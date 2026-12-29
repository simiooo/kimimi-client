import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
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
      _actionLabel = '正在启动进程…';
      _actionError = null;
      _lastRetry = null;
    });
    try {
      final result = await widget.api.startProcess();
      if (!mounted) return;
      _applyActionResult(
        result,
        acceptedMessage: '进程启动任务已受理',
        doneMessage: '进程已启动',
      );
    } catch (error) {
      if (!mounted) return;
      final message = isAdminForbiddenError(error)
          ? '需要系统管理员权限（403）'
          : '启动失败：${describeAdminError(error)}';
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
    );
    if (!mounted || grace == null) return;
    await _stopProcessWithGrace(grace);
  }

  Future<void> _stopProcessWithGrace(int gracePeriodSec) async {
    if (_actionBusy) return;
    setState(() {
      _actionBusy = true;
      _actionLabel = '正在停止进程…';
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
        acceptedMessage: '进程停止任务已受理',
        doneMessage: '进程已停止',
      );
    } catch (error) {
      if (!mounted) return;
      final message = isAdminForbiddenError(error)
          ? '需要系统管理员权限（403）'
          : '停止失败：${describeAdminError(error)}';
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
      _actionLabel = '正在重启进程…';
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
        acceptedMessage: '进程重启任务已受理',
        doneMessage: '进程已重启',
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
      final message = isAdminForbiddenError(error)
          ? '需要系统管理员权限（403）'
          : '重启失败：${describeAdminError(error)}';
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
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = KimiTokens.of(dialogContext);
        final preview = sessions.take(5).map((session) {
          final id = (session['id'] ?? '').trim();
          final title = (session['title'] ?? '').trim();
          if (id.isNotEmpty && title.isNotEmpty) return '$id（$title）';
          if (title.isNotEmpty) return title;
          if (id.isNotEmpty) return id;
          return '未命名会话';
        }).toList();
        return AlertDialog(
          title: const Text('有会话正在运行'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sessions.isEmpty
                      ? '当前有会话正在运行中。'
                      : '当前有 ${sessions.length} 个会话正在运行中：',
                ),
                if (preview.isNotEmpty) ...[
                  SizedBox(height: tokens.space2),
                  for (final item in preview)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text('• $item'),
                    ),
                  if (sessions.length > 5)
                    Text('…还有 ${sessions.length - 5} 个会话'),
                ],
                SizedBox(height: tokens.space3),
                const Text('强制重启会中断这些轮次。确定继续重启吗？'),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('busy-restart-cancel-button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              key: const ValueKey('busy-restart-force-button'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('强制重启'),
            ),
          ],
        );
      },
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
    if (_loading && _process == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_forbidden && _process == null) {
      return AdminTabScrollBody(
        child: AdminErrorCard(
          message: _error ?? '需要系统管理员权限（403）',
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
          _buildProcessCard(tokens),
          SizedBox(height: tokens.space4),
          _buildLogsCard(tokens),
        ],
      ),
    );
  }

  Widget _buildProcessCard(KimiTokens tokens) {
    final process = _process ?? const <String, dynamic>{};
    final probes = asJsonMap(process['probes']);
    final startup = asJsonMap(probes['startup'])['state']?.toString();
    final liveness = asJsonMap(probes['liveness'])['state']?.toString();
    final readiness = asJsonMap(probes['readiness'])['state']?.toString();
    final upstream = asJsonMap(process['upstream']);
    final pid = process['pid'];
    final restartTotal = process['restart_total'];

    return AdminSectionCard(
      title: '进程状态',
      icon: Icons.memory_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.space4,
            runSpacing: tokens.space2,
            children: [
              Text(
                '状态：${processStateLabel(_state)}',
                key: const ValueKey('process-state-text'),
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              Text(
                '模式：${processModeLabel(process['mode']?.toString())}',
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                'PID：${(pid == null || pid.toString().isEmpty) ? '--' : pid}',
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                '运行时长：${formatDurationSec(asJsonNum(process['uptime_sec']))}',
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                '累计重启：${restartTotal ?? '--'}',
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
                  '上游 WS：${upstream['ws_connected'] == true ? '已连接' : '未连接'}',
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textSecondary,
                  ),
                ),
                if (upstream['server_version'] != null)
                  Text(
                    '上游版本：${upstream['server_version']}',
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
                if (asJsonInt(upstream['rtt_ms']) != null)
                  Text(
                    '上游 RTT：${asJsonInt(upstream['rtt_ms'])} ms',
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
              AdminProbeBadge(name: 'Startup', state: startup),
              AdminProbeBadge(name: 'Liveness', state: liveness),
              AdminProbeBadge(name: 'Readiness', state: readiness),
            ],
          ),
          if (_isExternal) ...[
            SizedBox(height: tokens.space3),
            Text(
              '当前 CLI 由外部托管，无法通过网关启停，请通过对应的 systemd/Docker 重启。',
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
              '重启时允许中断运行中的会话',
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
                label: const Text('启动'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('process-stop-button'),
                onPressed: (!_actionBusy && _canStop) ? _stopProcess : null,
                icon: const Icon(Icons.stop_outlined),
                label: const Text('停止'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('process-restart-button'),
                onPressed: (!_actionBusy && _canRestart)
                    ? () => _restartProcess(allowInterrupt: false)
                    : null,
                icon: const Icon(Icons.restart_alt),
                label: const Text('重启'),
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
                border: Border.all(color: tokens.danger.withValues(alpha: 0.3)),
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
                      child: const Text('重试'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLogsCard(KimiTokens tokens) {
    return AdminSectionCard(
      title: '进程日志',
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
                  decoration: const InputDecoration(
                    labelText: 'Tail 行数',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey('process-logs-refresh-button'),
                onPressed: _logsLoading ? null : () => _loadLogs(),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('刷新日志'),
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
                  const Text('自动滚动到底部'),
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
                      '日志加载失败：$_logsError',
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.danger,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('process-logs-retry-button'),
                    onPressed: () => _loadLogs(),
                    child: const Text('重试'),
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
                '暂无日志',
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
                border: Border.all(color: tokens.borderSubtle),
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
                            borderRadius: BorderRadius.circular(4),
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
    final parsed = _parsed;
    return AlertDialog(
      title: const Text('停止 CLI 进程'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('将先发送优雅停止信号，超时后强制终止进程组。'),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('process-grace-input'),
              controller: _controller,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: '优雅停止等待秒数（grace_period_sec）',
                errorText: parsed == null ? '请输入有效的秒数' : null,
                border: const OutlineInputBorder(),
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
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('process-stop-confirm-button'),
          onPressed: parsed == null
              ? null
              : () => Navigator.of(context).pop(parsed),
          child: const Text('确认停止'),
        ),
      ],
    );
  }
}
