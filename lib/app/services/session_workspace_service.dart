import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:kimi_client/app/di/ws_rpc_bus.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/gateway_socket.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/subscription_lease_manager.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/attachments/attachments_feature.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_models.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/features/composer/domain/composer_config_scope.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:ulid/ulid.dart';
import 'package:kimi_client/l10n/l10n.dart';

/// 会话历史初次加载三态。
enum SessionHistoryLoadStatus { loading, ready, error }

/// 会话工作台依赖（生产由路由页组装，测试可注入 fake/fake seam）。
class SessionWorkspaceDeps {
  const SessionWorkspaceDeps({
    required this.db,
    required this.hostId,
    required this.baseUrl,
    required this.mode,
    required this.ownerUserKey,
    required this.workspaceId,
    required this.commandPort,
    required this.apiClient,
    this.sessionId,
    this.draftUlid,
    this.initialAgentId = 'main',
    this.initialTitle = '',
    this.projectName,
    this.userId = 'local-device',
    this.userName = '',
    this.tokenProvider,
    this.runtime,
    this.qualityMaxConcurrent,
    this.sessionEvents,
    this.createDraftController,
    this.loadTurns,
    this.loadTurnsPage,
    this.createSwarmController,
    this.createCollabManager,
    this.createAttachmentCoordinator,
    this.enableRealtime = true,
    this.enableAttachments = true,
    this.enableNetworkIO = true,
    this.historyLoadTimeout = const Duration(seconds: 8),
    this.sessionAccessInitialDelay = const Duration(milliseconds: 400),
    this.sessionAccessPollInterval = const Duration(seconds: 12),
    this.externalReconcileDelay = const Duration(milliseconds: 600),
  });

  final AppDatabase db;
  final String hostId;
  final String baseUrl;
  final String mode;
  final String ownerUserKey;
  final String workspaceId;
  final SessionCommandPort commandPort;
  final HostApiClient apiClient;
  final String? sessionId;
  final String? draftUlid;
  final String initialAgentId;
  final String initialTitle;
  final String? projectName;
  final String userId;
  final String userName;
  final String? Function()? tokenProvider;
  final Object? runtime;
  final int Function()? qualityMaxConcurrent;
  final Stream<SessionEvent>? sessionEvents;
  final ComposerDraftController Function(DraftScope scope)?
  createDraftController;
  final Future<List<Map<String, dynamic>>> Function(
    String sessionId,
    String agentId,
  )?
  loadTurns;
  final Future<({List<Map<String, dynamic>> turns, bool hasMore})> Function(
    String sessionId,
    String agentId,
    int? beforeOrdinal,
    int pageSize,
  )?
  loadTurnsPage;
  final SwarmController Function()? createSwarmController;
  final CollabSessionManager Function()? createCollabManager;
  final AttachmentUploadCoordinator Function()? createAttachmentCoordinator;
  final bool enableRealtime;
  final bool enableAttachments;
  final bool enableNetworkIO;
  final Duration historyLoadTimeout;
  final Duration sessionAccessInitialDelay;
  final Duration sessionAccessPollInterval;
  final Duration externalReconcileDelay;

  bool get isGateway => mode != 'direct';
  bool get isDirect => !isGateway;

  Stream<SessionEvent> get eventStream {
    final explicit = sessionEvents;
    if (explicit != null) return explicit;
    return syncEngine?.sessionEvents ?? const Stream<SessionEvent>.empty();
  }

  GatewaySocket? get socket => _runtimeSocket(runtime);
  SyncEngine? get syncEngine => _runtimeSync(runtime);
}

GatewaySocket? _runtimeSocket(Object? runtime) {
  if (runtime == null) return null;
  try {
    final dynamic dynamicRuntime = runtime;
    final dynamic socket = dynamicRuntime.socket;
    return socket is GatewaySocket ? socket : null;
  } catch (_) {
    return null;
  }
}

SyncEngine? _runtimeSync(Object? runtime) {
  if (runtime == null) return null;
  try {
    final dynamic dynamicRuntime = runtime;
    final dynamic engine = dynamicRuntime.syncEngine;
    return engine is SyncEngine ? engine : null;
  } catch (_) {
    return null;
  }
}

ConnectionSnapshot? _runtimeConnection(Object? runtime) {
  if (runtime == null) return null;
  try {
    final dynamic dynamicRuntime = runtime;
    final dynamic snap = dynamicRuntime.currentConnection;
    return snap is ConnectionSnapshot ? snap : null;
  } catch (_) {
    return null;
  }
}

Stream<ConnectionSnapshot> _runtimeConnectionSnapshots(Object? runtime) {
  if (runtime == null) return const Stream<ConnectionSnapshot>.empty();
  try {
    final dynamic dynamicRuntime = runtime;
    final dynamic stream = dynamicRuntime.connectionSnapshots;
    return stream is Stream<ConnectionSnapshot>
        ? stream
        : const Stream<ConnectionSnapshot>.empty();
  } catch (_) {
    return const Stream<ConnectionSnapshot>.empty();
  }
}

/// 会话接管结果（供 UI 区分 declined / timeout / 网络错误等状态）。
class SessionTakeoverOutcome {
  const SessionTakeoverOutcome({
    required this.status,
    this.reason,
    this.holderLabel,
  });

  final String status;
  final String? reason;
  final String? holderLabel;

  bool get succeeded =>
      status == 'accepted' ||
      status == 'already_writable' ||
      status == 'taken_over';

  bool get isDeclined => status == 'declined';
}

/// 会话详情工作台控制器：聚合对话状态流、草稿 CRDT、协同、附件上传、队列、
/// Swarm、侧聊、预览资源生命周期。所有网络/数据库副作用都从方法或显式
/// `initialize()` 触发，绝不在构造或组件 `build()` 中执行。
class SessionWorkspaceController extends ChangeNotifier {
  SessionWorkspaceController({
    required this.deps,
    this.initialState = const ConversationState(),
  }) {
    _statesByAgent[_activeAgentId] = initialState;
  }

  final SessionWorkspaceDeps deps;
  final ConversationState initialState;

  String? _sessionId;
  String _activeAgentId = 'main';
  String _workspaceId = '';
  String? _draftUlid;
  String _title = '';
  String? _projectName;
  bool _initialized = false;
  bool _initializing = false;
  bool _disposed = false;
  String? _errorMessage;
  SessionHistoryLoadStatus _initialHistoryStatus =
      SessionHistoryLoadStatus.ready;
  String? _initialHistoryError;
  bool _initialHistoryNeedsLogin = false;
  int _historyLoadSeq = 0;
  Timer? _historyLoadTimeoutTimer;
  Object? _restHistoryError;
  String? _noticeMessage;
  String? _boundCreatedSessionId;
  String? _pendingRouteSessionId;
  Future<String>? _creatingSession;

  bool _sessionWritable = true;
  bool _sessionAccessChecking = false;
  String? _sessionLockHolderName;
  Map<String, dynamic>? _sessionAccessRaw;
  Future<void>? _sessionAccessFuture;
  Timer? _sessionAccessInitialTimer;
  Timer? _sessionAccessPollTimer;
  Future<bool>? _takeoverFuture;
  SessionTakeoverOutcome? _lastTakeoverOutcome;
  Timer? _externalReconcileTimer;

  final Map<String, ConversationState> _statesByAgent =
      <String, ConversationState>{};
  final StreamController<QueueSnapshot> _queueStreamController =
      StreamController<QueueSnapshot>.broadcast();
  QueueSnapshot? _lastNotifiedQueue;
  ComposerDraftController? _draftController;
  CollabSessionManager? _collabManager;
  CollabSessionHandle? _collabHandle;
  StreamSubscription<List<EditorPresence>>? _editorsSub;
  List<EditorPresence> _onlineEditors = const <EditorPresence>[];
  AttachmentUploadCoordinator? _attachmentCoordinator;
  final Set<String> _uploadStartedKeys = <String>{};
  SwarmController? _swarmController;
  WsRpcBus? _rpcBus;
  SubscriptionLease? _lease;
  StreamSubscription<SessionEvent>? _eventSub;
  StreamSubscription<ConnectionSnapshot>? _connSub;
  ConnectionSnapshot? _connection;
  PreviewSessionController? _previewController;
  List<SideChatTabItem> _sideChats = const <SideChatTabItem>[];

  void Function(String sessionId)? onSessionCreated;
  void Function(String message)? onNotice;

  bool get isInitialized => _initialized;
  bool get isInitializing => _initializing;
  bool get isDisposed => _disposed;
  String? get errorMessage => _errorMessage;
  String? get noticeMessage => _noticeMessage;
  bool get loadingHistory => isInitialHistoryLoading;
  SessionHistoryLoadStatus get initialHistoryStatus => _sessionId == null
      ? SessionHistoryLoadStatus.ready
      : _initialHistoryStatus;
  String? get initialHistoryError =>
      initialHistoryStatus == SessionHistoryLoadStatus.error
      ? _initialHistoryError
      : null;
  bool get isInitialHistoryLoading =>
      _sessionId != null &&
      _initialHistoryStatus == SessionHistoryLoadStatus.loading;
  bool get initialHistoryNeedsLogin =>
      initialHistoryStatus == SessionHistoryLoadStatus.error &&
      _initialHistoryNeedsLogin;
  String? get sessionId => _sessionId;
  bool get isNewDraft => _sessionId == null;
  String get activeAgentId => _activeAgentId;
  String get workspaceId => _workspaceId;
  String? get draftUlid => _draftUlid;
  String get title => _title;
  String? get projectName => _projectName;
  bool get isGateway => deps.isGateway;
  bool get canUseAcl => deps.isGateway && _sessionId != null;
  String? get boundSessionId => _boundCreatedSessionId;
  SessionCommandPort get commandPort => deps.commandPort;
  HostApiClient get apiClient => deps.apiClient;
  ComposerDraftController? get draftController => _draftController;
  SwarmController? get swarmController => _swarmController;
  CollabSessionManager? get collabManager => _collabManager;
  AttachmentUploadCoordinator? get attachmentCoordinator =>
      _attachmentCoordinator;
  List<EditorPresence> get onlineEditors => _onlineEditors;
  List<SideChatTabItem> get sideChats => _sideChats;
  ConnectionSnapshot? get connection => _connection;
  PreviewSessionController? get previewController => _previewController;
  bool get sessionWritable => _sessionWritable;
  bool get sessionAccessChecking => _sessionAccessChecking;
  String? get sessionLockHolderName => _sessionLockHolderName;
  Map<String, dynamic>? get sessionAccessRaw => _sessionAccessRaw;
  bool get isTakingOver => _takeoverFuture != null;
  SessionTakeoverOutcome? get lastTakeoverOutcome => _lastTakeoverOutcome;

  ConversationState get state =>
      _statesByAgent[_activeAgentId] ?? _statesByAgent['main'] ?? initialState;

  ConversationState stateFor(String agentId) =>
      _statesByAgent[agentId] ?? const ConversationState();

  int get queueCount => state.queue.queued.length;
  int get swarmActiveCount => _swarmController?.activeSwarmCount ?? 0;

  void _notify() {
    if (_disposed) return;
    notifyListeners();
    final queue = state.queue;
    if (!identical(queue, _lastNotifiedQueue)) {
      _lastNotifiedQueue = queue;
      if (!_queueStreamController.isClosed) {
        _queueStreamController.add(queue);
      }
    }
  }

  void clearNotice() {
    if (_noticeMessage == null) return;
    _noticeMessage = null;
    _notify();
  }

  void setTitle(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == _title) return;
    _title = trimmed;
    _notify();
  }

  void setProjectName(String? value) {
    _projectName = value;
  }

  // ---------------------------------------------------------------------------
  // 初始化
  // ---------------------------------------------------------------------------

  Future<void> initialize() async {
    if (_initialized || _initializing || _disposed) return;
    _initializing = true;
    try {
      _sessionId = deps.sessionId;
      _workspaceId = deps.workspaceId;
      _draftUlid = deps.draftUlid;
      _projectName = deps.projectName;
      _title = deps.initialTitle;
      _activeAgentId = deps.initialAgentId.trim().isEmpty
          ? 'main'
          : deps.initialAgentId.trim();
      if (_sessionId != null) {
        _initialHistoryStatus = SessionHistoryLoadStatus.loading;
        _initialHistoryError = null;
        _initialHistoryNeedsLogin = false;
      } else {
        _initialHistoryStatus = SessionHistoryLoadStatus.ready;
        _initialHistoryError = null;
        _initialHistoryNeedsLogin = false;
      }
      _connection = _runtimeConnection(deps.runtime);
      _connSub = _runtimeConnectionSnapshots(deps.runtime).listen((snapshot) {
        if (_disposed) return;
        final wasOnline = _connection?.isOnline ?? false;
        _connection = snapshot;
        _notify();
        if (snapshot.isOnline && !wasOnline) {
          // 重连上线：强制恢复会话写锁/权限状态、补齐模型等元信息，
          // 并静默重拉历史补齐断线期间已发出的消息与回复（不闪全屏骨架）。
          unawaited(refreshSessionAccess(force: true));
          final sid = _sessionId;
          if (sid != null) {
            final agent = _activeAgentId;
            unawaited(refreshHistory());
            unawaited(_fetchSessionMeta(sid, agent));
            unawaited(_hydrateContextAndQueue(sid, agent, _historyLoadSeq));
          }
        }
      }, onError: (Object _, StackTrace _) {});

      _eventSub = deps.eventStream.listen(
        _handleSessionEvent,
        onError: (Object _, StackTrace _) {},
      );

      _setupSwarm();
      await _bindAgent(_activeAgentId);
      if (_sessionId != null) {
        _bindSessionAccessWatcher();
        unawaited(_startInitialHistoryLoad(_activeAgentId, forceLoading: true));
      }
      _initialized = true;
    } catch (error) {
      _errorMessage = _describeError(error);
    } finally {
      _initializing = false;
      _notify();
    }
  }

  Future<void> _bindAgent(String agentId) async {
    final scope = _scopeFor(agentId);
    final factory = deps.createDraftController;
    final ComposerDraftController controller;
    if (factory != null) {
      controller = factory(scope);
    } else {
      controller = ComposerDraftController(
        scope: scope,
        database: deps.db,
        fileStore: DraftFileStore(),
      );
    }
    try {
      await controller.load();
    } catch (_) {
      // 本地草稿恢复失败仍允许输入（内存态可用）。
    }
    if (_disposed) {
      controller.dispose();
      return;
    }
    _draftController = controller;
    final restoredModel = controller.selectedModel;
    if (restoredModel != null && restoredModel.isNotEmpty) {
      _patchState(
        activeAgentId,
        state.copyWith(
          model: restoredModel,
          thinking: controller.selectedThinking ?? state.thinking,
        ),
      );
    }
    controller.addListener(_onDraftChanged);
    controller.onAttachmentRemoved = (attId) {
      _uploadStartedKeys.removeWhere((key) => key.startsWith('$attId|'));
      _attachmentCoordinator?.cancel(attId, hostId: deps.hostId);
    };
    _attachUploads(controller);
    _attachCollab(controller);
    if (_sessionId != null && deps.isGateway && deps.enableRealtime) {
      _acquireLease(_sessionId!, agentId);
    }
    _onDraftChanged();
    _notify();
  }

  DraftScope _scopeFor(String agentId) {
    final sid = _sessionId;
    if (sid != null) {
      return DraftScope.session(
        hostId: deps.hostId,
        ownerUserKey: deps.ownerUserKey,
        sessionId: sid,
        agentId: agentId,
        workspaceId: _workspaceId,
      );
    }
    return DraftScope.newDraft(
      hostId: deps.hostId,
      ownerUserKey: deps.ownerUserKey,
      workspaceId: _workspaceId,
      draftUlid: _draftUlid ?? Ulid().toString(),
      agentId: agentId,
    );
  }

  void _acquireLease(String sessionId, String agentId) {
    _lease?.dispose();
    _lease = null;
    final engine = deps.syncEngine;
    if (engine == null || !deps.enableRealtime) return;
    try {
      _lease = engine.leaseManager.acquireSubscription(
        sessionId: sessionId,
        agentId: agentId,
      );
    } catch (_) {
      _lease = null;
    }
  }

  // ---------------------------------------------------------------------------
  // 协同（CRDT）
  // ---------------------------------------------------------------------------

  void _attachCollab(ComposerDraftController controller) {
    _editorsSub?.cancel();
    _collabHandle?.dispose();
    _collabHandle = null;
    _onlineEditors = const <EditorPresence>[];
    CollabSessionManager? manager = _collabManager;
    if (manager == null) {
      final factory = deps.createCollabManager;
      if (factory != null) {
        manager = factory();
      } else {
        final socket = deps.socket;
        if (socket != null && deps.enableRealtime) {
          manager = CollabSessionManager(
            transport: GatewaySocketCollabTransport(socket),
            userId: deps.userId,
            displayName: deps.userName.isEmpty
                ? L10n.current.routeSelfName
                : deps.userName,
          );
        }
      }
      if (manager != null) {
        _collabManager = manager;
        manager.onDraftBoundExternal = _handleExternalDraftBound;
      }
    }
    if (manager == null) return;
    try {
      final handle = manager.attach(controller: controller);
      _collabHandle = handle;
      _onlineEditors = handle.session.onlineEditors;
      _editorsSub = handle.session.editorsChanged.listen((editors) {
        if (_disposed) return;
        _onlineEditors = editors;
        _notify();
      }, onError: (Object _, StackTrace _) {});
    } catch (_) {
      _collabHandle = null;
    }
  }

  void _handleExternalDraftBound(String draftUlid, String sessionId) {
    if (_disposed) return;
    final currentDraft = _draftController?.scope.draftUlid ?? _draftUlid;
    if (currentDraft != draftUlid) return;
    if (_sessionId != null) return;
    unawaited(_adoptBoundSession(sessionId));
  }

  Future<void> _adoptBoundSession(String sessionId) async {
    if (_disposed || _sessionId != null) return;
    final oldWorkModeKey = _workModeStorageKey();
    _sessionId = sessionId;
    _migrateArmedWorkModeStorage(oldWorkModeKey, _workModeStorageKey());
    _boundCreatedSessionId = sessionId;
    final draft = _draftController;
    if (draft != null && !draft.isDisposed) {
      try {
        await draft.migrateToSession(sessionId);
      } catch (_) {}
    }
    _acquireLease(sessionId, _activeAgentId);
    _resetSwarmForSession(sessionId);
    _bindSessionAccessWatcher();
    unawaited(
      _startInitialHistoryLoad(
        _activeAgentId,
        forceLoading: false,
        includeSessionMeta: false,
        hydrateAuxState: false,
      ),
    );
    _notify();
  }

  // ---------------------------------------------------------------------------
  // 附件自动上传闭环
  // ---------------------------------------------------------------------------

  void _attachUploads(ComposerDraftController controller) {
    if (!deps.enableAttachments) return;
    AttachmentUploadCoordinator? coordinator = _attachmentCoordinator;
    if (coordinator == null) {
      final factory = deps.createAttachmentCoordinator;
      if (factory != null) {
        coordinator = factory();
      } else {
        coordinator = AttachmentUploadCoordinator(
          api: GatewayAttachmentApi(
            baseUrl: deps.baseUrl,
            tokenProvider: deps.tokenProvider,
          ),
          config: const AttachmentUploadConfig(),
          maxConcurrentProvider:
              deps.qualityMaxConcurrent ??
              () => _runtimeQualityMaxConcurrent() ?? 3,
        );
      }
      _attachmentCoordinator = coordinator;
    }
    coordinator.attachComposerController(controller);
    _uploadStartedKeys.clear();
  }

  int? _runtimeQualityMaxConcurrent() {
    try {
      final dynamic runtime = deps.runtime;
      if (runtime == null) return null;
      final dynamic monitor = runtime.qualityMonitor;
      final dynamic policy = monitor.mediaPolicy;
      final dynamic value = policy.maxConcurrentDownloads;
      return value is int ? value : null;
    } catch (_) {
      return null;
    }
  }

  void _onDraftChanged() {
    final controller = _draftController;
    if (controller == null || _disposed) return;
    _scanPendingUploads(controller);
  }

  void _scanPendingUploads(ComposerDraftController controller) {
    final coordinator = _attachmentCoordinator;
    if (coordinator == null || controller.isDisposed || !controller.isLoaded) {
      return;
    }
    for (final attachment in controller.attachments) {
      if (attachment.uploadState != AttachmentUploadStates.localOnly) continue;
      if (attachment.isReadyForSend) continue;
      if (attachment.effectiveLocalRelPath.isEmpty) continue;
      final key = '${attachment.attId}|${attachment.effectiveLocalRelPath}';
      if (_uploadStartedKeys.contains(key)) continue;
      if (coordinator.isUploading(attachment.attId, hostId: deps.hostId)) {
        _uploadStartedKeys.add(key);
        continue;
      }
      _uploadStartedKeys.add(key);
      final mode = deps.isDirect
          ? AttachmentUploadMode.direct
          : AttachmentUploadMode.gateway;
      unawaited(
        coordinator
            .startUploadForComposerAttachment(
              controller: controller,
              attachment: attachment,
              mode: mode,
            )
            .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
    }
  }

  void updateLocalCursor(int base, int extent) {
    _collabHandle?.session.updateLocalCursor(base: base, extent: extent);
  }

  Future<void> retryUpload(String attId) async {
    final controller = _draftController;
    final coordinator = _attachmentCoordinator;
    if (controller == null || coordinator == null || controller.isDisposed) {
      return;
    }
    var exists = false;
    for (final attachment in controller.attachments) {
      if (attachment.attId == attId) {
        exists = true;
        break;
      }
    }
    if (!exists) return;
    coordinator.cancel(attId, hostId: deps.hostId);
    _uploadStartedKeys.removeWhere((key) => key.startsWith('$attId|'));
    try {
      await controller.retryAttachmentUpload(attId);
    } catch (_) {}
    if (_disposed || controller.isDisposed) return;
    _scanPendingUploads(controller);
  }

  // ---------------------------------------------------------------------------
  // 对话状态流与历史
  // ---------------------------------------------------------------------------

  void _handleSessionEvent(SessionEvent event) {
    if (_disposed) return;
    final sid = _sessionId;
    if (sid == null || event.sessionId != sid) return;
    if (event is SessionSnapshotEvent) {
      final agentId = event.agentId.isEmpty ? 'main' : event.agentId;
      var next = _statesByAgent[agentId] ?? const ConversationState();
      for (final entry in event.states.entries) {
        final type = entry.key.trim();
        final payload = entry.value;
        if (type.isEmpty || payload is! Map) continue;
        next = ConversationReducer.applyUpstreamFrame(
          next,
          type,
          Map<String, dynamic>.from(payload),
          agentId: agentId,
        );
      }
      next = ConversationReducer.applyUpstreamFrame(
        next,
        'turns',
        <String, dynamic>{'turns': event.turns, 'has_more': event.hasMore},
      );
      _statesByAgent[agentId] = next;
      if (agentId == _activeAgentId) _notify();
      if (agentId == _activeAgentId &&
          _initialHistoryStatus == SessionHistoryLoadStatus.loading) {
        _finishHistoryLoadReady();
      }
      return;
    }
    if (event is SessionStreamEvent) {
      final payload = event.payload;
      final type = payload['type'];
      if (type is! String || type.isEmpty) return;
      final eventAgent = event.agentId.trim();
      final payloadAgent = payload['agent_id'];
      final agentId = eventAgent.isNotEmpty
          ? eventAgent
          : (payloadAgent is String && payloadAgent.isNotEmpty
                ? payloadAgent
                : _activeAgentId);
      final current = _statesByAgent[agentId] ?? const ConversationState();
      final next = ConversationReducer.applyUpstreamFrame(
        current,
        type,
        payload,
        agentId: agentId,
      );
      if (!identical(next, current)) {
        _statesByAgent[agentId] = next;
        if (agentId == _activeAgentId) _notify();
      }
      final turnEnded =
          type == 'turn.ended' ||
          (type == 'turn' && _turnFrameIsEnded(payload));
      if (turnEnded && agentId == _activeAgentId) {
        _scheduleExternalReconcile(agentId);
      }
    }
  }

  bool _turnFrameIsEnded(Map<String, dynamic> payload) {
    if (payload['status'] == 'ended') return true;
    final rawTurn = payload['turn'];
    return rawTurn is Map && rawTurn['status'] == 'ended';
  }

  void _scheduleExternalReconcile(String agentId) {
    if (_disposed || !deps.enableNetworkIO || _sessionId == null) return;
    _externalReconcileTimer?.cancel();
    _externalReconcileTimer = Timer(deps.externalReconcileDelay, () {
      _externalReconcileTimer = null;
      if (_disposed) return;
      unawaited(_reconcileTurnsSilently(agentId));
    });
  }

  /// 外部轮次结束后的静默增量对账：复用历史页 REST 合并逻辑，
  /// 不显示全屏骨架、不清空已有乐观气泡与草稿。
  Future<void> _reconcileTurnsSilently(String agentId) async {
    final sid = _sessionId;
    if (sid == null || _disposed) return;
    try {
      final _TurnsPage page;
      final loader = deps.loadTurns;
      if (loader != null) {
        page = _TurnsPage(await loader(sid, agentId), false);
      } else {
        page = await _fetchTurnsPage(sid, agentId);
      }
      if (_disposed) return;
      _applyTurnsForAgent(agentId, page.turns, hasMore: page.hasMore);
    } catch (_) {
      // 弱网丢帧兜底失败静默忽略，下次事件继续自愈。
    }
  }

  List<Map<String, dynamic>> _extractTurns(Object? data) {
    if (data is List) {
      return <Map<String, dynamic>>[
        for (final entry in data)
          if (entry is Map) Map<String, dynamic>.from(entry),
      ];
    }
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final raw = map['turns'] ?? map['items'];
      if (raw is List) {
        return <Map<String, dynamic>>[
          for (final entry in raw)
            if (entry is Map) Map<String, dynamic>.from(entry),
        ];
      }
      final nested = map['data'];
      if (nested != null) return _extractTurns(nested);
    }
    return const <Map<String, dynamic>>[];
  }

  Future<List<Map<String, dynamic>>> _fetchTurnsRaw(
    String sessionId,
    String agentId,
  ) async {
    final response = await deps.apiClient.get(
      '/api/v1/sessions/$sessionId/agents/$agentId/turns',
      queryParameters: const <String, dynamic>{'page_size': 200},
    );
    return _extractTurns(response.data);
  }

  Future<_TurnsPage> _fetchTurnsPage(String sessionId, String agentId) async {
    return _fetchTurnsPageQuery(sessionId, agentId, null, 200);
  }

  Future<_TurnsPage> _fetchTurnsPageQuery(
    String sessionId,
    String agentId,
    int? beforeOrdinal,
    int pageSize,
  ) async {
    final response = await deps.apiClient.get(
      '/api/v1/sessions/$sessionId/agents/$agentId/turns',
      queryParameters: <String, dynamic>{
        'page_size': pageSize,
        'before_ordinal': ?beforeOrdinal,
      },
    );
    final data = response.data;
    bool? hasMore;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final raw = map['has_more'] ?? map['hasMore'];
      if (raw is bool) hasMore = raw;
      if (hasMore == null) {
        final nested = map['data'];
        if (nested is Map) {
          final inner = Map<String, dynamic>.from(nested);
          final innerRaw = inner['has_more'] ?? inner['hasMore'];
          if (innerRaw is bool) hasMore = innerRaw;
        }
      }
    }
    return _TurnsPage(_extractTurns(data), hasMore ?? false);
  }

  Future<void> _startInitialHistoryLoad(
    String agentId, {
    bool forceLoading = false,
    bool includeSessionMeta = true,
    bool hydrateAuxState = true,
  }) async {
    final sid = _sessionId;
    if (sid == null || _disposed) return;
    final seq = ++_historyLoadSeq;
    _historyLoadTimeoutTimer?.cancel();
    _historyLoadTimeoutTimer = null;
    _restHistoryError = null;
    _initialHistoryNeedsLogin = false;
    final shouldShowLoading =
        forceLoading ||
        (_initialHistoryStatus == SessionHistoryLoadStatus.error &&
            agentId == _activeAgentId);
    if (shouldShowLoading) {
      _initialHistoryStatus = SessionHistoryLoadStatus.loading;
      _initialHistoryError = null;
    }
    if (_initialHistoryStatus == SessionHistoryLoadStatus.loading) {
      _historyLoadTimeoutTimer = Timer(deps.historyLoadTimeout, () {
        _handleHistoryLoadTimeout(seq, agentId);
      });
    }
    _notify();
    if (deps.isGateway && deps.enableRealtime) {
      final engine = deps.syncEngine;
      if (engine != null) {
        try {
          engine.leaseManager.forceResync(sid, agentId: agentId);
        } catch (_) {}
      }
    }
    final metaFuture = includeSessionMeta
        ? _fetchSessionMeta(sid, agentId)
        : Future<void>.value();
    if (hydrateAuxState) {
      unawaited(_hydrateContextAndQueue(sid, agentId, seq));
    }
    await _completeHistoryLoadFromRest(sid, agentId, seq);
    await metaFuture;
  }

  Future<void> _completeHistoryLoadFromRest(
    String sid,
    String agentId,
    int seq,
  ) async {
    try {
      final _TurnsPage page;
      final loader = deps.loadTurns;
      if (loader != null) {
        page = _TurnsPage(await loader(sid, agentId), false);
      } else {
        page = await _fetchTurnsPage(sid, agentId);
      }
      if (_disposed || seq != _historyLoadSeq) return;
      _applyTurnsForAgent(agentId, page.turns, hasMore: page.hasMore);
      if (agentId == _activeAgentId &&
          _initialHistoryStatus == SessionHistoryLoadStatus.loading) {
        _finishHistoryLoadReady();
      }
    } catch (error) {
      if (_disposed || seq != _historyLoadSeq) return;
      _restHistoryError = error;
      if (agentId == _activeAgentId &&
          _initialHistoryStatus == SessionHistoryLoadStatus.loading &&
          _isAuthError(error)) {
        _finishHistoryLoadError(
          L10n.current.sessionLoadAuthExpired,
          needsLogin: true,
        );
      }
      // 404/405（旧 Gateway 未代理 turns 路由）等错误不立即失败，等待 WS 快照或超时。
    }
  }

  void _handleHistoryLoadTimeout(int seq, String agentId) {
    if (_disposed || seq != _historyLoadSeq) return;
    _historyLoadTimeoutTimer = null;
    if (agentId != _activeAgentId) return;
    if (_initialHistoryStatus != SessionHistoryLoadStatus.loading) return;
    final current = _statesByAgent[agentId] ?? const ConversationState();
    if (current.turns.isNotEmpty || current.optimistic.isNotEmpty) {
      _finishHistoryLoadReady();
      return;
    }
    if (_isAuthError(_restHistoryError)) {
      _finishHistoryLoadError(
        L10n.current.sessionLoadAuthExpired,
        needsLogin: true,
      );
    } else {
      _finishHistoryLoadError(L10n.current.sessionLoadTimeout);
    }
  }

  void _finishHistoryLoadReady() {
    _historyLoadTimeoutTimer?.cancel();
    _historyLoadTimeoutTimer = null;
    _initialHistoryStatus = SessionHistoryLoadStatus.ready;
    _initialHistoryError = null;
    _initialHistoryNeedsLogin = false;
    _notify();
  }

  void _finishHistoryLoadError(String message, {bool needsLogin = false}) {
    _historyLoadTimeoutTimer?.cancel();
    _historyLoadTimeoutTimer = null;
    _initialHistoryStatus = SessionHistoryLoadStatus.error;
    _initialHistoryError = message;
    _initialHistoryNeedsLogin = needsLogin;
    _notify();
  }

  bool _isAuthError(Object? error) {
    if (error is! GatewayApiException) return false;
    if (error.httpStatus == 401) return true;
    if (error.kind == ApiErrorKind.unauthorized) return true;
    if (error.code == 401) return true;
    return error.code >= 40100 && error.code < 40200;
  }

  Future<void> _fetchSessionMeta(String sessionId, String agentId) async {
    if (!deps.isGateway) return;
    try {
      final response = await deps.apiClient.get('/api/v1/sessions/$sessionId');
      if (_disposed || _sessionId != sessionId) return;
      final data = response.dataMap;
      if (data == null) return;
      final rawSession = data['session'];
      final session = rawSession is Map
          ? Map<String, dynamic>.from(rawSession)
          : Map<String, dynamic>.from(data);
      final model = _extractSessionMetaString(session, const <String>[
        'model',
        'model_id',
        'modelId',
      ]);
      final thinking = _extractSessionMetaString(session, const <String>[
        'thinking',
        'thinking_level',
      ]);
      final permission = _extractSessionMetaString(session, const <String>[
        'permission_mode',
        'permissionMode',
      ]);
      if (model.isEmpty && thinking.isEmpty && permission.isEmpty) return;
      final current = _statesByAgent[agentId] ?? const ConversationState();
      final nextModel =
          (current.model == null || current.model!.trim().isEmpty) &&
              model.isNotEmpty
          ? model
          : current.model;
      final nextThinking =
          (current.thinking == null || current.thinking!.trim().isEmpty) &&
              thinking.isNotEmpty
          ? thinking
          : current.thinking;
      final nextPermission =
          (current.permissionMode == null ||
                  current.permissionMode!.trim().isEmpty) &&
              permission.isNotEmpty
          ? permission
          : current.permissionMode;
      if (nextModel == current.model &&
          nextThinking == current.thinking &&
          nextPermission == current.permissionMode) {
        return;
      }
      _statesByAgent[agentId] = current.copyWith(
        model: nextModel,
        thinking: nextThinking,
        permissionMode: nextPermission,
      );
      if (agentId == _activeAgentId) _notify();
    } catch (_) {
      // 会话详情兜底失败不影响主加载流程。
    }
  }

  String _extractSessionMetaString(
    Map<String, dynamic> session,
    List<String> keys,
  ) {
    final candidates = <Map<String, dynamic>>[session];
    for (final containerKey in const <String>[
      'agent_config',
      'agentConfig',
      'agent',
      'profile',
      'meta',
      'metadata',
      'state',
    ]) {
      final raw = session[containerKey];
      if (raw is Map) candidates.add(Map<String, dynamic>.from(raw));
    }
    for (final map in candidates) {
      for (final key in keys) {
        final raw = map[key];
        if (raw is String) {
          final trimmed = raw.trim();
          if (trimmed.isNotEmpty) return trimmed;
        }
      }
    }
    return '';
  }

  void _applyTurnsForAgent(
    String agentId,
    List<Map<String, dynamic>> turns, {
    bool hasMore = false,
  }) {
    if (_disposed) return;
    final current = _statesByAgent[agentId] ?? const ConversationState();
    final next = ConversationReducer.applyUpstreamFrame(
      current,
      'turns',
      <String, dynamic>{'turns': turns, 'has_more': hasMore},
    );
    _statesByAgent[agentId] = next;
    if (agentId == _activeAgentId) _notify();
  }

  Future<void> refreshHistory({bool showFullLoading = false}) async {
    final sid = _sessionId;
    if (sid == null) return;
    await _startInitialHistoryLoad(
      _activeAgentId,
      forceLoading: showFullLoading,
    );
  }

  bool _loadingOlderRequest = false;

  Future<void> loadOlderHistory() async {
    final sid = _sessionId;
    if (sid == null || _disposed || _loadingOlderRequest) return;
    final agentId = _activeAgentId;
    final current = _statesByAgent[agentId] ?? const ConversationState();
    if (!current.hasMoreHistory ||
        current.isLoadingOlder ||
        current.turns.isEmpty) {
      return;
    }
    var minOrdinal = current.turns.first.ordinal;
    for (final turn in current.turns) {
      if (turn.ordinal < minOrdinal) minOrdinal = turn.ordinal;
    }
    if (minOrdinal <= 0) {
      final next = current.copyWith(hasMoreHistory: false);
      _statesByAgent[agentId] = next;
      if (agentId == _activeAgentId) _notify();
      return;
    }
    _loadingOlderRequest = true;
    _setOlderLoadingState(agentId, current, loading: true, clearError: true);
    try {
      final loader = deps.loadTurnsPage;
      final _TurnsPage page;
      if (loader != null) {
        final result = await loader(sid, agentId, minOrdinal, 50);
        page = _TurnsPage(result.turns, result.hasMore);
      } else {
        page = await _fetchTurnsPageQuery(sid, agentId, minOrdinal, 50);
      }
      if (_disposed) return;
      final latest = _statesByAgent[agentId] ?? current;
      final older = <ChatTurn>[
        for (final raw in page.turns) ChatTurn.fromJson(raw),
      ];
      final next = ConversationReducer.prependOlderPage(
        latest,
        older,
        page.hasMore,
      );
      _statesByAgent[agentId] = next;
      if (agentId == _activeAgentId) _notify();
    } catch (_) {
      if (_disposed) return;
      final latest = _statesByAgent[agentId] ?? current;
      _statesByAgent[agentId] = ConversationReducer.setHistoryError(
        latest,
        L10n.current.chatLoadOlderFailedReason,
      );
      if (agentId == _activeAgentId) _notify();
    } finally {
      _loadingOlderRequest = false;
    }
  }

  void _setOlderLoadingState(
    String agentId,
    ConversationState current, {
    required bool loading,
    bool clearError = false,
  }) {
    var next = ConversationReducer.setLoadingOlder(current, loading);
    if (clearError && next.historyError != null) {
      next = ConversationReducer.setHistoryError(next, null);
    }
    _statesByAgent[agentId] = next;
    if (agentId == _activeAgentId) _notify();
  }

  Future<void> retryInitialHistory() async {
    if (_disposed) return;
    final sid = _sessionId;
    if (sid == null) return;
    if (_sessionId != null && deps.isGateway && deps.enableRealtime) {
      _acquireLease(sid, _activeAgentId);
    }
    unawaited(_startInitialHistoryLoad(_activeAgentId, forceLoading: true));
  }

  Future<List<Map<String, dynamic>>> loadContextItems() async {
    final sid = _sessionId;
    if (sid == null) return const <Map<String, dynamic>>[];
    try {
      final response = await deps.apiClient.get(
        '/api/v1/sessions/$sid/context/items',
      );
      final data = response.data;
      if (data is List) return _extractTurns(data);
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final raw = map['items'] ?? map['context_items'] ?? map['data'];
        if (raw is List) return _extractTurns(raw);
      }
    } catch (_) {
      // 忽略上下文条目加载失败。
    }
    return const <Map<String, dynamic>>[];
  }

  // ---------------------------------------------------------------------------
  // 会话写锁（session_access）与接管
  // ---------------------------------------------------------------------------

  void _bindSessionAccessWatcher() {
    _cancelSessionAccessTimers();
    final sid = _sessionId;
    if (sid == null || _disposed || !deps.enableNetworkIO) return;
    final delay = deps.sessionAccessInitialDelay;
    if (delay <= Duration.zero) {
      unawaited(refreshSessionAccess());
    } else {
      _sessionAccessInitialTimer = Timer(delay, () {
        _sessionAccessInitialTimer = null;
        if (_disposed || _sessionId == null) return;
        unawaited(refreshSessionAccess());
      });
    }
    final interval = deps.sessionAccessPollInterval;
    if (interval > Duration.zero) {
      _sessionAccessPollTimer = Timer.periodic(interval, (_) {
        if (_disposed || _sessionId == null) return;
        unawaited(refreshSessionAccess());
      });
    }
  }

  void _cancelSessionAccessTimers() {
    _sessionAccessInitialTimer?.cancel();
    _sessionAccessInitialTimer = null;
    _sessionAccessPollTimer?.cancel();
    _sessionAccessPollTimer = null;
  }

  Future<void> refreshSessionAccess({bool force = false}) {
    final sid = _sessionId;
    if (_disposed || sid == null || !deps.enableNetworkIO) {
      return Future<void>.value();
    }
    final inFlight = _sessionAccessFuture;
    if (inFlight != null) {
      if (!force) return inFlight;
      return inFlight
          .then<void>((_) {}, onError: (Object _, StackTrace _) {})
          .then<void>((_) async {
            if (_disposed || _sessionId != sid) return;
            await refreshSessionAccess();
          });
    }
    final future = _doRefreshSessionAccess(sid);
    _sessionAccessFuture = future;
    return future.whenComplete(() {
      if (identical(_sessionAccessFuture, future)) {
        _sessionAccessFuture = null;
      }
    });
  }

  Future<void> _doRefreshSessionAccess(String sid) async {
    if (!_sessionAccessChecking) {
      _sessionAccessChecking = true;
      _notify();
    }
    try {
      final response = await deps.apiClient.get(
        '/api/v1/sessions/${Uri.encodeComponent(sid)}',
      );
      if (_disposed || _sessionId != sid) return;
      final data = response.dataMap;
      if (data == null) return;
      final Map<String, dynamic> sessionMap;
      final rawSession = data['session'];
      if (rawSession is Map) {
        sessionMap = Map<String, dynamic>.from(rawSession);
      } else {
        sessionMap = data;
      }
      final rawAccess = sessionMap['session_access'];
      if (rawAccess is! Map) {
        _applySessionAccess(writable: true, holderName: null, raw: null);
        return;
      }
      final access = Map<String, dynamic>.from(rawAccess);
      final writableRaw = access['writable'];
      final writable = writableRaw is bool ? writableRaw : true;
      Map<String, dynamic>? holder;
      final rawHolder = access['holder'];
      if (rawHolder is Map) {
        holder = Map<String, dynamic>.from(rawHolder);
      }
      final holderName = writable ? null : _friendlyHolderName(holder);
      _applySessionAccess(
        writable: writable,
        holderName: holderName,
        raw: access,
      );
    } catch (_) {
      // 旧版服务端（404）或网络错误：静默保留旧状态。
    } finally {
      if (_sessionAccessChecking) {
        _sessionAccessChecking = false;
        _notify();
      }
    }
  }

  void _applySessionAccess({
    required bool writable,
    required String? holderName,
    required Map<String, dynamic>? raw,
  }) {
    final nextHolder = writable ? null : holderName;
    final changed =
        _sessionWritable != writable || _sessionLockHolderName != nextHolder;
    _sessionWritable = writable;
    _sessionLockHolderName = nextHolder;
    _sessionAccessRaw = raw;
    if (changed) _notify();
  }

  String _readTrimmedString(Object? value) {
    if (value is! String) return '';
    return value.trim();
  }

  String? _friendlyHolderName(Map<String, dynamic>? holder) {
    if (holder == null) return L10n.current.sessionLockHolderOther;
    final display = _readTrimmedString(holder['client_display_name']);
    final identity = _readTrimmedString(holder['client_identity']);
    final candidate = display.isNotEmpty ? display : identity;
    if (candidate.isEmpty) return L10n.current.sessionLockHolderOther;
    if (_looksLikeTerminalClient(candidate)) {
      return L10n.current.sessionLockHolderTerminal;
    }
    return candidate;
  }

  bool _looksLikeTerminalClient(String value) {
    final lower = value.toLowerCase().trim();
    if (lower.isEmpty) return false;
    const exact = <String>{
      'cli',
      'tui',
      'kimi-tui',
      'kimi tui',
      'kimi-cli',
      'kimi cli',
      'terminal',
      'kimi-code',
      'kimi code',
    };
    if (exact.contains(lower)) return true;
    return lower.contains('kimi-tui') ||
        lower.contains('kimi tui') ||
        lower.contains('kimi-cli') ||
        lower.contains('terminal');
  }

  Future<bool> requestTakeover({String mode = 'graceful'}) {
    const validModes = <String>{'graceful', 'cancel', 'kill_background'};
    if (!validModes.contains(mode)) {
      _lastTakeoverOutcome = const SessionTakeoverOutcome(status: 'invalid');
      _notify();
      return Future<bool>.value(false);
    }
    final existing = _takeoverFuture;
    if (existing != null) return existing;
    final sid = _sessionId;
    if (_disposed || sid == null || !deps.enableNetworkIO) {
      _lastTakeoverOutcome = const SessionTakeoverOutcome(
        status: 'unavailable',
      );
      _notify();
      return Future<bool>.value(false);
    }
    final future = _doRequestTakeover(sid, mode);
    _takeoverFuture = future;
    _notify();
    return future.whenComplete(() {
      if (identical(_takeoverFuture, future)) {
        _takeoverFuture = null;
      }
      _notify();
    });
  }

  Future<bool> _doRequestTakeover(String sid, String mode) async {
    final requestId = Ulid().toString();
    try {
      final response = await deps.apiClient.post(
        '/api/v1/sessions/${Uri.encodeComponent(sid)}:takeover',
        data: <String, dynamic>{'mode': mode, 'request_id': requestId},
        headers: <String, String>{'Idempotency-Key': requestId},
      );
      final data = response.dataMap ?? const <String, dynamic>{};
      final statusRaw = data['status'];
      final status = statusRaw is String && statusRaw.trim().isNotEmpty
          ? statusRaw.trim()
          : 'unknown';
      final takenOver = data['taken_over'] == true;
      final succeeded =
          status == 'accepted' || status == 'already_writable' || takenOver;
      if (succeeded) {
        _lastTakeoverOutcome = SessionTakeoverOutcome(
          status: status == 'unknown' ? 'accepted' : status,
        );
        await refreshSessionAccess(force: true);
        if (!_disposed) _notify();
        return true;
      }
      String? holderLabel;
      final rawHolder = data['holder'];
      if (rawHolder is Map) {
        holderLabel = _friendlyHolderName(Map<String, dynamic>.from(rawHolder));
      }
      final reason = _readTrimmedString(
        data['reason'] ?? data['message'] ?? data['msg'],
      );
      _lastTakeoverOutcome = SessionTakeoverOutcome(
        status: status,
        reason: reason.isEmpty ? null : reason,
        holderLabel: holderLabel,
      );
      return false;
    } on GatewayApiException catch (error) {
      _lastTakeoverOutcome = SessionTakeoverOutcome(
        status: _takeoverStatusFromError(error),
        reason: error.msg.trim().isEmpty ? null : error.msg.trim(),
      );
      return false;
    } catch (error) {
      _lastTakeoverOutcome = SessionTakeoverOutcome(
        status: 'error',
        reason: _describeError(error),
      );
      return false;
    }
  }

  String _takeoverStatusFromError(GatewayApiException error) {
    if (error.code == 42001 ||
        error.httpStatus == 409 ||
        error.reason == 'LOCKED' ||
        error.reason == 'MUTATION_LOCKED') {
      return 'declined';
    }
    if (error.kind == ApiErrorKind.timeout) return 'timeout';
    if (error.kind == ApiErrorKind.cancelled) return 'cancelled';
    return 'error';
  }

  // ---------------------------------------------------------------------------
  // Swarm 与队列
  // ---------------------------------------------------------------------------

  void _onSwarmControllerChanged() {
    if (_disposed) return;
    notifyListeners();
  }

  void _attachSwarmController(SwarmController? controller) {
    controller?.addListener(_onSwarmControllerChanged);
  }

  void _detachSwarmController(SwarmController? controller) {
    controller?.removeListener(_onSwarmControllerChanged);
  }

  void _replaceSwarmController(SwarmController? next) {
    final previous = _swarmController;
    if (identical(previous, next)) return;
    _detachSwarmController(previous);
    _swarmController = next;
    _attachSwarmController(next);
  }

  void _setupSwarm() {
    final factory = deps.createSwarmController;
    if (factory != null) {
      _replaceSwarmController(factory());
      return;
    }
    final sid = _sessionId;
    if (sid == null) return;
    _resetSwarmForSession(sid);
  }

  void _resetSwarmForSession(String sessionId) {
    final previous = _swarmController;
    _replaceSwarmController(null);
    previous?.dispose();
    _rpcBus?.dispose();
    _rpcBus = null;
    final factory = deps.createSwarmController;
    if (factory != null) {
      _replaceSwarmController(factory());
      return;
    }
    final socket = deps.socket;
    final engine = deps.syncEngine;
    if (socket != null && engine != null && deps.enableRealtime) {
      final bus = WsRpcBus(transport: socket);
      _rpcBus = bus;
      final controller = SwarmController(
        sessionId: sessionId,
        agentId: _activeAgentId,
        upstreamEvents: swarmEventsForSession(engine.eventBus, sessionId),
        taskCommand: bus.taskCommand,
        initialLoader: () async {
          try {
            final data = await bus.taskCommand('task.list', {
              'session_id': sessionId,
            });
            final raw = data['tasks'] ?? data['items'] ?? const <dynamic>[];
            return SwarmTaskItem.fromTaskListFrame(<String, dynamic>{
              'type': 'task.list',
              'tasks': raw,
            });
          } catch (_) {
            return const <SwarmTaskItem>[];
          }
        },
        childTurnsLoader: (childId) => _fetchTurnsRaw(sessionId, childId),
        cancelChildAgent: (sid, childId) async {
          try {
            final response = await deps.apiClient.post(
              '/api/v1/sessions/$sid:cancel',
              data: <String, dynamic>{
                'agent_id': childId,
                'include_background': true,
              },
            );
            return response.dataMap?['cancelled'] == true;
          } on GatewayApiException catch (error) {
            if (error.code == 40904 || error.code == 40406) return true;
            return false;
          } catch (_) {
            return false;
          }
        },
      );
      _replaceSwarmController(controller);
      unawaited(controller.loadInitial());
      return;
    }
    _replaceSwarmController(
      SwarmController(
        sessionId: sessionId,
        agentId: _activeAgentId,
        upstreamEvents: const Stream<Map<String, dynamic>>.empty(),
        taskCommand: (type, payload) async => const <String, dynamic>{},
      ),
    );
  }

  ScopedComposerConfigStore? _scopedStore;
  Map<ComposerConfigScope, String?> _scopedModel = _emptyScopedStringMap();
  Map<ComposerConfigScope, String?> _scopedThinking = _emptyScopedStringMap();
  Map<ComposerConfigScope, String?> _scopedPermission = _emptyScopedStringMap();
  String? _scopedContextKey;
  int _scopedLoadSeq = 0;
  bool _scopedLoadedOnce = false;
  String? _armedWorkMode;
  int _armedWorkModeEpoch = 0;
  SettingsRepository? _workModeSettingsRepo;
  final Map<String, int> _scopedFieldEpoch = <String, int>{
    'model': 0,
    'thinking': 0,
    'permission': 0,
  };

  static Map<ComposerConfigScope, String?> _emptyScopedStringMap() => {
    for (final s in ComposerConfigScope.values) s: null,
  };

  bool get scopedConfigLoaded => _scopedLoadedOnce;

  String? get scopedDefaultModel =>
      resolveScopedValueFor(ComposerConfigScope.session, _scopedModel).value;
  String? get scopedDefaultThinking =>
      resolveScopedValueFor(ComposerConfigScope.session, _scopedThinking).value;
  String? get scopedDefaultPermission => resolveScopedValueFor(
    ComposerConfigScope.session,
    _scopedPermission,
  ).value;

  Map<ComposerConfigScope, String?> get scopedModelMap => _scopedModel;
  Map<ComposerConfigScope, String?> get scopedThinkingMap => _scopedThinking;
  Map<ComposerConfigScope, String?> get scopedPermissionMap =>
      _scopedPermission;

  Map<String, String?> get scopedModelValues => {
    for (final e in _scopedModel.entries) e.key.name: e.value,
  };
  Map<String, ComposerConfigScope?> get modelScopeInheritedFrom => {
    for (final s in ComposerConfigScope.values)
      s.name: resolveScopedValueFor(s, _scopedModel).source,
  };
  Set<String> get modelScopeHasOverride => {
    for (final e in _scopedModel.entries)
      if (e.value != null && e.value!.trim().isNotEmpty) e.key.name,
  };

  String? get armedWorkMode => _armedWorkMode;

  String _workModeStorageKey({String? sessionId}) {
    final sid = sessionId ?? _sessionId;
    final scopePart = (sid != null && sid.isNotEmpty)
        ? sid
        : 'draft:${_draftController?.scope.draftUlid ?? _draftUlid ?? ''}';
    return 'composer_work_mode.v1.${deps.hostId}.$scopePart';
  }

  void _loadArmedWorkModeFromSettings() {
    final expectedKey = _workModeStorageKey();
    final epochAtLoad = _armedWorkModeEpoch;
    final repo = _workModeSettingsRepo ??= SettingsRepository(deps.db);
    repo
        .getSetting(key: expectedKey, ownerUserKey: deps.ownerUserKey)
        .then((value) {
          if (_disposed) return;
          if (_workModeStorageKey() != expectedKey) return;
          if (_armedWorkModeEpoch != epochAtLoad) return;
          final normalized = (value == 'goal' || value == 'plan')
              ? value
              : null;
          if (_armedWorkMode == normalized) return;
          _armedWorkMode = normalized;
          _notify();
        })
        .catchError((Object _) {});
  }

  void _persistArmedWorkMode(String? mode, {String? storageKey}) {
    final key = storageKey ?? _workModeStorageKey();
    final repo = _workModeSettingsRepo ??= SettingsRepository(deps.db);
    final Future<void> op;
    if (mode == null) {
      op = repo.deleteSetting(key: key, ownerUserKey: deps.ownerUserKey);
    } else {
      op = repo.upsertSetting(
        key: key,
        ownerUserKey: deps.ownerUserKey,
        value: mode,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    }
    op.catchError((Object _) {});
  }

  void setArmedWorkMode(String? mode) {
    final normalized = (mode == 'goal' || mode == 'plan') ? mode : null;
    if (_armedWorkMode == normalized) return;
    _armedWorkModeEpoch++;
    _armedWorkMode = normalized;
    _persistArmedWorkMode(normalized);
    if (normalized == 'goal' && state.planMode) {
      final sid = _sessionId;
      if (sid != null) {
        unawaited(
          deps.commandPort
              .setAgentConfig(
                sessionId: sid,
                agentId: _activeAgentId,
                patch: const AgentConfigPatch(planMode: false),
              )
              .then<void>((_) {}, onError: (Object _) {}),
        );
      }
      _patchState(activeAgentId, state.copyWith(planMode: false));
    }
    _notify();
  }

  void _migrateArmedWorkModeStorage(String oldKey, String newKey) {
    if (oldKey == newKey || _armedWorkMode == null) return;
    _persistArmedWorkMode(_armedWorkMode, storageKey: newKey);
    final repo = _workModeSettingsRepo ??= SettingsRepository(deps.db);
    repo
        .deleteSetting(key: oldKey, ownerUserKey: deps.ownerUserKey)
        .catchError((Object _) {});
  }

  /// 选择官方内联工作模式（`goal` / `plan`）；返回非空字符串为拒绝提示。
  Future<String?> selectWorkMode(String mode) async {
    if (_disposed) return L10n.current.routePageClosed;
    if (mode == 'goal') {
      if (_armedWorkMode == 'goal') return null;
      final goal = state.goal;
      final status = (goal?['status'] ?? '').toString().trim();
      const finishedStatuses = <String>{
        'completed',
        'done',
        'complete',
        'cancelled',
        'canceled',
      };
      if (goal != null &&
          (goal['objective'] != null || status.isNotEmpty) &&
          !finishedStatuses.contains(status)) {
        return L10n.current.compGoalAlreadyActive;
      }
      setArmedWorkMode('goal');
      return null;
    }
    if (mode == 'plan') {
      if (_armedWorkMode == 'plan') return null;
      if (state.planMode) return L10n.current.compPlanAlreadyActive;
      setArmedWorkMode('plan');
      return null;
    }
    return null;
  }

  /// 工作模式发送：`goal` 直接创建目标；`plan` 先原子提交 plan_mode 再发送输入内容。
  Future<ComposerSubmitResult> submitArmedWorkMode(
    String mode,
    ComposerSubmitRequest request,
  ) async {
    if (_disposed) {
      return ComposerSubmitResult.failure(L10n.current.routePageClosed);
    }
    final text = request.displayText.trim();
    if (text.isEmpty) {
      return ComposerSubmitResult.failure(L10n.current.routeGoalEmpty);
    }
    final String sid;
    try {
      sid = await _ensureSessionCreated(request);
    } catch (error) {
      return ComposerSubmitResult.failure(_describeError(error));
    }
    if (_disposed) {
      return ComposerSubmitResult.failure(L10n.current.routePageClosed);
    }
    try {
      if (mode == 'goal') {
        await _setAgentConfigAtomic(
          sid,
          AgentConfigPatch(
            goalObjective: text,
            planMode: false,
            towerMode: false,
          ),
          fieldTargets: <String, dynamic>{
            'goal_objective': text,
            'plan_mode': false,
            'tower_mode': false,
          },
        );
        _patchState(
          activeAgentId,
          state.copyWith(planMode: false, towerMode: false),
        );
        setArmedWorkMode(null);
        return ComposerSubmitResult.success();
      }
      if (mode == 'plan') {
        await _setAgentConfigAtomic(
          sid,
          const AgentConfigPatch(planMode: true, towerMode: false),
          fieldTargets: <String, dynamic>{
            'plan_mode': true,
            'tower_mode': false,
          },
        );
        _patchState(
          activeAgentId,
          state.copyWith(planMode: true, towerMode: false),
        );
        setArmedWorkMode(null);
        return await submitPrompt(request);
      }
      return ComposerSubmitResult.failure(L10n.current.routeUnsupportedCommand);
    } catch (error) {
      return ComposerSubmitResult.failure(_describeError(error));
    }
  }

  /// 拉取 `context/summary` 分组构成与占用，供上下文详情面板实时刷新。
  Future<ContextUsage> loadContextSummary() async {
    final sid = _sessionId;
    if (sid == null) {
      return ContextUsage.fromWsContext(<String, dynamic>{
        'context_tokens': state.contextTokens ?? 0,
        'max_context_tokens': state.maxContextTokens ?? 0,
      });
    }
    final response = await deps.apiClient.get(
      '/api/v1/sessions/$sid/context/summary',
      queryParameters: <String, dynamic>{'agent_id': _activeAgentId},
    );
    final raw = response.dataMap ?? response.data;
    if (raw is! Map) {
      throw StateError('context summary unavailable');
    }
    final map = Map<String, dynamic>.from(raw);
    if (map['tokens'] is! Map && map['context_tokens'] == null) {
      throw StateError('context summary malformed');
    }
    final usage = ContextUsage.fromSummaryJson(
      map,
      maxContextTokens: state.maxContextTokens,
    );
    if (!_disposed && _sessionId == sid) {
      _patchState(
        _activeAgentId,
        state.copyWith(
          contextTokens: usage.usedTokens,
          maxContextTokens: usage.maxTokens > 0
              ? usage.maxTokens
              : state.maxContextTokens,
        ),
      );
    }
    return usage;
  }

  void ensureScopedComposerConfigLoaded() {
    if (_disposed) return;
    final sid = _sessionId;
    final draftKey = _draftController?.scope.draftUlid ?? _draftUlid ?? '';
    final key =
        '${sid ?? 'draft:$draftKey'}|$_workspaceId|${deps.ownerUserKey}';
    if (key == _scopedContextKey) return;
    _scopedContextKey = key;
    _loadArmedWorkModeFromSettings();
    _scopedLoadedOnce = false;
    final store = _scopedStore ??= ScopedComposerConfigStore(
      deps.db,
      ownerUserKey: deps.ownerUserKey,
    );
    final seq = ++_scopedLoadSeq;
    final epochs = <String, int>{..._scopedFieldEpoch};
    final hostId = deps.hostId;
    final ws = _workspaceId;
    Future.wait(<Future<Map<ComposerConfigScope, String?>>>[
          store.loadField(
            field: 'model',
            hostId: hostId,
            workspaceId: ws,
            sessionId: sid,
          ),
          store.loadField(
            field: 'thinking',
            hostId: hostId,
            workspaceId: ws,
            sessionId: sid,
          ),
          store.loadField(
            field: 'permission',
            hostId: hostId,
            workspaceId: ws,
            sessionId: sid,
          ),
        ])
        .then((results) {
          if (_disposed || seq != _scopedLoadSeq) return;
          if (_scopedFieldEpoch['model'] == epochs['model']) {
            _scopedModel = results[0];
          }
          if (_scopedFieldEpoch['thinking'] == epochs['thinking']) {
            _scopedThinking = results[1];
          }
          if (_scopedFieldEpoch['permission'] == epochs['permission']) {
            _scopedPermission = results[2];
          }
          _scopedLoadedOnce = true;
          _notify();
        })
        .catchError((Object _) {});
  }

  Future<void> setScopedModelThinking({
    required ComposerConfigScope scope,
    required String modelId,
    required String thinking,
  }) async {
    final store = _scopedStore ??= ScopedComposerConfigStore(
      deps.db,
      ownerUserKey: deps.ownerUserKey,
    );
    final modelWrites = computeScopeCascadeWrites(
      changedScope: scope,
      value: modelId,
      currentValues: _scopedModel,
    );
    final thinkingWrites = computeScopeCascadeWrites(
      changedScope: scope,
      value: thinking,
      currentValues: _scopedThinking,
    );
    _scopedFieldEpoch['model'] = (_scopedFieldEpoch['model'] ?? 0) + 1;
    _scopedFieldEpoch['thinking'] = (_scopedFieldEpoch['thinking'] ?? 0) + 1;
    for (final e in modelWrites.entries) {
      _scopedModel[e.key] = e.value;
    }
    for (final e in thinkingWrites.entries) {
      _scopedThinking[e.key] = e.value;
    }
    final beforeModel = scopedDefaultModel;
    final beforeThinking = scopedDefaultThinking;
    _notify();
    try {
      for (final e in modelWrites.entries) {
        await store.saveField(
          field: 'model',
          scope: e.key,
          value: e.value,
          hostId: deps.hostId,
          workspaceId: _workspaceId,
          sessionId: _sessionId,
        );
      }
      for (final e in thinkingWrites.entries) {
        await store.saveField(
          field: 'thinking',
          scope: e.key,
          value: e.value,
          hostId: deps.hostId,
          workspaceId: _workspaceId,
          sessionId: _sessionId,
        );
      }
    } catch (_) {}
    if (_disposed) return;
    final effectiveModel = scopedDefaultModel ?? modelId;
    final effectiveThinking = scopedDefaultThinking ?? thinking;
    if (scope == ComposerConfigScope.session ||
        effectiveModel != beforeModel ||
        effectiveThinking != beforeThinking) {
      await updateModelThinking(
        modelId: effectiveModel,
        thinking: effectiveThinking,
      );
    } else {
      _notify();
    }
  }

  Future<void> clearScopedModelOverride(ComposerConfigScope scope) async {
    _scopedFieldEpoch['model'] = (_scopedFieldEpoch['model'] ?? 0) + 1;
    _scopedFieldEpoch['thinking'] = (_scopedFieldEpoch['thinking'] ?? 0) + 1;
    final store = _scopedStore ??= ScopedComposerConfigStore(
      deps.db,
      ownerUserKey: deps.ownerUserKey,
    );
    _scopedModel[scope] = null;
    _scopedThinking[scope] = null;
    _notify();
    try {
      await store.saveField(
        field: 'model',
        scope: scope,
        value: null,
        hostId: deps.hostId,
        workspaceId: _workspaceId,
        sessionId: _sessionId,
      );
      await store.saveField(
        field: 'thinking',
        scope: scope,
        value: null,
        hostId: deps.hostId,
        workspaceId: _workspaceId,
        sessionId: _sessionId,
      );
    } catch (_) {}
    if (_disposed) return;
    final m = scopedDefaultModel;
    final t = scopedDefaultThinking;
    if (m != null && m.isNotEmpty) {
      await updateModelThinking(
        modelId: m,
        thinking: (t != null && t.isNotEmpty)
            ? t
            : (state.thinking ?? 'medium'),
      );
    } else {
      _notify();
    }
  }

  Future<void> setScopedPermissionMode({
    required ComposerConfigScope scope,
    required String mode,
  }) async {
    final store = _scopedStore ??= ScopedComposerConfigStore(
      deps.db,
      ownerUserKey: deps.ownerUserKey,
    );
    final writes = computeScopeCascadeWrites(
      changedScope: scope,
      value: mode,
      currentValues: _scopedPermission,
    );
    _scopedFieldEpoch['permission'] =
        (_scopedFieldEpoch['permission'] ?? 0) + 1;
    for (final e in writes.entries) {
      _scopedPermission[e.key] = e.value;
    }
    final beforeEffective = scopedDefaultPermission;
    _notify();
    try {
      for (final e in writes.entries) {
        await store.saveField(
          field: 'permission',
          scope: e.key,
          value: e.value,
          hostId: deps.hostId,
          workspaceId: _workspaceId,
          sessionId: _sessionId,
        );
      }
    } catch (_) {}
    if (_disposed) return;
    final effective = scopedDefaultPermission ?? mode;
    if (scope == ComposerConfigScope.session || effective != beforeEffective) {
      await updatePermissionMode(effective);
    } else {
      _notify();
    }
  }

  Future<void> clearScopedPermissionOverride(ComposerConfigScope scope) async {
    _scopedFieldEpoch['permission'] =
        (_scopedFieldEpoch['permission'] ?? 0) + 1;
    final store = _scopedStore ??= ScopedComposerConfigStore(
      deps.db,
      ownerUserKey: deps.ownerUserKey,
    );
    _scopedPermission[scope] = null;
    _notify();
    try {
      await store.saveField(
        field: 'permission',
        scope: scope,
        value: null,
        hostId: deps.hostId,
        workspaceId: _workspaceId,
        sessionId: _sessionId,
      );
    } catch (_) {}
    if (_disposed) return;
    final eff = scopedDefaultPermission;
    if (eff != null && eff.isNotEmpty) {
      await updatePermissionMode(eff);
    } else {
      _notify();
    }
  }

  Stream<QueueSnapshot> get queueStream => _queueStreamController.stream;

  Future<QueueSnapshot> reloadQueue({String? agentId}) async {
    final sid = _sessionId;
    final aid = agentId ?? _activeAgentId;
    if (sid == null) return state.queue;
    final map = await _fetchQueueMap(sid, aid);
    if (map == null) return state.queue;
    _applyQueueMap(aid, map);
    return QueueSnapshot.fromJson(map);
  }

  Future<Map<String, dynamic>?> _fetchQueueMap(
    String sid,
    String agentId,
  ) async {
    for (final path in <String>[
      '/api/v1/sessions/$sid/prompts',
      '/api/v1/sessions/$sid/agents/$agentId/queue',
    ]) {
      try {
        final response = await deps.apiClient.get(path);
        final raw = response.dataMap ?? response.data;
        final extracted = _extractQueueMap(raw);
        if (extracted != null) return extracted;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Map<String, dynamic>? _extractQueueMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    if (map['queued'] is List || map['inputs'] is List) return map;
    if (map['data'] is Map) return _extractQueueMap(map['data']);
    return null;
  }

  void _applyQueueMap(String agentId, Map<String, dynamic> map) {
    if (_disposed) return;
    final current = _statesByAgent[agentId] ?? const ConversationState();
    final next = ConversationReducer.applyUpstreamFrame(current, 'queue', map);
    if (!identical(next, current)) {
      _statesByAgent[agentId] = next;
      if (agentId == _activeAgentId) _notify();
    }
  }

  Future<void> _hydrateContextAndQueue(
    String sid,
    String agentId,
    int seq,
  ) async {
    await Future.wait(<Future<void>>[
      _hydrateContextUsage(sid, agentId, seq),
      _hydrateQueueState(sid, agentId, seq),
    ]);
  }

  Future<void> _hydrateContextUsage(String sid, String agentId, int seq) async {
    try {
      final response = await deps.apiClient.get(
        '/api/v1/sessions/$sid/context/summary',
        queryParameters: <String, dynamic>{'agent_id': agentId},
      );
      final raw = response.dataMap ?? response.data;
      if (raw is! Map) return;
      final map = Map<String, dynamic>.from(raw);
      if (map['tokens'] is! Map && map['context_tokens'] == null) return;
      if (_disposed || _sessionId != sid || seq != _historyLoadSeq) return;
      final usage = ContextUsage.fromSummaryJson(map);
      final current = _statesByAgent[agentId] ?? const ConversationState();
      _statesByAgent[agentId] = current.copyWith(
        contextTokens: usage.usedTokens,
        maxContextTokens: usage.maxTokens > 0
            ? usage.maxTokens
            : current.maxContextTokens,
      );
      if (agentId == _activeAgentId) _notify();
    } catch (_) {
      // 上下文摘要拉取失败时保留实时 context 帧已有值。
    }
  }

  Future<void> _hydrateQueueState(String sid, String agentId, int seq) async {
    final map = await _fetchQueueMap(sid, agentId);
    if (map == null ||
        _disposed ||
        _sessionId != sid ||
        seq != _historyLoadSeq) {
      return;
    }
    _applyQueueMap(agentId, map);
  }

  // ---------------------------------------------------------------------------
  // 侧聊标签
  // ---------------------------------------------------------------------------

  Future<void> switchAgent(String agentId) async {
    if (_disposed || agentId == _activeAgentId) return;
    final old = _draftController;
    _editorsSub?.cancel();
    _editorsSub = null;
    _collabHandle?.dispose();
    _collabHandle = null;
    _onlineEditors = const <EditorPresence>[];
    _lease?.dispose();
    _lease = null;
    if (old != null) {
      old.removeListener(_onDraftChanged);
      old.onAttachmentRemoved = null;
      try {
        await old.flush();
      } catch (_) {}
      if (!old.isDisposed) old.dispose();
      _draftController = null;
    }
    _uploadStartedKeys.clear();
    _activeAgentId = agentId;
    _statesByAgent.putIfAbsent(agentId, () => const ConversationState());
    await _bindAgent(agentId);
    if (_sessionId != null) {
      final target = _statesByAgent[agentId] ?? const ConversationState();
      unawaited(
        _startInitialHistoryLoad(agentId, forceLoading: target.turns.isEmpty),
      );
    }
    _notify();
  }

  Future<void> createSideChat() async {
    final sid = _sessionId;
    if (sid == null) {
      _showNotice(L10n.current.routeSendFirstMessage);
      return;
    }
    try {
      final response = await deps.apiClient.post(
        '/api/v1/sessions/$sid:btw',
        data: <String, dynamic>{'client_request_id': Ulid().toString()},
      );
      final data = response.dataMap ?? const <String, dynamic>{};
      final rawId = data['agent_id'] ?? data['btw_agent_id'] ?? data['agentId'];
      final agentId = rawId == null ? '' : rawId.toString().trim();
      if (agentId.isEmpty) {
        _showNotice(L10n.current.routeCreateSideChatFailed);
        return;
      }
      final rawTitle = data['title'];
      final title = rawTitle is String && rawTitle.trim().isNotEmpty
          ? rawTitle.trim()
          : L10n.current.routeSideChatTitle(_sideChats.length + 1);
      _sideChats = <SideChatTabItem>[
        ..._sideChats,
        SideChatTabItem(agentId: agentId, title: title),
      ];
      _notify();
      await switchAgent(agentId);
    } catch (error) {
      _showNotice(
        L10n.current.routeCreateSideChatFailedWithError(_describeError(error)),
      );
    }
  }

  Future<void> closeSideChat(String agentId) async {
    final sid = _sessionId;
    if (sid == null) return;
    try {
      await deps.apiClient.post(
        '/api/v1/sessions/$sid:cancel',
        data: <String, dynamic>{
          'agent_id': agentId,
          'include_background': true,
        },
      );
    } catch (_) {}
    try {
      await deps.apiClient.post(
        '/api/v1/sessions/$sid/agents/$agentId:close',
        data: const <String, dynamic>{},
      );
    } catch (_) {}
    _sideChats = _sideChats
        .where((item) => item.agentId != agentId)
        .toList(growable: false);
    if (_activeAgentId == agentId) {
      await switchAgent('main');
    } else {
      _notify();
    }
  }

  // ---------------------------------------------------------------------------
  // 发送（新建草稿原子流程 / consume_room / fixed_payload）
  // ---------------------------------------------------------------------------

  Future<String> _ensureSessionCreated(ComposerSubmitRequest request) {
    final sid = _sessionId;
    if (sid != null) return Future<String>.value(sid);
    final existing = _creatingSession;
    if (existing != null) return existing;
    final future = _doCreateSession(request);
    _creatingSession = future;
    return future.whenComplete(() {
      if (identical(_creatingSession, future)) _creatingSession = null;
    });
  }

  Future<String> _doCreateSession(ComposerSubmitRequest request) async {
    final draftUlid = _draftController?.scope.draftUlid ?? _draftUlid;
    if (draftUlid == null || draftUlid.isEmpty) {
      throw StateError(L10n.current.routeMissingDraftId);
    }
    final title = _deriveTitle(request);
    final newSessionId = await deps.commandPort.createSession(
      workspaceId: _workspaceId,
      draftUlid: draftUlid,
      title: title,
      idempotencyKey: 'create_$draftUlid',
    );
    if (_disposed) return newSessionId;
    final oldWorkModeKey = _workModeStorageKey();
    _sessionId = newSessionId;
    _migrateArmedWorkModeStorage(oldWorkModeKey, _workModeStorageKey());
    _boundCreatedSessionId = newSessionId;
    final draft = _draftController;
    String? pendingModel;
    String? pendingThinking;
    if (draft != null && !draft.isDisposed) {
      pendingModel = draft.selectedModel;
      pendingThinking = draft.selectedThinking;
      try {
        await draft.migrateToSession(newSessionId);
      } catch (_) {}
    }
    pendingModel ??= draft?.selectedModel;
    pendingThinking ??= draft?.selectedThinking;
    pendingModel ??= scopedDefaultModel;
    pendingThinking ??= scopedDefaultThinking;
    if (pendingModel != null && pendingModel.isNotEmpty && !_disposed) {
      try {
        await deps.commandPort.setAgentConfig(
          sessionId: newSessionId,
          patch: AgentConfigPatch(
            model: pendingModel,
            thinking: pendingThinking,
          ),
        );
        if (!_disposed) {
          _patchState(
            activeAgentId,
            state.copyWith(model: pendingModel, thinking: pendingThinking),
          );
        }
      } catch (_) {}
    }
    final permDefault = scopedDefaultPermission;
    if (permDefault != null && permDefault.isNotEmpty && !_disposed) {
      try {
        await deps.commandPort.setAgentConfig(
          sessionId: newSessionId,
          patch: AgentConfigPatch(permissionMode: permDefault),
        );
        if (!_disposed) {
          _patchState(
            activeAgentId,
            state.copyWith(permissionMode: permDefault),
          );
        }
      } catch (_) {}
    }
    _acquireLease(newSessionId, _activeAgentId);
    _scopedContextKey = null;
    ensureScopedComposerConfigLoaded();
    _resetSwarmForSession(newSessionId);
    _bindSessionAccessWatcher();
    unawaited(
      _startInitialHistoryLoad(
        _activeAgentId,
        forceLoading: false,
        includeSessionMeta: false,
        hydrateAuxState: false,
      ),
    );
    _notify();
    return newSessionId;
  }

  String? _deriveTitle(ComposerSubmitRequest request) {
    final raw = request.displayText.trim().isNotEmpty
        ? request.displayText.trim()
        : request.wireText.trim();
    if (raw.isEmpty) return null;
    final firstLine = raw.split('\n').first.trim();
    if (firstLine.isEmpty) return null;
    return firstLine.length <= 20 ? firstLine : firstLine.substring(0, 20);
  }

  Future<ComposerSubmitResult> submitPrompt(
    ComposerSubmitRequest request,
  ) async {
    if (_disposed) {
      return ComposerSubmitResult.failure(L10n.current.routePageClosed);
    }
    final String sid;
    try {
      sid = await _ensureSessionCreated(request);
    } catch (error) {
      return ComposerSubmitResult.failure(_describeError(error));
    }
    if (_disposed) {
      return ComposerSubmitResult.failure(L10n.current.routePageClosed);
    }
    final agentId = _activeAgentId;
    final online = _connection?.isOnline ?? true;
    if (deps.isGateway && online) {
      try {
        final body = <String, dynamic>{
          'prompt_id': request.promptId,
          'payload_source': PayloadSource.consumeRoom.wireValue,
          'agent_id': agentId,
          'content': request.content
              .map((block) => Map<String, dynamic>.from(block))
              .toList(growable: false),
          'delivery': request.delivery.wireValue,
          if (request.skills != null && request.skills!.isNotEmpty)
            'skills': request.skills!
                .map((skill) => Map<String, dynamic>.from(skill))
                .toList(growable: false),
          if (request.clientYjsUpdate.isNotEmpty)
            'client_yjs_update': request.clientYjsUpdate,
        };
        final response = await deps.apiClient.post(
          '/api/v1/sessions/$sid/prompts:commit',
          data: body,
          headers: <String, String>{'Idempotency-Key': request.promptId},
        );
        final data = response.dataMap ?? const <String, dynamic>{};
        final stateText = data['state']?.toString();
        if (stateText == 'failed') {
          return ComposerSubmitResult.failure(L10n.current.compSendFailedRetry);
        }
        final updated = data['updated_doc_state'];
        final jobIdRaw = data['job_id'];
        _maybeNotifySessionCreated(sid);
        return ComposerSubmitResult.success(
          updatedDocStateBase64: updated is String && updated.isNotEmpty
              ? updated
              : null,
          jobId: jobIdRaw?.toString(),
        );
      } on GatewayApiException catch (error) {
        if (_isSessionLockError(error)) {
          return ComposerSubmitResult.failure(
            L10n.current.sessionLockSendBlocked,
          );
        }
        if (error.isTransientNetworkFailure) {
          return ComposerSubmitResult.failure(
            L10n.current.routeNetworkUnstable,
          );
        }
        return ComposerSubmitResult.failure(
          error.msg.trim().isEmpty
              ? L10n.current.compSendFailedRetry
              : error.msg.trim(),
        );
      } catch (error) {
        return ComposerSubmitResult.failure(_describeError(error));
      }
    }
    try {
      final result = await deps.commandPort.sendPrompt(
        SendPromptInput(
          sessionId: sid,
          promptId: request.promptId,
          agentId: agentId,
          payloadSource: PayloadSource.fixedPayload,
          delivery: request.delivery,
          content: request.content,
          skills: request.skills,
        ),
      );
      if (!result.submitted) {
        return ComposerSubmitResult.failure(L10n.current.compSendFailedRetry);
      }
      _maybeNotifySessionCreated(sid);
      return ComposerSubmitResult.success(jobId: result.jobId);
    } catch (error) {
      return ComposerSubmitResult.failure(_describeError(error));
    }
  }

  void _maybeNotifySessionCreated(String sessionId) {
    final bound = _boundCreatedSessionId;
    if (bound == null || bound != sessionId) return;
    if (_pendingRouteSessionId == sessionId) return;
    _pendingRouteSessionId = sessionId;
    final callback = onSessionCreated;
    if (callback != null) callback(sessionId);
  }

  Future<ComposerSubmitResult> submitBuiltinAction(
    String action,
    String arg,
    ComposerSubmitRequest request,
  ) async {
    if (_disposed) {
      return ComposerSubmitResult.failure(L10n.current.routePageClosed);
    }
    final sid = _sessionId;
    if (sid == null) {
      return ComposerSubmitResult.failure(
        L10n.current.routeSendFirstBeforeCreate,
      );
    }
    final normalized = action.trim().toLowerCase();
    try {
      switch (normalized) {
        case 'compact':
          final instruction = arg.trim();
          await deps.commandPort.compact(
            sessionId: sid,
            instruction: instruction.isEmpty ? null : instruction,
            promptId: request.promptId,
            idempotencyKey: 'compact_${request.promptId}',
          );
          unawaited(refreshHistory());
          return ComposerSubmitResult.success();
        case 'plan':
          final next = !state.planMode;
          await deps.commandPort.setAgentConfig(
            sessionId: sid,
            patch: AgentConfigPatch(planMode: next),
          );
          _patchState(activeAgentId, state.copyWith(planMode: next));
          return ComposerSubmitResult.success();
        case 'swarm':
          await setSwarmModeEnabled(true);
          return ComposerSubmitResult.success();
        case 'undo':
          final latest = state.latestTurn;
          if (latest == null) {
            return ComposerSubmitResult.failure(
              L10n.current.routeNothingToUndo,
            );
          }
          await deps.commandPort.undo(
            sessionId: sid,
            turnId: latest.turnId,
            agentId: _activeAgentId,
            idempotencyKey: 'undo_${request.promptId}',
          );
          unawaited(refreshHistory());
          return ComposerSubmitResult.success();
        case 'fork':
          final result = await deps.commandPort.forkSession(
            ForkInput(
              sessionId: sid,
              mode: ForkMode.clone,
              idempotencyKey: 'fork_${request.promptId}',
            ),
          );
          if (result.sessionId.isNotEmpty) {
            onSessionCreated?.call(result.sessionId);
          }
          return ComposerSubmitResult.success(jobId: result.jobId);
        case 'reload':
          await refreshHistory();
          return ComposerSubmitResult.success();
        case 'goal':
          final objective = arg.trim().isEmpty
              ? request.displayText.trim()
              : arg.trim();
          if (objective.isEmpty) {
            return ComposerSubmitResult.failure(L10n.current.routeGoalEmpty);
          }
          await deps.commandPort.setAgentConfig(
            sessionId: sid,
            agentId: _activeAgentId,
            patch: AgentConfigPatch(goalObjective: objective),
          );
          return ComposerSubmitResult.success();
        default:
          return ComposerSubmitResult.failure(
            L10n.current.routeUnsupportedCommand,
          );
      }
    } catch (error) {
      return ComposerSubmitResult.failure(_describeError(error));
    }
  }

  void _patchState(String agentId, ConversationState next) {
    _statesByAgent[agentId] = next;
    if (agentId == _activeAgentId) _notify();
  }

  Future<void> controlGoal(String action) async {
    final sid = _sessionId;
    if (sid == null) return;
    await deps.commandPort.setAgentConfig(
      sessionId: sid,
      agentId: _activeAgentId,
      patch: AgentConfigPatch(goalControl: action),
    );
  }

  Future<void> updatePermissionMode(String mode) async {
    final sid = _sessionId;
    if (sid != null) {
      await _setAgentConfigAtomic(
        sid,
        AgentConfigPatch(permissionMode: mode),
        fieldTargets: <String, dynamic>{'permission_mode': mode},
      );
    }
    _patchState(activeAgentId, state.copyWith(permissionMode: mode));
  }

  final Map<String, Map<String, int>> _sessionFieldRevs =
      <String, Map<String, int>>{};

  bool _isFieldConflict(Object error) {
    return error is GatewayApiException &&
        (error.code == 42003 ||
            error.reason == 'FIELD_CONFLICT' ||
            error.details?['reason'] == 'FIELD_CONFLICT');
  }

  Future<Map<String, dynamic>> _setAgentConfigAtomic(
    String sessionId,
    AgentConfigPatch patch, {
    required Map<String, dynamic> fieldTargets,
  }) async {
    final cachedRevs = _sessionFieldRevs.putIfAbsent(
      sessionId,
      () => <String, int>{},
    );
    final expected = <String, int>{
      for (final key in fieldTargets.keys)
        if (cachedRevs[key] != null) key: cachedRevs[key]!,
    };
    var rebasedAfterConflict = false;

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await deps.commandPort.setAgentConfig(
          sessionId: sessionId,
          patch: patch.withExpectedFieldRev(expected.isEmpty ? null : expected),
        );
        for (final e in expected.entries) {
          cachedRevs[e.key] = e.value + 1;
        }
        if (rebasedAfterConflict) {
          _showNotice(L10n.current.sessionConfigMergedNotice);
        }
        return res;
      } catch (error) {
        if (!_isFieldConflict(error)) rethrow;
        final details = error is GatewayApiException ? error.details : null;
        final field = details?['field'] as String?;
        final curRevRaw = details?['current_field_rev'];
        final curRev = curRevRaw is num ? curRevRaw.toInt() : null;
        if (field == null ||
            curRev == null ||
            !fieldTargets.containsKey(field)) {
          rethrow;
        }
        cachedRevs[field] = curRev;
        expected[field] = curRev;
        if (jsonEncode(details?['current_value']) ==
            jsonEncode(fieldTargets[field])) {
          return <String, dynamic>{'merged': 'already_applied'};
        }
        if (attempt == 0) {
          rebasedAfterConflict = true;
          continue;
        }
        _showNotice(L10n.current.sessionConfigConflictNotice);
        rethrow;
      }
    }
    return <String, dynamic>{};
  }

  Future<void> setSwarmModeEnabled(bool enabled) async {
    final sid = _sessionId;
    if (sid != null) {
      await _setAgentConfigAtomic(
        sid,
        AgentConfigPatch(swarmMode: enabled),
        fieldTargets: <String, dynamic>{'swarm_mode': enabled},
      );
    }
    _patchState(activeAgentId, state.copyWith(swarmMode: enabled));
  }

  Future<void> setTowerModeEnabled(bool enabled) async {
    final sid = _sessionId;
    if (sid != null) {
      await _setAgentConfigAtomic(
        sid,
        AgentConfigPatch(towerMode: enabled),
        fieldTargets: <String, dynamic>{'tower_mode': enabled},
      );
    }
    _patchState(activeAgentId, state.copyWith(towerMode: enabled));
  }

  Future<void> updateModelThinking({
    required String modelId,
    required String thinking,
  }) async {
    final draft = _draftController;
    if (draft != null && !draft.isDisposed) {
      await draft.setModelThinking(modelId: modelId, thinking: thinking);
    }
    final sid = _sessionId;
    if (sid == null) {
      _patchState(
        activeAgentId,
        state.copyWith(model: modelId, thinking: thinking),
      );
      return;
    }
    await _setAgentConfigAtomic(
      sid,
      AgentConfigPatch(model: modelId, thinking: thinking),
      fieldTargets: <String, dynamic>{'model': modelId, 'thinking': thinking},
    );
    _patchState(
      activeAgentId,
      state.copyWith(model: modelId, thinking: thinking),
    );
  }

  Future<InteractionReplyOutcome> respondInteraction(
    String sessionId,
    String interactionId,
    InteractionReplyInput reply,
  ) async {
    try {
      final response = await deps.apiClient.post(
        '/api/v1/sessions/$sessionId/interactions/$interactionId',
        data: reply.toJson(),
      );
      final outcome = response.dataMap?['outcome']?.toString();
      return InteractionReplyOutcome.success(outcome: outcome);
    } catch (error) {
      return InteractionReplyOutcome.fromError(error);
    }
  }

  // ---------------------------------------------------------------------------
  // 预览
  // ---------------------------------------------------------------------------

  void setPreviewController(PreviewSessionController? controller) {
    if (identical(_previewController, controller)) return;
    _previewController?.dispose();
    _previewController = controller;
    _notify();
  }

  void closePreview() => setPreviewController(null);

  // ---------------------------------------------------------------------------
  // 生命周期
  // ---------------------------------------------------------------------------

  void _showNotice(String message) {
    _noticeMessage = message;
    onNotice?.call(message);
    _notify();
  }

  bool _isSessionLockError(Object error) {
    if (error is GatewayApiException) {
      if (error.code == 42001 || error.httpStatus == 409) return true;
      final reason = (error.reason ?? '').toUpperCase();
      if (reason == 'LOCKED' ||
          reason == 'MUTATION_LOCKED' ||
          reason == 'SESSION_LOCKED') {
        return true;
      }
      return _messageLooksLocked(error.msg);
    }
    if (error is CommandException) {
      return error.code == 42001 || _messageLooksLocked(error.message);
    }
    return _messageLooksLocked(error.toString());
  }

  bool _messageLooksLocked(String message) {
    final lower = message.toLowerCase();
    return lower.contains('lock') ||
        lower.contains('writable') ||
        lower.contains('occupied') ||
        lower.contains('session in use') ||
        lower.contains('session_access');
  }

  String _describeError(Object error) {
    if (_isSessionLockError(error)) {
      return L10n.current.sessionLockSendBlocked;
    }
    if (error is CommandException) {
      return error.message.trim().isEmpty
          ? L10n.current.routeRequestFailedWithCode(error.code)
          : error.message.trim();
    }
    if (error is GatewayApiException) {
      return error.msg.trim().isEmpty
          ? L10n.current.routeRequestFailed
          : error.msg.trim();
    }
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    return text.isEmpty ? L10n.current.routeRequestFailedRetry : text;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_queueStreamController.close());
    _historyLoadSeq++;
    _historyLoadTimeoutTimer?.cancel();
    _historyLoadTimeoutTimer = null;
    _cancelSessionAccessTimers();
    _externalReconcileTimer?.cancel();
    _externalReconcileTimer = null;
    _editorsSub?.cancel();
    _editorsSub = null;
    _eventSub?.cancel();
    _eventSub = null;
    _connSub?.cancel();
    _connSub = null;
    _lease?.dispose();
    _lease = null;
    // 铁律：Awareness / 协同句柄先于 Doc 销毁。
    _collabHandle?.dispose();
    _collabHandle = null;
    _collabManager?.dispose();
    _collabManager = null;
    _rpcBus?.dispose();
    _rpcBus = null;
    _detachSwarmController(_swarmController);
    _swarmController?.dispose();
    _swarmController = null;
    _attachmentCoordinator?.cancelAll();
    _attachmentCoordinator?.dispose();
    _attachmentCoordinator = null;
    _previewController?.dispose();
    _previewController = null;
    final draft = _draftController;
    _draftController = null;
    if (draft != null) {
      draft.removeListener(_onDraftChanged);
      draft.onAttachmentRemoved = null;
      if (!draft.isDisposed) draft.dispose();
    }
    super.dispose();
  }
}

class _TurnsPage {
  const _TurnsPage(this.turns, this.hasMore);

  final List<Map<String, dynamic>> turns;
  final bool hasMore;
}
