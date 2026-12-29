// ignore_for_file: depend_on_referenced_packages, prefer_initializing_formals
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:yjs_dart/yjs_dart.dart';

import '../../composer/controller/composer_draft_controller.dart';
import '../../composer/domain/composer_models.dart'
    show DraftModes, EditorPresence, RoomChangeCallback;
import '../../composer/domain/draft_scope.dart';
import '../domain/collab_models.dart';
import '../domain/collab_state_vector.dart';
import '../transport/collab_transport.dart';

/// 这些 origin 由 `ComposerDraftController` 在远端合并 / 持久化回放 / 迁移合并时使用，
/// 监听器必须排除，防止回声循环与把本地恢复误当成本地新编辑上传。
const Set<String> kComposerNonLocalOrigins = <String>{
  'remote',
  'snapshot-load',
  'local-update-replay',
  'migrate-target',
  'gateway-sync',
  'collab-remote',
};

class _PresenceUser {
  const _PresenceUser({
    required this.userId,
    required this.displayName,
    required this.colorValue,
    required this.state,
  });

  final String userId;
  final String displayName;
  final int colorValue;
  final String state;

  bool get isAway => state == 'away';
  bool get isEditing => state == 'editing';
}

/// 单个草稿房间的协同会话（绑定一个 `ComposerDraftController`）。
///
/// 负责：
/// - 与 Gateway `collab.sync` 的标准 y-protocols SyncStep1/Step2/Update 双向同步；
/// - 本地 doc update 同步转发（过滤远端 origin 防回声）与 IME composing 保护配合；
/// - `collab.awareness` 光标/正在输入广播与在线成员解析；
/// - `presence.state` 在线成员合并；
/// - `draft.bound` 迁移到正式会话房间；
/// - 铁律四：静默收敛校验与基于「空 SV SyncStep1 → 服务端全量 SyncStep2」的 CRDT 自愈。
class CollabRoomSession {
  CollabRoomSession({
    required this.controller,
    required this.transport,
    required this.userId,
    required this.displayName,
    int? colorValue,
    bool canWrite = true,
    this.autoConnect = true,
    this.quietConvergenceDelay = const Duration(milliseconds: 300),
    this.convergenceVerifyTimeout = const Duration(seconds: 3),
    this.awarenessThrottle = const Duration(milliseconds: 80),
    this.autoVerifyConvergence = true,
    this.maxSyncRetries = 3,
    this.includeSelfInOnlineEditors = false,
    this.subscribeToTransportEvents = true,
    this.extraAwarenessFields,
    DateTime Function()? now,
    this.onResyncNeeded,
    this.onSyncError,
    this.onEditorsChanged,
    this.onSyncStatusChanged,
    this.onScopeChanged,
  }) : _localColorValue =
           colorValue ?? collaboratorColorFor('$userId\u0000$displayName'),
       _canWrite = canWrite,
       _now = now ?? DateTime.now {
    final scope = controller.scope;
    _currentRoomKey = scope.roomKey;
    _currentScopeKey = scope.scopeKey;
    _aliases = _buildAliases(scope);
  }

  final ComposerDraftController controller;
  final CollabTransport transport;
  final String userId;
  final String displayName;
  final int _localColorValue;
  final bool autoConnect;
  final Duration quietConvergenceDelay;
  final Duration convergenceVerifyTimeout;
  final Duration awarenessThrottle;
  final bool autoVerifyConvergence;
  final int maxSyncRetries;
  final bool includeSelfInOnlineEditors;
  final bool subscribeToTransportEvents;
  final Map<String, dynamic> Function()? extraAwarenessFields;
  final DateTime Function() _now;

  /// 自愈重试仍失败时通知上层（不清空本地草稿）。
  void Function(String reason)? onResyncNeeded;
  void Function(String message)? onSyncError;
  void Function(List<EditorPresence> editors)? onEditorsChanged;
  void Function(CollabSyncStatus status)? onSyncStatusChanged;

  /// 草稿房间切换（`setDraftMode` / `draft.bound` 迁移）通知管理器重排索引。
  void Function(String oldRoomKey, DraftScope newScope)? onScopeChanged;

  bool _canWrite;
  bool _isServerReadOnly = false;

  final StreamController<List<EditorPresence>> _editorsController =
      StreamController<List<EditorPresence>>.broadcast();
  final StreamController<CollabSyncStatus> _statusController =
      StreamController<CollabSyncStatus>.broadcast();

  Stream<List<EditorPresence>> get editorsChanged => _editorsController.stream;
  Stream<CollabSyncStatus> get syncStatusChanged => _statusController.stream;

  Awareness? _awareness;
  late final void Function(Object? changes, [Object? origin])
  _awarenessUpdateListener = _onAwarenessUpdate;
  void Function()? _removeDocListener;

  StreamSubscription<Map<String, dynamic>>? _framesSub;
  StreamSubscription<bool>? _connectionSub;

  Future<void>? _startFuture;
  Future<void>? _recoveryFuture;
  Future<void> _draftBoundChain = Future<void>.value();

  Timer? _watchdogTimer;
  Timer? _quietVerifyTimer;
  Timer? _awarenessThrottleTimer;
  DateTime? _lastAwarenessSentAt;

  bool _started = false;
  bool _closed = false;
  bool _wasConnected = false;
  bool _handshakeComplete = false;
  bool _receivedServerSync = false;
  bool _quietVerifyDone = false;
  bool _watchdogExhausted = false;
  bool _needsFullResync = false;
  bool _needsAttention = false;
  bool _lastConvergenceOk = false;
  int _watchdogRetryCount = 0;
  String? _lastSyncError;
  DateTime? _lastRemoteAppliedAt;
  DateTime? _lastConvergenceAt;

  CollabSyncStatus _syncStatus = CollabSyncStatus.idle;
  List<EditorPresence> _lastNotifiedEditors = const <EditorPresence>[];

  String? _currentRoomKey;
  String? _currentScopeKey;
  Set<String> _aliases = const <String>{};
  String? _boundSessionId;
  String? _previousBoundSessionId;
  RoomChangeCallback? _previousOnRoomChanged;

  final Map<String, _PresenceUser> _presenceUsers = <String, _PresenceUser>{};
  final Map<int, String> _awarenessClientUsers = <int, String>{};

  int _lastLocalBase = 0;
  int _lastLocalExtent = 0;

  // 请求关联与测试可观测计数。
  int _requestSeq = 0;
  final List<String> _recentRequestIds = <String>[];
  final Map<String, Completer<Uint8List?>> _pendingFullRequests =
      <String, Completer<Uint8List?>>{};
  String? _fallbackFullRequestId;

  int _outboundUpdateCount = 0;
  int _outboundSyncStep1Count = 0;
  int _outboundSyncStep2Count = 0;
  int _outboundAwarenessCount = 0;
  int _receivedSyncFrameCount = 0;
  int _receivedAwarenessFrameCount = 0;
  int _malformedSyncCount = 0;
  int _malformedAwarenessCount = 0;
  int _malformedFrameCount = 0;
  int _remoteApplyFailureCount = 0;
  int _appliedRemoteUpdateCount = 0;
  int _deferredRemoteUpdateCount = 0;
  int _convergenceVerifyCount = 0;
  int _convergenceRetryCount = 0;
  int _fullSnapshotRequestCount = 0;
  int _scratchDocCreatedCount = 0;
  int _scratchDocDestroyedCount = 0;
  int _awarenessInstanceCount = 0;
  int _handshakeCompletedCount = 0;
  int _viewerRejectCount = 0;

  // ---- 公开只读视图 ----

  DraftScope get scope => controller.scope;

  /// 当前房间键（`controller.scope.roomKey`）。
  String get roomKey => controller.scope.roomKey;

  /// 当前别名集合：`roomKey`、`scopeKey`，以及个人/共享前缀容错别名。
  Set<String> get roomAliases => Set<String>.unmodifiable(_aliases);

  bool get isStarted => _started;
  bool get isClosed => _closed;
  bool get canWrite => _canWrite;
  bool get isReadOnlyRoom => !_canWrite || _isServerReadOnly;
  bool get isServerReadOnly => _isServerReadOnly;
  bool get handshakeComplete => _handshakeComplete;
  bool get receivedServerSync => _receivedServerSync;
  bool get needsFullResync => _needsFullResync;
  bool get needsAttention => _needsAttention;
  bool get lastConvergenceOk => _lastConvergenceOk;
  String? get lastSyncError => _lastSyncError;
  DateTime? get lastRemoteAppliedAt => _lastRemoteAppliedAt;
  DateTime? get lastConvergenceAt => _lastConvergenceAt;
  CollabSyncStatus get syncStatus => _syncStatus;

  /// 本地 Y.Doc clientID（Awareness 创建前为 0）。
  int get localClientId => _awareness?.clientID ?? 0;
  Map<String, Object?>? get localAwarenessState => _awareness?.getLocalState();
  bool get isAwarenessActive => _awareness != null;

  int get outboundUpdateCount => _outboundUpdateCount;
  int get outboundSyncStep1Count => _outboundSyncStep1Count;
  int get outboundSyncStep2Count => _outboundSyncStep2Count;
  int get outboundAwarenessCount => _outboundAwarenessCount;
  int get receivedSyncFrameCount => _receivedSyncFrameCount;
  int get receivedAwarenessFrameCount => _receivedAwarenessFrameCount;
  int get malformedSyncCount => _malformedSyncCount;
  int get malformedAwarenessCount => _malformedAwarenessCount;
  int get malformedFrameCount => _malformedFrameCount;
  int get remoteApplyFailureCount => _remoteApplyFailureCount;
  int get appliedRemoteUpdateCount => _appliedRemoteUpdateCount;
  int get deferredRemoteUpdateCount => _deferredRemoteUpdateCount;
  int get convergenceVerifyCount => _convergenceVerifyCount;
  int get convergenceRetryCount => _convergenceRetryCount;
  int get fullSnapshotRequestCount => _fullSnapshotRequestCount;
  int get scratchDocCreatedCount => _scratchDocCreatedCount;
  int get scratchDocDestroyedCount => _scratchDocDestroyedCount;
  int get awarenessInstanceCount => _awarenessInstanceCount;
  int get handshakeCompletedCount => _handshakeCompletedCount;
  int get viewerRejectCount => _viewerRejectCount;
  int get watchdogRetryCount => _watchdogRetryCount;

  /// 在线协作者（远端 Awareness 状态与 presence.state 合并去重，默认排除本人）。
  List<EditorPresence> get onlineEditors {
    final entries = <({int clientId, EditorPresence presence})>[];
    final seenUserIds = <String>{};
    final aw = _awareness;
    if (aw != null) {
      for (final entry in aw.states.entries) {
        if (entry.key == aw.clientID) continue;
        final parsed = _parseAwarenessPresence(entry.key, entry.value);
        if (parsed == null) continue;
        entries.add((clientId: entry.key, presence: parsed));
        seenUserIds.add(parsed.userId);
      }
    }
    for (final user in _presenceUsers.values) {
      if (!includeSelfInOnlineEditors && user.userId == userId) continue;
      if (seenUserIds.contains(user.userId)) continue;
      seenUserIds.add(user.userId);
      entries.add((
        clientId: -1,
        presence: EditorPresence(
          userId: user.userId,
          name: user.displayName,
          colorValue: user.colorValue,
          isTyping: user.isEditing,
          selectionStart: 0,
          selectionEnd: 0,
          isOnline: !user.isAway,
        ),
      ));
    }
    entries.sort((a, b) {
      final byUser = a.presence.userId.compareTo(b.presence.userId);
      if (byUser != 0) return byUser;
      return a.clientId.compareTo(b.clientId);
    });
    return List<EditorPresence>.unmodifiable(
      entries.map((entry) => entry.presence),
    );
  }

  // ---- 生命周期 ----

  /// 启动协同会话（幂等）：加载草稿、创建 Awareness、挂本地更新监听并握手。
  Future<void> start() {
    if (_closed) return Future<void>.value();
    final existing = _startFuture;
    if (existing != null) return existing;
    final future = _doStart();
    _startFuture = future;
    return future;
  }

  Future<void> _doStart() async {
    try {
      if (!controller.isLoaded) {
        await controller.ready;
      }
    } catch (_) {
      // 本地加载异常不阻止协同启动，后续仍可接收远端更新。
    }
    if (_closed || controller.isDisposed || _started) return;

    final latestScope = controller.scope;
    final previousRoomKey = _currentRoomKey;
    _currentRoomKey = latestScope.roomKey;
    _currentScopeKey = latestScope.scopeKey;
    _aliases = _buildAliases(latestScope);
    if (previousRoomKey != null && previousRoomKey != latestScope.roomKey) {
      onScopeChanged?.call(previousRoomKey, latestScope);
    }

    final awareness = Awareness(controller.doc);
    _awarenessInstanceCount++;
    _awareness = awareness;
    try {
      awareness.setLocalState(
        _buildLocalState(base: 0, extent: 0, typing: false),
      );
    } catch (_) {
      // 初始状态写入失败不影响后续握手。
    }
    awareness.on('update', _awarenessUpdateListener);

    _wrapControllerRoomChanged();
    _removeDocListener = attachComposerUpdateListener(
      controller.doc,
      _onLocalDocUpdate,
    );
    _started = true;

    if (subscribeToTransportEvents) {
      try {
        _framesSub = transport.frames.listen(
          _onTransportFrame,
          onError: (Object error, StackTrace stackTrace) {},
        );
      } catch (_) {
        // 传输流不可用时保持静默，由外部 handleEnvelope 驱动。
      }
      try {
        _connectionSub = transport.connectionChanges?.listen(
          _onTransportConnectionChange,
          onError: (Object error, StackTrace stackTrace) {},
        );
      } catch (_) {
        // 忽略连接流缺失。
      }
      _wasConnected = transport.isConnected;
    }

    _recomputeSyncStatus();
    if (!autoConnect) return;
    if (transport.isConnected) {
      if (_canWrite && !_isServerReadOnly && _hasLocalDocContent()) {
        sendFullLocalState();
      }
      sendSyncStep1();
      sendLocalAwareness();
      _startWatchdog();
    }
  }

  /// 幂等关闭：停止广播、发送离线 Awareness、摘除监听并销毁 Awareness 内部 Timer。
  ///
  /// 绝不销毁 `controller` 或 `controller.doc`（生命周期归上层 Registry 所有）。
  void close() {
    if (_closed) return;
    _closed = true;
    _cancelWatchdog();
    _cancelQuietVerify();
    _awarenessThrottleTimer?.cancel();
    _awarenessThrottleTimer = null;
    _completePendingFullRequests(null);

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

    final removeDocListener = _removeDocListener;
    _removeDocListener = null;
    if (removeDocListener != null) {
      try {
        removeDocListener();
      } catch (_) {
        // 忽略重复退订。
      }
    }
    _unwrapControllerRoomChanged();

    final awareness = _awareness;
    _awareness = null;
    if (awareness != null) {
      try {
        awareness.off('update', _awarenessUpdateListener);
      } catch (_) {
        // 忽略监听器已清理。
      }
      try {
        // 先置 null（递增 clock）并广播离场状态，让对端立即移除本用户。
        awareness.setLocalState(null);
        final bytes = encodeAwarenessUpdate(awareness, [awareness.clientID]);
        final payload = _buildRoomPayload()
          ..['client_id'] = '${awareness.clientID}';
        transport.sendEnvelope(
          _envelope(CollabFrameTypes.awareness, payload, bin: bytes),
        );
      } catch (_) {
        // best-effort 离场广播。
      }
      try {
        awareness.destroy();
      } catch (_) {
        // 幂等销毁。
      }
    }
    _presenceUsers.clear();
    _awarenessClientUsers.clear();
    if (!_editorsController.isClosed) unawaited(_editorsController.close());
    if (!_statusController.isClosed) unawaited(_statusController.close());
  }

  /// `close` 的幂等别名。
  void dispose() => close();

  // ---- 请求 id 与房间信封 ----

  String _nextRequestId(String prefix) => '$prefix-${++_requestSeq}';

  void _rememberRequestId(String requestId) {
    _recentRequestIds.add(requestId);
    if (_recentRequestIds.length > 64) {
      _recentRequestIds.removeAt(0);
    }
  }

  /// 该 response 的 request_id 是否属于本会话的请求（供管理器路由）。
  bool handlesResponseRequest(String? requestId) {
    if (requestId == null || requestId.isEmpty) return false;
    return _pendingFullRequests.containsKey(requestId) ||
        _recentRequestIds.contains(requestId);
  }

  /// 帧的 `room_key` 是否命中本会话别名（空 room_key 返回 true 交给会话兜底）。
  bool matchesResponseRequest(String? requestId) =>
      handlesResponseRequest(requestId);

  bool matchesRoomKey(String? roomKey) {
    if (roomKey == null || roomKey.isEmpty) return true;
    return _aliases.contains(roomKey);
  }

  Set<String> _buildAliases(DraftScope scope) {
    final aliases = <String>{scope.roomKey};
    final scopeKey = scope.scopeKey;
    if (scopeKey.isNotEmpty) {
      aliases.add(scopeKey);
      if (scope.mode == DraftModes.shared) {
        aliases.add('shared:$scopeKey');
      } else {
        aliases.add('personal:${scope.ownerUserKey}:$scopeKey');
      }
    }
    return aliases;
  }

  Map<String, dynamic> _buildRoomPayload() {
    final scope = controller.scope;
    return <String, dynamic>{
      'room_key': scope.roomKey,
      if (scope.sessionId != null && scope.sessionId!.isNotEmpty)
        'session_id': scope.sessionId,
      'agent_id': scope.agentId,
      if (scope.draftUlid != null && scope.draftUlid!.isNotEmpty)
        'draft_ulid': scope.draftUlid,
      if (scope.workspaceId.isNotEmpty) 'workspace_id': scope.workspaceId,
      'schema_version': 1,
    };
  }

  Map<String, dynamic> _envelope(
    String type,
    Map<String, dynamic> payload, {
    String? channel,
    String? requestId,
    Uint8List? bin,
  }) {
    return <String, dynamic>{
      'type': type,
      'channel': channel ?? CollabFrameTypes.collabChannel,
      if (requestId != null && requestId.isNotEmpty) 'request_id': requestId,
      'payload': payload,
      if (bin != null) 'bin': base64Encode(bin),
    };
  }

  // ---- 出站消息 ----

  /// 发送 SyncStep1（携带本地 state vector），返回本次 request_id。
  String? sendSyncStep1() {
    if (_closed) return null;
    try {
      final encoder = createEncoder();
      writeSyncStep1(encoder, controller.doc);
      final bin = toUint8Array(encoder);
      final requestId = _nextRequestId('s1');
      _rememberRequestId(requestId);
      final sent = transport.sendEnvelope(
        _envelope(
          CollabFrameTypes.sync,
          _buildRoomPayload(),
          requestId: requestId,
          bin: bin,
        ),
      );
      if (sent) _outboundSyncStep1Count++;
      return requestId;
    } catch (error) {
      _recordSyncError('send_sync_step1_failed: $error');
      return null;
    }
  }

  /// 上传本地全量状态（`encodeStateAsUpdate` 封装为 Sync Update）。
  ///
  /// 用于重连后补齐断线期间的本地未上云编辑（服务端 applyUpdate 幂等合并）。
  void sendFullLocalState() {
    if (_closed || !_canWrite || _isServerReadOnly) return;
    try {
      final full = encodeStateAsUpdate(controller.doc);
      final encoder = createEncoder();
      writeUpdate(encoder, full);
      final bin = toUint8Array(encoder);
      final requestId = _nextRequestId('u');
      _rememberRequestId(requestId);
      final sent = transport.sendEnvelope(
        _envelope(
          CollabFrameTypes.sync,
          _buildRoomPayload(),
          requestId: requestId,
          bin: bin,
        ),
      );
      if (sent) _outboundUpdateCount++;
    } catch (error) {
      _recordSyncError('send_full_state_failed: $error');
    }
  }

  /// 广播当前本地 Awareness（光标/正在输入/在线成员信息）。
  void sendLocalAwareness() {
    if (_closed || _awareness == null) return;
    _sendAwarenessNow();
  }

  void _sendAwarenessNow() {
    final awareness = _awareness;
    if (_closed || awareness == null) return;
    try {
      final bytes = encodeAwarenessUpdate(awareness, [awareness.clientID]);
      final payload = _buildRoomPayload()
        ..['client_id'] = '${awareness.clientID}';
      final sent = transport.sendEnvelope(
        _envelope(CollabFrameTypes.awareness, payload, bin: bytes),
      );
      if (sent) _outboundAwarenessCount++;
      _lastAwarenessSentAt = _now();
    } catch (error) {
      _recordSyncError('send_awareness_failed: $error');
    }
  }

  void _sendSyncStep2Reply(
    Uint8List serverStateVector, {
    String? replyRequestId,
  }) {
    if (_closed || !_canWrite || _isServerReadOnly) return;
    try {
      final encoder = createEncoder();
      writeSyncStep2(encoder, controller.doc, serverStateVector);
      final bin = toUint8Array(encoder);
      final requestId = replyRequestId ?? _nextRequestId('s2');
      _rememberRequestId(requestId);
      final sent = transport.sendEnvelope(
        _envelope(
          CollabFrameTypes.sync,
          _buildRoomPayload(),
          requestId: requestId,
          bin: bin,
        ),
      );
      if (sent) _outboundSyncStep2Count++;
    } catch (error) {
      _recordSyncError('send_sync_step2_failed: $error');
    }
  }

  void _recordSyncError(String message) {
    _lastSyncError = message;
    onSyncError?.call(message);
  }

  // ---- 本地 doc 监听（同步非阻塞发送） ----

  bool _hasLocalDocContent() {
    try {
      final doc = controller.doc;
      return composerText(doc).length > 0 ||
          composerAttachmentOrder(doc).length > 0 ||
          composerAttachments(doc).keys.isNotEmpty ||
          composerCommandState(doc).keys.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _onLocalDocUpdate(Uint8List update, Object? origin) {
    try {
      if (_closed || !_started) return;
      if (origin is String && kComposerNonLocalOrigins.contains(origin)) return;
      if (!_canWrite || _isServerReadOnly) return;
      if (update.isEmpty) return;
      final encoder = createEncoder();
      writeUpdate(encoder, update);
      final bin = toUint8Array(encoder);
      final requestId = _nextRequestId('u');
      _rememberRequestId(requestId);
      final sent = transport.sendEnvelope(
        _envelope(
          CollabFrameTypes.sync,
          _buildRoomPayload(),
          requestId: requestId,
          bin: bin,
        ),
      );
      if (sent) _outboundUpdateCount++;
    } catch (error) {
      // 监听器异常绝不能外抛（Observable 会吞掉并且中断后续更新）。
      _recordSyncError('local_update_send_failed: $error');
    }
  }

  // ---- 入站帧处理 ----

  void _onTransportFrame(Map<String, dynamic> frame) {
    if (_closed) return;
    handleEnvelope(frame);
  }

  void _onTransportConnectionChange(bool connected) {
    if (_closed) return;
    if (connected) {
      if (_wasConnected) return;
      _wasConnected = true;
      handleTransportReconnected();
    } else {
      _wasConnected = false;
      handleTransportDisconnected();
    }
  }

  /// 处理一条 Gateway WS 信封（可由管理器路由或测试直接注入）。
  void handleEnvelope(Map<String, dynamic> frame) {
    if (_closed) return;
    try {
      final type = frame['type'];
      if (type is! String) return;
      final payload = _payloadOf(frame);
      switch (type) {
        case CollabFrameTypes.sync:
          if (!_frameMatchesRoom(payload)) return;
          _handleSyncFrame(frame, payload);
          break;
        case CollabFrameTypes.awareness:
          if (!_frameMatchesRoom(payload)) return;
          _handleAwarenessFrame(frame);
          break;
        case CollabFrameTypes.presence:
          if (!_frameMatchesRoom(payload)) return;
          _handlePresenceFrame(payload);
          break;
        case CollabFrameTypes.response:
          _handleResponseFrame(frame, payload);
          break;
        case CollabFrameTypes.draftBound:
          _handleDraftBoundFrame(payload);
          break;
        default:
          break;
      }
    } catch (_) {
      _malformedFrameCount++;
    }
  }

  Map<String, dynamic> _payloadOf(Map<String, dynamic> frame) {
    final raw = frame['payload'];
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map((key, value) => MapEntry(key.toString(), value));
        }
      } catch (_) {
        // 畸形 payload 当作空 map。
      }
    }
    return <String, dynamic>{};
  }

  bool _frameMatchesRoom(Map<String, dynamic> payload) {
    final roomKey = _asString(payload['room_key']);
    if (roomKey != null && roomKey.isNotEmpty) {
      return _aliases.contains(roomKey);
    }
    final sessionId = _asString(payload['session_id']);
    if (sessionId != null && sessionId.isNotEmpty) {
      return controller.scope.sessionId == sessionId;
    }
    final draftUlid = _asString(payload['draft_ulid']);
    if (draftUlid != null && draftUlid.isNotEmpty) {
      return controller.scope.draftUlid == draftUlid;
    }
    return true;
  }

  Uint8List? _decodeBin(Map<String, dynamic> frame) {
    final raw = frame['bin'];
    if (raw == null) return null;
    if (raw is Uint8List) return raw;
    if (raw is String) {
      if (raw.isEmpty) return Uint8List(0);
      try {
        return base64Decode(raw);
      } catch (_) {
        return null;
      }
    }
    if (raw is List) {
      try {
        final bytes = <int>[];
        for (final item in raw) {
          if (item is int) {
            bytes.add(item & 0xFF);
          } else if (item is num) {
            bytes.add(item.toInt() & 0xFF);
          } else {
            return null;
          }
        }
        return Uint8List.fromList(bytes);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  void _handleSyncFrame(
    Map<String, dynamic> frame,
    Map<String, dynamic> payload,
  ) {
    final rawBin = frame['bin'];
    if (rawBin == null) return;
    if (rawBin is String && rawBin.isEmpty) return;
    if (rawBin is List && rawBin.isEmpty) return;
    final bytes = _decodeBin(frame);
    if (bytes == null || bytes.isEmpty) {
      _malformedSyncCount++;
      return;
    }

    final requestId = _asString(frame['request_id']);
    int msgType;
    Uint8List? updateBytes;
    Uint8List? serverStateVector;
    try {
      final decoder = createDecoder(bytes);
      msgType = readVarUint(decoder);
      if (msgType == CollabSyncMessageTypes.syncStep1) {
        serverStateVector = hasContent(decoder)
            ? readVarUint8Array(decoder)
            : Uint8List(0);
      } else if (msgType == CollabSyncMessageTypes.syncStep2 ||
          msgType == CollabSyncMessageTypes.update) {
        updateBytes = readVarUint8Array(decoder);
      } else {
        _malformedSyncCount++;
        return;
      }
    } catch (_) {
      _malformedSyncCount++;
      return;
    }

    _receivedSyncFrameCount++;
    _receivedServerSync = true;
    _cancelWatchdog();

    if (msgType == CollabSyncMessageTypes.syncStep1) {
      _markHandshakeComplete();
      _sendSyncStep2Reply(
        serverStateVector ?? Uint8List(0),
        replyRequestId: requestId,
      );
      return;
    }

    final pendingCompleter = _matchPendingFullRequest(requestId, msgType);
    if (pendingCompleter != null) {
      if (!pendingCompleter.isCompleted) {
        pendingCompleter.complete(updateBytes);
      }
      _markHandshakeComplete(scheduleQuietVerify: false);
      return;
    }

    _applyRemoteUpdateBytes(updateBytes ?? Uint8List(0));
  }

  Completer<Uint8List?>? _matchPendingFullRequest(
    String? requestId,
    int msgType,
  ) {
    if (requestId != null && requestId.isNotEmpty) {
      final completer = _pendingFullRequests.remove(requestId);
      if (completer != null && _fallbackFullRequestId == requestId) {
        _fallbackFullRequestId = null;
      }
      return completer;
    }
    if (msgType == CollabSyncMessageTypes.syncStep2) {
      final fallbackId = _fallbackFullRequestId;
      if (fallbackId != null) {
        final completer = _pendingFullRequests.remove(fallbackId);
        _fallbackFullRequestId = null;
        return completer;
      }
    }
    return null;
  }

  void _applyRemoteUpdateBytes(Uint8List updateBytes) {
    if (updateBytes.isEmpty) {
      _markHandshakeComplete();
      return;
    }
    try {
      controller.applyRemoteUpdate(updateBytes);
      _lastRemoteAppliedAt = _now();
      if (controller.hasDeferredRemoteUpdates) {
        _deferredRemoteUpdateCount++;
      } else {
        _appliedRemoteUpdateCount++;
      }
      _markHandshakeComplete();
    } catch (error) {
      _remoteApplyFailureCount++;
      _needsFullResync = true;
      _lastSyncError = 'remote_apply_failed: $error';
      onSyncError?.call(_lastSyncError!);
      _recomputeSyncStatus();
      _triggerFullRecovery();
    }
  }

  void _handleAwarenessFrame(Map<String, dynamic> frame) {
    final rawBin = frame['bin'];
    if (rawBin == null) return;
    if (rawBin is String && rawBin.isEmpty) return;
    if (rawBin is List && rawBin.isEmpty) return;
    final bytes = _decodeBin(frame);
    if (bytes == null || bytes.isEmpty) {
      _malformedAwarenessCount++;
      return;
    }
    final awareness = _awareness;
    if (awareness == null) return;
    try {
      applyAwarenessUpdate(awareness, bytes, 'remote');
      _receivedAwarenessFrameCount++;
    } catch (_) {
      _malformedAwarenessCount++;
    }
  }

  void _handlePresenceFrame(Map<String, dynamic> payload) {
    final rawUsers = payload['users'];
    if (rawUsers is! List) return;
    final next = <String, _PresenceUser>{};
    for (final item in rawUsers) {
      if (item is! Map) continue;
      final nestedUser = item['user'];
      final userId =
          _asString(item['user_id']) ??
          _asString(item['id']) ??
          (nestedUser is Map ? _asString(nestedUser['id']) : null);
      if (userId == null || userId.isEmpty) continue;
      final displayName =
          _asString(item['display_name']) ??
          _asString(item['name']) ??
          (nestedUser is Map ? _asString(nestedUser['name']) : null) ??
          userId;
      final colorRaw =
          item['avatar_color'] ??
          item['color'] ??
          (nestedUser is Map ? nestedUser['color'] : null);
      final colorValue =
          parseCollaboratorColor(colorRaw) ?? collaboratorColorFor(userId);
      final stateRaw = _asString(item['state']) ?? 'online';
      next[userId] = _PresenceUser(
        userId: userId,
        displayName: displayName,
        colorValue: colorValue,
        state: stateRaw,
      );
    }
    _presenceUsers
      ..clear()
      ..addAll(next);
    _notifyEditorsChanged();
  }

  void _handleResponseFrame(
    Map<String, dynamic> frame,
    Map<String, dynamic> payload,
  ) {
    final requestId = _asString(frame['request_id']);
    final code = _asInt(payload['code']);
    final details = payload['details'];
    final reason = details is Map ? _asString(details['reason']) : null;

    if (code == CollabErrorCodes.viewerReadOnly &&
        reason == CollabErrorCodes.viewerReadOnlyReason) {
      _viewerRejectCount++;
      final firstTransition = !_isServerReadOnly;
      _isServerReadOnly = true;
      _lastSyncError = 'VIEWER_READ_ONLY';
      if (firstTransition) {
        onSyncError?.call(_lastSyncError!);
      }
      _recomputeSyncStatus();
      if (firstTransition) {
        // 以服务端权威状态重新握手合并（viewer 仍可发送 SyncStep1）。
        sendSyncStep1();
      }
      return;
    }
    if (code == null || code == 0) return;
    if (requestId != null &&
        requestId.isNotEmpty &&
        !matchesResponseRequest(requestId)) {
      return;
    }
    final message = _asString(payload['msg']) ?? 'gateway_error';
    _recordSyncError('gateway_$code: $message');
    _recomputeSyncStatus();
  }

  void _handleDraftBoundFrame(Map<String, dynamic> payload) {
    final draftUlid = _asString(payload['draft_ulid']);
    if (draftUlid == null || draftUlid.isEmpty) return;
    if (controller.scope.draftUlid != draftUlid) return;
    final sessionId = _asString(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    unawaited(handleDraftBound(sessionId));
  }

  // ---- 房间切换与 draft.bound 迁移 ----

  void _wrapControllerRoomChanged() {
    _previousOnRoomChanged = controller.onRoomChanged;
    controller.onRoomChanged = _onControllerRoomChanged;
  }

  void _unwrapControllerRoomChanged() {
    if (identical(controller.onRoomChanged, _onControllerRoomChanged)) {
      controller.onRoomChanged = _previousOnRoomChanged;
    }
  }

  void _onControllerRoomChanged(String roomKey, String mode, DraftScope scope) {
    _applyScopeChange(scope);
    _previousOnRoomChanged?.call(roomKey, mode, scope);
  }

  /// 外部在覆盖 `controller.onRoomChanged` 后手动通知房间变化时调用。
  void refreshScopeFromController() {
    if (_closed) return;
    _applyScopeChange(controller.scope);
  }

  void _applyScopeChange(DraftScope newScope) {
    if (_closed) return;
    final previousRoomKey = _currentRoomKey;
    if (previousRoomKey == newScope.roomKey &&
        _currentScopeKey == newScope.scopeKey) {
      return;
    }
    _currentRoomKey = newScope.roomKey;
    _currentScopeKey = newScope.scopeKey;
    _aliases = _buildAliases(newScope);
    _resetRoomStateForSwitch();
    onScopeChanged?.call(previousRoomKey ?? newScope.roomKey, newScope);
    _notifyEditorsChanged();
    if (_started &&
        autoConnect &&
        transport.isConnected &&
        previousRoomKey != newScope.roomKey) {
      if (_canWrite && !_isServerReadOnly) sendFullLocalState();
      sendSyncStep1();
      sendLocalAwareness();
      _startWatchdog();
    }
    _recomputeSyncStatus();
  }

  void _resetRoomStateForSwitch() {
    _cancelWatchdog();
    _cancelQuietVerify();
    _completePendingFullRequests(null);
    _handshakeComplete = false;
    _receivedServerSync = false;
    _quietVerifyDone = false;
    _watchdogExhausted = false;
    _watchdogRetryCount = 0;
    _presenceUsers.clear();
    _awarenessClientUsers.clear();
    _lastNotifiedEditors = const <EditorPresence>[];
    _lastLocalBase = 0;
    _lastLocalExtent = 0;
    final awareness = _awareness;
    if (awareness != null) {
      final remoteIds = awareness.states.keys
          .where((id) => id != awareness.clientID)
          .toList(growable: false);
      if (remoteIds.isNotEmpty) {
        removeAwarenessStates(awareness, remoteIds, 'room-change');
      }
      try {
        awareness.setLocalState(
          _buildLocalState(base: 0, extent: 0, typing: false),
        );
      } catch (_) {
        // 忽略。
      }
    }
  }

  /// 处理 `draft.bound`：迁移到正式会话房间并向新房间重新握手（幂等）。
  Future<void> handleDraftBound(String newSessionId) {
    final sessionId = newSessionId.trim();
    if (_closed || sessionId.isEmpty) return Future<void>.value();
    if (_boundSessionId == sessionId &&
        controller.scope.sessionId == sessionId) {
      return Future<void>.value();
    }
    final chained = _draftBoundChain.then(
      (_) => _doHandleDraftBound(sessionId),
    );
    _draftBoundChain = chained.catchError((_) {});
    return chained;
  }

  Future<void> _doHandleDraftBound(String sessionId) async {
    if (_closed) return;
    final currentScope = controller.scope;
    if (currentScope.sessionId == sessionId && _boundSessionId == sessionId) {
      return;
    }
    if (currentScope.sessionId == sessionId) {
      _boundSessionId = sessionId;
      if (_currentRoomKey != currentScope.roomKey ||
          _currentScopeKey != currentScope.scopeKey) {
        _applyScopeChange(currentScope);
      }
      return;
    }
    try {
      await controller.handleDraftBound(sessionId);
    } catch (error) {
      _recordSyncError('draft_bound_failed: $error');
      return;
    }
    if (_closed) return;
    _boundSessionId = sessionId;
    _previousBoundSessionId = currentScope.sessionId;
    final newScope = controller.scope;
    _applyScopeChange(newScope);
  }

  String? get boundSessionId => _boundSessionId;
  String? get previousBoundSessionId => _previousBoundSessionId;

  // ---- 光标 / typing Awareness ----

  /// 更新本地光标选区与正在输入状态，节流广播 Awareness。
  void updateLocalCursor({
    required int base,
    required int extent,
    bool? isTyping,
    String? cursorLabel,
  }) {
    if (_closed || _awareness == null) return;
    final changed = base != _lastLocalBase || extent != _lastLocalExtent;
    final typing = isTyping ?? changed;
    _lastLocalBase = base;
    _lastLocalExtent = extent;
    try {
      _awareness!.setLocalState(
        _buildLocalState(
          base: base,
          extent: extent,
          typing: typing,
          cursorLabel: cursorLabel,
        ),
      );
    } catch (_) {
      // 状态写入失败忽略。
    }
  }

  /// 仅更新正在输入标记（沿用上次选区）。
  void updateLocalTyping(bool isTyping) {
    updateLocalCursor(
      base: _lastLocalBase,
      extent: _lastLocalExtent,
      isTyping: isTyping,
    );
  }

  Map<String, Object?> _buildLocalState({
    required int base,
    required int extent,
    required bool typing,
    String? cursorLabel,
  }) {
    final colorHex = formatCollaboratorColor(_localColorValue);
    final previousLabel =
        cursorLabel ??
        (_awareness?.getLocalState()?[CollabAwarenessKeys.cursorLabel]
            as String?);
    final extras = extraAwarenessFields?.call() ?? const <String, dynamic>{};
    return <String, Object?>{
      CollabAwarenessKeys.userId: userId,
      CollabAwarenessKeys.name: displayName,
      CollabAwarenessKeys.color: colorHex,
      CollabAwarenessKeys.typing: typing,
      CollabAwarenessKeys.selection: <String, Object?>{
        'base': base,
        'extent': extent,
      },
      if (previousLabel != null && previousLabel.isNotEmpty)
        CollabAwarenessKeys.cursorLabel: previousLabel,
      CollabAwarenessKeys.user: <String, Object?>{
        'id': userId,
        'name': displayName,
        'color': colorHex,
      },
      CollabAwarenessKeys.cursor: <String, Object?>{
        'anchor': base,
        'head': extent,
      },
      if (extras.isNotEmpty) ...extras,
      CollabAwarenessKeys.ts: _now().millisecondsSinceEpoch,
    };
  }

  void _onAwarenessUpdate(Object? changes, [Object? origin]) {
    if (_closed || _awareness == null) return;
    if (origin == 'local') {
      _scheduleAwarenessBroadcast();
      return;
    }
    _syncAwarenessClientUsers();
    _notifyEditorsChanged();
  }

  void _scheduleAwarenessBroadcast() {
    if (_closed || _awareness == null) return;
    final now = _now();
    final last = _lastAwarenessSentAt;
    if (last == null || now.difference(last) >= awarenessThrottle) {
      _awarenessThrottleTimer?.cancel();
      _awarenessThrottleTimer = null;
      _sendAwarenessNow();
      return;
    }
    if (_awarenessThrottleTimer != null) return;
    final delay = awarenessThrottle - now.difference(last);
    _awarenessThrottleTimer = Timer(delay, () {
      _awarenessThrottleTimer = null;
      if (_closed || _awareness == null) return;
      _sendAwarenessNow();
    });
  }

  void _syncAwarenessClientUsers() {
    final awareness = _awareness;
    if (awareness == null) return;
    final current = <int, String>{};
    for (final entry in awareness.states.entries) {
      if (entry.key == awareness.clientID) continue;
      final parsed = _parseAwarenessPresence(entry.key, entry.value);
      if (parsed == null) continue;
      current[entry.key] = parsed.userId;
    }
    for (final previous in _awarenessClientUsers.entries) {
      if (current.containsKey(previous.key)) continue;
      final userId = previous.value;
      if (!current.values.contains(userId)) {
        // 对端显式离场（state=null）后，立即从在线列表移除该用户的 presence 兜底项。
        _presenceUsers.remove(userId);
      }
    }
    _awarenessClientUsers
      ..clear()
      ..addAll(current);
  }

  EditorPresence? _parseAwarenessPresence(
    int clientId,
    Map<String, Object?> state,
  ) {
    if (state.isEmpty) return null;
    final nestedUser = state[CollabAwarenessKeys.user];
    final userMap = nestedUser is Map ? nestedUser : null;
    final rawUserId =
        state[CollabAwarenessKeys.userId] ??
        userMap?['id'] ??
        userMap?['user_id'];
    final resolvedUserId = _asString(rawUserId);
    final userId = (resolvedUserId != null && resolvedUserId.isNotEmpty)
        ? resolvedUserId
        : 'user-$clientId';
    final rawName =
        state[CollabAwarenessKeys.name] ??
        userMap?['name'] ??
        userMap?['display_name'];
    final resolvedName = _asString(rawName);
    final name = (resolvedName != null && resolvedName.isNotEmpty)
        ? resolvedName
        : userId;
    final colorRaw =
        state[CollabAwarenessKeys.color] ??
        userMap?['color'] ??
        userMap?['avatar_color'];
    final colorValue =
        parseCollaboratorColor(colorRaw) ?? collaboratorColorFor(userId);

    var base = 0;
    var extent = 0;
    final selectionRaw = state[CollabAwarenessKeys.selection];
    if (selectionRaw is Map) {
      base = _asInt(selectionRaw['base'] ?? selectionRaw['anchor']) ?? base;
      extent = _asInt(selectionRaw['extent'] ?? selectionRaw['head']) ?? base;
    } else {
      final cursorRaw = state[CollabAwarenessKeys.cursor];
      if (cursorRaw is Map) {
        base = _asInt(cursorRaw['anchor'] ?? cursorRaw['base']) ?? base;
        extent = _asInt(cursorRaw['head'] ?? cursorRaw['extent']) ?? base;
      }
    }
    final typing = state[CollabAwarenessKeys.typing] == true;
    final online = state['online'] != false;
    return EditorPresence(
      userId: userId,
      name: name,
      colorValue: colorValue,
      isTyping: typing,
      selectionStart: base,
      selectionEnd: extent,
      isOnline: online,
    );
  }

  void _notifyEditorsChanged() {
    if (_closed) return;
    final editors = onlineEditors;
    if (_editorsEqual(editors, _lastNotifiedEditors)) return;
    _lastNotifiedEditors = editors;
    if (!_editorsController.isClosed) _editorsController.add(editors);
    onEditorsChanged?.call(editors);
  }

  bool _editorsEqual(List<EditorPresence> a, List<EditorPresence> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.userId != y.userId ||
          x.name != y.name ||
          x.colorValue != y.colorValue ||
          x.isTyping != y.isTyping ||
          x.selectionStart != y.selectionStart ||
          x.selectionEnd != y.selectionEnd ||
          x.isOnline != y.isOnline) {
        return false;
      }
    }
    return true;
  }

  // ---- 握手、看门狗与收敛自愈（铁律四） ----

  void _markHandshakeComplete({bool scheduleQuietVerify = true}) {
    final wasComplete = _handshakeComplete;
    _handshakeComplete = true;
    _watchdogExhausted = false;
    _cancelWatchdog();
    if (!wasComplete) {
      _handshakeCompletedCount++;
    }
    if (scheduleQuietVerify &&
        autoVerifyConvergence &&
        !_quietVerifyDone &&
        !_closed) {
      _scheduleQuietVerify();
    }
    _recomputeSyncStatus();
  }

  void _scheduleQuietVerify() {
    if (_closed || !autoVerifyConvergence || _quietVerifyDone) return;
    _quietVerifyTimer?.cancel();
    _quietVerifyTimer = Timer(quietConvergenceDelay, () {
      _quietVerifyTimer = null;
      if (_closed || _quietVerifyDone) return;
      _quietVerifyDone = true;
      if (!transport.isConnected) return;
      _triggerFullRecovery();
    });
  }

  void _cancelQuietVerify() {
    _quietVerifyTimer?.cancel();
    _quietVerifyTimer = null;
  }

  void _triggerFullRecovery() {
    if (_closed) return;
    if (_recoveryFuture != null) return;
    final future = verifyConvergence();
    _recoveryFuture = future.whenComplete(() {
      _recoveryFuture = null;
    });
    unawaited(_recoveryFuture!.catchError((_) => false));
  }

  void _startWatchdog() {
    _cancelWatchdog();
    if (_closed || !transport.isConnected) return;
    _watchdogRetryCount = 0;
    _watchdogExhausted = false;
    _scheduleWatchdog();
  }

  void _scheduleWatchdog() {
    _watchdogTimer?.cancel();
    if (_closed) return;
    _watchdogTimer = Timer(convergenceVerifyTimeout, _onWatchdogTick);
  }

  void _onWatchdogTick() {
    _watchdogTimer = null;
    if (_closed) return;
    if (_handshakeComplete || _receivedServerSync) return;
    if (!transport.isConnected) {
      _recomputeSyncStatus();
      return;
    }
    if (_watchdogRetryCount >= maxSyncRetries) {
      _watchdogExhausted = true;
      _recordSyncError('handshake_timeout');
      _recomputeSyncStatus();
      return;
    }
    _watchdogRetryCount++;
    sendSyncStep1();
    _scheduleWatchdog();
  }

  void _cancelWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
  }

  /// 重连后双向补齐：先上传本地全量状态，再发 SyncStep1 拉取服务端缺失部分。
  void handleTransportReconnected() {
    if (_closed) return;
    _cancelWatchdog();
    _cancelQuietVerify();
    _completePendingFullRequests(null);
    _handshakeComplete = false;
    _receivedServerSync = false;
    _quietVerifyDone = false;
    _watchdogExhausted = false;
    _watchdogRetryCount = 0;
    _lastAwarenessSentAt = null;
    _recomputeSyncStatus();
    if (!_started || !autoConnect) return;
    if (!transport.isConnected) return;
    if (_canWrite && !_isServerReadOnly) {
      sendFullLocalState();
    }
    sendSyncStep1();
    sendLocalAwareness();
    _startWatchdog();
  }

  void handleTransportDisconnected() {
    if (_closed) return;
    _handshakeComplete = false;
    _watchdogExhausted = false;
    _cancelWatchdog();
    _cancelQuietVerify();
    _completePendingFullRequests(null);
    _recomputeSyncStatus();
  }

  void _completePendingFullRequests(Uint8List? bytes) {
    if (_pendingFullRequests.isEmpty) {
      _fallbackFullRequestId = null;
      return;
    }
    final pending = _pendingFullRequests.values.toList(growable: false);
    _pendingFullRequests.clear();
    _fallbackFullRequestId = null;
    for (final completer in pending) {
      if (!completer.isCompleted) completer.complete(bytes);
    }
  }

  /// 铁律四：向权威端请求全量状态（空 SV 的 SyncStep1 → 服务端全量 SyncStep2），
  /// 通过 CRDT 合并补齐缺失内容；本地未上云的新字绝不会被覆盖。
  ///
  /// 应用失败时自动重发一次全量请求重试；仍失败则置 `needsAttention` 并回调
  /// [onResyncNeeded]，本地草稿保持不变。
  Future<bool> verifyConvergence({Duration? timeout}) async {
    if (_closed || controller.isDisposed) return false;
    _convergenceVerifyCount++;
    final initialBytes = await _requestFullSnapshot(timeout: timeout);
    if (_closed) return false;
    if (initialBytes == null) {
      _lastConvergenceOk = false;
      _recordSyncError('convergence_verify_timeout');
      _recomputeSyncStatus();
      return false;
    }
    var bytes = initialBytes;

    var attempt = 0;
    while (attempt < 2) {
      attempt++;
      final beforeSv = encodeStateVector(controller.doc);
      try {
        controller.applyRemoteUpdate(bytes);
      } catch (error) {
        _remoteApplyFailureCount++;
        _lastSyncError = 'apply_failed: $error';
        onSyncError?.call(_lastSyncError!);
        if (attempt < 2) {
          final retryBytes = await _requestFullSnapshot(timeout: timeout);
          if (_closed) return false;
          if (retryBytes != null) {
            bytes = retryBytes;
            continue;
          }
        }
        break;
      }
      final afterSv = encodeStateVector(controller.doc);
      if (!isStateVectorSubset(beforeSv, afterSv)) {
        _lastSyncError = 'convergence_state_vector_regressed';
        if (attempt < 2) {
          final retryBytes = await _requestFullSnapshot(timeout: timeout);
          if (_closed) return false;
          if (retryBytes != null) {
            bytes = retryBytes;
            continue;
          }
        }
        break;
      }
      if (attempt > 1) _convergenceRetryCount++;
      if (controller.hasDeferredRemoteUpdates) {
        _deferredRemoteUpdateCount++;
      } else {
        _appliedRemoteUpdateCount++;
      }
      _needsFullResync = false;
      _needsAttention = false;
      _lastConvergenceOk = true;
      _lastSyncError = null;
      _lastRemoteAppliedAt = _now();
      _lastConvergenceAt = _now();
      _markHandshakeComplete(scheduleQuietVerify: false);
      _recomputeSyncStatus();
      return true;
    }

    _lastConvergenceOk = false;
    _needsAttention = true;
    _needsFullResync = true;
    final reason = _lastSyncError ?? 'convergence_failed';
    _recomputeSyncStatus();
    onResyncNeeded?.call(reason);
    return false;
  }

  Future<Uint8List?> _requestFullSnapshot({Duration? timeout}) async {
    if (_closed || !transport.isConnected) return null;
    final requestId = _nextRequestId('cv');
    final completer = Completer<Uint8List?>();
    _pendingFullRequests[requestId] = completer;

    Uint8List step1;
    Doc? scratch;
    try {
      scratch = createComposerDoc();
      _scratchDocCreatedCount++;
      final encoder = createEncoder();
      writeSyncStep1(encoder, scratch);
      step1 = toUint8Array(encoder);
    } finally {
      if (scratch != null) {
        try {
          scratch.destroy();
        } catch (_) {
          // doc 销毁幂等。
        }
        _scratchDocDestroyedCount++;
      }
    }

    _rememberRequestId(requestId);
    final sent = transport.sendEnvelope(
      _envelope(
        CollabFrameTypes.sync,
        _buildRoomPayload(),
        requestId: requestId,
        bin: step1,
      ),
    );
    if (!sent) {
      _pendingFullRequests.remove(requestId);
      if (!completer.isCompleted) completer.complete(null);
      return null;
    }
    _outboundSyncStep1Count++;
    _fullSnapshotRequestCount++;
    _fallbackFullRequestId ??= requestId;
    try {
      return await completer.future.timeout(
        timeout ?? convergenceVerifyTimeout,
      );
    } on TimeoutException {
      return null;
    } finally {
      _pendingFullRequests.remove(requestId);
      if (_fallbackFullRequestId == requestId) {
        _fallbackFullRequestId = null;
      }
    }
  }

  CollabSyncStatus _computeSyncStatus() {
    if (!transport.isConnected) return CollabSyncStatus.offline;
    if (_watchdogExhausted || _needsAttention) return CollabSyncStatus.error;
    if (!_handshakeComplete) return CollabSyncStatus.syncing;
    if (_needsFullResync) return CollabSyncStatus.syncing;
    if (isReadOnlyRoom) return CollabSyncStatus.readOnly;
    return CollabSyncStatus.synced;
  }

  void _recomputeSyncStatus() {
    if (_closed) return;
    final next = _computeSyncStatus();
    if (next == _syncStatus) return;
    _syncStatus = next;
    if (!_statusController.isClosed) _statusController.add(next);
    onSyncStatusChanged?.call(next);
  }

  /// 动态切换写权限（创建会话后得知 ACL 时调用）。
  void setCanWrite(bool canWrite) {
    if (_closed) return;
    if (_canWrite == canWrite) return;
    _canWrite = canWrite;
    if (!canWrite) {
      _lastSyncError = 'VIEWER_READ_ONLY';
    }
    _recomputeSyncStatus();
  }

  // ---- 小工具 ----

  static String? _asString(Object? raw) {
    if (raw is String) return raw;
    if (raw == null) return null;
    return raw.toString();
  }

  static int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }
}
