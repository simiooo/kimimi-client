import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/kimi_theme.dart';
import '../../app/ui/kimimi_ui_kit.dart';
import '../../l10n/l10n.dart';
import '../auth/domain/bootstrap_link.dart';
import '../auth/domain/invite_link.dart';
import '../hosts/domain/address_autofill.dart';
import '../hosts/ui/gateway_address_field.dart';
import 'onboarding_models.dart';
import 'onboarding_prefs_store.dart';

enum OnboardingConnectMethod { scan, paste, manual }

/// 三幕首次使用引导：本地自由探索预览，仅在最后一幕确认连接时写入一次。
class OnboardingFlowPage extends StatefulWidget {
  const OnboardingFlowPage({
    super.key,
    required this.onConnect,
    this.onSkip,
    this.onDone,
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
  final void Function(String baseUrl, String code)? onInviteLink;

  /// 扫码/粘贴识别到 `kimiapp://bootstrap` 链接时直接进入统一认证初始化面板。
  final Future<void> Function(String baseUrl, String bootstrapToken)?
  onBootstrapLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? onScanQr;
  final Future<bool> Function(OnboardingConnectDraft draft)? probeConnection;

  /// 地址输入防抖连通校验（为空时不发起网络探测）。
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;

  /// 连接成功后带草稿回调（存在时替代 [onDone]，由路由决定进收件箱或认证页）。
  final void Function(OnboardingConnectDraft draft)? onConnectFinished;
  final OnboardingPrefsStore? prefsStore;
  final Duration pageTransitionDuration;

  @override
  State<OnboardingFlowPage> createState() => _OnboardingFlowPageState();
}

class _OnboardingFlowPageState extends State<OnboardingFlowPage> {
  final PageController _pageController = PageController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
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

  @override
  void initState() {
    super.initState();
    _prefsStore = widget.prefsStore ?? InMemoryOnboardingPrefsStore();
    _addressController.addListener(_onFieldChanged);
    _nicknameController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _addressController.removeListener(_onFieldChanged);
    _nicknameController.removeListener(_onFieldChanged);
    _addressController.dispose();
    _nicknameController.dispose();
    _keyController.dispose();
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
    if (next == _step || next < 0 || next > 2) return;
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
    if (isBootstrapLink(trimmed)) {
      ParsedBootstrapLink parsed;
      try {
        parsed = parseBootstrapLink(trimmed);
      } on FormatException {
        setState(() => _errorMessage = L10n.of(context).onbUnrecognizedInput);
        return;
      }
      if (parsed.hasBaseUrl) {
        _addressController.text = parsed.baseUrl!;
      }
      final callback = widget.onBootstrapLink;
      if (callback != null) {
        setState(() => _errorMessage = null);
        unawaited(
          callback(parsed.baseUrl ?? _normalizedAddress ?? '', parsed.token),
        );
        return;
      }
      setState(() {
        _invite = null;
        _pendingBootstrapToken = parsed.token;
        _errorMessage = null;
        _method = OnboardingConnectMethod.manual;
      });
      _goToStep(2);
      return;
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
      _goToStep(2);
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
    _goToStep(2);
  }

  Future<void> _pasteFromClipboard() async {
    final text = await _readClipboardText();
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) return;
    _applyRawInput(text);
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

  void _onMethodChanged(OnboardingConnectMethod method) {
    if (method == _method) return;
    setState(() {
      _method = method;
      _invite = null;
      _errorMessage = null;
    });
  }

  void _selectMethodFromStep(OnboardingConnectMethod method) {
    if (method == _method && _errorMessage == null) return;
    setState(() {
      _method = method;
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
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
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
                  _buildCapabilitiesStep(context),
                  _buildConnectStep(context),
                ],
              ),
            ),
            _buildProgress(context),
            _buildBottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            if (_step > 0)
              IconButton(
                key: const ValueKey('onboarding_back'),
                icon: const Icon(Icons.arrow_back_rounded, size: 22),
                tooltip: l10n.commonBack,
                onPressed: _connecting ? null : () => _goToStep(_step - 1),
              )
            else
              const SizedBox(width: 48),
            const Spacer(),
            if (_step < 2)
              TextButton(
                key: const ValueKey('onboarding_skip'),
                onPressed: _handleSkip,
                child: Text(l10n.onbSkip),
              )
            else
              const SizedBox(width: 48, height: 44),
          ],
        ),
      ),
    );
  }

  Widget _buildProgress(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            GestureDetector(
              key: ValueKey('onboarding_progress_tap_$i'),
              behavior: HitTestBehavior.opaque,
              onTap: _connecting ? null : () => _goToStep(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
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
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: switch (_step) {
        0 => _buildIntroActions(context),
        1 => _primaryButton(
          key: const ValueKey('onboarding_next'),
          label: l10n.commonNext,
          icon: Icons.arrow_forward_rounded,
          onPressed: () => _goToStep(2),
        ),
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
      height: 52,
      child: FilledButton(
        key: key,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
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
    return Row(
      children: [
        Expanded(
          child: _primaryButton(
            key: const ValueKey('onboarding_start'),
            label: l10n.onbStart,
            icon: Icons.arrow_forward_rounded,
            onPressed: () => _goToStep(1),
          ),
        ),
        const SizedBox(width: 12),
        IconPillAction(
          key: const ValueKey('onboarding_paste_entry'),
          icon: Icons.content_paste_rounded,
          tooltip: L10n.of(context).onbPasteInviteTooltip,
          onTap: _connecting ? null : _pasteFromClipboard,
        ),
      ],
    );
  }

  Widget _buildConnectAction(BuildContext context) {
    final l10n = L10n.of(context);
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
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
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
                const SizedBox(height: 28),
                StaggerIn(
                  index: 1,
                  child: Text(
                    l10n.onbTitle,
                    key: const ValueKey('onboarding_title'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: tokens.textPrimary,
                      fontFamilyFallback: kimiFontFallback,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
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

  Widget _buildCapabilitiesStep(BuildContext context) {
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
    final subtitles = <OnboardingConnectMethod, String>{
      OnboardingConnectMethod.scan: l10n.onbMethodScanSubtitle,
      OnboardingConnectMethod.paste: l10n.onbMethodPasteSubtitle,
      OnboardingConnectMethod.manual: l10n.onbMethodManualSubtitle,
    };
    const icons = <OnboardingConnectMethod, IconData>{
      OnboardingConnectMethod.scan: Icons.qr_code_scanner_rounded,
      OnboardingConnectMethod.paste: Icons.content_paste_rounded,
      OnboardingConnectMethod.manual: Icons.keyboard_alt_outlined,
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4, bottom: 14),
            child: Text(
              l10n.onbMethodsTitle,
              key: const ValueKey('onboarding_methods_title'),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          for (var i = 0; i < methods.length; i++) ...[
            StaggerIn(
              index: i,
              child: _MethodCard(
                key: ValueKey('onboarding_method_${methods[i].name}'),
                icon: icons[methods[i]]!,
                title: titles[methods[i]]!,
                subtitle: subtitles[methods[i]]!,
                selected: _method == methods[i],
                onTap: () => _selectMethodFromStep(methods[i]),
              ),
            ),
            if (i != methods.length - 1) const SizedBox(height: 12),
          ],
          const SizedBox(height: 14),
          FluidExpand(
            expanded: true,
            child: AnimatedSwitcher(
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
          ),
        ],
      ),
    );
  }

  Widget _buildConnectStep(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final hasPreview =
        _invite != null ||
        (_method == OnboardingConnectMethod.manual &&
            _normalizedAddress != null);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4, bottom: 14),
            child: Text(
              l10n.onbConnectTitle,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          SpringSegmented<OnboardingConnectMethod>(
            selected: _method,
            onChanged: _onMethodChanged,
            compact: true,
            options: [
              SegmentOption(
                value: OnboardingConnectMethod.scan,
                label: l10n.onbSegmentScan,
                icon: Icons.qr_code_scanner,
              ),
              SegmentOption(
                value: OnboardingConnectMethod.paste,
                label: l10n.onbSegmentPaste,
                icon: Icons.content_paste_go,
              ),
              SegmentOption(
                value: OnboardingConnectMethod.manual,
                label: l10n.onbMethodManualTitle,
                icon: Icons.keyboard_alt_outlined,
              ),
            ],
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
          if (_invite != null) ...[
            const SizedBox(height: 16),
            _buildInvitePreviewCard(context),
          ] else if (_method == OnboardingConnectMethod.manual &&
              _normalizedAddress != null) ...[
            const SizedBox(height: 16),
            _buildDevicePreviewCard(context),
          ],
          if (_errorMessage != null && !hasPreview) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusXl + 4),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.bgElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tokens.borderStrong, width: 1.5),
            ),
            child: Icon(
              Icons.qr_code_2_rounded,
              size: 60,
              color: tokens.textTertiary,
            ),
          ),
          const SizedBox(height: 18),
          PressableScale(
            onTap: _connecting ? null : _scan,
            borderRadius: BorderRadius.circular(22),
            child: Material(
              color: scheme.primary,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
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
    final scheme = Theme.of(context).colorScheme;
    return PressableScale(
      key: const ValueKey('onboarding_paste_box'),
      onTap: _connecting ? null : _pasteFromClipboard,
      borderRadius: BorderRadius.circular(tokens.radiusXl + 4),
      child: Container(
        height: 132,
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.06),
            tokens.bgSurface,
          ),
          borderRadius: BorderRadius.circular(tokens.radiusXl + 4),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.content_paste_rounded, size: 34, color: scheme.primary),
            const SizedBox(height: 10),
            Text(
              l10n.onbPasteBoxLabel,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualBody(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GatewayAddressField(
          fieldKey: const ValueKey('onboarding_address_field'),
          controller: _addressController,
          enabled: !_connecting,
          textInputAction: TextInputAction.done,
          addressProbe: widget.addressProbe,
          previewKey: const ValueKey('onboarding_address_preview'),
          statusKey: const ValueKey('onboarding_address_probe_status'),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.computer_outlined, size: 20),
            hintText: l10n.onbAddressHint,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: IconPillAction(
            key: const ValueKey('onboarding_advanced_toggle'),
            icon: _showAdvanced
                ? Icons.expand_less_rounded
                : Icons.tune_rounded,
            label: l10n.onbMoreLabel,
            selected: _showAdvanced,
            tooltip: l10n.onbMoreTooltip,
            onTap: () => setState(() => _showAdvanced = !_showAdvanced),
          ),
        ),
        FluidExpand(
          expanded: _showAdvanced,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const ValueKey('onboarding_nickname_field'),
                  controller: _nicknameController,
                  enabled: !_connecting,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                    hintText: l10n.onbNicknameHint,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('onboarding_key_field'),
                  controller: _keyController,
                  enabled: !_connecting,
                  obscureText: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    hintText: l10n.onbKeyHint,
                  ),
                ),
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
    );
  }

  Widget _previewShell({required Widget child, Key? key}) {
    final tokens = KimiTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: key,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.08),
          tokens.bgSurface,
        ),
        borderRadius: BorderRadius.circular(tokens.radiusXl + 4),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
      ),
      child: child,
    );
  }

  Widget _previewError(BuildContext context) {
    if (_errorMessage == null) return const SizedBox.shrink();
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        _errorMessage!,
        key: const ValueKey('onboarding_error'),
        style: TextStyle(
          fontSize: tokens.fontSm,
          color: tokens.danger,
          fontFamilyFallback: kimiFontFallback,
        ),
      ),
    );
  }

  Widget _buildDevicePreviewCard(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final scheme = Theme.of(context).colorScheme;
    final baseUrl = _normalizedAddress;
    if (baseUrl == null) return const SizedBox.shrink();
    final displayAddress = baseUrl.replaceFirst(RegExp(r'^https?://'), '');
    return _previewShell(
      key: const ValueKey('onboarding_device_preview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [scheme.primary, tokens.thinking],
                  ),
                ),
                child: const Icon(
                  Icons.computer_rounded,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayNickname(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: tokens.fontLg,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                        fontFamilyFallback: kimiFontFallback,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayAddress,
                      key: const ValueKey('onboarding_preview_address'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.textSecondary,
                        fontFamilyFallback: kimiMonoFontFallback,
                      ),
                    ),
                  ],
                ),
              ),
              const StatusBreathDot(),
            ],
          ),
          _previewError(context),
        ],
      ),
    );
  }

  Widget _buildInvitePreviewCard(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final scheme = Theme.of(context).colorScheme;
    final invite = _invite!;
    final baseUrl = invite.baseUrl ?? '';
    final displayAddress = baseUrl.isEmpty
        ? null
        : baseUrl.replaceFirst(RegExp(r'^https?://'), '');
    return _previewShell(
      key: const ValueKey('onboarding_invite_preview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [scheme.primary, tokens.thinking],
                  ),
                ),
                child: const Icon(
                  Icons.computer_rounded,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.onbInviteReceived,
                      style: TextStyle(
                        fontSize: tokens.fontLg,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                        fontFamilyFallback: kimiFontFallback,
                      ),
                    ),
                    if (displayAddress != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        displayAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontSm,
                          color: tokens.textSecondary,
                          fontFamilyFallback: kimiMonoFontFallback,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const StatusBreathDot(),
            ],
          ),
          _previewError(context),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(tokens.radiusXl + 4);
    return PressableScale(
      onTap: onTap,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? tokens.brandSoft : tokens.bgElevated,
          borderRadius: radius,
          border: Border.all(
            color: selected ? scheme.primary : tokens.borderSubtle,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Stack(
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : tokens.brandSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: selected ? Colors.white : scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontLg,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                          fontFamilyFallback: kimiFontFallback,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontSm,
                          color: tokens.textSecondary,
                          fontFamilyFallback: kimiFontFallback,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      Icons.check_circle,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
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
