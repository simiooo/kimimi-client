import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/kimi_theme.dart';
import '../../app/ui/kimimi_ui_kit.dart';
import '../../l10n/l10n.dart';
import '../auth/domain/invite_link.dart';
import '../hosts/domain/address_autofill.dart';
import '../hosts/domain/connection_qr_parser.dart';
import '../hosts/ui/gateway_address_field.dart';
import 'onboarding_models.dart';
import 'onboarding_prefs_store.dart';

enum OnboardingConnectMethod { scan, paste, manual }

/// 两幕首次使用引导：欢迎探索与连接页，仅在确认连接时写入一次。
class OnboardingFlowPage extends StatefulWidget {
  const OnboardingFlowPage({
    super.key,
    required this.onConnect,
    this.onSkip,
    this.onDone,
    this.onLogin,
    this.onInviteLink,
    this.onBootstrapLink,
    this.readClipboard,
    this.onScanQr,
    this.probeConnection,
    this.addressProbe,
    this.onConnectFinished,
    this.prefsStore,
    this.pageTransitionDuration = const Duration(milliseconds: 360),
  });

  final OnboardingConnectCallback onConnect;
  final VoidCallback? onSkip;
  final VoidCallback? onDone;

  /// 生产一步登录回调（非空时手动/扫码/链接均在第 2 步内完成登录并直达目标页）。
  final OnboardingLoginCallback? onLogin;
  final void Function(String baseUrl, String code)? onInviteLink;

  /// 扫码/粘贴识别到 `kimiapp://bootstrap` 链接时直接进入统一认证初始化面板。
  final Future<void> Function(String baseUrl, String bootstrapToken)?
  onBootstrapLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? onScanQr;
  final Future<bool> Function(OnboardingConnectDraft draft)? probeConnection;

  /// 地址输入防抖连通校验（为空时不发起网络探测）。
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;

  /// 连接成功后带草稿回调（存在时替代 [onDone]，由路由决定进项目页或认证页）。
  final void Function(OnboardingConnectDraft draft)? onConnectFinished;
  final OnboardingPrefsStore? prefsStore;
  final Duration pageTransitionDuration;

  @override
  State<OnboardingFlowPage> createState() => _OnboardingFlowPageState();
}

class _OnboardingFlowPageState extends State<OnboardingFlowPage> {
  final PageController _pageController = PageController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _pasteTextController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final OnboardingPrefsStore _prefsStore;

  int _step = 0;
  OnboardingConnectMethod _method = OnboardingConnectMethod.manual;
  String _mode = 'gateway';
  bool _showAdvanced = false;
  bool _connecting = false;
  bool _finished = false;
  bool _completionWritten = false;
  String? _errorMessage;
  ParsedInviteLink? _invite;
  String? _pendingBootstrapToken;
  AddressProbeStatus _previewProbe = AddressProbeStatus.idle;

  @override
  void initState() {
    super.initState();
    _prefsStore = widget.prefsStore ?? InMemoryOnboardingPrefsStore();
    _addressController.addListener(_onFieldChanged);
    _nicknameController.addListener(_onFieldChanged);
    _usernameController.addListener(_onFieldChanged);
    _passwordController.addListener(_onFieldChanged);
    _keyController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _addressController.removeListener(_onFieldChanged);
    _nicknameController.removeListener(_onFieldChanged);
    _addressController.dispose();
    _pasteTextController.dispose();
    _nicknameController.dispose();
    _keyController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() {});
  }

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  String? _normalizeRaw(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.contains('://') && trimmed.length < 4) return null;
    return tryNormalizeGatewayAddressInput(trimmed);
  }

  String? get _normalizedAddress => _normalizeRaw(_addressController.text);

  String _displayNickname(AppLocalizations l10n) {
    final nickname = _nicknameController.text.trim();
    return nickname.isEmpty ? l10n.onbDefaultComputerName : nickname;
  }

  String? _trimmedOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  OnboardingConnectDraft? _currentDraft(AppLocalizations l10n) {
    final invite = _invite;
    if (invite != null) {
      return OnboardingConnectDraft(
        baseUrl: invite.baseUrl ?? '',
        nickname: _displayNickname(l10n),
        mode: _mode,
        isInvite: true,
        inviteCode: invite.code,
        accessKey: _trimmedOrNull(_keyController.text),
      );
    }
    final baseUrl = _normalizedAddress;
    if (baseUrl == null) return null;
    return OnboardingConnectDraft(
      baseUrl: baseUrl,
      nickname: _displayNickname(l10n),
      mode: _mode,
      isInvite: false,
      bootstrapToken: _pendingBootstrapToken,
      accessKey: _trimmedOrNull(_keyController.text),
    );
  }

  void _goToStep(int next) {
    if (next == _step || next < 0 || next > 1) return;
    setState(() {
      _step = next;
      _errorMessage = null;
    });
    if (!_pageController.hasClients) return;
    final duration = _reduceMotion
        ? Duration.zero
        : widget.pageTransitionDuration;
    if (duration <= Duration.zero) {
      _pageController.jumpToPage(next);
    } else {
      _pageController.animateToPage(
        next,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _markCompleted() async {
    if (_completionWritten) return;
    _completionWritten = true;
    try {
      await _prefsStore.setCompleted();
    } catch (_) {
      // 本地设置写入失败不应阻断引导完成。
    }
  }

  Future<void> _handleSkip() async {
    if (widget.onSkip != null) {
      widget.onSkip!();
      return;
    }
    await _markCompleted();
    if (!mounted) return;
    widget.onDone?.call();
  }

  Future<String?> _readClipboardText() async {
    try {
      if (widget.readClipboard != null) return await widget.readClipboard!();
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      return data?.text;
    } catch (_) {
      return null;
    }
  }

  bool _looksLikeInvite(String raw) {
    final lower = raw.toLowerCase();
    if (lower.startsWith('kimiapp://') || lower.startsWith('kimi-gateway://')) {
      return true;
    }
    if (lower.startsWith('{')) return true;
    if (lower.contains('://')) return false;
    if (raw.contains(' ') || raw.contains('/')) return false;
    if (raw.contains('.') || raw.contains(':')) return false;
    return RegExp(r'^[A-Za-z0-9_\-]{4,}$').hasMatch(raw);
  }

  void _applyRawInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final payload = parseConnectionQrPayload(trimmed);
    if (payload != null) {
      switch (payload.kind) {
        case ConnectionQrKind.bootstrap:
          final token = payload.token?.trim() ?? '';
          if (token.isEmpty) {
            setState(
              () => _errorMessage = L10n.of(context).onbUnrecognizedInput,
            );
            return;
          }
          if (payload.baseUrl.isNotEmpty) {
            _addressController.text = payload.baseUrl;
          }
          if (widget.onLogin != null) {
            setState(() {
              _invite = null;
              _pendingBootstrapToken = token;
              _mode = 'gateway';
              _errorMessage = null;
              _method = OnboardingConnectMethod.manual;
            });
            if (payload.baseUrl.isNotEmpty) {
              _addressController.text = payload.baseUrl;
            }
            _goToStep(1);
            return;
          }
          final callback = widget.onBootstrapLink;
          if (callback != null) {
            setState(() => _errorMessage = null);
            unawaited(
              callback(
                payload.baseUrl.isNotEmpty
                    ? payload.baseUrl
                    : (_normalizedAddress ?? ''),
                token,
              ),
            );
            return;
          }
          setState(() {
            _invite = null;
            _pendingBootstrapToken = token;
            _errorMessage = null;
            _method = OnboardingConnectMethod.manual;
          });
          _goToStep(1);
          return;
        case ConnectionQrKind.invite:
          final code = payload.inviteCode?.trim() ?? '';
          if (code.isEmpty) {
            setState(
              () => _errorMessage = L10n.of(context).onbUnrecognizedInput,
            );
            return;
          }
          final baseUrl = payload.baseUrl;
          if (baseUrl.isNotEmpty) {
            _addressController.text = baseUrl;
          }
          setState(() {
            _invite = ParsedInviteLink(
              baseUrl: baseUrl.isEmpty ? null : baseUrl,
              code: code,
            );
            _pendingBootstrapToken = null;
            _errorMessage = null;
            if (widget.onLogin != null) {
              _method = OnboardingConnectMethod.manual;
              _mode = 'gateway';
            }
          });
          _goToStep(1);
          return;
        case ConnectionQrKind.address:
          setState(() {
            _invite = null;
            _pendingBootstrapToken = null;
            _errorMessage = null;
            _method = OnboardingConnectMethod.manual;
          });
          _addressController.text = payload.baseUrl;
          _goToStep(1);
          return;
      }
    }
    if (_looksLikeInvite(trimmed)) {
      ParsedInviteLink parsed;
      try {
        parsed = parseInviteLink(trimmed);
      } on FormatException {
        setState(() => _errorMessage = L10n.of(context).onbUnrecognizedInput);
        return;
      }
      final baseUrl = parsed.baseUrl;
      if (baseUrl != null && baseUrl.isNotEmpty) {
        _addressController.text = baseUrl;
      }
      setState(() {
        _invite = parsed;
        _pendingBootstrapToken = null;
        _errorMessage = null;
      });
      _goToStep(1);
      return;
    }
    if (_normalizeRaw(trimmed) == null) {
      setState(() {
        _invite = null;
        _errorMessage = L10n.of(context).onbUnrecognizedInput;
      });
      return;
    }
    setState(() {
      _invite = null;
      _pendingBootstrapToken = null;
      _errorMessage = null;
      _method = OnboardingConnectMethod.manual;
    });
    _addressController.text = trimmed;
    _goToStep(1);
  }

  Future<void> _pasteFromClipboard() async {
    final text = await _readClipboardText();
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) return;
    final trimmed = text.trim();
    if (_pasteTextController.text != trimmed) {
      _pasteTextController.text = trimmed;
    }
    _applyRawInput(trimmed);
  }

  void _onPasteFieldChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    final recognized =
        parseConnectionQrPayload(trimmed) != null ||
        _looksLikeInvite(trimmed) ||
        _normalizeRaw(trimmed) != null;
    if (!recognized) return;
    _applyRawInput(trimmed);
  }

  Future<void> _scan() async {
    if (_connecting) return;
    String? raw;
    try {
      raw = await widget.onScanQr?.call(context);
    } catch (_) {
      raw = null;
    }
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    _applyRawInput(raw);
  }

  void _selectMethodFromStep(OnboardingConnectMethod method) {
    if (method == _method && _errorMessage == null) return;
    setState(() {
      _method = method;
      _previewProbe = AddressProbeStatus.idle;
      if (method != OnboardingConnectMethod.paste) _invite = null;
      _errorMessage = null;
    });
  }

  Future<void> _handleAcceptInvite() async {
    final invite = _invite;
    final handler = widget.onInviteLink;
    if (invite == null || handler == null || _connecting || _finished) return;
    _connecting = true;
    setState(() => _errorMessage = null);
    await _markCompleted();
    if (!mounted) return;
    _connecting = false;
    _finished = true;
    setState(() {});
    handler(invite.baseUrl ?? '', invite.code);
  }

  Future<void> _handleOneStepLogin() async {
    final callback = widget.onLogin;
    if (callback == null || _connecting || _finished) return;
    final l10n = L10n.of(context);
    final draft = _currentDraft(l10n);
    if (draft == null || draft.baseUrl.isEmpty) return;
    _connecting = true;
    setState(() => _errorMessage = null);
    String? error;
    try {
      error = await callback(
        draft,
        _usernameController.text.trim(),
        _passwordController.text,
      );
    } catch (_) {
      error = l10n.onbConnectFailed;
    }
    if (!mounted) return;
    if (error != null && error.isNotEmpty) {
      setState(() {
        _connecting = false;
        _errorMessage = error;
      });
      return;
    }
    await _markCompleted();
    if (!mounted) return;
    _finished = true;
    setState(() => _connecting = false);
  }

  Future<void> _handleConnect() async {
    if (_connecting || _finished) return;
    final l10n = L10n.of(context);
    final draft = _currentDraft(l10n);
    if (draft == null || draft.baseUrl.isEmpty) return;
    _connecting = true;
    setState(() => _errorMessage = null);
    try {
      final probe = widget.probeConnection;
      if (probe != null) {
        bool reachable = false;
        try {
          reachable = await probe(draft);
        } catch (_) {
          reachable = false;
        }
        if (!mounted) return;
        if (!reachable) {
          setState(() {
            _connecting = false;
            _errorMessage = l10n.onbConnectFailed;
          });
          return;
        }
      }
      bool ok = false;
      try {
        ok = await widget.onConnect(draft);
      } catch (_) {
        ok = false;
      }
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _connecting = false;
          _errorMessage = l10n.onbConnectFailed;
        });
        return;
      }
      await _markCompleted();
      if (!mounted) return;
      _finished = true;
      setState(() => _connecting = false);
      final finished = widget.onConnectFinished;
      if (finished != null) {
        finished(draft);
      } else {
        widget.onDone?.call();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _errorMessage = l10n.onbConnectFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                top: museFloatingHeaderInset(
                  context,
                  gap: kMuseHeaderBottomGap,
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        physics: const PageScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        onPageChanged: (index) {
                          if (!mounted || index == _step) return;
                          setState(() {
                            _step = index;
                            _errorMessage = null;
                          });
                        },
                        children: [
                          _buildIntroStep(context),
                          _buildConnectStep(context),
                        ],
                      ),
                    ),
                    _buildProgress(context),
                    _buildBottomBar(context),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: topInset + kMuseHeaderTopOffset,
            left: 16,
            right: 16,
            child: _buildHeader(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return SizedBox(
      height: kMuseHeaderButtonExtent,
      child: Row(
        children: [
          if (_step > 0)
            MuseCircleButton(
              key: const ValueKey('onboarding_back'),
              icon: Icons.arrow_back_rounded,
              tooltip: l10n.commonBack,
              onPressed: _connecting ? null : () => _goToStep(_step - 1),
            ),
          const Spacer(),
          PressableScale(
            key: const ValueKey('onboarding_skip'),
            onTap: _handleSkip,
            borderRadius: BorderRadius.circular(kMuseHeaderButtonExtent / 2),
            child: Material(
              color: tokens.bgElevated,
              shape: const StadiumBorder(),
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMuseHeaderButtonExtent,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: Text(
                      l10n.onbSkip,
                      style: TextStyle(
                        fontSize: tokens.fontBase,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                        fontFamilyFallback: kimiFontFallback,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 2; i++)
              GestureDetector(
                key: ValueKey('onboarding_progress_tap_$i'),
                behavior: HitTestBehavior.opaque,
                onTap: _connecting ? null : () => _goToStep(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 8,
                  ),
                  child: AnimatedContainer(
                    key: ValueKey('onboarding_progress_$i'),
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    width: i == _step ? 24 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _step ? scheme.primary : tokens.borderStrong,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: switch (_step) {
        0 => _buildIntroActions(context),
        _ => _buildConnectAction(context),
      },
    );
  }

  Widget _primaryButton({
    Key? key,
    required String label,
    IconData? icon,
    Widget? leading,
    VoidCallback? onPressed,
  }) {
    final tokens = KimiTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        key: key,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: tokens.brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: tokens.bgSurface,
          disabledForegroundColor: tokens.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          side: BorderSide.none,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          textStyle: TextStyle(
            fontSize: tokens.fontLg,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: kimiFontFallback,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading, const SizedBox(width: 8)],
            Text(label),
            if (icon != null) ...[
              const SizedBox(width: 6),
              Icon(icon, size: 20),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildIntroActions(BuildContext context) {
    final l10n = L10n.of(context);
    return _primaryButton(
      key: const ValueKey('onboarding_start'),
      label: l10n.onbStart,
      icon: Icons.arrow_forward_rounded,
      onPressed: () => _goToStep(1),
    );
  }

  Widget _buildConnectAction(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    if (widget.onLogin != null) {
      final draft = _currentDraft(l10n);
      final hasAddress = draft != null && draft.baseUrl.isNotEmpty;
      final credsOk = _mode == 'direct'
          ? (draft?.accessKey?.isNotEmpty ?? false)
          : (_usernameController.text.trim().isNotEmpty &&
                _passwordController.text.isNotEmpty);
      final enabled = !_connecting && !_finished && hasAddress && credsOk;
      return _primaryButton(
        key: const ValueKey('onboarding_primary_action'),
        label: _connecting ? l10n.onbConnecting : l10n.onbLoginConnectSubmit,
        icon: Icons.login_rounded,
        leading: _connecting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : null,
        onPressed: enabled ? _handleOneStepLogin : null,
      );
    }
    final invite = _invite;
    final inviteAction = invite != null && widget.onInviteLink != null;
    final draft = _currentDraft(l10n);
    final hasDraft =
        inviteAction || (draft != null && draft.baseUrl.isNotEmpty);
    final enabled = !_connecting && !_finished && hasDraft;
    final label = inviteAction
        ? l10n.onbAcceptInvite
        : (_connecting ? l10n.onbConnecting : l10n.onbConnect);
    return _primaryButton(
      key: const ValueKey('onboarding_primary_action'),
      label: label,
      icon: inviteAction ? Icons.arrow_forward_rounded : Icons.bolt_rounded,
      leading: _connecting
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: tokens.brand,
              ),
            )
          : null,
      onPressed: enabled
          ? () {
              if (inviteAction) {
                _handleAcceptInvite();
              } else {
                _handleConnect();
              }
            }
          : null,
    );
  }

  Widget _buildIntroStep(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final heroSize = (constraints.maxWidth * 0.56).clamp(120.0, 236.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight.isFinite
                  ? math.max(0, constraints.maxHeight)
                  : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                StaggerIn(
                  index: 0,
                  child: SizedBox(
                    width: heroSize,
                    height: heroSize,
                    child: CustomPaint(
                      painter: _HeroVisualPainter(
                        primary: theme.colorScheme.primary,
                        secondary: tokens.thinking,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: kMuseSectionGap),
                StaggerIn(
                  index: 1,
                  child: Text(
                    l10n.onbTitle,
                    key: const ValueKey('onboarding_title'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: tokens.textPrimary,
                      fontFamilyFallback: kimiFontFallback,
                    ),
                  ),
                ),
                const SizedBox(height: kMuseItemGap),
                StaggerIn(
                  index: 2,
                  child: Text(
                    l10n.onbSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: tokens.fontLg,
                      color: tokens.textSecondary,
                      fontFamilyFallback: kimiFontFallback,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _methodHint(AppLocalizations l10n, OnboardingConnectMethod method) {
    switch (method) {
      case OnboardingConnectMethod.scan:
        return l10n.onbMethodHintScan;
      case OnboardingConnectMethod.paste:
        return l10n.onbMethodHintPaste;
      case OnboardingConnectMethod.manual:
        return l10n.onbMethodHintManual;
    }
  }

  Widget _buildConnectStep(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    const methods = <OnboardingConnectMethod>[
      OnboardingConnectMethod.scan,
      OnboardingConnectMethod.paste,
      OnboardingConnectMethod.manual,
    ];
    final titles = <OnboardingConnectMethod, String>{
      OnboardingConnectMethod.scan: l10n.onbMethodScanTitle,
      OnboardingConnectMethod.paste: l10n.onbMethodPasteTitle,
      OnboardingConnectMethod.manual: l10n.onbMethodManualTitle,
    };
    const icons = <OnboardingConnectMethod, IconData>{
      OnboardingConnectMethod.scan: Icons.qr_code_scanner_rounded,
      OnboardingConnectMethod.paste: Icons.content_paste_rounded,
      OnboardingConnectMethod.manual: Icons.keyboard_alt_outlined,
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4, bottom: 12),
            child: Text(
              l10n.onbMethodsTitle,
              key: const ValueKey('onboarding_methods_title'),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          Container(
            height: 52,
            padding: const EdgeInsets.all(4),
            decoration: ShapeDecoration(
              color: tokens.bgElevated,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < methods.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _buildMethodTab(
                      method: methods[i],
                      icon: icons[methods[i]]!,
                      title: titles[methods[i]]!,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: Text(
              _methodHint(l10n, _method),
              key: ValueKey('onboarding_method_hint_${_method.name}'),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey(_method),
              child: _buildMethodBody(context),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              key: const ValueKey('onboarding_error'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.danger,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMethodTab({
    required OnboardingConnectMethod method,
    required IconData icon,
    required String title,
  }) {
    final tokens = KimiTokens.of(context);
    final selected = _method == method;
    return Material(
      color: selected ? tokens.brand : Colors.transparent,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        key: ValueKey('onboarding_method_${method.name}'),
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        onTap: _connecting ? null : () => _selectMethodFromStep(method),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : tokens.textSecondary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : tokens.textSecondary,
                    fontFamilyFallback: kimiFontFallback,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMethodBody(BuildContext context) {
    return switch (_method) {
      OnboardingConnectMethod.scan => _buildScanBody(context),
      OnboardingConnectMethod.paste => _buildPasteBody(context),
      OnboardingConnectMethod.manual => _buildManualBody(context),
    };
  }

  Widget _buildScanBody(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Icon(Icons.qr_code_2_rounded, size: 56, color: tokens.brand),
          const SizedBox(height: kMuseGroupGap),
          Text(
            l10n.onbMethodHintScan,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
              fontFamilyFallback: kimiFontFallback,
            ),
          ),
          const SizedBox(height: kMuseCardPadding),
          PressableScale(
            onTap: _connecting ? null : _scan,
            borderRadius: BorderRadius.circular(23),
            child: Material(
              color: tokens.brand,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(23),
              ),
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 132, minHeight: 46),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 11,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.onbScanButton,
                        style: TextStyle(
                          fontSize: tokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontFamilyFallback: kimiFontFallback,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasteBody(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return TextField(
      key: const ValueKey('onboarding_paste_field'),
      controller: _pasteTextController,
      enabled: !_connecting,
      minLines: 1,
      maxLines: 2,
      keyboardType: TextInputType.url,
      onChanged: _onPasteFieldChanged,
      decoration: InputDecoration(
        filled: true,
        fillColor: tokens.bgElevated,
        hintText: l10n.onbPasteBoxLabel,
        prefixIcon: const Icon(Icons.link_rounded, size: 20),
        suffixIcon: IconButton(
          key: const ValueKey('onboarding_paste_box'),
          tooltip: l10n.onbPasteInviteTooltip,
          onPressed: _connecting ? null : _pasteFromClipboard,
          icon: Icon(Icons.content_paste_go_rounded, color: tokens.brand),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }

  Widget _buildAdvancedToggle(KimiTokens tokens, AppLocalizations l10n) {
    return Tooltip(
      message: l10n.onbMoreTooltip,
      child: PressableScale(
        key: const ValueKey('onboarding_advanced_toggle'),
        onTap: () => setState(() => _showAdvanced = !_showAdvanced),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _showAdvanced ? Icons.expand_less_rounded : Icons.tune_rounded,
                size: 18,
                color: tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.onbMoreLabel,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                  fontFamilyFallback: kimiFontFallback,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _flatFieldDecoration(
    KimiTokens tokens, {
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: tokens.bgCanvas,
      prefixIcon: Icon(icon, size: 20),
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _buildAccessKeyField(KimiTokens tokens, AppLocalizations l10n) {
    return TextField(
      key: const ValueKey('onboarding_key_field'),
      controller: _keyController,
      enabled: !_connecting,
      obscureText: true,
      decoration: _flatFieldDecoration(
        tokens,
        hint: widget.onLogin != null ? l10n.onbDirectKeyHint : l10n.onbKeyHint,
        icon: Icons.lock_outline,
      ),
    );
  }

  Widget _buildManualBody(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final isProdLogin = widget.onLogin != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isProdLogin && _pendingBootstrapToken != null) ...[
            Text(
              l10n.onbBootPrefillHint,
              key: const ValueKey('onboarding_boot_hint'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.brand),
            ),
            const SizedBox(height: 12),
          ] else if (isProdLogin && _invite != null) ...[
            Text(
              l10n.onbInvitePrefillHint,
              key: const ValueKey('onboarding_invite_hint'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.brand),
            ),
            const SizedBox(height: 12),
          ],
          GatewayAddressField(
            fieldKey: const ValueKey('onboarding_address_field'),
            controller: _addressController,
            enabled: !_connecting,
            textInputAction: TextInputAction.done,
            addressProbe: widget.addressProbe,
            onProbeStateChanged: (status) {
              if (!mounted || _previewProbe == status) return;
              setState(() => _previewProbe = status);
            },
            previewKey: const ValueKey('onboarding_address_preview'),
            statusKey: const ValueKey('onboarding_address_probe_status'),
            decoration:
                _flatFieldDecoration(
                  tokens,
                  hint: l10n.onbAddressHint,
                  icon: Icons.computer_outlined,
                ).copyWith(
                  prefixIcon: const Icon(Icons.computer_outlined, size: 20),
                ),
          ),
          if (_previewProbe != AddressProbeStatus.idle)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _buildPreviewProbeBadge(tokens, l10n),
              ),
            ),
          if (isProdLogin) ...[
            const SizedBox(height: 10),
            if (_mode == 'gateway') ...[
              TextField(
                key: const ValueKey('onboarding_username_field'),
                controller: _usernameController,
                enabled: !_connecting,
                autocorrect: false,
                decoration: _flatFieldDecoration(
                  tokens,
                  hint: l10n.authUsernameHint,
                  icon: Icons.person_outline,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('onboarding_password_field'),
                controller: _passwordController,
                enabled: !_connecting,
                obscureText: true,
                decoration: _flatFieldDecoration(
                  tokens,
                  hint: l10n.authPasswordHint,
                  icon: Icons.lock_outline,
                ),
              ),
            ] else
              _buildAccessKeyField(tokens, l10n),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: _buildAdvancedToggle(tokens, l10n),
          ),
          FluidExpand(
            expanded: _showAdvanced,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const ValueKey('onboarding_nickname_field'),
                    controller: _nicknameController,
                    enabled: !_connecting,
                    decoration: _flatFieldDecoration(
                      tokens,
                      hint: l10n.onbNicknameHint,
                      icon: Icons.badge_outlined,
                    ),
                  ),
                  if (!isProdLogin) ...[
                    const SizedBox(height: 10),
                    _buildAccessKeyField(tokens, l10n),
                  ],
                  const SizedBox(height: 10),
                  SpringSegmented<String>(
                    selected: _mode,
                    compact: true,
                    height: 40,
                    options: [
                      SegmentOption(
                        value: 'gateway',
                        label: l10n.hostModeGatewayLabel,
                      ),
                      SegmentOption(
                        value: 'direct',
                        label: l10n.hostModeDirectLabel,
                      ),
                    ],
                    onChanged: (value) => setState(() => _mode = value),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewProbeBadge(KimiTokens tokens, AppLocalizations l10n) {
    switch (_previewProbe) {
      case AddressProbeStatus.probing:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 6),
            Text(
              l10n.onbPreviewChecking,
              style: TextStyle(
                fontSize: tokens.fontXs,
                color: tokens.textSecondary,
              ),
            ),
          ],
        );
      case AddressProbeStatus.ok:
      case AddressProbeStatus.fail:
      case AddressProbeStatus.idle:
        final isOk = _previewProbe == AddressProbeStatus.ok;
        final isFail = _previewProbe == AddressProbeStatus.fail;
        final dotColor = isOk
            ? tokens.success
            : (isFail ? tokens.danger : tokens.textTertiary);
        final text = isOk
            ? l10n.hostAddressProbeOk
            : (isFail ? l10n.onbPreviewOffline : l10n.onbPreviewUnverified);
        return Row(
          key: const ValueKey('onboarding_preview_probe_status'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(fontSize: tokens.fontXs, color: dotColor),
            ),
          ],
        );
    }
  }
}

class _HeroVisualPainter extends CustomPainter {
  const _HeroVisualPainter({required this.primary, required this.secondary});

  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [primary.withValues(alpha: 0.22), primary.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glow);

    final bigSide = size.shortestSide * 0.54;
    canvas.save();
    canvas.translate(
      center.dx - size.width * 0.12,
      center.dy - size.height * 0.12,
    );
    canvas.rotate(-0.2);
    final bigRect = Rect.fromCenter(
      center: Offset.zero,
      width: bigSide,
      height: bigSide,
    );
    final bigPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary.withValues(alpha: 0.92),
          primary.withValues(alpha: 0.5),
        ],
      ).createShader(bigRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bigRect, Radius.circular(bigSide * 0.28)),
      bigPaint,
    );
    canvas.restore();

    final midSide = size.shortestSide * 0.42;
    canvas.save();
    canvas.translate(
      center.dx + size.width * 0.14,
      center.dy + size.height * 0.14,
    );
    canvas.rotate(0.28);
    final midRect = Rect.fromCenter(
      center: Offset.zero,
      width: midSide,
      height: midSide,
    );
    final midPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          secondary.withValues(alpha: 0.75),
          secondary.withValues(alpha: 0.28),
        ],
      ).createShader(midRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(midRect, Radius.circular(midSide * 0.3)),
      midPaint,
    );
    canvas.restore();

    final dotRadius = size.shortestSide * 0.11;
    final dotOffset = Offset(
      center.dx - size.width * 0.22,
      center.dy + size.height * 0.2,
    );
    canvas.drawCircle(
      dotOffset,
      dotRadius,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawCircle(dotOffset, dotRadius * 0.48, Paint()..color = primary);

    canvas.drawCircle(
      Offset(center.dx + size.width * 0.24, center.dy - size.height * 0.22),
      dotRadius * 0.42,
      Paint()..color = secondary.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroVisualPainter oldDelegate) {
    return oldDelegate.primary != primary || oldDelegate.secondary != secondary;
  }
}
