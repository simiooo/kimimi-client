import 'dart:async';
// ignore_for_file: prefer_initializing_formals

import 'package:kimi_client/core/sync/subscription_lease_manager.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

/// 单会话对话运行时：绑定 `(sessionId, agentId)`，订阅 SyncEngine 事件流，
/// 把 `ev` 与快照喂给 [ConversationReducer]，并持有独立订阅租约。
class SessionRuntime {
  SessionRuntime({
    required SyncEngine engine,
    required this.sessionId,
    this.agentId = 'main',
    int Function()? nowMs,
  }) : hostId = engine.hostId,
       _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _lease = engine.leaseManager.acquireSubscription(
      sessionId: sessionId,
      agentId: agentId,
    );
    _eventsSub = engine.sessionEvents.listen(
      _onSessionEvent,
      onError: (Object error, StackTrace stackTrace) {},
    );
    _lastUsedAtMs = _nowMs();
  }

  final String hostId;
  final String sessionId;
  final String agentId;
  final int Function() _nowMs;

  late final SubscriptionLease _lease;
  late final StreamSubscription<SessionEvent> _eventsSub;
  final StreamController<ConversationState> _stateController =
      StreamController<ConversationState>.broadcast();

  ConversationState _state = const ConversationState();
  bool _disposed = false;
  int _lastUsedAtMs = 0;
  int _openHandleCount = 0;
  void Function()? _onStateChanged;

  ConversationState get state => _state;

  Stream<ConversationState> get stateStream => _stateController.stream;

  SubscriptionLease get activeLease => _lease;

  bool get isDisposed => _disposed;

  int get lastUsedAtMs => _lastUsedAtMs;

  int get openHandleCount => _openHandleCount;

  bool get hasOpenHandles => _openHandleCount > 0;

  bool get isBusy {
    if (_state.isAgentRunning || _state.activeRunningTurn != null) return true;
    for (final message in _state.optimistic) {
      if (message.deliveryState == OptimisticDeliveryState.sendingToGateway ||
          message.deliveryState == OptimisticDeliveryState.dispatching) {
        return true;
      }
    }
    return false;
  }

  bool get hasPendingInteraction => _state.pendingInteractionCount > 0;

  void touch() {
    _lastUsedAtMs = _nowMs();
  }

  void _attachHandle() {
    _openHandleCount++;
  }

  void _detachHandle() {
    if (_openHandleCount > 0) _openHandleCount--;
  }

  set onStateChanged(void Function()? callback) {
    _onStateChanged = callback;
  }

  void _setState(ConversationState next, {bool force = false}) {
    if (_disposed) return;
    if (!force && identical(next, _state)) return;
    _state = next;
    touch();
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
    _onStateChanged?.call();
  }

  void _onSessionEvent(SessionEvent event) {
    if (_disposed) return;
    if (event.sessionId != sessionId || event.agentId != agentId) return;
    if (event is SessionSnapshotEvent) {
      _applySnapshot(event);
      return;
    }
    if (event is SessionStreamEvent) {
      final type = event.frameType;
      if (type == null || type.isEmpty) return;
      final next = ConversationReducer.applyUpstreamFrame(
        _state,
        type,
        event.payload,
        agentId: agentId,
      );
      _setState(next);
    }
  }

  void _applySnapshot(SessionSnapshotEvent event) {
    final base = ConversationState(
      optimistic: _state.optimistic,
      settledPromptIds: _state.settledPromptIds,
    );
    var next = ConversationReducer.applyUpstreamFrame(
      base,
      'turns',
      <String, dynamic>{'turns': event.turns, 'has_more': event.hasMore},
      agentId: agentId,
    );
    event.states.forEach((key, value) {
      if (key == 'turns') return;
      final Map<String, dynamic> frame;
      if (value is Map) {
        frame = <String, dynamic>{'type': key};
        value.forEach((k, v) {
          if (k != 'type') frame[k] = v;
        });
      } else if (key == 'todo' && value is List) {
        frame = <String, dynamic>{'type': 'todo', 'items': value};
      } else {
        return;
      }
      next = ConversationReducer.applyUpstreamFrame(
        next,
        key,
        frame,
        agentId: agentId,
      );
    });
    _setState(next, force: true);
  }

  /// 乐观消息入口（发送中气泡等）。
  void applyOptimistic(OptimisticMessage message) {
    if (_disposed) return;
    _setState(ConversationReducer.addOptimistic(_state, message));
  }

  /// HTTP/WS commit ack 推进乐观消息状态机。
  void applyCommitResult(String promptId, PromptCommitAck ack, {int? nowMs}) {
    if (_disposed) return;
    _setState(
      ConversationReducer.applyCommitResult(
        _state,
        promptId,
        ack,
        nowMs: nowMs ?? _nowMs(),
      ),
    );
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _onStateChanged = null;
    await _eventsSub.cancel();
    _lease.dispose();
    if (!_stateController.isClosed) {
      await _stateController.close();
    }
  }
}

/// 池内会话句柄；[dispose] 幂等，释放额外订阅引用计数并触发 LRU 收敛。
class SessionRuntimeHandle {
  SessionRuntimeHandle._(this.runtime, this._lease, this._pool);

  final SessionRuntime runtime;
  final SubscriptionLease _lease;
  final SessionRuntimePool _pool;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    runtime._detachHandle();
    _lease.dispose();
    _pool._onHandleReleased(runtime);
  }
}

/// 会话运行时 LRU 池（PLAN §17.1/§17.2），默认最多缓存 10 个 runtime。
///
/// 保护条件（即使超容量也不驱逐）：
/// - 有打开租约句柄（`openHandleCount > 0`）；
/// - `busy` / 流式输出中；
/// - 草稿非空（通过注入的 `hasDraft(sessionId)` 回调判断）；
/// - 有未决审批/提问。
///
/// 保护解除后自动回落到容量上限以内；被淘汰者释放租约、取消订阅、
/// 关闭状态流。
class SessionRuntimePool {
  SessionRuntimePool({
    required SyncEngine engine,
    int maxRuntimes = 10,
    bool Function(String sessionId)? hasDraft,
    int Function()? nowMs,
  }) : assert(maxRuntimes > 0, 'maxRuntimes must be positive'),
       _engine = engine,
       _maxRuntimes = maxRuntimes,
       _hasDraft = hasDraft,
       _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final SyncEngine _engine;
  final int _maxRuntimes;
  final bool Function(String sessionId)? _hasDraft;
  final int Function() _nowMs;
  final Map<String, SessionRuntime> _runtimes = <String, SessionRuntime>{};
  bool _disposed = false;
  bool _evictScheduled = false;

  int get maxRuntimes => _maxRuntimes;

  int get runtimeCount => _runtimes.length;

  int get length => _runtimes.length;

  List<SessionRuntime> get runtimes => _runtimes.values.toList(growable: false);

  bool get isDisposed => _disposed;

  static String _key(String sessionId, String agentId) =>
      '$sessionId::$agentId';

  SessionRuntimeHandle acquire({
    required String sessionId,
    String agentId = 'main',
  }) {
    if (_disposed) {
      throw StateError('SessionRuntimePool is disposed');
    }
    final key = _key(sessionId, agentId);
    var runtime = _runtimes[key];
    if (runtime == null || runtime.isDisposed) {
      runtime = SessionRuntime(
        engine: _engine,
        sessionId: sessionId,
        agentId: agentId,
        nowMs: _nowMs,
      );
      runtime.onStateChanged = _scheduleEvict;
      _runtimes[key] = runtime;
    }
    runtime._attachHandle();
    runtime.touch();
    final extraLease = _engine.leaseManager.acquireSubscription(
      sessionId: sessionId,
      agentId: agentId,
    );
    final handle = SessionRuntimeHandle._(runtime, extraLease, this);
    evictIfNeeded();
    return handle;
  }

  SessionRuntime? runtimeFor(String sessionId, {String agentId = 'main'}) {
    return _runtimes[_key(sessionId, agentId)];
  }

  bool isProtected(SessionRuntime runtime) {
    if (runtime.hasOpenHandles) return true;
    if (runtime.isBusy) return true;
    if (runtime.hasPendingInteraction) return true;
    final draftCheck = _hasDraft;
    if (draftCheck != null && draftCheck(runtime.sessionId)) return true;
    return false;
  }

  void _onHandleReleased(SessionRuntime runtime) {
    runtime.touch();
    _scheduleEvict();
  }

  void _scheduleEvict() {
    if (_evictScheduled || _disposed) return;
    _evictScheduled = true;
    scheduleMicrotask(() {
      _evictScheduled = false;
      if (!_disposed) evictIfNeeded();
    });
  }

  /// 淘汰最久未使用且无保护的 runtime，直到不超过容量上限或无可淘汰项。
  void evictIfNeeded() {
    if (_disposed) return;
    while (_runtimes.length > _maxRuntimes) {
      SessionRuntime? victim;
      for (final runtime in _runtimes.values) {
        if (isProtected(runtime)) continue;
        if (victim == null ||
            runtime.lastUsedAtMs < victim.lastUsedAtMs ||
            (runtime.lastUsedAtMs == victim.lastUsedAtMs &&
                runtime.sessionId.compareTo(victim.sessionId) < 0)) {
          victim = runtime;
        }
      }
      if (victim == null) break;
      _runtimes.remove(_key(victim.sessionId, victim.agentId));
      unawaited(victim.dispose());
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final all = _runtimes.values.toList(growable: false);
    _runtimes.clear();
    await Future.wait(all.map((runtime) => runtime.dispose()));
  }
}
