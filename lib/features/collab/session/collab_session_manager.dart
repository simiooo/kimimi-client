// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import '../../composer/controller/composer_draft_controller.dart';
import '../../composer/domain/draft_scope.dart';
import '../domain/collab_models.dart';
import '../transport/collab_transport.dart';
import 'collab_room_session.dart';

class _SessionEntry {
  _SessionEntry({
    required this.session,
    required this.roomKey,
    required this.scopeKey,
  });

  final CollabRoomSession session;
  String roomKey;
  String scopeKey;
  int refCount = 0;
  Timer? graceTimer;
}

/// 单个房间协同会话租约句柄。
///
/// [dispose] 幂等：只释放本句柄对应的引用计数；同房间其他句柄仍在使用时
/// 不会关闭共享的 [CollabRoomSession]（吸收 StrictMode / 路由转场双挂载）。
class CollabSessionHandle {
  CollabSessionHandle._(this._manager, this._entry, this._session);

  final CollabSessionManager _manager;
  final _SessionEntry _entry;
  final CollabRoomSession _session;
  bool _disposed = false;

  CollabRoomSession get session => _session;
  bool get isDisposed => _disposed;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _manager._releaseEntry(_entry);
  }
}

/// 管理多个草稿房间协同会话：
/// - 单条 `transport.frames` 订阅按房间别名路由到各 [CollabRoomSession]；
/// - `draft.bound` 路由到匹配 `draftUlid` 的会话并触发迁移；
/// - 引用计数 + `closeGracePeriod` 宽限期复用/销毁；
/// - 连接断开/恢复时通知所有活跃会话重发本地全量状态 + SyncStep1 + Awareness；
/// - 绝不销毁 `ComposerDraftController` 或其 `Doc`（生命周期归上层 Registry）。
class CollabSessionManager {
  CollabSessionManager({
    required this.transport,
    required this.userId,
    required this.displayName,
    this.canWrite = true,
    this.closeGracePeriod = const Duration(milliseconds: 200),
    this.quietConvergenceDelay = const Duration(milliseconds: 300),
    this.convergenceVerifyTimeout = const Duration(seconds: 3),
    this.awarenessThrottle = const Duration(milliseconds: 80),
    this.autoVerifyConvergence = true,
    this.maxSyncRetries = 3,
    this.includeSelfInOnlineEditors = false,
    this.onDraftBoundExternal,
    this.extraAwarenessFields,
    int? colorValue,
    DateTime Function()? now,
  }) : _colorValue = colorValue,
       _now = now ?? DateTime.now {
    _framesSub = transport.frames.listen(
      _handleIncomingFrame,
      onError: (Object error, StackTrace stackTrace) {},
      onDone: () {},
    );
    _connectionSub = transport.connectionChanges?.listen(
      _handleConnectionEvent,
      onError: (Object error, StackTrace stackTrace) {},
    );
    _lastConnected = transport.isConnected;
  }

  final CollabTransport transport;
  final String userId;
  final String displayName;
  final bool canWrite;
  final Duration closeGracePeriod;
  final Duration quietConvergenceDelay;
  final Duration convergenceVerifyTimeout;
  final Duration awarenessThrottle;
  final bool autoVerifyConvergence;
  final int maxSyncRetries;
  final bool includeSelfInOnlineEditors;
  final int? _colorValue;
  final DateTime Function() _now;

  /// 外部监听 `draft.bound` 事件（例如更新路由/会话 ID）。
  void Function(String draftUlid, String sessionId)? onDraftBoundExternal;

  /// 附加进本地 Awareness state 的业务字段（如 `device`、`focus`）。
  Map<String, dynamic> Function()? extraAwarenessFields;

  final List<_SessionEntry> _entries = <_SessionEntry>[];
  final Map<String, Set<_SessionEntry>> _aliasIndex =
      <String, Set<_SessionEntry>>{};

  StreamSubscription<Map<String, dynamic>>? _framesSub;
  StreamSubscription<bool>? _connectionSub;
  bool _lastConnected = false;
  bool _disposed = false;
  int _malformedFrameCount = 0;

  bool get isDisposed => _disposed;
  bool get isConnected => transport.isConnected;
  int get malformedFrameCount => _malformedFrameCount;

  /// 当前由管理器托管的会话数量（包含宽限期内的会话）。
  int get activeSessionCount => _entries.length;

  /// 当前引用计数总和。
  int get attachedHandleCount =>
      _entries.fold<int>(0, (sum, entry) => sum + entry.refCount);

  bool get hasPendingGraceTimers =>
      _entries.any((entry) => entry.graceTimer?.isActive ?? false);

  List<CollabRoomSession> get sessions => List<CollabRoomSession>.unmodifiable(
    _entries.map((entry) => entry.session),
  );

  /// 按房间键或别名查找活跃会话。
  CollabRoomSession? sessionForRoomKey(String roomKey) {
    final indexed = _aliasIndex[roomKey];
    if (indexed != null && indexed.isNotEmpty) {
      return indexed.first.session;
    }
    for (final entry in _entries) {
      if (entry.session.matchesRoomKey(roomKey)) return entry.session;
    }
    return null;
  }

  /// attach 一个草稿控制器；同一控制器/房间复用已有会话并增加引用计数。
  CollabSessionHandle attach({
    required ComposerDraftController controller,
    bool? canWrite,
    bool autoStart = true,
  }) {
    if (_disposed) {
      throw StateError('CollabSessionManager has been disposed');
    }
    final scope = controller.scope;
    _SessionEntry? existing;
    for (final entry in _entries) {
      if (identical(entry.session.controller, controller) &&
          !entry.session.isClosed) {
        if (entry.roomKey == scope.roomKey &&
            entry.scopeKey == scope.scopeKey) {
          existing = entry;
          break;
        }
      }
    }
    if (existing != null) {
      existing.graceTimer?.cancel();
      existing.graceTimer = null;
      existing.refCount++;
      if (autoStart && !existing.session.isStarted) {
        unawaited(existing.session.start());
      }
      return CollabSessionHandle._(this, existing, existing.session);
    }

    late final _SessionEntry entry;
    final session = CollabRoomSession(
      controller: controller,
      transport: transport,
      userId: userId,
      displayName: displayName,
      colorValue: _colorValue,
      canWrite: canWrite ?? this.canWrite,
      autoConnect: true,
      quietConvergenceDelay: quietConvergenceDelay,
      convergenceVerifyTimeout: convergenceVerifyTimeout,
      awarenessThrottle: awarenessThrottle,
      autoVerifyConvergence: autoVerifyConvergence,
      maxSyncRetries: maxSyncRetries,
      includeSelfInOnlineEditors: includeSelfInOnlineEditors,
      subscribeToTransportEvents: false,
      extraAwarenessFields: extraAwarenessFields,
      now: _now,
      onScopeChanged: (oldRoomKey, newScope) =>
          _handleSessionScopeChanged(entry, oldRoomKey, newScope),
    );
    entry = _SessionEntry(
      session: session,
      roomKey: scope.roomKey,
      scopeKey: scope.scopeKey,
    );
    entry.refCount = 1;
    _entries.add(entry);
    _indexAliases(entry);
    if (autoStart) {
      unawaited(session.start());
    }
    return CollabSessionHandle._(this, entry, session);
  }

  void _indexAliases(_SessionEntry entry) {
    for (final alias in entry.session.roomAliases) {
      _aliasIndex.putIfAbsent(alias, () => <_SessionEntry>{}).add(entry);
    }
  }

  void _removeAliases(_SessionEntry entry) {
    final emptyKeys = <String>[];
    _aliasIndex.forEach((alias, set) {
      set.remove(entry);
      if (set.isEmpty) emptyKeys.add(alias);
    });
    for (final key in emptyKeys) {
      _aliasIndex.remove(key);
    }
  }

  void _releaseEntry(_SessionEntry entry) {
    if (_disposed) return;
    if (!_entries.contains(entry)) return;
    if (entry.refCount <= 0) return;
    entry.refCount--;
    if (entry.refCount > 0) return;
    entry.graceTimer?.cancel();
    entry.graceTimer = null;
    if (closeGracePeriod <= Duration.zero) {
      _closeEntry(entry);
      return;
    }
    entry.graceTimer = Timer(closeGracePeriod, () {
      entry.graceTimer = null;
      if (_disposed) return;
      if (entry.refCount > 0) return;
      _closeEntry(entry);
    });
  }

  void _closeEntry(_SessionEntry entry) {
    if (!_entries.remove(entry)) return;
    entry.graceTimer?.cancel();
    entry.graceTimer = null;
    _removeAliases(entry);
    entry.session.close();
  }

  void _handleSessionScopeChanged(
    _SessionEntry entry,
    String oldRoomKey,
    DraftScope newScope,
  ) {
    if (_disposed || !_entries.contains(entry)) return;
    _removeAliases(entry);
    entry.roomKey = newScope.roomKey;
    entry.scopeKey = newScope.scopeKey;
    _indexAliases(entry);
  }

  // ---- 帧路由 ----

  void _handleIncomingFrame(Map<String, dynamic> frame) {
    if (_disposed) return;
    try {
      handleFrame(frame);
    } catch (_) {
      _malformedFrameCount++;
    }
  }

  /// 路由一条 WS 帧到匹配的会话（测试可直接调用，也可以走 transport.frames）。
  void handleFrame(Map<String, dynamic> frame) {
    if (_disposed) return;
    final type = frame['type'];
    if (type is! String) return;
    final payload = _payloadOf(frame);
    switch (type) {
      case CollabFrameTypes.response:
        _routeResponse(frame, payload);
        break;
      case CollabFrameTypes.draftBound:
        _routeDraftBound(payload);
        break;
      case CollabFrameTypes.sync:
      case CollabFrameTypes.awareness:
      case CollabFrameTypes.presence:
        _routeRoomFrame(type, frame, payload);
        break;
      default:
        break;
    }
  }

  Map<String, dynamic> _payloadOf(Map<String, dynamic> frame) {
    final raw = frame['payload'];
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  void _routeRoomFrame(
    String type,
    Map<String, dynamic> frame,
    Map<String, dynamic> payload,
  ) {
    final roomKey = payload['room_key'] is String
        ? payload['room_key'] as String
        : null;
    final sessionId = payload['session_id'] is String
        ? payload['session_id'] as String
        : null;
    final agentId = payload['agent_id'] is String
        ? payload['agent_id'] as String
        : null;
    final targets = <_SessionEntry>{};

    if (roomKey != null && roomKey.isNotEmpty) {
      final matched = _aliasIndex[roomKey];
      if (matched != null) targets.addAll(matched);
    }
    final allowSessionFallback =
        type == CollabFrameTypes.presence || roomKey == null || roomKey.isEmpty;
    if (allowSessionFallback && sessionId != null && sessionId.isNotEmpty) {
      for (final entry in _entries) {
        final scope = entry.session.controller.scope;
        if (scope.sessionId != sessionId) continue;
        if (agentId != null && agentId.isNotEmpty && scope.agentId != agentId) {
          continue;
        }
        targets.add(entry);
      }
    }
    if (targets.isEmpty) return;
    for (final entry in targets.toList(growable: false)) {
      if (_disposed) return;
      if (!_entries.contains(entry) || entry.session.isClosed) continue;
      entry.session.handleEnvelope(frame);
    }
  }

  void _routeResponse(
    Map<String, dynamic> frame,
    Map<String, dynamic> payload,
  ) {
    final requestId = frame['request_id'] is String
        ? frame['request_id'] as String
        : null;
    final targets = <_SessionEntry>{};
    if (requestId != null && requestId.isNotEmpty) {
      for (final entry in _entries) {
        if (entry.session.handlesResponseRequest(requestId)) {
          targets.add(entry);
        }
      }
    }
    if (targets.isEmpty) {
      final roomKey = payload['room_key'] is String
          ? payload['room_key'] as String
          : null;
      if (roomKey != null && roomKey.isNotEmpty) {
        final matched = _aliasIndex[roomKey];
        if (matched != null) targets.addAll(matched);
      }
    }
    if (targets.isEmpty) {
      final code = payload['code'];
      final codeInt = code is int ? code : (code is num ? code.toInt() : null);
      final details = payload['details'];
      final reason = details is Map ? details['reason'] : null;
      if (codeInt == CollabErrorCodes.viewerReadOnly &&
          reason == CollabErrorCodes.viewerReadOnlyReason &&
          _entries.length == 1) {
        targets.add(_entries.first);
      }
    }
    if (targets.isEmpty) return;
    for (final entry in targets.toList(growable: false)) {
      if (_disposed) return;
      if (!_entries.contains(entry) || entry.session.isClosed) continue;
      entry.session.handleEnvelope(frame);
    }
  }

  void _routeDraftBound(Map<String, dynamic> payload) {
    final draftUlid = payload['draft_ulid'] is String
        ? payload['draft_ulid'] as String
        : null;
    final sessionId = payload['session_id'] is String
        ? payload['session_id'] as String
        : null;
    if (draftUlid == null ||
        draftUlid.isEmpty ||
        sessionId == null ||
        sessionId.isEmpty) {
      return;
    }
    onDraftBoundExternal?.call(draftUlid, sessionId);
    final matches = _entries
        .where(
          (entry) =>
              !entry.session.isClosed &&
              entry.session.controller.scope.draftUlid == draftUlid,
        )
        .toList(growable: false);
    for (final entry in matches) {
      unawaited(entry.session.handleDraftBound(sessionId));
    }
  }

  // ---- 连接生命周期 ----

  void _handleConnectionEvent(bool connected) {
    if (_disposed) return;
    if (connected) {
      if (_lastConnected) return;
      _lastConnected = true;
      onTransportConnected();
    } else {
      _lastConnected = false;
      onTransportDisconnected();
    }
  }

  /// 上层 `SyncEngine` 检测到连接恢复时调用（也可由 transport.connectionChanges 驱动）。
  void onTransportConnected() {
    if (_disposed) return;
    _lastConnected = true;
    for (final entry in _entries.toList(growable: false)) {
      if (!entry.session.isClosed) {
        entry.session.handleTransportReconnected();
      }
    }
  }

  /// 连接断开通知所有会话进入离线待同步状态。
  void onTransportDisconnected() {
    if (_disposed) return;
    _lastConnected = false;
    for (final entry in _entries.toList(growable: false)) {
      if (!entry.session.isClosed) {
        entry.session.handleTransportDisconnected();
      }
    }
  }

  /// 幂等释放全部会话与流订阅；不调用 `controller.dispose()` 也不销毁 `doc`。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final framesSub = _framesSub;
    _framesSub = null;
    if (framesSub != null) {
      unawaited(framesSub.cancel().catchError((_) {}));
    }
    final connectionSub = _connectionSub;
    _connectionSub = null;
    if (connectionSub != null) {
      unawaited(connectionSub.cancel().catchError((_) {}));
    }
    final entries = List<_SessionEntry>.from(_entries);
    _entries.clear();
    _aliasIndex.clear();
    for (final entry in entries) {
      entry.graceTimer?.cancel();
      entry.graceTimer = null;
      entry.refCount = 0;
      entry.session.close();
    }
  }
}
