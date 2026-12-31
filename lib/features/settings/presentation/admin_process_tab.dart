import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'admin_widgets.dart';

/// 进程控制与日志 Tab：启停/重启（含 409 PROCESS_BUSY 二次确认）与日志 tail。
class AdminProcessTab extends StatefulWidget {
  const AdminProcessTab({
    super.key,
    required this.api,
    this.autoLoad = true,
    this.refreshToken = 0,
  });

  final AdminGatewayApi api;
  final bool autoLoad;
  final int refreshToken;

  @override
  State<AdminProcessTab> createState() => _AdminProcessTabState();
}

class _AdminProcessTabState extends State<AdminProcessTab> {
  Map<String, dynamic>? _process;
  bool _loading = true;
  bool _forbidden = false;
  String? _error;

  bool _actionBusy = false;
  String? _actionLabel;
  String? _actionError;
  Future<void> Function()? _lastRetry;
  bool _allowInterrupt = false;

  Timer? _pollTimer;
  int _pollRemaining = 0;
  bool _disposed = false;

  final TextEditingController _tailController = TextEditingController(
    text: '200',
  );
  final ScrollController _logScrollController = ScrollController();
  List<Map<String, dynamic>> _logs = const <Map<String, dynamic>>[];
  bool _logsLoading = true;
  String? _logsError;
  bool _autoScrollLogs = true;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      _loadProcess(showLoading: false);
      _loadLogs(showLoading: false);
    } else {
      _loading = false;
      _logsLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant AdminProcessTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken && widget.autoLoad) {
      _loadProcess(showLoading: false);
      _loadLogs(showLoading: false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelPolling();
    _tailController.dispose();
    _logScrollController.dispose();
    super.dispose();
  }

  String get _state => _process?['state']?.toString() ?? '';
  bool get _isExternal =>
      (_process?['mode']?.toString() ?? 'managed') == 'external';
  bool get _canStart =>
      !_isExternal &&
      (_state == 'inactive' || _state == 'stopped' || _state == 'failed');
  bool get _canStop => !_isExternal && _state == 'active';
  bool get _canRestart =>
      !_isExternal &&
      (_state == 'active' || _state == 'backoff' || _state == 'failed');

  static bool _isTransitional(String? state) {
    return state == 'starting' || state == 'stopping' || state == 'restarting';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _cancelPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _beginPolling() {
    _cancelPolling();
    _pollRemaining = 20;
    _schedulePoll();
  }

  void _schedulePoll() {
    if (_disposed || !mounted || _pollRemaining <= 0) return;
    _pollTimer = Timer(const Duration(milliseconds: 500), _pollOnce);
  }

  Future<void> _pollOnce() async {
    _pollTimer = null;
    if (_disposed || !mounted || _pollRemaining <= 0) return;
    _pollRemaining--;
    try {
      final next = await widget.api.process();
      if (_disposed || !mounted) return;
      setState(() => _process = next);
      if (!_isTransitional(next['state']?.toString())) return;
    } catch (_) {
      if (_disposed || !mounted) return;
    }
    if (_pollRemaining > 0) _schedulePoll();
  }

  Future<void> _loadProcess({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await widget.api.process();
      if (!mounted) return;
      setState(() {
        _process = data;
        _loading = false;
        _error = null;
        _forbidden = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _forbidden = isAdminForbiddenError(error);
        _error = describeAdminError(error);
      });
    }
  }

  Future<void> _loadLogs({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _logsLoading = true;
        _logsError = null;
      });
    }
    final parsed = int.tryParse(_tailController.text.trim());
    final tail = (parsed == null || parsed <= 0) ? 200 : parsed;
    try {
      final lines = await widget.api.processLogs(tail: tail);
      if (!mounted) return;
      setState(() {
        _logs = lines;
        _logsLoading = false;
        _logsError = null;
      });
      _scrollLogsToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _logsLoading = false;
        _logsError = describeAdminError(error);
      });
    }
  }

  void _scrollLogsToBottom() {
    if (!_autoScrollLogs) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_autoScrollLogs) return;
      if (_logScrollController.hasClients) {
        _logScrollController.jumpTo(
          _logScrollController.position.maxScrollExtent,
        );
      }
    });
  }

  void _applyActionResult(
    Map<String, dynamic> result, {
    required String acceptedMessage,
    required String doneMessage,
  }) {
    final nested = asJsonMap(result['process']);
    final state = result['state']?.toString();
    final asyncAccepted =
        result.containsKey('job_id') || _isTransitional(state);
    final nextProcess = nested.isNotEmpty ? nested : result;
    if (asyncAccepted) {
      final merged = <String, dynamic>{...nextProcess};
      if (state != null) merged['state'] = state;
      setState(() {
        _process = merged;
        _error = null;
      });
      _showSnack(acceptedMessage);
      _beginPolling();
    } else {
      setState(() {
        _process = nextProcess;
        _error = null;
      });
      _showSnack(doneMessage);
    }
  }

  Future<void> _startProcess() async {
    if (_actionBusy) return;
    setState(() {
      _actionBusy = true;
      _actionLabel = L10n.of(context).adminProcessStartingAction;
      _actionError = null;
      _lastRetry = null;
    });
    try {
      final result = await widget.api.startProcess();
      if (!mounted) return;
      _applyActionResult(
        result,
        acceptedMessage: L10n.of(context).adminProcessStartAccepted,
        doneMessage: L10n.of(context).adminProcessStarted,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = L10n.of(context);
      final message = isAdminForbiddenError(error)
          ? l10n.adminForbiddenTitle
          : l10n.adminProcessStartFailed(describeAdminError(error));
      setState(() {
        _actionError = message;
        _lastRetry = _startProcess;
      });
      _showSnack(message);
    } finally {
      if (mounted) {
        setState(() {
          _actionBusy = false;
          _actionLabel = null;
        });
      }
    }
  }

  Future<void> _stopProcess() async {
    if (_actionBusy) return;
    final grace = await showDialog<int>(
      context: context,
      builder: (_) => const _StopProcessDialog(defaultGraceSec: 10),
      useRootNavigator: true,
    );
    if (!mounted || grace == null) return;
    await _stopProcessWithGrace(grace);
  }

  Future<void> _stopProcessWithGrace(int gracePeriodSec) async {
    if (_actionBusy) return;
    setState(() {
      _actionBusy = true;
      _actionLabel = L10n.of(context).adminProcessStoppingAction;
      _actionError = null;
      _lastRetry = null;
    });
    try {
      final result = await widget.api.stopProcess(
        gracePeriodSec: gracePeriodSec,
      );
      if (!mounted) return;
      _applyActionResult(
        result,
        acceptedMessage: L10n.of(context).adminProcessStopAccepted,
        doneMessage: L10n.of(context).adminProcessStopped,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = L10n.of(context);
      final message = isAdminForbiddenError(error)
          ? l10n.adminForbiddenTitle
          : l10n.adminProcessStopFailed(describeAdminError(error));
      setState(() {
        _actionError = message;
        _lastRetry = () => _stopProcessWithGrace(gracePeriodSec);
      });
      _showSnack(message);
    } finally {
      if (mounted) {
        setState(() {
          _actionBusy = false;
          _actionLabel = null;
        });
      }
    }
  }

  Future<void> _restartProcess({required bool allowInterrupt}) async {
    if (_actionBusy) return;
    final effectiveAllow = allowInterrupt || _allowInterrupt;
    setState(() {
      _actionBusy = true;
      _actionLabel = L10n.of(context).adminProcessRestartingAction;
      _actionError = null;
      _lastRetry = null;
    });
    try {
      final result = await widget.api.restartProcess(
        allowInterruptRunning: effectiveAllow,
      );
      if (!mounted) return;
      _applyActionResult(
        result,
        acceptedMessage: L10n.of(context).adminProcessRestartAccepted,
        doneMessage: L10n.of(context).adminProcessRestarted,
      );
    } catch (error) {
      if (!mounted) return;
      if (!effectiveAllow && isProcessBusyError(error)) {
        setState(() {
          _actionBusy = false;
          _actionLabel = null;
        });
        final busySessions = busySessionsFromError(error);
        final confirmed = await _showBusyRestartDialog(busySessions);
        if (!mounted) return;
        if (confirmed) {
          await _restartProcess(allowInterrupt: true);
        }
        return;
      }
      final l10n = L10n.of(context);
      final message = isAdminForbiddenError(error)
          ? l10n.adminForbiddenTitle
          : l10n.adminProcessRestartFailed(describeAdminError(error));
      setState(() {
        _actionError = message;
        _lastRetry = () => _restartProcess(allowInterrupt: effectiveAllow);
      });
      _showSnack(message);
    } finally {
      if (mounted && _actionBusy) {
        setState(() {
          _actionBusy = false;
          _actionLabel = null;
        });
      }
    }
  }

  Future<bool> _showBusyRestartDialog(
    List<Map<String, String>> sessions,
  ) async {
    final l10n = L10n.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = KimiTokens.of(dialogContext);
        final preview = sessions.take(5).map((session) {
          final id = (session['id'] ?? '').trim();
          final title = (session['title'] ?? '').trim();
          if (id.isNotEmpty && title.isNotEmpty) {
            return l10n.adminSessionTitleWithId(id, title);
          }
          if (title.isNotEmpty) return title;
          if (id.isNotEmpty) return id;
          return l10n.adminUnnamedSession;
        }).toList();
        return AlertDialog(
          title: Text(l10n.adminBusyRestartTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sessions.isEmpty
                      ? l10n.adminBusyRestartBodyEmpty
                      : l10n.adminBusyRestartBodyCount(sessions.length),
                ),
                if (preview.isNotEmpty) ...[
                  SizedBox(height: tokens.space2),
                  for (final item in preview)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text('• $item'),
                    ),
                  if (sessions.length > 5)
                    Text(l10n.adminMoreSessions(sessions.length - 5)),
                ],
                SizedBox(height: tokens.space3),
                Text(l10n.adminBusyRestartConfirm),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('busy-restart-cancel-button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('busy-restart-force-button'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.adminForceRestart),
            ),
          ],
        );
      },
      useRootNavigator: true,
    );
    return result == true;
  }

  Future<void> _reloadAll() async {
    await _loadProcess();
    await _loadLogs();
  }

  Color _levelColor(KimiTokens tokens, String level) {
    final upper = level.toUpperCase();
    if (upper.contains('ERROR') || upper.contains('FATAL')) {
      return tokens.danger;
    }
    if (upper.contains('WARN')) return tokens.warning;
    if (upper.contains('INFO')) return tokens.brand;
    return tokens.textTertiary;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    if (_loading && _process == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_forbidden && _process == null) {
      return AdminTabScrollBody(
        child: AdminErrorCard(
          message: _error ?? l10n.adminForbiddenTitle,
          forbidden: true,
          onRetry: _reloadAll,
        ),
      );
    }
    if (_error != null && _process == null) {
      return AdminTabScrollBody(
        child: AdminErrorCard(message: _error!, onRetry: _reloadAll),
      );
    }
    return AdminTabScrollBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildProcessCard(tokens, l10n),
          SizedBox(height: tokens.space4),
          _buildLogsCard(tokens, l10n),
        ],
      ),
    );
  }

  Widget _buildProcessCard(KimiTokens tokens, AppLocalizations l10n) {
    final process = _process ?? const <String, dynamic>{};
    final probes = asJsonMap(process['probes']);
    final startup = asJsonMap(probes['startup'])['state']?.toString();
    final liveness = asJsonMap(probes['liveness'])['state']?.toString();
    final readiness = asJsonMap(probes['readiness'])['state']?.toString();
    final upstream = asJsonMap(process['upstream']);
    final pid = process['pid'];
    final restartTotal = process['restart_total'];

    return AdminSectionCard(
      title: l10n.adminProcessCardTitle,
      icon: Icons.memory_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.space4,
            runSpacing: tokens.space2,
            children: [
              Text(
                l10n.adminInfoPair(
                  l10n.adminLabelStatus,
                  processStateLabel(_state, l10n: l10n),
                ),
                key: const ValueKey('process-state-text'),
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              Text(
                l10n.adminInfoPair(
                  l10n.adminLabelMode,
                  processModeLabel(process['mode']?.toString(), l10n: l10n),
                ),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminInfoPair(
                  'PID',
                  (pid == null || pid.toString().isEmpty)
                      ? '--'
                      : pid.toString(),
                ),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminInfoPair(
                  l10n.adminLabelUptime,
                  formatDurationSec(
                    asJsonNum(process['uptime_sec']),
                    l10n: l10n,
                  ),
                ),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminInfoPair(
                  l10n.adminLabelRestartTotal,
                  '${restartTotal ?? '--'}',
                ),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
          if (upstream.isNotEmpty) ...[
            SizedBox(height: tokens.space2),
            Wrap(
              spacing: tokens.space3,
              runSpacing: tokens.space1,
              children: [
                Text(
                  l10n.adminInfoPair(
                    l10n.adminLabelHostConnection,
                    upstream['ws_connected'] == true
                        ? l10n.settingsPhaseOnline
                        : l10n.settingsPhaseDisconnected,
                  ),
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textSecondary,
                  ),
                ),
                if (upstream['server_version'] != null)
                  Text(
                    l10n.adminInfoPair(
                      l10n.adminLabelHostVersion,
                      '${upstream['server_version']}',
                    ),
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
                if (asJsonInt(upstream['rtt_ms']) != null)
                  Text(
                    l10n.adminInfoPair(
                      l10n.settingsLatency,
                      '${asJsonInt(upstream['rtt_ms'])} ms',
                    ),
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
          SizedBox(height: tokens.space3),
          Wrap(
            spacing: tokens.space2,
            runSpacing: tokens.space2,
            children: [
              AdminProbeBadge(name: l10n.adminProbeStartup, state: startup),
              AdminProbeBadge(name: l10n.adminProbeLiveness, state: liveness),
              AdminProbeBadge(name: l10n.adminProbeReadiness, state: readiness),
            ],
          ),
          if (_isExternal) ...[
            SizedBox(height: tokens.space3),
            Text(
              l10n.adminExternalModeHint,
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.warning),
            ),
          ],
          SizedBox(height: tokens.space3),
          CheckboxListTile(
            key: const ValueKey('process-allow-interrupt-switch'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _allowInterrupt,
            onChanged: _actionBusy
                ? null
                : (value) => setState(() => _allowInterrupt = value ?? false),
            title: Text(
              l10n.adminAllowInterruptLabel,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textPrimary,
              ),
            ),
          ),
          SizedBox(height: tokens.space2),
          Wrap(
            spacing: tokens.space3,
            runSpacing: tokens.space2,
            children: [
              FilledButton.icon(
                key: const ValueKey('process-start-button'),
                onPressed: (!_actionBusy && _canStart) ? _startProcess : null,
                icon: const Icon(Icons.play_arrow),
                label: Text(l10n.adminProcessStartButton),
              ),
              OutlinedButton.icon(
                key: const ValueKey('process-stop-button'),
                onPressed: (!_actionBusy && _canStop) ? _stopProcess : null,
                icon: const Icon(Icons.stop_outlined),
                label: Text(l10n.adminProcessStopButton),
              ),
              OutlinedButton.icon(
                key: const ValueKey('process-restart-button'),
                onPressed: (!_actionBusy && _canRestart)
                    ? () => _restartProcess(allowInterrupt: false)
                    : null,
                icon: const Icon(Icons.restart_alt),
                label: Text(l10n.adminProcessRestartButton),
              ),
            ],
          ),
          if (_actionBusy) ...[
            SizedBox(height: tokens.space3),
            const LinearProgressIndicator(
              key: ValueKey('process-action-progress'),
            ),
            if (_actionLabel != null) ...[
              SizedBox(height: tokens.space1),
              Text(
                _actionLabel!,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ],
          if (_actionError != null) ...[
            SizedBox(height: tokens.space3),
            Container(
              padding: EdgeInsets.all(tokens.space3),
              decoration: BoxDecoration(
                color: tokens.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: tokens.danger),
                  SizedBox(width: tokens.space2),
                  Expanded(
                    child: Text(
                      _actionError!,
                      key: const ValueKey('process-action-error'),
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.danger,
                      ),
                    ),
                  ),
                  if (_lastRetry != null)
                    TextButton(
                      key: const ValueKey('process-retry-action-button'),
                      onPressed: _actionBusy ? null : () => _lastRetry?.call(),
                      child: Text(l10n.commonRetry),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLogsCard(KimiTokens tokens, AppLocalizations l10n) {
    return AdminSectionCard(
      title: l10n.adminProcessLogsTitle,
      icon: Icons.article_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.space3,
            runSpacing: tokens.space2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 120,
                child: TextField(
                  key: const ValueKey('process-logs-tail-field'),
                  controller: _tailController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.adminLogsTailLabel,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey('process-logs-refresh-button'),
                onPressed: _logsLoading ? null : () => _loadLogs(),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l10n.adminRefreshLogs),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    key: const ValueKey('process-logs-autoscroll-checkbox'),
                    value: _autoScrollLogs,
                    onChanged: (value) {
                      setState(() => _autoScrollLogs = value ?? false);
                      if (_autoScrollLogs) _scrollLogsToBottom();
                    },
                  ),
                  Text(l10n.adminAutoScrollLogs),
                ],
              ),
            ],
          ),
          SizedBox(height: tokens.space3),
          if (_logsLoading && _logs.isEmpty)
            const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_logsError != null && _logs.isEmpty)
            Container(
              padding: EdgeInsets.all(tokens.space3),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.adminLogsLoadFailed(_logsError!),
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.danger,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('process-logs-retry-button'),
                    onPressed: () => _loadLogs(),
                    child: Text(l10n.commonRetry),
                  ),
                ],
              ),
            )
          else if (_logs.isEmpty)
            Container(
              height: 120,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Text(
                l10n.adminNoLogs,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textTertiary,
                ),
              ),
            )
          else
            Container(
              height: 280,
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: ListView.builder(
                key: const ValueKey('process-log-list'),
                controller: _logScrollController,
                padding: EdgeInsets.all(tokens.space2),
                itemCount: _logs.length,
                itemBuilder: (context, index) {
                  final entry = _logs[index];
                  final level = (entry['level']?.toString() ?? 'INFO')
                      .toUpperCase();
                  final source = entry['source']?.toString() ?? '';
                  final line = entry['line']?.toString() ?? '';
                  final ts = asJsonInt(entry['ts_ms']);
                  final text = [
                    if (ts != null) formatClockMs(ts),
                    if (source.isNotEmpty) source,
                    line,
                  ].join('  ');
                  final levelColor = _levelColor(tokens, level);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: levelColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            level,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: levelColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: SelectableText(
                            text,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: 'monospace',
                              fontFamilyFallback: kimiMonoFontFallback,
                              color: tokens.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StopProcessDialog extends StatefulWidget {
  const _StopProcessDialog({required this.defaultGraceSec});

  final int defaultGraceSec;

  @override
  State<_StopProcessDialog> createState() => _StopProcessDialogState();
}

class _StopProcessDialogState extends State<_StopProcessDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.defaultGraceSec}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _parsed {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 0) return null;
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final parsed = _parsed;
    return AlertDialog(
      title: Text(l10n.adminStopDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.adminStopDialogBody),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('process-grace-input'),
              controller: _controller,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.adminStopGraceLabel,
                errorText: parsed == null ? l10n.adminStopGraceError : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('process-stop-cancel-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('process-stop-confirm-button'),
          onPressed: parsed == null
              ? null
              : () => Navigator.of(context).pop(parsed),
          child: Text(l10n.adminStopConfirm),
        ),
      ],
    );
  }
}
