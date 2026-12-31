import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/instance_admin_api.dart';
import '../domain/kimi_account_models.dart';
import 'admin_common.dart';

Future<bool?> showKimiOAuthLoginSheet(
  BuildContext context, {
  required InstanceAdminApi api,
  String initialRegion = 'mainland-cn',
  OAuthFlowInfo? existingFlow,
}) {
  final tokens = KimiTokens.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: tokens.bgElevated,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: KimiOAuthLoginSheet(
          api: api,
          initialRegion: initialRegion,
          existingFlow: existingFlow,
        ),
      );
    },
  );
}

class KimiOAuthLoginSheet extends StatefulWidget {
  const KimiOAuthLoginSheet({
    super.key,
    required this.api,
    required this.initialRegion,
    this.existingFlow,
  });

  final InstanceAdminApi api;
  final String initialRegion;
  final OAuthFlowInfo? existingFlow;

  @override
  State<KimiOAuthLoginSheet> createState() => _KimiOAuthLoginSheetState();
}

class _KimiOAuthLoginSheetState extends State<KimiOAuthLoginSheet>
    with WidgetsBindingObserver {
  OAuthFlowInfo? _flow;
  late String _region;
  String? _statusOverride;
  String? _errorText;
  bool _busyStart = false;
  bool _pollInFlight = false;
  bool _done = false;
  Timer? _ticker;
  int _secondsSincePoll = 0;

  @override
  void initState() {
    super.initState();
    _region = widget.initialRegion;
    WidgetsBinding.instance.addObserver(this);
    final existing = widget.existingFlow;
    if (existing != null && existing.isPending) {
      _flow = existing;
      _startTicker();
    } else {
      unawaited(_startLogin());
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _ticker?.cancel();
      _ticker = null;
    } else if (state == AppLifecycleState.resumed) {
      _startTicker();
      if (_flow != null && _flow!.isPending && !_done) {
        unawaited(_poll());
      }
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    if (_done || _flow == null || !_flow!.isPending) return;
    _secondsSincePoll = 0;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _done || _flow == null || !_flow!.isPending) {
        _ticker?.cancel();
        _ticker = null;
        return;
      }
      final expires = _flow!.expiresAt;
      if (expires != null && DateTime.now().isAfter(expires.toLocal())) {
        _ticker?.cancel();
        setState(() => _statusOverride = L10n.of(context).kimiOauthExpired);
        return;
      }
      final intervalSec = _flow!.intervalSec < 2 ? 2 : _flow!.intervalSec;
      _secondsSincePoll += 1;
      if (_secondsSincePoll >= intervalSec) {
        unawaited(_poll());
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _startLogin({bool force = false}) async {
    if (_busyStart || _done) return;
    setState(() {
      _busyStart = true;
      _errorText = null;
      _statusOverride = null;
    });
    try {
      final flow = await widget.api.oauthLoginStart(
        region: _region,
        force: force,
      );
      if (!mounted) return;
      setState(() {
        _flow = flow;
        _busyStart = false;
      });
      _secondsSincePoll = 0;
      if (flow != null && flow.isAuthenticated) {
        await _onAuthenticated();
        return;
      }
      if (flow == null || !flow.isPending) {
        setState(() => _statusOverride = l10nOrContextStatus(flow));
      } else {
        _startTicker();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyStart = false;
        _errorText = friendlyInstanceAdminError(L10n.of(context), error);
      });
    }
  }

  String l10nOrContextStatus(OAuthFlowInfo? flow) {
    if (flow == null) return L10n.current.kimiOauthCancelled;
    return oauthStatusMessage(L10n.current, flow.status);
  }

  Future<void> _poll() async {
    if (_pollInFlight || _done || !mounted) return;
    _pollInFlight = true;
    _secondsSincePoll = 0;
    try {
      final flow = await widget.api.oauthLoginPoll();
      if (!mounted || _done) return;
      if (flow == null) {
        // 流程被其他管理员取消或在上游消失：保持安静可重新发起。
        _ticker?.cancel();
        setState(() => _statusOverride = L10n.of(context).kimiOauthCancelled);
        return;
      }
      if (flow.isAuthenticated) {
        await _onAuthenticated();
        return;
      }
      if (!flow.isPending) {
        _ticker?.cancel();
        setState(() {
          _flow = flow;
          _statusOverride = oauthStatusMessage(L10n.of(context), flow.status);
        });
        return;
      }
      setState(() {
        _flow = flow;
        _statusOverride = null;
      });
      _startTickerIfNeeded();
    } catch (_) {
      // 弱网单次轮询失败不打断倒计时，下个周期自动重试。
    } finally {
      _pollInFlight = false;
    }
  }

  void _startTickerIfNeeded() {
    if (_ticker == null && _flow != null && _flow!.isPending && !_done) {
      _startTicker();
    }
  }

  Future<void> _onAuthenticated() async {
    if (_done) return;
    _done = true;
    _ticker?.cancel();
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _cancelFlowOnHost() async {
    _ticker?.cancel();
    try {
      await widget.api.oauthLoginCancel();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  Future<void> _openBrowser() async {
    final flow = _flow;
    if (flow == null) return;
    final url = flow.verificationUriComplete.isNotEmpty
        ? flow.verificationUriComplete
        : flow.verificationUri;
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  String _mmss(Duration d) {
    final totalSec = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final flow = _flow;
    final pending =
        flow != null &&
        flow.isPending &&
        _statusOverride == null &&
        (flow.expiresAt == null ||
            !DateTime.now().isAfter(flow.expiresAt!.toLocal()));

    final Duration remaining = pending && flow.expiresAt != null
        ? flow.expiresAt!.toLocal().difference(DateTime.now())
        : Duration(seconds: flow?.expiresInSec ?? 0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.borderStrong,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                kimiKAvatar(size: 36, radius: 10),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.kimiOauthTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('oauth-sheet-close'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    Icons.close,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.kimiOauthStepHint,
              style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
            ),
            const SizedBox(height: 16),
            if (!pending) ...[
              adminFieldLabel(context, l10n.kimiAccountRegionLabel),
              Row(
                children: [
                  Expanded(
                    child: _regionChip(
                      tokens,
                      label: l10n.kimiAccountRegionCn,
                      value: 'mainland-cn',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _regionChip(
                      tokens,
                      label: l10n.kimiAccountRegionGlobal,
                      value: 'global',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            if (_busyStart)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (pending) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: ShapeDecoration(
                  color: tokens.bgSurface,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.kimiOauthUserCodeLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            flow.userCode,
                            key: const Key('oauth-user-code'),
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('oauth-copy-code'),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: flow.userCode),
                            );
                            if (!mounted) return;
                            showAdminSnack(this.context, l10n.kimiOauthCopied);
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(l10n.kimiOauthCopyCode),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.hourglass_top_rounded,
                          size: 14,
                          color: tokens.textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.kimiOauthExpiresIn(_mmss(remaining)),
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('oauth-open-browser-button'),
                onPressed: _openBrowser,
                style: adminDarkButtonStyle(tokens).copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size.fromHeight(48),
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(l10n.kimiOauthOpenBrowser),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.kimiOauthWaiting,
                    key: const Key('oauth-waiting-text'),
                    style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('oauth-cancel-flow-button'),
                onPressed: _cancelFlowOnHost,
                child: Text(
                  l10n.kimiOauthCancelAction,
                  style: TextStyle(color: tokens.danger),
                ),
              ),
            ] else ...[
              if (_errorText != null || _statusOverride != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    _errorText ?? _statusOverride!,
                    key: const Key('oauth-status-error'),
                    style: TextStyle(fontSize: 14, color: tokens.danger),
                  ),
                ),
              ],
              FilledButton(
                key: const Key('oauth-start-login-button'),
                onPressed: _busyStart ? null : () => _startLogin(force: true),
                style: adminDarkButtonStyle(tokens).copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size.fromHeight(48),
                  ),
                ),
                child: Text(
                  _errorText != null || _statusOverride != null
                      ? l10n.kimiOauthRestartAction
                      : l10n.kimiAccountLoginAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _regionChip(
    KimiTokens tokens, {
    required String label,
    required String value,
  }) {
    final selected = _region == value;
    return InkWell(
      key: Key('oauth-region-$value'),
      onTap: () => setState(() => _region = value),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: selected
              ? tokens.textPrimary.withValues(alpha: 0.1)
              : tokens.bgSurface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: tokens.textPrimary,
          ),
        ),
      ),
    );
  }
}
