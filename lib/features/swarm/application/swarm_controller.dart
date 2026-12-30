import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../l10n/l10n.dart';
import '../domain/swarm_task_item.dart';

/// 向 Gateway WS 发送 `task.*` 命令并等待匹配 `request_id` 响应的发送器。
///
/// 总装层实现：向 WS 发送 `{type, request_id, channel: 'sync', payload}` 并返回
/// 解包后的 data map；非 0 业务错误可抛 [CommandException]（也可直接返回含
/// `code` 字段的 map，controller 两种形式都兼容）。
typedef TaskCommandSender = Future<Map<String, dynamic>> Function(
  String type,
  Map<String, dynamic> payload,
);

/// 兜底取消子 agent loop 的回调（`POST /sessions/{sid}:cancel {agent_id, include_background:true}`）。
typedef CancelChildAgent = Future<bool> Function(
  String sessionId,
  String childAgentId,
);

/// 已结束子 agent 的只读历史 turns 加载器（一次性 REST，不拉起 agent 句柄）。
typedef SwarmTurnsLoader = Future<List<Map<String, dynamic>>> Function(
  String childAgentId,
);

/// 初次加载 / 刷新任务列表的兜底加载器。
typedef SwarmInitialLoader = Future<List<SwarmTaskItem>> Function();

const Set<String> _protocolKeys = <String>{
  'type',
  'session_id',
  'agent_id',
  'event_created_at',
};

const int _taskNotFoundCode = 40406;
const int _taskAlreadyFinishedCode = 40904;

bool _isConvergentStopCode(int code) =>
    code == _taskNotFoundCode || code == _taskAlreadyFinishedCode;

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _readString(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  return null;
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (key, entry) => MapEntry<String, dynamic>(key.toString(), entry),
    );
  }
  return const <String, dynamic>{};
}

/// Swarm 子 agent 任务状态控制器。
///
/// 接收上游扁平事件流（`task.list` / `task` / `task.output`），维护任务表与
/// 流式输出缓冲，并提供停止编排（`task.stop` + grace 兜底 `:cancel` 回调）、
/// `task.watch` 引用计数与生命周期清理。
class SwarmController extends ChangeNotifier {
  SwarmController({
    required this.sessionId,
    this.agentId = 'main',
    required Stream<Map<String, dynamic>> upstreamEvents,
    required this.taskCommand,
    this.initialLoader,
    this.childTurnsLoader,
    this.cancelChildAgent,
    DateTime Function()? clock,
    this.stopGracePeriod = const Duration(seconds: 3),
    this.maxOutputChars = 200000,
    this.showAllKinds = false,
  }) : clock = clock ?? DateTime.now {
    _subscription = upstreamEvents.listen(handleEvent, onError: (Object _) {});
    final loader = initialLoader;
    if (loader != null) {
      unawaited(loadInitial());
    }
  }

  final String sessionId;
  final String agentId;
  final TaskCommandSender taskCommand;
  final SwarmInitialLoader? initialLoader;
  final SwarmTurnsLoader? childTurnsLoader;
  final CancelChildAgent? cancelChildAgent;
  final DateTime Function() clock;
  final Duration stopGracePeriod;
  final int maxOutputChars;
  final bool showAllKinds;

  final Map<String, SwarmTaskItem> _tasks = <String, SwarmTaskItem>{};
  final Map<String, Map<String, dynamic>> _rawTasks =
      <String, Map<String, dynamic>>{};
  final Map<String, String> _outputs = <String, String>{};
  final Map<String, int> _outputOffsets = <String, int>{};
  final Set<String> _stoppingIds = <String>{};
  final Map<String, Timer> _stopTimers = <String, Timer>{};
  final Map<String, int> _watchRefCounts = <String, int>{};
  final Set<String> _watchedIds = <String>{};

  StreamSubscription<Map<String, dynamic>>? _subscription;
  bool _disposed = false;
  String? _errorMessage;
  String? _noticeMessage;
  String? _watchError;

  bool get isDisposed => _disposed;
  String? get errorMessage => _errorMessage;
  String? get noticeMessage => _noticeMessage;
  String? get watchError => _watchError;
  DateTime now() => clock();

  /// 全部任务（未过滤 kind）。
  List<SwarmTaskItem> get allTasks =>
      List<SwarmTaskItem>.unmodifiable(_tasks.values);

  /// Swarm / 子 agent 任务视图：默认只含子 agent 相关任务，运行中在前，
  /// 其次按 `swarmIndex`、`startedAtMs` 排序。
  List<SwarmTaskItem> get swarmTasks {
    final list = _tasks.values
        .where((task) => showAllKinds || task.isSubagentLike)
        .toList();
    list.sort(_compareTasks);
    return List<SwarmTaskItem>.unmodifiable(list);
  }

  /// 运行中的子 agent 数量（供外部角标显示）。
  int get activeSwarmCount {
    var count = 0;
    for (final task in _tasks.values) {
      if (!(showAllKinds || task.isSubagentLike)) continue;
      if (task.status == 'running') count += 1;
    }
    return count;
  }

  int _compareTasks(SwarmTaskItem a, SwarmTaskItem b) {
    final endedA = a.isEnded ? 1 : 0;
    final endedB = b.isEnded ? 1 : 0;
    if (endedA != endedB) return endedA.compareTo(endedB);
    final indexA = a.swarmIndex;
    final indexB = b.swarmIndex;
    if (indexA != null && indexB != null && indexA != indexB) {
      return indexA.compareTo(indexB);
    }
    if (indexA != null && indexB == null) return -1;
    if (indexA == null && indexB != null) return 1;
    final startA = a.startedAtMs ?? 0;
    final startB = b.startedAtMs ?? 0;
    return startA.compareTo(startB);
  }

  SwarmTaskItem? taskOf(String taskId) => _tasks[taskId];

  String outputOf(String taskId) => _outputs[taskId] ?? '';

  int outputOffsetOf(String taskId) => _outputOffsets[taskId] ?? 0;

  Map<String, String> get outputs => Map<String, String>.unmodifiable(_outputs);

  bool isStopping(String taskId) => _stoppingIds.contains(taskId);

  Set<String> get stoppingIds => Set<String>.unmodifiable(_stoppingIds);

  bool isWatched(String taskId) => _watchedIds.contains(taskId);

  int watchRefCountOf(String taskId) => _watchRefCounts[taskId] ?? 0;

  void clearMessages() {
    if (_errorMessage == null &&
        _noticeMessage == null &&
        _watchError == null) {
      return;
    }
    _errorMessage = null;
    _noticeMessage = null;
    _watchError = null;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 事件流处理
  // ---------------------------------------------------------------------------

  /// 处理单条上游扁平事件帧（流订阅与单测都走此入口）。
  void handleEvent(Map<String, dynamic> event) {
    if (_disposed) return;
    var frame = event;
    if (frame['type'] == null && frame['payload'] is Map) {
      frame = _asMap(frame['payload']);
    }
    final type = _readString(frame['type']);
    switch (type) {
      case 'task.list':
        _handleTaskList(frame);
      case 'task':
        _handleTaskUpdate(frame);
      case 'task.output':
        _handleTaskOutput(frame);
      default:
        return;
    }
  }

  void _handleTaskList(Map<String, dynamic> frame) {
    final items = SwarmTaskItem.fromTaskListFrame(frame);
    final nextTasks = <String, SwarmTaskItem>{};
    final nextRaw = <String, Map<String, dynamic>>{};
    for (final item in items) {
      final oldRaw = _rawTasks[item.taskId];
      final merged = _mergeRaw(oldRaw, _stripProtocol(item.raw));
      nextRaw[item.taskId] = merged;
      nextTasks[item.taskId] = SwarmTaskItem.fromJson(merged);
    }
    _tasks
      ..clear()
      ..addAll(nextTasks);
    _rawTasks
      ..clear()
      ..addAll(nextRaw);
    _cleanupStoppingForEnded();
    _safeNotify();
  }

  void _handleTaskUpdate(Map<String, dynamic> frame) {
    final nested = frame['task'];
    final source = nested is Map
        ? <String, dynamic>{
            ..._asMap(nested),
            if (_asMap(nested)['task_id'] == null && frame['task_id'] != null)
              'task_id': frame['task_id'],
          }
        : frame;
    final taskId = _readString(source['task_id']);
    if (taskId == null) return;
    final patch = _stripProtocol(source);
    final merged = _mergeRaw(_rawTasks[taskId], patch);
    _rawTasks[taskId] = merged;
    final item = SwarmTaskItem.fromJson(merged);
    _tasks[taskId] = item;
    if (item.isEnded) {
      _stopTimers.remove(taskId)?.cancel();
      _stoppingIds.remove(taskId);
    }
    _safeNotify();
  }

  void _handleTaskOutput(Map<String, dynamic> frame) {
    final taskId = _readString(frame['task_id']);
    if (taskId == null) return;
    final text = frame['text'];
    if (text is! String || text.isEmpty) return;
    final offset = _readInt(frame['offset']);
    final changed = _appendOutput(taskId, offset, text);
    if (changed) _safeNotify();
  }

  bool _appendOutput(String taskId, int? offset, String text) {
    final current = _outputs[taskId] ?? '';
    final currentOffset = _outputOffsets[taskId] ?? 0;
    final chunkBytes = utf8.encode(text);

    String appended;
    int nextOffset;
    if (offset == null) {
      appended = text;
      nextOffset = currentOffset + chunkBytes.length;
    } else if (offset < currentOffset) {
      final overlap = currentOffset - offset;
      if (overlap >= chunkBytes.length) {
        // 完全重复的旧片段，直接忽略。
        return false;
      }
      final suffix = chunkBytes.sublist(overlap);
      appended = utf8.decode(suffix, allowMalformed: true);
      nextOffset = offset + chunkBytes.length;
    } else if (offset > currentOffset) {
      // 存在空隙（丢包/未 watch 区间）：直接追加保证不卡死。
      appended = text;
      nextOffset = offset + chunkBytes.length;
    } else {
      appended = text;
      nextOffset = offset + chunkBytes.length;
    }

    var updated = current + appended;
    if (updated.length > maxOutputChars) {
      updated = updated.substring(updated.length - maxOutputChars);
    }
    _outputs[taskId] = updated;
    _outputOffsets[taskId] = nextOffset;
    return appended.isNotEmpty;
  }

  Map<String, dynamic> _stripProtocol(Map<String, dynamic> source) {
    final result = <String, dynamic>{};
    source.forEach((key, value) {
      if (_protocolKeys.contains(key)) return;
      if (value == null) return;
      result[key] = value;
    });
    return result;
  }

  Map<String, dynamic> _mergeRaw(
    Map<String, dynamic>? oldRaw,
    Map<String, dynamic> patch,
  ) {
    final merged = <String, dynamic>{...?oldRaw};
    patch.forEach((key, value) {
      if (value == null) return;
      merged[key] = value;
    });
    return merged;
  }

  void _cleanupStoppingForEnded() {
    for (final taskId in List<String>.of(_stopTimers.keys)) {
      final task = _tasks[taskId];
      if (task == null || task.isEnded) {
        _stopTimers.remove(taskId)?.cancel();
        _stoppingIds.remove(taskId);
      }
    }
    _stoppingIds.removeWhere((taskId) {
      final task = _tasks[taskId];
      return task == null || task.isEnded;
    });
  }

  // ---------------------------------------------------------------------------
  // 初次加载 / 刷新
  // ---------------------------------------------------------------------------

  Future<void> loadInitial() async {
    final loader = initialLoader;
    if (loader == null || _disposed) return;
    try {
      final items = await loader();
      if (_disposed) return;
      _mergeLoadedTasks(items);
      _safeNotify();
    } catch (_) {
      // 初次加载失败不阻塞事件流；后续 task 帧仍会更新。
    }
  }

  /// 主动刷新任务列表（停止幂等收敛 / 重试时使用）。
  Future<void> refreshTasks() async {
    final loader = initialLoader;
    if (loader == null || _disposed) return;
    try {
      final items = await loader();
      if (_disposed) return;
      _mergeLoadedTasks(items);
      _safeNotify();
    } catch (_) {}
  }

  void _mergeLoadedTasks(List<SwarmTaskItem> items) {
    for (final item in items) {
      if (item.taskId.isEmpty) continue;
      final oldRaw = _rawTasks[item.taskId];
      final incoming = item.raw.isNotEmpty
          ? _stripProtocol(item.raw)
          : _rawFromItem(item);
      final merged = _mergeRaw(oldRaw, incoming);
      _rawTasks[item.taskId] = merged;
      _tasks[item.taskId] = SwarmTaskItem.fromJson(merged);
    }
    _cleanupStoppingForEnded();
  }

  Map<String, dynamic> _rawFromItem(SwarmTaskItem item) {
    return <String, dynamic>{
      'task_id': item.taskId,
      'kind': item.kind,
      'status': item.status,
      'outcome': ?item.outcome,
      'phase': ?item.phase,
      'detached': item.detached,
      'description': ?item.description,
      'child_agent_id': ?item.childAgentId,
      'parent_tool_call_id': ?item.parentToolCallId,
      'swarm_index': ?item.swarmIndex,
      'command': ?item.command,
      'started_at_ms': ?item.startedAtMs,
      'ended_at_ms': ?item.endedAtMs,
      'result_summary': ?item.resultSummary,
      'error': ?item.error,
      'state_reason': ?item.stateReason,
      'model': ?item.model,
      'thinking': ?item.thinking,
    };
  }

  // ---------------------------------------------------------------------------
  // 停止编排
  // ---------------------------------------------------------------------------

  /// 停止某个子 agent 任务。
  ///
  /// 先发 `task.stop`，`stopGracePeriod`（默认 3 秒）内未收到终态 `task` 帧则
  /// 触发一次兜底取消（注入的 [cancelChildAgent] 优先，否则再发一次 `task.stop`）。
  /// 对 `40904 TASK_ALREADY_FINISHED` / `40406 TASK_NOT_FOUND` 与
  /// `cancelled: false` 做幂等收敛，不弹致命错误。
  Future<void> stopTask(String taskId) async {
    if (_disposed) return;
    final task = _tasks[taskId];
    if (task == null || task.isEnded) return;
    if (_stoppingIds.contains(taskId)) return;

    _stoppingIds.add(taskId);
    _errorMessage = null;
    _noticeMessage = null;
    _stopTimers.remove(taskId)?.cancel();
    _stopTimers[taskId] = Timer(stopGracePeriod, () {
      _stopTimers.remove(taskId);
      if (_disposed) return;
      unawaited(_fallbackStop(taskId));
    });
    _safeNotify();

    final payload = _taskPayload(taskId);
    try {
      final result = await taskCommand('task.stop', payload);
      if (_disposed) return;
      _handleStopCommandResult(taskId, result);
    } on CommandException catch (error) {
      if (_disposed) return;
      if (_isConvergentStopCode(error.code)) {
        unawaited(_convergeStopped(taskId, outcome: null));
      } else {
        _noticeMessage = L10n.current.swarmNoticeStopUnconfirmed;
        _safeNotify();
      }
    } catch (_) {
      if (_disposed) return;
      _noticeMessage = L10n.current.swarmNoticeStopFailedFallback;
      _safeNotify();
    }
  }

  Map<String, dynamic> _taskPayload(String taskId) => <String, dynamic>{
    'session_id': sessionId,
    'agent_id': agentId,
    'task_id': taskId,
  };

  void _handleStopCommandResult(String taskId, Map<String, dynamic> result) {
    final code = _readInt(result['code']);
    if (code != null && code != 0) {
      if (_isConvergentStopCode(code)) {
        unawaited(_convergeStopped(taskId, outcome: null));
      } else {
        _noticeMessage = L10n.current.swarmNoticeStopUnconfirmed;
        _safeNotify();
      }
      return;
    }
    if (result['cancelled'] == false) {
      unawaited(_convergeStopped(taskId, outcome: null));
      return;
    }
    final state = result['task'] is Map ? _asMap(result['task']) : result;
    final merged = _mergeTaskStateIfPresent(taskId, state);
    if (merged != null && merged.isEnded) {
      return;
    }
    // task.stop 成功但尚未收到终态帧：继续等待 task 帧或 grace 兜底。
  }

  Future<void> _fallbackStop(String taskId) async {
    if (_disposed) return;
    final task = _tasks[taskId];
    if (task == null || task.isEnded) {
      _cleanupStopState(taskId);
      _safeNotify();
      return;
    }

    final childId = task.childAgentId;
    final cancel = cancelChildAgent;
    if (cancel != null && childId != null && childId.isNotEmpty) {
      try {
        final cancelled = await cancel(sessionId, childId);
        if (_disposed) return;
        // cancelled == false 只表示 loop 当前没在跑，不是失败：幂等收敛并核对状态。
        await _refreshOrConverge(taskId, outcome: cancelled ? 'killed' : null);
      } on CommandException catch (error) {
        if (_disposed) return;
        if (_isConvergentStopCode(error.code)) {
          await _refreshOrConverge(taskId, outcome: null);
        } else {
          _stopFailure(taskId, L10n.current.swarmErrorStopFailed);
        }
      } catch (_) {
        if (_disposed) return;
        _stopFailure(taskId, L10n.current.swarmErrorStopFailed);
      }
      return;
    }

    // 未注入 :cancel 回调：兜底再发一次 task.stop。
    try {
      final result = await taskCommand('task.stop', _taskPayload(taskId));
      if (_disposed) return;
      final code = _readInt(result['code']);
      if (code != null && code != 0 && !_isConvergentStopCode(code)) {
        _stopFailure(taskId, L10n.current.swarmErrorStopFailed);
        return;
      }
      if (code != null && _isConvergentStopCode(code)) {
        await _refreshOrConverge(taskId, outcome: null);
        return;
      }
      final state = result['task'] is Map ? _asMap(result['task']) : result;
      final merged = _mergeTaskStateIfPresent(taskId, state);
      if (merged != null && merged.isEnded) {
        _cleanupStopState(taskId);
        _safeNotify();
        return;
      }
      await _refreshOrConverge(taskId, outcome: 'killed');
    } on CommandException catch (error) {
      if (_disposed) return;
      if (_isConvergentStopCode(error.code)) {
        await _refreshOrConverge(taskId, outcome: null);
      } else {
        _stopFailure(taskId, L10n.current.swarmErrorStopFailed);
      }
    } catch (_) {
      if (_disposed) return;
      _stopFailure(taskId, L10n.current.swarmErrorStopFailed);
    }
  }

  SwarmTaskItem? _mergeTaskStateIfPresent(
    String taskId,
    Map<String, dynamic> state,
  ) {
    final hasStateFields =
        state.containsKey('status') ||
        state.containsKey('task_id') ||
        state.containsKey('taskId');
    if (!hasStateFields) return null;
    final patch = _stripProtocol(state);
    if (!patch.containsKey('task_id')) {
      patch['task_id'] = _readString(state['task_id']) ?? taskId;
    }
    final merged = _mergeRaw(_rawTasks[taskId], patch);
    _rawTasks[taskId] = merged;
    final item = SwarmTaskItem.fromJson(merged);
    _tasks[taskId] = item;
    if (item.isEnded) {
      _cleanupStopState(taskId);
    }
    _safeNotify();
    return item;
  }

  Future<void> _refreshOrConverge(String taskId, {String? outcome}) async {
    final loader = initialLoader;
    if (loader != null) {
      try {
        final items = await loader();
        if (_disposed) return;
        _mergeLoadedTasks(items);
        final task = _tasks[taskId];
        if (task == null || task.isEnded) {
          _cleanupStopState(taskId);
          _safeNotify();
          return;
        }
      } catch (_) {
        // 刷新失败则回退本地收敛。
      }
    }
    if (_disposed) return;
    await _convergeStopped(taskId, outcome: outcome);
  }

  Future<void> _convergeStopped(String taskId, {String? outcome}) async {
    if (_disposed) return;
    _cleanupStopState(taskId);
    final task = _tasks[taskId];
    if (task != null && !task.isEnded) {
      final patch = <String, dynamic>{'status': 'ended', 'outcome': ?outcome};
      final merged = _mergeRaw(_rawTasks[taskId], patch);
      _rawTasks[taskId] = merged;
      _tasks[taskId] = SwarmTaskItem.fromJson(merged);
    }
    _noticeMessage = null;
    _safeNotify();
  }

  void _cleanupStopState(String taskId) {
    _stopTimers.remove(taskId)?.cancel();
    _stoppingIds.remove(taskId);
  }

  void _stopFailure(String taskId, String message) {
    _cleanupStopState(taskId);
    _errorMessage = message;
    _safeNotify();
  }

  /// 将 detached 后台任务显式移到后台（`task.background`）。
  Future<bool> backgroundTask(String taskId) async {
    if (_disposed) return false;
    _errorMessage = null;
    try {
      final result = await taskCommand('task.background', _taskPayload(taskId));
      if (_disposed) return false;
      final code = _readInt(result['code']);
      if (code != null && code != 0) {
        _errorMessage = L10n.current.swarmErrorBackgroundCode(code);
        _safeNotify();
        return false;
      }
      final state = result['task'] is Map ? _asMap(result['task']) : result;
      _mergeTaskStateIfPresent(taskId, state);
      return true;
    } on CommandException catch (error) {
      if (_disposed) return false;
      if (_isConvergentStopCode(error.code)) {
        _mergeTaskStateIfPresent(taskId, <String, dynamic>{
          'task_id': taskId,
          'status': 'ended',
        });
        return true;
      }
      _errorMessage = L10n.current.swarmErrorBackgroundMessage(error.message);
      _safeNotify();
      return false;
    } catch (_) {
      if (_disposed) return false;
      _errorMessage = L10n.current.swarmErrorBackgroundFailed;
      _safeNotify();
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // task.watch / task.unwatch 引用计数
  // ---------------------------------------------------------------------------

  /// 打开任务输出 watch（引用计数）。同一任务多个详情引用时只发一次 `task.watch`。
  Future<bool> watchTask(String taskId) async {
    if (_disposed) return false;
    final next = (_watchRefCounts[taskId] ?? 0) + 1;
    _watchRefCounts[taskId] = next;
    if (next > 1) {
      _safeNotify();
      return true;
    }
    try {
      final result = await taskCommand('task.watch', <String, dynamic>{
        'session_id': sessionId,
        'agent_id': agentId,
        'task_id': taskId,
        'tail_bytes': 32768,
      });
      if (_disposed) return false;
      _watchedIds.add(taskId);
      _watchError = null;
      final code = _readInt(result['code']);
      if (code != null && code != 0) {
        _watchError = _isConvergentStopCode(code)
            ? L10n.current.swarmWatchTaskMissing
            : L10n.current.swarmWatchFailed;
      } else {
        final state = result['task'] is Map ? _asMap(result['task']) : result;
        if (state['task_id'] != null || state['status'] != null) {
          _mergeTaskStateIfPresent(taskId, state);
        }
      }
      _safeNotify();
      return _watchError == null;
    } on CommandException catch (error) {
      if (_disposed) return false;
      _watchedIds.add(taskId);
      _watchError = _isConvergentStopCode(error.code)
          ? L10n.current.swarmWatchTaskMissing
          : L10n.current.swarmWatchFailed;
      _safeNotify();
      return false;
    } catch (_) {
      if (_disposed) return false;
      _watchedIds.add(taskId);
      _watchError = L10n.current.swarmWatchFailed;
      _safeNotify();
      return false;
    }
  }

  /// 关闭任务输出 watch；引用计数归零时才发一次 `task.unwatch`。
  Future<void> unwatchTask(String taskId) async {
    if (_disposed) return;
    final current = _watchRefCounts[taskId] ?? 0;
    if (current <= 0) return;
    if (current > 1) {
      _watchRefCounts[taskId] = current - 1;
      _safeNotify();
      return;
    }
    _watchRefCounts.remove(taskId);
    final wasWatched = _watchedIds.remove(taskId);
    _safeNotify();
    if (!wasWatched) return;
    try {
      await taskCommand('task.unwatch', _taskPayload(taskId));
    } catch (_) {
      // best-effort
    }
  }

  // ---------------------------------------------------------------------------
  // 生命周期
  // ---------------------------------------------------------------------------

  /// 释放订阅、取消全部兜底 Timer，并对仍在 watch 的任务 best-effort 发
  /// `task.unwatch`（fire-and-forget，不阻塞 dispose）。
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    for (final timer in _stopTimers.values) {
      timer.cancel();
    }
    _stopTimers.clear();
    _stoppingIds.clear();
    final watched = _watchedIds.toList(growable: false);
    _watchedIds.clear();
    _watchRefCounts.clear();
    for (final taskId in watched) {
      taskCommand(
        'task.unwatch',
        _taskPayload(taskId),
      ).catchError((Object _) => <String, dynamic>{});
    }
    _tasks.clear();
    _rawTasks.clear();
    _outputs.clear();
    _outputOffsets.clear();
    super.dispose();
  }
}
