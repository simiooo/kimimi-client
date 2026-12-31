import 'dart:async';
// ignore_for_file: prefer_initializing_formals
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/subscription_lease_manager.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

/// 列表增量拉取函数：返回 Gateway `GET /api/v1/sync/list` 的 `data` 对象
/// (`{changes: [...], next_rev, reset_required}`)。
typedef SyncListFetcher = Future<Map<String, dynamic>> Function({
  required int sinceRev,
  String? cursor,
});

class _ChannelState {
  _ChannelState(this.sessionId, this.agentId);

  final String sessionId;
  final String agentId;

  String? cursor;
  Map<String, dynamic>? headMarker;
  String? epoch;
  int? lastAppliedSeq;
  bool buffering = false;
  bool awaitingSnapshot = false;
  bool recovering = false;
  final List<Map<String, dynamic>> bufferedEvents = <Map<String, dynamic>>[];
  Map<String, Map<String, dynamic>>? pendingReadyStates;

  bool persisting = false;
  bool pendingDelete = false;
  String? pendingPersistCursor;
  Future<void>? drainFuture;

  String get key => '$sessionId::$agentId';
}

/// 单 Host 增量同步引擎（PLAN §4.1 / §4.4(D) / §20.2）：
/// - 处理 `sync.ready` / `sync.snapshot` / `sync.catchup` /
///   `sync.reset_required` / `sync.resync_required` / `digest_ack` / `ev`；
/// - `ev` 按 `channel_seq` 单调去重、缺口检测触发重订恢复；
/// - 不透明 `last_cursor` 串行落库（后写覆盖先写不乱序）；
/// - 快照竞态缓冲：进快照先缓冲 ev，应用快照后按 `base_seq` 过滤重放；
/// - 列表 `list_rev` 持久化、`refreshList` 单飞、B 类缓存增量合并；
/// - 会话摘要 / 已读 / 访问撤销 / 类型化 Gateway 事件分发；
/// - 连接重连后重放活跃 `sub.sync` 与 `sync.digest`。
class SyncEngine {
  SyncEngine({
    required this.hostId,
    required this.ownerUserKey,
    required AppDatabase db,
    SyncTransport? transport,
    HostApiClient? apiClient,
    SyncListFetcher? listFetcher,
    Duration unsubscribeGrace = const Duration(seconds: 2),
    int Function()? nowMs,
  }) : _db = db,
       _transport = transport,
       _apiClient = apiClient,
       _listFetcher = listFetcher,
       _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _cursorRepo = LocalReadCursorRepository(db);
    _settingsRepo = SettingsRepository(db);
    _maintenanceRepo = MaintenanceRepository(db);
    _leaseManager = SubscriptionLeaseManager(
      isConnected: () => _transport?.isConnected ?? false,
      sendFrame: (frame) => _transport?.sendFrame(frame) ?? false,
      unsubscribeGrace: unsubscribeGrace,
      cursorProvider: _lookupCursor,
    );
    _attachTransport();
  }

  static const String listRevSettingKey = 'sync.list_rev';

  final String hostId;
  final String ownerUserKey;
  final AppDatabase _db;
  final SyncTransport? _transport;
  final HostApiClient? _apiClient;
  final SyncListFetcher? _listFetcher;
  final int Function() _nowMs;

  late final LocalReadCursorRepository _cursorRepo;
  late final SettingsRepository _settingsRepo;
  late final MaintenanceRepository _maintenanceRepo;
  late final SubscriptionLeaseManager _leaseManager;

  final StreamController<SessionEvent> _sessionEventsController =
      StreamController<SessionEvent>.broadcast();
  final StreamController<GatewayEvent> _gatewayEventsController =
      StreamController<GatewayEvent>.broadcast();
  final StreamController<SyncRecoveryNotice> _recoveryController =
      StreamController<SyncRecoveryNotice>.broadcast();

  final Map<String, _ChannelState> _channels = <String, _ChannelState>{};
  final Map<String, String?> _cursorCache = <String, String?>{};
  final Map<String, Map<String, dynamic>> _headMarkerCache =
      <String, Map<String, dynamic>>{};
  final Set<Future<void>> _cursorDrains = <Future<void>>{};
  final Set<Future<void>> _backgroundTasks = <Future<void>>{};

  StreamSubscription<Map<String, dynamic>>? _framesSub;
  StreamSubscription<ConnectionSnapshot>? _snapshotsSub;

  bool _disposed = false;
  bool _initialized = false;
  bool _connectionOnline = false;
  int _listRev = 0;
  int _dedupCount = 0;
  int _gapCount = 0;
  Future<void>? _refreshListFuture;

  SubscriptionLeaseManager get leaseManager => _leaseManager;

  Stream<SessionEvent> get sessionEvents => _sessionEventsController.stream;

  /// 实时增量事件流（`SessionStreamEvent`）。
  Stream<SessionStreamEvent> get eventBus => sessionEvents
      .where((event) => event is SessionStreamEvent)
      .cast<SessionStreamEvent>();

  Stream<GatewayEvent> get gatewayEvents => _gatewayEventsController.stream;

  Stream<SessionSummaryUpdatedEvent> get summaryUpdates => gatewayEvents
      .where((event) => event is SessionSummaryUpdatedEvent)
      .cast<SessionSummaryUpdatedEvent>();

  Stream<ReadStateEvent> get readStateUpdates => gatewayEvents
      .where((event) => event is ReadStateEvent)
      .cast<ReadStateEvent>();

  Stream<AccessRevokedEvent> get accessRevokedEvents => gatewayEvents
      .where((event) => event is AccessRevokedEvent)
      .cast<AccessRevokedEvent>();

  Stream<SyncRecoveryNotice> get recoveryNotices => _recoveryController.stream;

  int get dedupCount => _dedupCount;

  int get gapCount => _gapCount;

  int get listRev => _listRev;

  bool get isDisposed => _disposed;

  void _attachTransport() {
    final transport = _transport;
    if (transport == null) return;
    _framesSub = transport.frames.listen((frame) {
      if (_disposed) return;
      unawaited(ingestFrame(frame));
    }, onError: (Object error, StackTrace stackTrace) {});
    _snapshotsSub = transport.connectionSnapshots.listen((snapshot) {
      if (_disposed) return;
      if (snapshot.phase == ConnectionPhase.online) {
        if (!_connectionOnline) {
          _connectionOnline = true;
          unawaited(handleConnectionRestored());
        }
      } else if (_connectionOnline) {
        _connectionOnline = false;
        handleConnectionLost();
      }
    });
  }

  /// 加载持久化游标、`list_rev` 与 head_marker 缓存。
  Future<void> initialize() async {
    if (_disposed || _initialized) return;
    final rawRev = await _settingsRepo.getSetting(
      key: listRevSettingKey,
      ownerUserKey: ownerUserKey,
      hostId: hostId,
    );
    _listRev = int.tryParse(rawRev ?? '') ?? 0;
    final rows =
        await (_db.select(_db.localReadCursors)..where(
              (t) =>
                  t.hostId.equals(hostId) & t.ownerUserKey.equals(ownerUserKey),
            ))
            .get();
    for (final row in rows) {
      final key = '${row.sessionId}::${row.agentId}';
      _cursorCache[key] = row.cursor;
      final markerJson = row.headMarkerJson;
      if (markerJson != null && markerJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(markerJson);
          if (decoded is Map) {
            _headMarkerCache[key] = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {
          // 损坏的 head_marker 忽略。
        }
      }
    }
    _initialized = true;
  }

  FutureOr<String?> _lookupCursor(String sessionId, String agentId) {
    final key = '$sessionId::$agentId';
    if (_cursorCache.containsKey(key)) {
      return _cursorCache[key];
    }
    return _loadCursorFromDb(sessionId, agentId, key);
  }

  Future<String?> _loadCursorFromDb(
    String sessionId,
    String agentId,
    String key,
  ) async {
    final row = await _cursorRepo.getCursor(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      sessionId: sessionId,
      agentId: agentId,
    );
    final cursor = row?.cursor;
    _cursorCache[key] = cursor;
    if (row?.headMarkerJson != null) {
      try {
        final decoded = jsonDecode(row!.headMarkerJson!);
        if (decoded is Map) {
          _headMarkerCache[key] = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return cursor;
  }

  /// 供 GatewaySocket 使用的 `sync.digest` 载荷构建器。
  Future<Map<String, dynamic>> buildDigestPayload() async {
    final items = <Map<String, dynamic>>[];
    for (final sub in _leaseManager.activeSubscriptions) {
      final cursor = await _lookupCursor(sub.sessionId, sub.agentId);
      if (cursor != null && cursor.isNotEmpty) {
        items.add(<String, dynamic>{
          'session_id': sub.sessionId,
          'agent_id': sub.agentId,
          'cursor': cursor,
        });
      }
    }
    return <String, dynamic>{'items': items, 'list_rev': _listRev};
  }

  /// 传输层恢复在线：重放活跃 `sub.sync`（带最新 cursor）与 `sync.digest`。
  Future<void> handleConnectionRestored() async {
    if (_disposed) return;
    await _leaseManager.handleConnectionRestored();
    _transport?.requestDigest();
  }

  void handleConnectionLost() {
    _leaseManager.handleConnectionLost();
  }

  _ChannelState _channel(String sessionId, String agentId) {
    final key = '$sessionId::$agentId';
    final existing = _channels[key];
    if (existing != null) return existing;
    final channel = _ChannelState(sessionId, agentId);
    channel.cursor = _cursorCache[key];
    channel.headMarker = _headMarkerCache[key];
    _channels[key] = channel;
    return channel;
  }

  /// 消费一帧已解码的服务端消息（公开便于单测直接喂帧）。
  Future<void> ingestFrame(Map<String, dynamic> frame) async {
    if (_disposed) return;
    final type = _stringOrNull(frame['type']);
    if (type == null) return;
    final payloadRaw = frame['payload'];
    final payload = payloadRaw is Map
        ? Map<String, dynamic>.from(payloadRaw)
        : const <String, dynamic>{};
    switch (type) {
      case 'sync.ready':
        _handleSyncReady(payload);
        break;
      case 'sync.snapshot':
        _handleSnapshot(payload);
        break;
      case 'sync.catchup':
        _handleCatchup(payload);
        break;
      case 'sync.reset_required':
        _handleResetRequired(payload, kind: SyncRecoveryKind.resetRequired);
        break;
      case 'sync.resync_required':
        _handleResetRequired(payload, kind: SyncRecoveryKind.resyncRequired);
        break;
      case 'digest_ack':
        _handleDigestAck(payload);
        break;
      case 'ev':
        _handleEv(payload);
        break;
      case 'session_summary.updated':
        _handleSummaryUpdated(payload);
        break;
      case 'read_state':
        _handleReadState(payload);
        break;
      case 'access.revoked':
        _handleAccessRevoked(payload);
        break;
      case 'prompt_delivery':
        _handlePromptDelivery(payload);
        break;
      case 'interaction_decided':
        _handleInteractionDecided(payload);
        break;
      case 'draft.bound':
        _handleDraftBound(payload);
        break;
      case 'draft.expired_restored':
        _handleDraftExpiredRestored(payload);
        break;
      case 'stop.completed':
        _handleStopCompleted(payload);
        break;
      case 'side_chat.added':
        _handleSideChatAdded(payload);
        break;
      case 'queue_stale_flags':
        _handleQueueStaleFlags(payload);
        break;
      case 'job.updated':
        _handleJobUpdated(payload);
        break;
      case 'gateway.notice':
        _handleGatewayNotice(payload);
        break;
      default:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // 同步帧处理
  // ---------------------------------------------------------------------------

  void _handleSyncReady(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    final agentId = _stringOrNull(payload['agent_id']) ?? 'main';
    final channel = _channel(sessionId, agentId);
    final mode = _stringOrNull(payload['mode']);
    final headMarker = payload['head_marker'];
    if (headMarker is Map) {
      channel.headMarker = Map<String, dynamic>.from(headMarker);
      _headMarkerCache[channel.key] = channel.headMarker!;
    }
    final epoch = _stringOrNull(payload['epoch']);
    if (epoch != null && epoch.isNotEmpty) channel.epoch = epoch;
    if (mode == 'snapshot') {
      channel.buffering = true;
      channel.awaitingSnapshot = true;
      channel.bufferedEvents.clear();
    } else {
      // delta / catchup（未知值按增量处理）
      channel.buffering = false;
      channel.awaitingSnapshot = false;
      channel.recovering = false;
      channel.pendingReadyStates = _parseReadyStates(payload['states']);
    }
  }

  Map<String, Map<String, dynamic>>? _parseReadyStates(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, Map<String, dynamic>>{};
    raw.forEach((key, value) {
      if (key is String && key.isNotEmpty && value is Map) {
        out[key] = Map<String, dynamic>.from(value);
      }
    });
    return out.isEmpty ? null : out;
  }

  void _handleSnapshot(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    final agentId = _stringOrNull(payload['agent_id']) ?? 'main';
    final channel = _channel(sessionId, agentId);
    final baseSeq = _intOrNull(payload['base_seq']) ?? 0;
    final cursor = _stringOrNull(payload['cursor']);
    final epoch = _stringOrNull(payload['epoch']) ?? channel.epoch ?? '';
    final headMarkerRaw = payload['head_marker'];
    final headMarker = headMarkerRaw is Map
        ? Map<String, dynamic>.from(headMarkerRaw)
        : <String, dynamic>{};
    final turns = _mapList(payload['turns']);
    final statesRaw = payload['states'];
    final states = statesRaw is Map
        ? Map<String, dynamic>.from(statesRaw)
        : <String, dynamic>{};
    final hasMore = payload['has_more'] == true;

    final buffered = List<Map<String, dynamic>>.from(channel.bufferedEvents);
    channel.bufferedEvents.clear();
    channel.buffering = false;
    channel.awaitingSnapshot = false;
    channel.recovering = false;
    channel.pendingReadyStates = null;
    channel.lastAppliedSeq = baseSeq;
    channel.epoch = epoch;
    channel.headMarker = headMarker;
    _headMarkerCache[channel.key] = headMarker;
    if (cursor != null && cursor.isNotEmpty) {
      _updateCursor(channel, cursor, headMarker: headMarker);
    }
    _emitSessionEvent(
      SessionSnapshotEvent(
        hostId: hostId,
        sessionId: sessionId,
        agentId: agentId,
        epoch: epoch,
        baseSeq: baseSeq,
        cursor: cursor ?? channel.cursor ?? '',
        headMarker: headMarker,
        turns: turns,
        hasMore: hasMore,
        states: states,
      ),
    );
    // 重放快照点之后的缓冲事件：<= baseSeq 丢弃，连续事件按序应用。
    for (final ev in buffered) {
      _applyEvPayload(channel, ev);
    }
  }

  void _handleCatchup(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    final agentId = _stringOrNull(payload['agent_id']) ?? 'main';
    final channel = _channel(sessionId, agentId);
    final eventsRaw = payload['events'];
    var gapOccurred = false;
    if (eventsRaw is List) {
      for (final raw in eventsRaw) {
        if (raw is! Map) continue;
        final ev = Map<String, dynamic>.from(raw);
        final seq = _intOrNull(ev['seq']);
        if (seq == null) continue;
        final last = channel.lastAppliedSeq;
        if (last != null) {
          if (seq <= last) {
            _dedupCount++;
            continue;
          }
          if (seq > last + 1) {
            gapOccurred = true;
            _handleGap(channel, seq: seq, last: last);
            break;
          }
        }
        channel.recovering = false;
        channel.lastAppliedSeq = seq;
        final frame = <String, dynamic>{};
        final bodyRaw = ev['payload'];
        if (bodyRaw is Map) frame.addAll(Map<String, dynamic>.from(bodyRaw));
        final type = _stringOrNull(ev['type']);
        if (type != null) frame['type'] = type;
        final evCursor = _stringOrNull(ev['cursor']);
        if (evCursor != null && evCursor.isNotEmpty) {
          _updateCursor(channel, evCursor);
        }
        _emitSessionEvent(
          SessionStreamEvent(
            hostId: hostId,
            sessionId: sessionId,
            agentId: agentId,
            payload: frame,
            channelSeq: seq,
            cursor: evCursor,
          ),
        );
      }
    }
    if (!gapOccurred) {
      final headMarkerRaw = payload['head_marker'];
      final headMarker = headMarkerRaw is Map
          ? Map<String, dynamic>.from(headMarkerRaw)
          : null;
      if (headMarker != null) {
        channel.headMarker = headMarker;
        _headMarkerCache[channel.key] = headMarker;
      }
      final cursor = _stringOrNull(payload['cursor']);
      if (cursor != null && cursor.isNotEmpty) {
        _updateCursor(channel, cursor, headMarker: headMarker);
      }
      channel.recovering = false;
      final readyStates = channel.pendingReadyStates;
      channel.pendingReadyStates = null;
      if (readyStates != null) {
        readyStates.forEach((type, body) {
          final frame = <String, dynamic>{...body, 'type': type};
          _emitSessionEvent(
            SessionStreamEvent(
              hostId: hostId,
              sessionId: sessionId,
              agentId: agentId,
              payload: frame,
            ),
          );
        });
      }
    }
  }

  void _handleResetRequired(
    Map<String, dynamic> payload, {
    required SyncRecoveryKind kind,
  }) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) {
      // 无 session 的全局重置：清空所有 channel 游标并通知。
      for (final channel in _channels.values) {
        _resetChannel(
          channel,
          kind: kind,
          reason: _stringOrNull(payload['reason']),
        );
      }
      return;
    }
    final agentId = _stringOrNull(payload['agent_id']) ?? 'main';
    final channel = _channel(sessionId, agentId);
    _resetChannel(
      channel,
      kind: kind,
      reason: _stringOrNull(payload['reason']),
    );
  }

  void _resetChannel(
    _ChannelState channel, {
    required SyncRecoveryKind kind,
    String? reason,
  }) {
    channel.lastAppliedSeq = null;
    channel.buffering = true;
    channel.awaitingSnapshot = true;
    channel.recovering = false;
    channel.bufferedEvents.clear();
    channel.pendingReadyStates = null;
    _clearChannelCursor(channel);
    _emitRecovery(
      SyncRecoveryNotice(
        sessionId: channel.sessionId,
        agentId: channel.agentId,
        kind: kind,
        reason: reason,
      ),
    );
    _leaseManager.resubscribe(
      sessionId: channel.sessionId,
      agentId: channel.agentId,
      includeCursor: false,
    );
  }

  void _handleDigestAck(Map<String, dynamic> payload) {
    final resetRaw = payload['reset_channels'];
    if (resetRaw is List) {
      for (final raw in resetRaw) {
        if (raw is! Map) continue;
        final sessionId = _stringOrNull(raw['session_id']);
        if (sessionId == null || sessionId.isEmpty) continue;
        final agentId = _stringOrNull(raw['agent_id']) ?? 'main';
        final channel = _channel(sessionId, agentId);
        _resetChannel(
          channel,
          kind: SyncRecoveryKind.digestReset,
          reason: 'digest_ack reset',
        );
      }
    }
    final listReset = payload['list_reset'] == true;
    final ackRev = _intOrNull(payload['list_rev']);
    if (listReset) {
      _trackBackground(_refreshListSilently(forceFull: true));
    } else if (ackRev != null && ackRev > _listRev) {
      _trackBackground(_refreshListSilently(forceFull: false));
    }
  }

  Future<void> _refreshListSilently({required bool forceFull}) async {
    try {
      await refreshList(forceFull: forceFull);
    } catch (_) {
      // 列表拉取失败留待下次重连/digest 重试。
    }
  }

  void _handleEv(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    final agentId = _stringOrNull(payload['agent_id']) ?? 'main';
    final channel = _channel(sessionId, agentId);
    if (channel.buffering || channel.awaitingSnapshot) {
      channel.bufferedEvents.add(Map<String, dynamic>.from(payload));
      return;
    }
    _applyEvPayload(channel, payload);
  }

  void _applyEvPayload(_ChannelState channel, Map<String, dynamic> evPayload) {
    final seq = _intOrNull(evPayload['channel_seq']);
    final cursor = _stringOrNull(evPayload['last_cursor']);
    if (seq != null) {
      final last = channel.lastAppliedSeq;
      if (last != null) {
        if (seq <= last) {
          _dedupCount++;
          return;
        }
        if (seq > last + 1) {
          _handleGap(channel, seq: seq, last: last);
          return;
        }
      }
    }
    channel.recovering = false;
    if (seq != null) channel.lastAppliedSeq = seq;
    if (cursor != null && cursor.isNotEmpty) {
      _updateCursor(channel, cursor);
    }
    final bodyRaw = evPayload['payload'];
    final frame = bodyRaw is Map
        ? Map<String, dynamic>.from(bodyRaw)
        : <String, dynamic>{};
    _emitSessionEvent(
      SessionStreamEvent(
        hostId: hostId,
        sessionId: channel.sessionId,
        agentId: channel.agentId,
        payload: frame,
        channelSeq: seq,
        cursor: cursor,
      ),
    );
  }

  void _handleGap(
    _ChannelState channel, {
    required int seq,
    required int last,
  }) {
    _gapCount++;
    if (channel.recovering) return;
    channel.recovering = true;
    _emitRecovery(
      SyncRecoveryNotice(
        sessionId: channel.sessionId,
        agentId: channel.agentId,
        kind: SyncRecoveryKind.gapDetected,
        reason: 'expected ${last + 1} but got $seq',
      ),
    );
    _leaseManager.resubscribe(
      sessionId: channel.sessionId,
      agentId: channel.agentId,
      includeCursor: true,
    );
    _transport?.requestDigest();
  }

  // ---------------------------------------------------------------------------
  // 游标持久化（串行队列，后写覆盖先写）
  // ---------------------------------------------------------------------------

  void _updateCursor(
    _ChannelState channel,
    String cursor, {
    Map<String, dynamic>? headMarker,
  }) {
    channel.cursor = cursor;
    _cursorCache[channel.key] = cursor;
    if (headMarker != null) {
      channel.headMarker = headMarker;
      _headMarkerCache[channel.key] = headMarker;
    }
    channel.pendingPersistCursor = cursor;
    _kickDrain(channel);
  }

  void _clearChannelCursor(_ChannelState channel) {
    channel.cursor = null;
    _cursorCache[channel.key] = null;
    channel.headMarker = null;
    _headMarkerCache.remove(channel.key);
    channel.pendingPersistCursor = null;
    channel.pendingDelete = true;
    _kickDrain(channel);
  }

  void _kickDrain(_ChannelState channel) {
    if (channel.persisting) return;
    channel.persisting = true;
    late final Future<void> drain;
    drain = _drainCursorPersist(channel).catchError((_) {}).whenComplete(() {
      channel.persisting = false;
      if (identical(channel.drainFuture, drain)) {
        channel.drainFuture = null;
      }
      _cursorDrains.remove(drain);
    });
    channel.drainFuture = drain;
    _cursorDrains.add(drain);
  }

  Future<void> _drainCursorPersist(_ChannelState channel) async {
    while (channel.pendingDelete || channel.pendingPersistCursor != null) {
      if (channel.pendingDelete) {
        channel.pendingDelete = false;
        channel.pendingPersistCursor = null;
        await _cursorRepo.deleteCursor(
          hostId: hostId,
          ownerUserKey: ownerUserKey,
          sessionId: channel.sessionId,
          agentId: channel.agentId,
        );
        continue;
      }
      final cursor = channel.pendingPersistCursor!;
      channel.pendingPersistCursor = null;
      final marker = channel.headMarker;
      await _cursorRepo.upsertCursor(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        sessionId: channel.sessionId,
        agentId: channel.agentId,
        cursor: cursor,
        nowMs: _nowMs(),
        headMarkerJson: marker == null ? null : jsonEncode(marker),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Gateway 事件
  // ---------------------------------------------------------------------------

  void _emitSessionEvent(SessionEvent event) {
    if (!_sessionEventsController.isClosed) {
      _sessionEventsController.add(event);
    }
  }

  void _emitGateway(GatewayEvent event) {
    if (!_gatewayEventsController.isClosed) {
      _gatewayEventsController.add(event);
    }
  }

  void _emitRecovery(SyncRecoveryNotice notice) {
    if (!_recoveryController.isClosed) {
      _recoveryController.add(notice);
    }
  }

  void _handleSummaryUpdated(Map<String, dynamic> payload) {
    final summaryRaw = payload['summary'];
    final summary =
        summaryRaw is Map
              ? Map<String, dynamic>.from(summaryRaw)
              : Map<String, dynamic>.from(payload)
          ..remove('summary');
    final sessionId =
        _stringOrNull(payload['session_id']) ??
        _stringOrNull(summary['session_id']) ??
        _stringOrNull(summary['id']);
    if (sessionId == null || sessionId.isEmpty) return;
    final normalized = <String, dynamic>{
      if (!summary.containsKey('session_id')) 'session_id': sessionId,
      ...summary,
    };
    _emitGateway(
      SessionSummaryUpdatedEvent(sessionId: sessionId, summary: normalized),
    );
    _trackBackground(_upsertCachedSessionFromSummary(sessionId, normalized));
  }

  Future<void> _upsertCachedSessionFromSummary(
    String sessionId,
    Map<String, dynamic> summary,
  ) async {
    final existing =
        await (_db.select(_db.cachedSessions)..where(
              (t) => t.hostId.equals(hostId) & t.sessionId.equals(sessionId),
            ))
            .getSingleOrNull();
    final workspaceId =
        _stringOrNull(summary['workspace_id']) ?? existing?.workspaceId;
    final title = _stringOrNull(summary['title']) ?? existing?.title;
    final updatedAtMs = _intOrNull(summary['updated_at_ms']) ?? _nowMs();
    await _db
        .into(_db.cachedSessions)
        .insertOnConflictUpdate(
          CachedSessionsCompanion(
            hostId: Value(hostId),
            sessionId: Value(sessionId),
            workspaceId: Value(workspaceId),
            title: Value(title),
            payloadJson: Value(jsonEncode(summary)),
            listRev: Value(existing?.listRev ?? 0),
            updatedAtMs: Value(updatedAtMs),
          ),
        );
  }

  void _handleReadState(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null || sessionId.isEmpty) return;
    _emitGateway(
      ReadStateEvent(
        sessionId: sessionId,
        lastReadAtMs: _intOrNull(payload['last_read_at_ms']),
        unread: payload['unread'] is bool ? payload['unread'] as bool : null,
      ),
    );
  }

  void _handleAccessRevoked(Map<String, dynamic> payload) {
    final scopeRaw = _stringOrNull(payload['scope']);
    final scope = switch (scopeRaw) {
      'gateway' => AccessRevokedScope.gateway,
      'project' => AccessRevokedScope.project,
      'session' => AccessRevokedScope.session,
      _ => null,
    };
    if (scope == null) return;
    final event = AccessRevokedEvent(
      scope: scope,
      workspaceId: _stringOrNull(payload['workspace_id']),
      sessionId: _stringOrNull(payload['session_id']),
      reason: _stringOrNull(payload['reason']),
    );
    _emitGateway(event);
    _trackBackground(_cleanupRevokedAccess(event));
  }

  Future<void> _cleanupRevokedAccess(AccessRevokedEvent event) async {
    switch (event.scope) {
      case AccessRevokedScope.session:
        final sessionId = event.sessionId;
        if (sessionId == null || sessionId.isEmpty) return;
        _leaseManager.forceUnsubscribeSession(sessionId);
        await _purgeSessionArtifacts(sessionId);
        await (_db.delete(_db.cachedSessions)..where(
              (t) => t.hostId.equals(hostId) & t.sessionId.equals(sessionId),
            ))
            .go();
        return;
      case AccessRevokedScope.project:
        final workspaceId = event.workspaceId;
        if (workspaceId == null || workspaceId.isEmpty) return;
        final rows =
            await (_db.select(_db.cachedSessions)..where(
                  (t) =>
                      t.hostId.equals(hostId) &
                      t.workspaceId.equals(workspaceId),
                ))
                .get();
        for (final row in rows) {
          _leaseManager.forceUnsubscribeSession(row.sessionId);
          await _purgeSessionArtifacts(row.sessionId);
        }
        await (_db.delete(_db.cachedSessions)..where(
              (t) =>
                  t.hostId.equals(hostId) & t.workspaceId.equals(workspaceId),
            ))
            .go();
        await (_db.delete(_db.cachedProjects)..where(
              (t) =>
                  t.hostId.equals(hostId) & t.workspaceId.equals(workspaceId),
            ))
            .go();
        return;
      case AccessRevokedScope.gateway:
        _leaseManager.forceUnsubscribeAll();
        final sessionIds = _channels.values
            .map((c) => c.sessionId)
            .toSet()
            .toList(growable: false);
        for (final sessionId in sessionIds) {
          await _purgeSessionArtifacts(sessionId);
        }
        _channels.clear();
        _cursorCache.clear();
        _headMarkerCache.clear();
        await (_db.delete(_db.localReadCursors)..where(
              (t) =>
                  t.hostId.equals(hostId) & t.ownerUserKey.equals(ownerUserKey),
            ))
            .go();
        await _maintenanceRepo.clearRebuildableCache(hostId: hostId);
        return;
    }
  }

  Future<void> _purgeSessionArtifacts(String sessionId) async {
    final agents = <String>{};
    for (final channel in _channels.values) {
      if (channel.sessionId == sessionId) agents.add(channel.agentId);
    }
    final rows =
        await (_db.select(_db.localReadCursors)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.sessionId.equals(sessionId),
            ))
            .get();
    for (final row in rows) {
      agents.add(row.agentId);
    }
    for (final agentId in agents) {
      await _purgeCursor(sessionId, agentId);
    }
    await (_db.delete(_db.localReadCursors)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.sessionId.equals(sessionId),
        ))
        .go();
  }

  Future<void> _purgeCursor(String sessionId, String agentId) async {
    final key = '$sessionId::$agentId';
    final channel = _channels.remove(key);
    _cursorCache.remove(key);
    _headMarkerCache.remove(key);
    if (channel != null) {
      channel.pendingPersistCursor = null;
      channel.pendingDelete = false;
      final drain = channel.drainFuture;
      if (drain != null) {
        try {
          await drain;
        } catch (_) {}
      }
    }
    await _cursorRepo.deleteCursor(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      sessionId: sessionId,
      agentId: agentId,
    );
  }

  void _handlePromptDelivery(Map<String, dynamic> payload) {
    final promptId = _stringOrNull(payload['prompt_id']);
    final state = _stringOrNull(payload['state']);
    if (promptId == null || state == null) return;
    final errorRaw = payload['error'];
    int? errorCode;
    String? errorMessage;
    bool? retryable;
    if (errorRaw is Map) {
      errorCode = _intOrNull(errorRaw['code']);
      errorMessage = _stringOrNull(errorRaw['message']);
      retryable = errorRaw['retryable'] is bool
          ? errorRaw['retryable'] as bool
          : null;
    }
    _emitGateway(
      PromptDeliveryEvent(
        promptId: promptId,
        state: state,
        sessionId: _stringOrNull(payload['session_id']),
        agentId: _stringOrNull(payload['agent_id']),
        acceptedAs: _stringOrNull(payload['accepted_as']),
        deliveryState: _stringOrNull(payload['delivery_state']),
        errorCode: errorCode,
        errorMessage: errorMessage,
        retryable: retryable,
      ),
    );
  }

  void _handleInteractionDecided(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    final interactionId = _stringOrNull(payload['interaction_id']);
    final outcome = _stringOrNull(payload['outcome']);
    if (sessionId == null || interactionId == null || outcome == null) return;
    _emitGateway(
      InteractionDecidedEvent(
        sessionId: sessionId,
        interactionId: interactionId,
        outcome: outcome,
        decidedBy: _stringOrNull(payload['decided_by']),
        decidedAtMs: _intOrNull(payload['decided_at_ms']),
      ),
    );
  }

  void _handleDraftBound(Map<String, dynamic> payload) {
    final draftUlid = _stringOrNull(payload['draft_ulid']);
    final sessionId = _stringOrNull(payload['session_id']);
    if (draftUlid == null || sessionId == null) return;
    _emitGateway(DraftBoundEvent(draftUlid: draftUlid, sessionId: sessionId));
  }

  void _handleDraftExpiredRestored(Map<String, dynamic> payload) {
    final promptId = _stringOrNull(payload['prompt_id']);
    final sessionId = _stringOrNull(payload['session_id']);
    if (promptId == null || sessionId == null) return;
    _emitGateway(
      DraftExpiredRestoredEvent(
        promptId: promptId,
        sessionId: sessionId,
        agentId: _stringOrNull(payload['agent_id']),
        userId: _stringOrNull(payload['user_id']),
        reason: _stringOrNull(payload['reason']),
        contentPreview: _stringOrNull(payload['content_preview']),
        restoredAtMs: _intOrNull(payload['restored_at_ms']),
      ),
    );
  }

  void _handleStopCompleted(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    final scope = _stringOrNull(payload['scope']);
    if (sessionId == null || scope == null) return;
    final idsRaw = payload['withdrawn_prompt_ids'];
    final ids = idsRaw is List
        ? idsRaw.whereType<String>().toList(growable: false)
        : const <String>[];
    _emitGateway(
      StopCompletedEvent(
        sessionId: sessionId,
        scope: scope,
        withdrawnCount: _intOrNull(payload['withdrawn_count']),
        withdrawnPromptIds: ids,
        gatewayOutboxPendingCount: _intOrNull(
          payload['gateway_outbox_pending_count'],
        ),
      ),
    );
  }

  void _handleSideChatAdded(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    final agentId = _stringOrNull(payload['agent_id']);
    if (sessionId == null || agentId == null) return;
    _emitGateway(
      SideChatAddedEvent(
        sessionId: sessionId,
        agentId: agentId,
        createdBy: _stringOrNull(payload['created_by']),
        title: _stringOrNull(payload['title']),
        createdAtMs: _intOrNull(payload['created_at_ms']),
      ),
    );
  }

  void _handleQueueStaleFlags(Map<String, dynamic> payload) {
    final sessionId = _stringOrNull(payload['session_id']);
    if (sessionId == null) return;
    final rawItems = payload['items'];
    final items = <QueueStaleFlag>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final promptId = _stringOrNull(raw['prompt_id']);
        if (promptId == null) continue;
        items.add(
          QueueStaleFlag(
            promptId: promptId,
            stale: raw['stale'] == true,
            waitedMs: _intOrNull(raw['waited_ms']),
          ),
        );
      }
    }
    _emitGateway(
      QueueStaleFlagsEvent(
        sessionId: sessionId,
        agentId: _stringOrNull(payload['agent_id']),
        items: items,
      ),
    );
  }

  void _handleJobUpdated(Map<String, dynamic> payload) {
    final jobId = _stringOrNull(payload['job_id']);
    final kind = _stringOrNull(payload['kind']);
    final state = _stringOrNull(payload['state']);
    if (jobId == null || kind == null || state == null) return;
    final progressRaw = payload['progress'];
    final errorRaw = payload['error'];
    final resultRaw = payload['result'];
    _emitGateway(
      JobUpdatedEvent(
        jobId: jobId,
        kind: kind,
        state: state,
        sessionId: _stringOrNull(payload['session_id']),
        progress: progressRaw is Map
            ? Map<String, dynamic>.from(progressRaw)
            : null,
        createdAt: _stringOrNull(payload['created_at']),
        updatedAt: _stringOrNull(payload['updated_at']),
        error: errorRaw is Map ? Map<String, dynamic>.from(errorRaw) : null,
        result: resultRaw is Map ? Map<String, dynamic>.from(resultRaw) : null,
      ),
    );
  }

  void _handleGatewayNotice(Map<String, dynamic> payload) {
    final message = _stringOrNull(payload['message']);
    if (message == null) return;
    _emitGateway(
      GatewayNoticeEvent(
        message: message,
        code: _intOrNull(payload['code']),
        severity: _stringOrNull(payload['severity']),
        action: _stringOrNull(payload['action']),
        upstreamStatus: _stringOrNull(payload['upstream_status']),
        atMs: _intOrNull(payload['at_ms']),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 列表增量同步（list_rev + B 类缓存）
  // ---------------------------------------------------------------------------

  /// 拉取列表增量并合并进 B 类缓存；单飞去重。
  /// [forceFull] 为 true 时先清空该 host 的 B 类可重建缓存再全量拉取，
  /// 绝不触碰 A 类草稿/Outbox 表。
  Future<void> refreshList({bool forceFull = false}) {
    if (_disposed) {
      return Future<void>.error(StateError('SyncEngine is disposed'));
    }
    final existing = _refreshListFuture;
    if (existing != null) return existing;
    late final Future<void> tracked;
    tracked = _doRefreshList(forceFull: forceFull).whenComplete(() {
      if (identical(_refreshListFuture, tracked)) {
        _refreshListFuture = null;
      }
    });
    _refreshListFuture = tracked;
    _trackBackground(tracked);
    return tracked;
  }

  Future<void> _doRefreshList({required bool forceFull}) async {
    if (forceFull) {
      await _maintenanceRepo.clearRebuildableCache(hostId: hostId);
    }
    var sinceRev = forceFull ? 0 : _listRev;
    var result = await _fetchList(sinceRev);
    if (result['reset_required'] == true && !forceFull) {
      await _maintenanceRepo.clearRebuildableCache(hostId: hostId);
      sinceRev = 0;
      result = await _fetchList(sinceRev);
    }
    final changesRaw = result['changes'];
    final nextRev = _intOrNull(result['next_rev']) ?? sinceRev;
    if (changesRaw is List) {
      for (final raw in changesRaw) {
        if (raw is! Map) continue;
        await _applyListChange(Map<String, dynamic>.from(raw), nextRev);
      }
    }
    _listRev = nextRev;
    await _settingsRepo.upsertSetting(
      key: listRevSettingKey,
      ownerUserKey: ownerUserKey,
      hostId: hostId,
      value: '$nextRev',
      nowMs: _nowMs(),
    );
  }

  Future<Map<String, dynamic>> _fetchList(int sinceRev) async {
    final fetcher = _listFetcher;
    if (fetcher != null) {
      return fetcher(sinceRev: sinceRev, cursor: null);
    }
    final client = _apiClient;
    if (client == null) {
      return <String, dynamic>{
        'changes': <dynamic>[],
        'next_rev': sinceRev,
        'reset_required': false,
      };
    }
    final response = await client.get(
      '/api/v1/sync/list',
      queryParameters: <String, dynamic>{'since_rev': sinceRev},
    );
    return response.dataMap ?? const <String, dynamic>{};
  }

  Future<void> _applyListChange(
    Map<String, dynamic> change,
    int fallbackRev,
  ) async {
    final entity = _stringOrNull(change['entity']);
    final op = _stringOrNull(change['op']);
    final id = _stringOrNull(change['id']);
    if (id == null || id.isEmpty || entity == null) return;
    final rev = _intOrNull(change['rev']) ?? fallbackRev;
    final isDelete = op == 'delete' || change['tombstone'] == true;
    final dataRaw = change['data'];
    final data = dataRaw is Map
        ? Map<String, dynamic>.from(dataRaw)
        : <String, dynamic>{};
    switch (entity) {
      case 'session':
        if (isDelete) {
          await (_db.delete(
                _db.cachedSessions,
              )..where((t) => t.hostId.equals(hostId) & t.sessionId.equals(id)))
              .go();
          return;
        }
        final existing =
            await (_db.select(_db.cachedSessions)..where(
                  (t) => t.hostId.equals(hostId) & t.sessionId.equals(id),
                ))
                .getSingleOrNull();
        final workspaceId =
            _stringOrNull(data['workspace_id']) ??
            _stringOrNull(change['workspace_id']) ??
            existing?.workspaceId;
        final title = _stringOrNull(data['title']) ?? existing?.title;
        await _db
            .into(_db.cachedSessions)
            .insertOnConflictUpdate(
              CachedSessionsCompanion(
                hostId: Value(hostId),
                sessionId: Value(id),
                workspaceId: Value(workspaceId),
                title: Value(title),
                payloadJson: Value(jsonEncode(data)),
                listRev: Value(rev),
                updatedAtMs: Value(_nowMs()),
              ),
            );
        return;
      case 'project':
        if (isDelete) {
          await (_db.delete(_db.cachedProjects)..where(
                (t) => t.hostId.equals(hostId) & t.workspaceId.equals(id),
              ))
              .go();
          return;
        }
        await _db
            .into(_db.cachedProjects)
            .insertOnConflictUpdate(
              CachedProjectsCompanion(
                hostId: Value(hostId),
                workspaceId: Value(id),
                payloadJson: Value(jsonEncode(data)),
                listRev: Value(rev),
                updatedAtMs: Value(_nowMs()),
              ),
            );
        return;
      default:
        return;
    }
  }

  // ---------------------------------------------------------------------------
  // 生命周期
  // ---------------------------------------------------------------------------

  void _trackBackground(Future<void> future) {
    late final Future<void> tracked;
    tracked = future.catchError((_) {}).whenComplete(() {
      _backgroundTasks.remove(tracked);
    });
    _backgroundTasks.add(tracked);
  }

  /// 等待所有后台游标写入 / 列表刷新 / 缓存写入完成（测试与优雅退出用）。
  Future<void> flushPending() async {
    while (true) {
      final pending = <Future<void>>[..._cursorDrains, ..._backgroundTasks];
      final hasPendingCursor = _channels.values.any(
        (c) =>
            c.persisting || c.pendingPersistCursor != null || c.pendingDelete,
      );
      if (pending.isEmpty && !hasPendingCursor) break;
      if (pending.isNotEmpty) {
        await Future.wait(pending.map((f) => f.catchError((_) {})));
      } else {
        await Future<void>.delayed(Duration.zero);
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final framesSub = _framesSub;
    _framesSub = null;
    if (framesSub != null) {
      await framesSub.cancel();
    }
    final snapshotsSub = _snapshotsSub;
    _snapshotsSub = null;
    if (snapshotsSub != null) {
      await snapshotsSub.cancel();
    }
    _leaseManager.dispose();
    await flushPending();
    if (!_sessionEventsController.isClosed) {
      await _sessionEventsController.close();
    }
    if (!_gatewayEventsController.isClosed) {
      await _gatewayEventsController.close();
    }
    if (!_recoveryController.isClosed) {
      await _recoveryController.close();
    }
  }

  // ---------------------------------------------------------------------------
  // 解析工具
  // ---------------------------------------------------------------------------

  String? _stringOrNull(dynamic raw) {
    if (raw is String) return raw;
    if (raw == null) return null;
    return raw.toString();
  }

  int? _intOrNull(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num && raw.isFinite && raw == raw.truncateToDouble()) {
      return raw.toInt();
    }
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  List<Map<String, dynamic>> _mapList(dynamic raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    final result = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) result.add(Map<String, dynamic>.from(item));
    }
    return result;
  }
}
