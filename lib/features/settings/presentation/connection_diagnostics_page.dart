import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../core/connection/connection_state.dart';
import '../../../l10n/l10n.dart';
import '../domain/settings_formatters.dart';

/// 弱网连接诊断页：展示连接阶段、弱网提示、RTT/重连指标与操作回调。
class ConnectionDiagnosticsPage extends StatefulWidget {
  const ConnectionDiagnosticsPage({
    super.key,
    this.initialSnapshot = const ConnectionSnapshot(),
    this.connectionStream,
    this.hostUrl,
    this.gatewayInstanceId,
    this.onReconnectNow,
    this.onRefreshProbes,
    this.onReAuth,
    this.rttHistory = const <int>[],
    this.nowMs,
  });

  final ConnectionSnapshot initialSnapshot;
  final Stream<ConnectionSnapshot>? connectionStream;
  final String? hostUrl;
  final String? gatewayInstanceId;
  final VoidCallback? onReconnectNow;
  final Future<void> Function()? onRefreshProbes;
  final VoidCallback? onReAuth;
  final List<int> rttHistory;
  final int Function()? nowMs;

  @override
  State<ConnectionDiagnosticsPage> createState() =>
      _ConnectionDiagnosticsPageState();
}

class _ConnectionDiagnosticsPageState extends State<ConnectionDiagnosticsPage> {
  late ConnectionSnapshot _snapshot;
  StreamSubscription<ConnectionSnapshot>? _subscription;
  Timer? _countdownTimer;
  Timer? _reconnectTimer;
  bool _reconnectCoolingDown = false;
  bool _refreshingProbes = false;
  String? _probeMessage;
  late int _nowMs;
  final List<int> _rttHistory = <int>[];

  @override
  void initState() {
    super.initState();
    _snapshot = widget.initialSnapshot;
    _rttHistory.addAll(widget.rttHistory);
    final initialRtt = _snapshot.rttMs;
    if (initialRtt != null) _appendRtt(initialRtt);
    _nowMs = _readNow();
    _syncCountdownTimer();
    _subscription = widget.connectionStream?.listen(_onSnapshot);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    super.dispose();
  }

  int _readNow() {
    return widget.nowMs?.call() ?? DateTime.now().millisecondsSinceEpoch;
  }

  void _appendRtt(int rttMs) {
    if (_rttHistory.isNotEmpty && _rttHistory.last == rttMs) return;
    _rttHistory.add(rttMs);
    while (_rttHistory.length > 20) {
      _rttHistory.removeAt(0);
    }
  }

  void _onSnapshot(ConnectionSnapshot next) {
    if (!mounted) return;
    final rtt = next.rttMs;
    if (rtt != null) _appendRtt(rtt);
    _snapshot = next;
    _nowMs = _readNow();
    _syncCountdownTimer();
    setState(() {});
  }

  void _syncCountdownTimer() {
    final needsCountdown = _snapshot.nextRetryAtMs != null;
    if (needsCountdown && _countdownTimer == null) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _nowMs = _readNow());
      });
    } else if (!needsCountdown && _countdownTimer != null) {
      _countdownTimer!.cancel();
      _countdownTimer = null;
    }
  }

  void _handleReconnectNow() {
    if (_reconnectCoolingDown) return;
    _reconnectCoolingDown = true;
    widget.onReconnectNow?.call();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 2), () {
      _reconnectTimer = null;
      if (!mounted) return;
      setState(() => _reconnectCoolingDown = false);
    });
    setState(() {});
  }

  Future<void> _handleRefreshProbes() async {
    if (_refreshingProbes) return;
    final callback = widget.onRefreshProbes;
    if (callback == null) {
      setState(
        () => _probeMessage = L10n.of(context).settingsRefreshUnavailable,
      );
      return;
    }
    setState(() {
      _refreshingProbes = true;
      _probeMessage = null;
    });
    try {
      await callback();
      if (!mounted) return;
      setState(() => _probeMessage = L10n.of(context).settingsRefreshDone);
    } catch (error) {
      if (!mounted) return;
      setState(() => _probeMessage = L10n.of(context).settingsRefreshFailed);
    } finally {
      if (mounted) setState(() => _refreshingProbes = false);
    }
  }

  Color _phaseColor(KimiTokens tokens) {
    switch (_snapshot.phase) {
      case ConnectionPhase.online:
        return tokens.success;
      case ConnectionPhase.connecting:
      case ConnectionPhase.reconnecting:
        return tokens.warning;
      case ConnectionPhase.offline:
        return tokens.danger;
      case ConnectionPhase.disconnected:
        return tokens.textTertiary;
    }
  }

  String _nextRetryText(AppLocalizations l10n) {
    final nextRetryAtMs = _snapshot.nextRetryAtMs;
    if (nextRetryAtMs == null) return '--';
    final remainingMs = nextRetryAtMs - _nowMs;
    if (remainingMs <= 0) return l10n.settingsRetryNow;
    final seconds = (remainingMs / 1000).ceil();
    return l10n.settingsSecondsLater(seconds);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final snapshot = _snapshot;
    final phaseColor = _phaseColor(tokens);
    final phaseLabel = connectionPhaseLabel(
      snapshot.phase,
      attempt: snapshot.attempt,
      l10n: l10n,
    );
    final showWeakBanner = snapshot.isWeakNetwork || snapshot.upstreamDegraded;
    final rtt = snapshot.rttMs;
    final rttHigh = rtt != null && rtt >= 200;
    final connectedAt = snapshot.connectedSinceMs ?? snapshot.lastConnectedAtMs;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsConnectionStatusTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                tokens.space4,
                tokens.space4,
                tokens.space4,
                tokens.space6,
              ),
              children: [
                _buildStatusCard(tokens, l10n, phaseColor, phaseLabel),
                if (showWeakBanner) ...[
                  SizedBox(height: tokens.space3),
                  Container(
                    key: const ValueKey('weak-network-banner'),
                    padding: EdgeInsets.all(tokens.space3),
                    decoration: BoxDecoration(
                      color: tokens.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(tokens.radiusMd),
                      border: Border.all(
                        color: tokens.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.signal_wifi_statusbar_connected_no_internet_4,
                          size: 20,
                          color: tokens.warning,
                        ),
                        SizedBox(width: tokens.space2),
                        Expanded(
                          child: Text(
                            l10n.settingsWeakNetworkBanner,
                            style: TextStyle(
                              fontSize: tokens.fontSm,
                              color: tokens.warning,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (snapshot.authRequired) ...[
                  SizedBox(height: tokens.space3),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('reauth-button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.danger,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: widget.onReAuth,
                      icon: const Icon(Icons.lock_open_outlined),
                      label: Text(l10n.settingsReauthButton),
                    ),
                  ),
                ],
                SizedBox(height: tokens.space4),
                _buildMetricsCard(
                  tokens,
                  theme,
                  l10n,
                  rtt: rtt,
                  rttHigh: rttHigh,
                  connectedAt: connectedAt,
                ),
                SizedBox(height: tokens.space4),
                _buildRttHistoryCard(tokens, l10n),
                SizedBox(height: tokens.space5),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('reconnect-now-button'),
                        onPressed: _reconnectCoolingDown
                            ? null
                            : _handleReconnectNow,
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          _reconnectCoolingDown
                              ? l10n.settingsReconnectingNow
                              : l10n.settingsReconnectNow,
                        ),
                      ),
                    ),
                    SizedBox(width: tokens.space3),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('test-connection-button'),
                        onPressed: _refreshingProbes
                            ? null
                            : _handleRefreshProbes,
                        icon: _refreshingProbes
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.speed_outlined),
                        label: Text(
                          _refreshingProbes
                              ? l10n.settingsRefreshing
                              : l10n.settingsRefreshStatus,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_probeMessage != null) ...[
                  SizedBox(height: tokens.space3),
                  Text(
                    _probeMessage!,
                    key: const ValueKey('probe-result-text'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    KimiTokens tokens,
    AppLocalizations l10n,
    Color phaseColor,
    String phaseLabel,
  ) {
    return Container(
      key: const ValueKey('connection-status-card'),
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: phaseColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: phaseColor.withValues(alpha: 0.35),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          SizedBox(width: tokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phaseLabel,
                  key: const ValueKey('connection-phase-label'),
                  style: TextStyle(
                    fontSize: tokens.fontXl,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                if (widget.hostUrl?.trim().isNotEmpty == true) ...[
                  SizedBox(height: tokens.space1),
                  Text(
                    widget.hostUrl!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
                if (widget.gatewayInstanceId?.trim().isNotEmpty == true) ...[
                  SizedBox(height: tokens.space1),
                  Text(
                    l10n.settingsDeviceIdLabel(
                      widget.gatewayInstanceId!.trim(),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      color: tokens.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsCard(
    KimiTokens tokens,
    ThemeData theme,
    AppLocalizations l10n, {
    required int? rtt,
    required bool rttHigh,
    required int? connectedAt,
  }) {
    return Container(
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsConnectionDetails,
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          SizedBox(height: tokens.space2),
          _MetricRow(
            label: l10n.settingsLatency,
            value: formatRtt(rtt),
            valueKey: const ValueKey('rtt-value'),
            valueColor: rttHigh ? tokens.warning : null,
            trailing: rttHigh
                ? Text(
                    l10n.settingsLatencyHigh,
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      color: tokens.warning,
                    ),
                  )
                : null,
          ),
          _MetricRow(
            label: l10n.settingsLastDataReceived,
            value: formatClockMs(_snapshot.lastSeenAtMs),
            valueKey: const ValueKey('last-seen-value'),
          ),
          _MetricRow(
            label: l10n.settingsReconnectAttempts,
            value: '${_snapshot.attempt}',
            valueKey: const ValueKey('attempt-value'),
          ),
          _MetricRow(
            label: l10n.settingsNextRetry,
            value: _nextRetryText(l10n),
            valueKey: const ValueKey('next-retry-value'),
          ),
          _MetricRow(
            label: l10n.settingsConnectedAt,
            value: formatDateTimeMs(connectedAt),
            valueKey: const ValueKey('connected-since-value'),
          ),
          _MetricRow(
            label: l10n.settingsHostResponse,
            value: _snapshot.upstreamDegraded
                ? l10n.settingsResponseSlow
                : l10n.settingsStatusNormal,
            valueKey: const ValueKey('upstream-state-value'),
            valueColor: _snapshot.upstreamDegraded ? tokens.warning : null,
          ),
          _MetricRow(
            label: l10n.settingsAuthStatus,
            value: _snapshot.authRequired
                ? l10n.settingsAuthRequired
                : l10n.settingsStatusNormal,
            valueKey: const ValueKey('auth-state-value'),
            valueColor: _snapshot.authRequired ? tokens.danger : null,
          ),
          if (_snapshot.lastError != null &&
              _snapshot.lastError!.trim().isNotEmpty)
            _MetricRow(
              label: l10n.settingsLastIssue,
              value: _snapshot.lastError!.trim(),
              valueKey: const ValueKey('last-error-value'),
              valueColor: theme.colorScheme.error,
            ),
        ],
      ),
    );
  }

  Widget _buildRttHistoryCard(KimiTokens tokens, AppLocalizations l10n) {
    return Container(
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsRttHistoryTitle,
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          SizedBox(height: tokens.space3),
          if (_rttHistory.isEmpty)
            Text(
              l10n.settingsNoRttHistory,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textTertiary,
              ),
            )
          else
            SizedBox(
              height: 56,
              width: double.infinity,
              child: CustomPaint(
                key: const ValueKey('rtt-sparkline'),
                painter: _RttSparklinePainter(
                  values: List<int>.unmodifiable(_rttHistory),
                  color: tokens.brand,
                  trackColor: tokens.bgSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.valueColor,
    this.trailing,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final Color? valueColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  key: valueKey,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? tokens.textPrimary,
                  ),
                ),
                if (trailing != null) ...[const SizedBox(height: 2), trailing!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RttSparklinePainter extends CustomPainter {
  _RttSparklinePainter({
    required this.values,
    required this.color,
    required this.trackColor,
  });

  final List<int> values;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final trackPaint = Paint()..color = trackColor;
    final barPaint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      trackPaint,
    );
    final maxValue = math.max(1, values.reduce(math.max));
    final count = values.length;
    final slotWidth = size.width / count;
    final barWidth = math.max(1.5, slotWidth * 0.6);
    for (var i = 0; i < count; i++) {
      final ratio = values[i] / maxValue;
      final barHeight = math.max(2.0, ratio * (size.height - 8));
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final rect = Rect.fromLTWH(
        left,
        size.height - 4 - barHeight,
        barWidth,
        barHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RttSparklinePainter oldDelegate) {
    if (oldDelegate.color != color || oldDelegate.trackColor != trackColor) {
      return true;
    }
    if (oldDelegate.values.length != values.length) return true;
    for (var i = 0; i < values.length; i++) {
      if (oldDelegate.values[i] != values[i]) return true;
    }
    return false;
  }
}
