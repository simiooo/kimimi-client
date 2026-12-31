import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../l10n/l10n.dart';
import '../../chat/domain/queue_model.dart';
import '../domain/queue_order_utils.dart';

/// 手动重拉权威队列快照的回调（由总装层接到 Gateway/上游拉取）。
typedef QueueReloadCallback = Future<QueueSnapshot> Function();

/// 读取当前已知 `queue_rev` 的回调（由总装层接入同步引擎）。
typedef QueueRevProvider = int Function();

/// 队列面板状态控制器。
///
/// 负责本地乐观列表、拖拽排序单飞/串行合并、插队 3 秒防连点、撤回与错误提示。
/// 所有网络写操作统一走 [SessionCommandPort]，本类不自行拼接任何 HTTP 请求。
class QueuePanelController extends ChangeNotifier {
  QueuePanelController({
    QueueSnapshot initialSnapshot = QueueSnapshot.empty,
    this.queueStream,
    this.commandPort,
    this.sessionId = '',
    this.agentId = 'main',
    this.baseQueueRevProvider,
    this.onReloadQueue,
    this.clock,
    this.staleAfter = const Duration(minutes: 60),
    this.steerCooldown = const Duration(seconds: 3),
    this.onPromptsWithdrawn,
  }) : _authoritative = initialSnapshot,
       _items = List<QueuedPromptItem>.of(initialSnapshot.queued) {
    final stream = queueStream;
    if (stream != null) {
      _subscription = stream.listen(
        (snapshot) => applySnapshot(snapshot),
        onError: (Object _) {},
      );
    }
  }

  final Stream<QueueSnapshot>? queueStream;
  final SessionCommandPort? commandPort;
  final String sessionId;
  final String agentId;
  final QueueRevProvider? baseQueueRevProvider;
  final QueueReloadCallback? onReloadQueue;
  final DateTime Function()? clock;
  final Duration staleAfter;
  final Duration steerCooldown;

  /// 确认撤回成功后回调被撤回文本列表（供输入框回填），失败或未撤回不触发。
  final ValueChanged<List<String>>? onPromptsWithdrawn;

  QueueSnapshot _authoritative;
  List<QueuedPromptItem> _items;
  StreamSubscription<QueueSnapshot>? _subscription;
  bool _disposed = false;

  bool _reordering = false;
  List<String>? _queuedReorderIds;
  List<String>? _failedReorderIds;

  final Set<String> _pendingIds = <String>{};
  final Set<String> _steeringIds = <String>{};
  final Map<String, DateTime> _steerCooldownUntil = <String, DateTime>{};
  final Map<String, Timer> _cooldownTimers = <String, Timer>{};

  String? _errorMessage;
  String? _noticeMessage;

  QueueSnapshot get authoritativeSnapshot => _authoritative;
  List<QueuedPromptItem> get items =>
      List<QueuedPromptItem>.unmodifiable(_items);
  List<String> get currentIds =>
      _items.map((item) => item.promptId).toList(growable: false);
  bool get isReordering => _reordering;
  bool get hasRetryableReorder => _failedReorderIds != null;
  List<String>? get failedReorderIds => _failedReorderIds == null
      ? null
      : List<String>.unmodifiable(_failedReorderIds!);
  String? get errorMessage => _errorMessage;
  String? get noticeMessage => _noticeMessage;
  Set<String> get pendingIds => Set<String>.unmodifiable(_pendingIds);
  bool get isEmpty => _items.isEmpty;

  DateTime _now() => (clock ?? DateTime.now)();

  /// 当前本地时钟。
  DateTime now() => _now();

  /// 某队列项是否处于等待时间过久（默认 ≥ 60 分钟）状态。
  bool isStale(QueuedPromptItem item) {
    final wait = queueWaitDuration(item, _now());
    if (wait == null) return false;
    return wait >= staleAfter;
  }

  bool isBusy(String promptId) => _pendingIds.contains(promptId);
  bool isSteering(String promptId) => _steeringIds.contains(promptId);

  bool isSteerCoolingDown(String promptId) {
    final until = _steerCooldownUntil[promptId];
    if (until == null) return false;
    return _now().isBefore(until);
  }

  bool canMoveUp(String promptId) {
    if (_reordering) return false;
    final index = _indexOf(promptId);
    if (index <= 0) return false;
    return _canReorderItem(_items[index]);
  }

  bool canMoveDown(String promptId) {
    if (_reordering) return false;
    final index = _indexOf(promptId);
    if (index < 0 || index >= _items.length - 1) return false;
    return _canReorderItem(_items[index]);
  }

  bool canMoveToFront(String promptId) {
    if (_reordering) return false;
    final index = _indexOf(promptId);
    if (index <= 0) return false;
    return _canReorderItem(_items[index]);
  }

  bool canMoveToBack(String promptId) {
    if (_reordering) return false;
    final index = _indexOf(promptId);
    if (index < 0 || index >= _items.length - 1) return false;
    return _canReorderItem(_items[index]);
  }

  bool canSteer(String promptId) {
    final item = itemOf(promptId);
    if (item == null) return false;
    if (item.steer == 'checking') return false;
    if (_steeringIds.contains(promptId)) return false;
    if (isSteerCoolingDown(promptId)) return false;
    return true;
  }

  bool canAbort(String promptId) {
    return !_pendingIds.contains(promptId) && itemOf(promptId) != null;
  }

  QueuedPromptItem? itemOf(String promptId) {
    final index = _indexOf(promptId);
    return index < 0 ? null : _items[index];
  }

  bool _canReorderItem(QueuedPromptItem item) {
    return item.steer != 'checking' && !_pendingIds.contains(item.promptId);
  }

  int _indexOf(String promptId) {
    return _items.indexWhere((item) => item.promptId == promptId);
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  /// 用权威快照覆盖本地列表与基线（例如收到新的 WS `queue` 帧或手动刷新）。
  void applySnapshot(QueueSnapshot snapshot) {
    if (_disposed) return;
    _authoritative = snapshot;
    if (!_reordering) {
      _items = List<QueuedPromptItem>.of(snapshot.queued);
    }
    _safeNotify();
  }

  /// 页面内联错误提示手动关闭。
  void clearMessages() {
    if (_errorMessage == null && _noticeMessage == null) return;
    _errorMessage = null;
    _noticeMessage = null;
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // 拖拽 / 快捷移动
  // ---------------------------------------------------------------------------

  /// 拖拽落点回调。一次拖拽只触发一次，内部只提交一次 `orderQueue`。
  ///
  /// [alreadyAdjusted] 为 true 时表示调用方使用新版 `onReorderItem`
  /// （`newIndex` 已是最终落点），否则按经典 `onReorder` 语义调整下标。
  void reorder(int oldIndex, int newIndex, {bool alreadyAdjusted = false}) {
    if (oldIndex < 0 || oldIndex >= _items.length) return;
    if (!_canReorderItem(_items[oldIndex])) return;
    final ids = computeReorderedIds(
      currentIds,
      oldIndex,
      newIndex,
      newIndexIsFinal: alreadyAdjusted,
    );
    if (_sameOrder(ids, currentIds)) return;
    unawaited(submitReorder(ids));
  }

  /// 提交完整目标顺序（`mode: reorder`）。
  ///
  /// 并发保护：若已有一个 reorder 在途，只保留最新一次意图，等当前请求结束后
  /// 串行补发一次，避免多次并发 reorder 乱序覆盖。网络/超时失败时回滚显示到
  /// 最近权威列表，并保留原目标顺序供内联「重试」按钮重发（不依赖已被污染的
  /// 乐观状态，Gateway 端 LCS 会幂等收敛）。
  Future<void> submitReorder(List<String> orderedIds) async {
    if (_disposed) return;
    final target = List<String>.of(orderedIds);
    if (target.isEmpty) return;

    _errorMessage = null;
    _noticeMessage = null;
    _failedReorderIds = null;
    _applyOptimisticOrder(target);

    if (_reordering) {
      _queuedReorderIds = target;
      _safeNotify();
      return;
    }

    _reordering = true;
    _safeNotify();

    var next = target;
    while (true) {
      await _executeReorder(next);
      if (_disposed) return;
      final queued = _queuedReorderIds;
      _queuedReorderIds = null;
      if (queued == null) break;
      next = queued;
      _errorMessage = null;
      _noticeMessage = null;
      _failedReorderIds = null;
      _applyOptimisticOrder(next);
      _safeNotify();
    }

    _reordering = false;
    _safeNotify();
  }

  Future<void> _executeReorder(List<String> orderedIds) async {
    final port = commandPort;
    if (port == null) {
      _errorMessage = L10n.current.queueErrorNoCommandPort;
      _rollbackToAuthoritative();
      return;
    }
    try {
      final result = await port.orderQueue(
        QueueOrderInput(
          sessionId: sessionId,
          agentId: agentId,
          mode: 'reorder',
          orderedPromptIds: List<String>.of(orderedIds),
          baseQueueRev: baseQueueRevProvider?.call() ?? 0,
        ),
      );
      if (_disposed) return;
      if (result.applied) {
        _failedReorderIds = null;
        if (result.queue.isNotEmpty) {
          _applyAuthoritative(_snapshotFromRows(result.queue), force: true);
          _safeNotify();
        } else {
          _authoritative = QueueSnapshot(
            activePrompt: _authoritative.activePrompt,
            queued: List<QueuedPromptItem>.of(_items),
            raw: _authoritative.raw,
          );
        }
        if (result.mergedWithConcurrent) {
          _noticeMessage = L10n.current.queueNoticeReorderMerged;
        }
      } else {
        final reason = result.reason;
        if (reason == 'prompt_started_or_gone') {
          _noticeMessage = L10n.current.queueNoticeReorderPromptGone;
          _failedReorderIds = null;
          await _restoreAuthoritativeFrom(result);
        } else {
          final l10n = L10n.current;
          _errorMessage = reason == null
              ? l10n.queueErrorReorderNotApplied
              : l10n.queueErrorReorderNotAppliedWithReason(reason);
          _failedReorderIds = List<String>.of(orderedIds);
          await _restoreAuthoritativeFrom(result);
        }
      }
    } on CommandException catch (error) {
      if (_disposed) return;
      if (error.code == 42004) {
        _noticeMessage = L10n.current.queueNoticeReorderStaleRev;
        _failedReorderIds = null;
        await _reloadFromServer();
      } else {
        _errorMessage = L10n.current.queueErrorReorderFailedWithReason(
          error.message,
        );
        _failedReorderIds = List<String>.of(orderedIds);
        _rollbackToAuthoritative();
      }
    } catch (_) {
      if (_disposed) return;
      _errorMessage = L10n.current.queueErrorReorderFailed;
      _failedReorderIds = List<String>.of(orderedIds);
      _rollbackToAuthoritative();
    }
  }

  /// 重试最近一次失败的排序（重发同一目标顺序）。
  Future<void> retryLastReorder() async {
    final ids = _failedReorderIds;
    if (ids == null) return;
    _failedReorderIds = null;
    await submitReorder(ids);
  }

  void moveToFront(String promptId) {
    if (!canMoveToFront(promptId)) return;
    final ids = List<String>.of(currentIds);
    final index = ids.indexOf(promptId);
    final moved = ids.removeAt(index);
    ids.insert(0, moved);
    unawaited(submitReorder(ids));
  }

  void moveToBack(String promptId) {
    if (!canMoveToBack(promptId)) return;
    final ids = List<String>.of(currentIds);
    final index = ids.indexOf(promptId);
    final moved = ids.removeAt(index);
    ids.add(moved);
    unawaited(submitReorder(ids));
  }

  void moveUp(String promptId) {
    if (!canMoveUp(promptId)) return;
    final ids = List<String>.of(currentIds);
    final index = ids.indexOf(promptId);
    final tmp = ids[index - 1];
    ids[index - 1] = ids[index];
    ids[index] = tmp;
    unawaited(submitReorder(ids));
  }

  void moveDown(String promptId) {
    if (!canMoveDown(promptId)) return;
    final ids = List<String>.of(currentIds);
    final index = ids.indexOf(promptId);
    final tmp = ids[index + 1];
    ids[index + 1] = ids[index];
    ids[index] = tmp;
    unawaited(submitReorder(ids));
  }

  // ---------------------------------------------------------------------------
  // 插队
  // ---------------------------------------------------------------------------

  /// 将单条排队消息插队到当前活跃轮。同一 `promptId` 3 秒冷却防连点。
  Future<void> steer(String promptId) async {
    final port = commandPort;
    if (port == null) return;
    if (!canSteer(promptId)) return;
    _steeringIds.add(promptId);
    _startSteerCooldown(promptId);
    _errorMessage = null;
    _noticeMessage = null;
    _safeNotify();
    try {
      final accepted = await port.steerQueuedPrompt(
        sessionId: sessionId,
        promptIds: <String>[promptId],
      );
      if (_disposed) return;
      if (!accepted) {
        _errorMessage = L10n.current.queueErrorSteerUnavailable;
      }
    } catch (_) {
      if (_disposed) return;
      _errorMessage = L10n.current.queueErrorSteerFailed;
    } finally {
      _steeringIds.remove(promptId);
      _safeNotify();
    }
  }

  void _startSteerCooldown(String promptId) {
    _steerCooldownUntil[promptId] = _now().add(steerCooldown);
    _cooldownTimers.remove(promptId)?.cancel();
    final timer = Timer(steerCooldown, () {
      _cooldownTimers.remove(promptId);
      if (!_disposed) notifyListeners();
    });
    _cooldownTimers[promptId] = timer;
  }

  // ---------------------------------------------------------------------------
  // 撤回
  // ---------------------------------------------------------------------------

  /// 撤回单条排队消息。上游 40402（已开始/已不存在）返回 false 时不报错，
  /// 静默移除并提示；网络异常保留行并显示错误供重试。
  String _textForPrompt(String promptId) {
    for (final item in _items) {
      if (item.promptId == promptId) return item.textPreview;
    }
    for (final item in _authoritative.queued) {
      if (item.promptId == promptId) return item.textPreview;
    }
    return '';
  }

  Future<void> abortPrompt(String promptId) async {
    final port = commandPort;
    if (port == null) return;
    if (!canAbort(promptId)) return;
    final targetText = _textForPrompt(promptId);
    _pendingIds.add(promptId);
    _errorMessage = null;
    _noticeMessage = null;
    _safeNotify();
    try {
      final ok = await port.abortQueuedPrompt(
        sessionId: sessionId,
        promptId: promptId,
        agentId: agentId,
      );
      if (ok && targetText.trim().isNotEmpty) {
        onPromptsWithdrawn?.call(<String>[targetText]);
      }
      if (_disposed) return;
      _removeLocally(promptId);
      if (ok) {
        _noticeMessage = L10n.current.queueNoticeWithdrawn;
      } else {
        _noticeMessage = L10n.current.queueNoticeAlreadyStartedOrEnded;
        unawaited(_reloadAfterGone());
      }
    } catch (_) {
      if (_disposed) return;
      _errorMessage = L10n.current.queueErrorWithdrawFailed;
    } finally {
      _pendingIds.remove(promptId);
      _safeNotify();
    }
  }

  /// 批量撤回队列中的全部消息（每批 ≤ 6 条并发，串行执行批次）。
  Future<void> abortAll() async {
    final port = commandPort;
    if (port == null) return;
    final ids = currentIds;
    if (ids.isEmpty) return;
    final textById = <String, String>{
      for (final item in _authoritative.queued) item.promptId: item.textPreview,
      for (final item in _items) item.promptId: item.textPreview,
    };
    final withdrawnTexts = <String>[];
    _errorMessage = null;
    _noticeMessage = null;
    var failed = 0;
    for (var start = 0; start < ids.length; start += 6) {
      final batch = ids.sublist(start, math.min(start + 6, ids.length));
      final batchWithdrawn = <String, String>{};
      await Future.wait(
        batch.map((id) async {
          if (_pendingIds.contains(id)) return;
          _pendingIds.add(id);
          _safeNotify();
          try {
            final ok = await port.abortQueuedPrompt(
              sessionId: sessionId,
              promptId: id,
              agentId: agentId,
            );
            if (ok) batchWithdrawn[id] = textById[id] ?? '';
            if (_disposed) return;
            _removeLocally(id);
          } catch (_) {
            failed += 1;
          } finally {
            _pendingIds.remove(id);
            _safeNotify();
          }
        }),
      );
      for (final id in batch) {
        final value = batchWithdrawn[id];
        if (value != null) withdrawnTexts.add(value);
      }
    }
    final nonEmptyTexts = <String>[
      for (final text in withdrawnTexts)
        if (text.trim().isNotEmpty) text,
    ];
    if (nonEmptyTexts.isNotEmpty) {
      onPromptsWithdrawn?.call(nonEmptyTexts);
    }
    if (_disposed) return;
    if (failed > 0) {
      final l10n = L10n.current;
      _errorMessage = failed == 1
          ? l10n.queueErrorWithdrawSomeFailedOne(failed)
          : l10n.queueErrorWithdrawSomeFailed(failed);
    } else if (_items.isEmpty) {
      _noticeMessage = L10n.current.queueNoticeWithdrawnAll;
    }
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // 刷新
  // ---------------------------------------------------------------------------

  /// 手动刷新权威队列快照。
  Future<void> reload() async {
    _errorMessage = null;
    await _reloadFromServer();
  }

  Future<void> _reloadFromServer() async {
    final loader = onReloadQueue;
    if (loader == null) {
      _rollbackToAuthoritative();
      _safeNotify();
      return;
    }
    try {
      final snapshot = await loader();
      if (_disposed) return;
      _authoritative = snapshot;
      _items = List<QueuedPromptItem>.of(snapshot.queued);
      _failedReorderIds = null;
    } catch (_) {
      if (_disposed) return;
      _errorMessage = L10n.current.queueErrorReloadFailed;
      _rollbackToAuthoritative();
    }
    _safeNotify();
  }

  Future<void> _reloadAfterGone() async {
    final loader = onReloadQueue;
    if (loader == null) return;
    try {
      final snapshot = await loader();
      if (_disposed) return;
      _authoritative = snapshot;
      if (!_reordering) {
        _items = List<QueuedPromptItem>.of(snapshot.queued);
      }
      _safeNotify();
    } catch (_) {
      // 静默刷新失败不影响已移除行。
    }
  }

  Future<void> _restoreAuthoritativeFrom(QueueOrderResult result) async {
    if (result.queue.isNotEmpty) {
      _applyAuthoritative(_snapshotFromRows(result.queue), force: true);
      _safeNotify();
      return;
    }
    final loader = onReloadQueue;
    if (loader == null) {
      _rollbackToAuthoritative();
      _safeNotify();
      return;
    }
    await _reloadFromServer();
  }

  // ---------------------------------------------------------------------------
  // 内部列表操作
  // ---------------------------------------------------------------------------

  void _applyOptimisticOrder(List<String> orderedIds) {
    final byId = <String, QueuedPromptItem>{
      for (final item in _items) item.promptId: item,
    };
    final next = <QueuedPromptItem>[];
    final seen = <String>{};
    for (final id in orderedIds) {
      final item = byId[id];
      if (item == null || !seen.add(id)) continue;
      next.add(item);
    }
    for (final item in _items) {
      if (seen.add(item.promptId)) next.add(item);
    }
    _items = next;
  }

  void _applyAuthoritative(QueueSnapshot snapshot, {bool force = false}) {
    _authoritative = snapshot;
    if (!_reordering || force) {
      _items = List<QueuedPromptItem>.of(snapshot.queued);
    }
  }

  void _rollbackToAuthoritative() {
    _items = List<QueuedPromptItem>.of(_authoritative.queued);
  }

  void _removeLocally(String promptId) {
    _items = List<QueuedPromptItem>.of(_items)
      ..removeWhere((item) => item.promptId == promptId);
  }

  QueueSnapshot _snapshotFromRows(List<Map<String, dynamic>> rows) {
    return QueueSnapshot.fromJson(<String, dynamic>{'inputs': rows});
  }

  bool _sameOrder(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    for (final timer in _cooldownTimers.values) {
      timer.cancel();
    }
    _cooldownTimers.clear();
    _queuedReorderIds = null;
    super.dispose();
  }
}
