// ignore_for_file: depend_on_referenced_packages, prefer_initializing_formals
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:yjs_dart/yjs_dart.dart';

import '../composer/test_support.dart' as cs;

/// 测试用窄传输实现：支持离线丢弃入站帧、记录出站信封与单次丢帧注入。
class FakeCollabTransport implements CollabTransport {
  FakeCollabTransport({bool connected = true}) : _connected = connected;

  final StreamController<Map<String, dynamic>> _framesController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  bool _connected;

  /// 发送信封时的同步钩子（测试中继用它收回出站信封）。
  void Function(Map<String, dynamic> envelope)? onSend;

  /// 返回 true 时丢弃该条入站帧（模拟同步丢包）。
  bool Function(Map<String, dynamic> frame)? dropIncoming;

  final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];

  @override
  bool get isConnected => _connected;

  @override
  Stream<Map<String, dynamic>> get frames => _framesController.stream;

  @override
  Stream<bool>? get connectionChanges => _connectionController.stream;

  @override
  bool sendEnvelope(Map<String, dynamic> envelope) {
    sent.add(envelope);
    if (!_connected) return false;
    onSend?.call(envelope);
    return true;
  }

  /// 模拟服务端向本连接投递一帧；断线期间直接丢弃。
  void injectFrame(Map<String, dynamic> frame) {
    if (!_connected) return;
    if (dropIncoming?.call(frame) ?? false) return;
    if (!_framesController.isClosed) {
      _framesController.add(frame);
    }
  }

  void setConnected(bool value, {bool emit = true}) {
    final changed = _connected != value;
    _connected = value;
    if (emit && changed && !_connectionController.isClosed) {
      _connectionController.add(value);
    }
  }

  Future<void> close() async {
    if (!_framesController.isClosed) await _framesController.close();
    if (!_connectionController.isClosed) await _connectionController.close();
  }
}

class RelayMessage {
  RelayMessage({
    required this.client,
    required this.type,
    this.msgType,
    this.requestId,
  });

  final RelayClient client;
  final String type;
  final int? msgType;
  final String? requestId;
}

class _PeerSub {
  _PeerSub({
    required this.roomKey,
    required this.sessionId,
    required this.agentId,
  });

  final String roomKey;
  String? sessionId;
  String? agentId;
  Uint8List? lastAwareness;
  int lastEditMs = 0;
}

class _RelayRoom {
  _RelayRoom(this.key) : doc = createComposerDoc();

  final String key;
  final Doc doc;
  final List<RelayClient> peers = <RelayClient>[];

  bool isPeer(RelayClient client) => peers.contains(client);
}

/// 测试用的「内存版 Yjs 权威服务端中继」。
///
/// 每个房间维护真实 `Doc`（`createComposerDoc()` 预建五共享类型），按 Gateway
/// `gatewayws` 语义处理 `collab.sync` / `collab.awareness` / `presence.state`：
/// - SyncStep1 → 回 SyncStep2（按客户端 state vector 生成差量）；
/// - SyncStep2/Update → apply 到服务端 Doc，并把新产生的 delta 以 Sync Update
///   广播给同房间其他连接（不含发送者，模拟 Gateway）；
/// - Awareness 原样转发并缓存最后状态，新成员加入时补发已有成员快照；
/// - 新成员加入/离开时广播 `presence.state`。
class InMemoryYjsRelay {
  final Map<String, _RelayRoom> _rooms = <String, _RelayRoom>{};
  final List<RelayMessage> messageLog = <RelayMessage>[];

  RelayClient connectClient({
    required String userId,
    required String displayName,
    bool connected = true,
  }) {
    final client = RelayClient._(
      this,
      userId: userId,
      displayName: displayName,
      connected: connected,
    );
    return client;
  }

  List<RelayMessage> messagesFrom(RelayClient client) => messageLog
      .where((message) => identical(message.client, client))
      .toList(growable: false);

  int updateMessagesFrom(RelayClient client) => messageLog
      .where(
        (message) =>
            identical(message.client, client) &&
            message.type == CollabFrameTypes.sync &&
            message.msgType == CollabSyncMessageTypes.update,
      )
      .length;

  int syncStep1MessagesFrom(RelayClient client) => messageLog
      .where(
        (message) =>
            identical(message.client, client) &&
            message.type == CollabFrameTypes.sync &&
            message.msgType == CollabSyncMessageTypes.syncStep1,
      )
      .length;

  Doc? docFor(String roomKey) => _rooms[roomKey]?.doc;

  String wireTextFor(String roomKey) {
    final room = _rooms[roomKey];
    if (room == null) return '';
    return composerText(room.doc).toString();
  }

  void broadcastFrame(Map<String, dynamic> frame, {RelayClient? onlyTo}) {
    if (onlyTo != null) {
      onlyTo.transport.injectFrame(frame);
      return;
    }
    for (final room in _rooms.values) {
      for (final peer in List<RelayClient>.from(room.peers)) {
        peer.transport.injectFrame(frame);
      }
    }
  }

  void _onClientEnvelope(RelayClient client, Map<String, dynamic> envelope) {
    final type = envelope['type'];
    if (type is! String) return;
    final payload = _payloadOf(envelope);
    switch (type) {
      case CollabFrameTypes.sync:
        _handleSync(client, envelope, payload);
        break;
      case CollabFrameTypes.awareness:
        _handleAwareness(client, envelope, payload);
        break;
      default:
        break;
    }
  }

  Map<String, dynamic> _payloadOf(Map<String, dynamic> envelope) {
    final raw = envelope['payload'];
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  String? _stringOf(Object? raw) => raw is String ? raw : null;

  _RelayRoom _join(
    RelayClient client,
    String roomKey,
    String? sessionId,
    String? agentId,
  ) {
    final room = _rooms.putIfAbsent(roomKey, () => _RelayRoom(roomKey));
    var sub = client._subs[roomKey];
    if (sub == null) {
      sub = _PeerSub(
        roomKey: roomKey,
        sessionId: sessionId,
        agentId: agentId ?? 'main',
      );
      client._subs[roomKey] = sub;
    } else {
      if (sessionId != null && sessionId.isNotEmpty) {
        sub.sessionId = sessionId;
      }
      if (agentId != null && agentId.isNotEmpty) sub.agentId = agentId;
    }
    if (!room.isPeer(client)) {
      room.peers.add(client);
      // 新成员加入：补发已有成员缓存的 Awareness 快照（模拟 Gateway）。
      final others = room.peers
          .where((peer) => !identical(peer, client))
          .toList(growable: false);
      for (final other in others) {
        final otherSub = other._subs[roomKey];
        final cached = otherSub?.lastAwareness;
        if (otherSub == null || cached == null || cached.isEmpty) continue;
        client.transport.injectFrame(<String, dynamic>{
          'type': CollabFrameTypes.awareness,
          'channel': CollabFrameTypes.collabChannel,
          'payload': _peerPayload(sub),
          'bin': base64Encode(cached),
        });
      }
      _broadcastPresence(room);
    }
    return room;
  }

  Map<String, dynamic> _peerPayload(_PeerSub sub) => <String, dynamic>{
    'room_key': sub.roomKey,
    if (sub.sessionId != null && sub.sessionId!.isNotEmpty)
      'session_id': sub.sessionId,
    'agent_id': sub.agentId ?? 'main',
    'schema_version': 1,
  };

  void _handleSync(
    RelayClient client,
    Map<String, dynamic> envelope,
    Map<String, dynamic> payload,
  ) {
    final roomKey = _stringOf(payload['room_key']);
    if (roomKey == null || roomKey.isEmpty) return;
    final requestId = _stringOf(envelope['request_id']);
    final rawBin = envelope['bin'];
    if (rawBin is! String || rawBin.isEmpty) return;
    Uint8List bytes;
    try {
      bytes = base64Decode(rawBin);
    } catch (_) {
      _sendResponse(
        client,
        requestId,
        40001,
        'invalid base64',
        details: <String, dynamic>{'reason': 'INVALID_SYNC_BIN'},
      );
      return;
    }
    int msgType;
    Uint8List clientStateVector = Uint8List(0);
    Uint8List? updateBytes;
    try {
      final decoder = createDecoder(bytes);
      msgType = readVarUint(decoder);
      if (msgType == CollabSyncMessageTypes.syncStep1) {
        if (hasContent(decoder)) {
          clientStateVector = readVarUint8Array(decoder);
        }
      } else if (msgType == CollabSyncMessageTypes.syncStep2 ||
          msgType == CollabSyncMessageTypes.update) {
        updateBytes = readVarUint8Array(decoder);
      } else {
        _sendResponse(
          client,
          requestId,
          40001,
          'unknown sync message type',
          details: <String, dynamic>{'reason': 'UNKNOWN_SYNC_TYPE'},
        );
        return;
      }
    } catch (_) {
      _sendResponse(
        client,
        requestId,
        40001,
        'malformed sync bin',
        details: <String, dynamic>{'reason': 'MALFORMED_SYNC_BIN'},
      );
      return;
    }

    final room = _join(
      client,
      roomKey,
      _stringOf(payload['session_id']),
      _stringOf(payload['agent_id']),
    );
    final sub = client._subs[roomKey]!;
    sub.lastEditMs = DateTime.now().millisecondsSinceEpoch;
    messageLog.add(
      RelayMessage(
        client: client,
        type: CollabFrameTypes.sync,
        msgType: msgType,
        requestId: requestId,
      ),
    );

    if (msgType == CollabSyncMessageTypes.syncStep1) {
      final encoder = createEncoder();
      writeSyncStep2(encoder, room.doc, clientStateVector);
      final replyBin = toUint8Array(encoder);
      client.transport.injectFrame(<String, dynamic>{
        'type': CollabFrameTypes.sync,
        'channel': CollabFrameTypes.collabChannel,
        if (requestId != null && requestId.isNotEmpty) 'request_id': requestId,
        'payload': _peerPayload(sub),
        'bin': base64Encode(replyBin),
      });
      return;
    }

    final update = updateBytes;
    if (update == null || update.isEmpty) return;
    final beforeSv = encodeStateVector(room.doc);
    try {
      applyUpdate(room.doc, update, 'relay-remote');
    } catch (_) {
      _sendResponse(
        client,
        requestId,
        40001,
        'failed to apply update',
        details: <String, dynamic>{'reason': 'BAD_UPDATE'},
      );
      return;
    }
    final afterSv = encodeStateVector(room.doc);
    if (!_byteListEquals(beforeSv, afterSv)) {
      final delta = encodeStateAsUpdate(room.doc, beforeSv);
      final encoder = createEncoder();
      writeUpdate(encoder, delta);
      final deltaBin = base64Encode(toUint8Array(encoder));
      for (final peer in List<RelayClient>.from(room.peers)) {
        if (identical(peer, client)) continue;
        final peerSub = peer._subs[roomKey];
        if (peerSub == null) continue;
        peer.transport.injectFrame(<String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': _peerPayload(peerSub),
          'bin': deltaBin,
        });
      }
    }
  }

  void _handleAwareness(
    RelayClient client,
    Map<String, dynamic> envelope,
    Map<String, dynamic> payload,
  ) {
    final roomKey = _stringOf(payload['room_key']);
    if (roomKey == null || roomKey.isEmpty) return;
    final rawBin = envelope['bin'];
    if (rawBin is! String || rawBin.isEmpty) return;
    Uint8List bytes;
    try {
      bytes = base64Decode(rawBin);
    } catch (_) {
      return;
    }
    final room = _join(
      client,
      roomKey,
      _stringOf(payload['session_id']),
      _stringOf(payload['agent_id']),
    );
    final sub = client._subs[roomKey]!;
    sub.lastAwareness = Uint8List.fromList(bytes);
    sub.lastEditMs = DateTime.now().millisecondsSinceEpoch;
    messageLog.add(
      RelayMessage(
        client: client,
        type: CollabFrameTypes.awareness,
        requestId: _stringOf(envelope['request_id']),
      ),
    );
    final clientId = _stringOf(payload['client_id']) ?? client.userId;
    for (final peer in List<RelayClient>.from(room.peers)) {
      if (identical(peer, client)) continue;
      final peerSub = peer._subs[roomKey];
      if (peerSub == null) continue;
      final peerPayload = _peerPayload(peerSub)..['client_id'] = clientId;
      peer.transport.injectFrame(<String, dynamic>{
        'type': CollabFrameTypes.awareness,
        'channel': CollabFrameTypes.collabChannel,
        'payload': peerPayload,
        'bin': rawBin,
      });
    }
  }

  void _broadcastPresence(_RelayRoom room) {
    if (room.peers.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final users = <Map<String, dynamic>>[];
    final seen = <String>{};
    String? sessionId;
    for (final peer in room.peers) {
      final sub = peer._subs[room.key];
      if (sub == null) continue;
      sessionId ??= sub.sessionId;
      if (!seen.add(peer.userId)) continue;
      final editing = sub.lastEditMs > 0 && nowMs - sub.lastEditMs < 5000;
      users.add(<String, dynamic>{
        'user_id': peer.userId,
        'display_name': peer.displayName,
        'state': editing ? 'editing' : 'online',
      });
    }
    for (final peer in List<RelayClient>.from(room.peers)) {
      final sub = peer._subs[room.key];
      if (sub == null) continue;
      peer.transport.injectFrame(<String, dynamic>{
        'type': CollabFrameTypes.presence,
        'channel': CollabFrameTypes.presenceChannel,
        'payload': <String, dynamic>{
          'session_id': sessionId ?? '',
          'room_key': sub.roomKey,
          'users': users,
        },
      });
    }
  }

  void _sendResponse(
    RelayClient client,
    String? requestId,
    int code,
    String msg, {
    Map<String, dynamic>? details,
  }) {
    client.transport.injectFrame(<String, dynamic>{
      'type': CollabFrameTypes.response,
      'channel': CollabFrameTypes.systemChannel,
      if (requestId != null && requestId.isNotEmpty) 'request_id': requestId,
      'payload': <String, dynamic>{
        'code': code,
        'msg': msg,
        'data': <String, dynamic>{},
        'details': ?details,
      },
    });
  }

  void _leaveClient(RelayClient client) {
    for (final roomKey in client._subs.keys.toList(growable: false)) {
      final room = _rooms[roomKey];
      if (room == null) continue;
      room.peers.remove(client);
      if (room.peers.isNotEmpty) {
        _broadcastPresence(room);
      }
    }
    client._subs.clear();
  }

  void disconnectClient(RelayClient client) {
    _leaveClient(client);
  }

  void dispose() {
    for (final room in _rooms.values) {
      try {
        room.doc.destroy();
      } catch (_) {
        // ignore
      }
    }
    _rooms.clear();
  }

  bool _byteListEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// 中继上的一个客户端连接。
class RelayClient {
  RelayClient._(
    this.relay, {
    required this.userId,
    required this.displayName,
    required bool connected,
  }) : transport = FakeCollabTransport(connected: connected) {
    transport.onSend = (envelope) => relay._onClientEnvelope(this, envelope);
  }

  final InMemoryYjsRelay relay;
  final String userId;
  final String displayName;
  final FakeCollabTransport transport;
  final Map<String, _PeerSub> _subs = <String, _PeerSub>{};

  /// 断线：停止投递入站帧并从房间成员表移除（触发 presence 更新）。
  void goOffline() {
    transport.setConnected(false);
    relay._leaveClient(this);
  }

  /// 恢复连接（模拟 WS 重连成功）。
  void goOnline() {
    transport.setConnected(true);
  }

  /// 仅为断线测试：断开网络但保留服务端房间成员（模拟对端仍在服务端房间）。
  void goOfflineWithoutLeavingRoom() {
    transport.setConnected(false);
  }
}

/// 15–25ms 条件轮询等待（带总超时，禁止长时间盲等）。
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 4),
  Duration interval = const Duration(milliseconds: 15),
  String? description,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('waitUntil timeout${description == null ? '' : ': $description'}');
    }
    await Future<void>.delayed(interval);
  }
}

Future<void> settleMicrotasks([int ms = 20]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

/// 测试客户端：独立内存 Drift DB + 独立 ComposerDraftController。
class CollabTestClient {
  CollabTestClient({
    required this.db,
    required this.controller,
    required this.relayClient,
  });

  final AppDatabase db;
  final ComposerDraftController controller;
  final RelayClient relayClient;

  FakeCollabTransport get transport => relayClient.transport;

  Future<void> disposeController() async {
    controller.dispose();
    await controller.awaitPersistence();
    await db.close();
  }
}

Future<CollabTestClient> createTestClient({
  required InMemoryYjsRelay relay,
  required DraftScope scope,
  required String userId,
  required String displayName,
  required DraftFileStore fileStore,
  bool connected = true,
}) async {
  final db = await cs.openMemoryDb();
  final controller = ComposerDraftController(
    scope: scope,
    database: db,
    fileStore: fileStore,
    throttle: const Duration(milliseconds: 20),
    selectionDebounce: const Duration(milliseconds: 10),
  );
  await controller.load();
  final relayClient = relay.connectClient(
    userId: userId,
    displayName: displayName,
    connected: connected,
  );
  return CollabTestClient(
    db: db,
    controller: controller,
    relayClient: relayClient,
  );
}

/// 共享房间草稿作用域（测试多人同一房间）。
DraftScope sharedSessionScope({
  String hostId = 'host-1',
  String owner = 'u_alice',
  String sessionId = 'sess-collab',
  String agentId = 'main',
}) {
  return DraftScope.session(
    hostId: hostId,
    ownerUserKey: owner,
    sessionId: sessionId,
    agentId: agentId,
    mode: DraftModes.shared,
  );
}

/// 个人房间草稿作用域（跨设备同步同 owner）。
DraftScope personalSessionScope({
  String hostId = 'host-1',
  String owner = 'u_alice',
  String sessionId = 'sess-collab',
  String agentId = 'main',
}) {
  return DraftScope.session(
    hostId: hostId,
    ownerUserKey: owner,
    sessionId: sessionId,
    agentId: agentId,
    mode: DraftModes.personal,
  );
}

void configureDynamicTestDrift() => cs.configureTestDrift();

Future<File> writeTempCollabFile(Directory dir, String name, List<int> bytes) =>
    cs.writeTempFile(dir, name, bytes);

Directory createCollabTempDir() =>
    Directory.systemTemp.createTempSync('collab_test_');

void deleteCollabTempDir(Directory dir) => cs.deleteTempDirSync(dir);

DraftFileStore createCollabFileStore(Directory dir) => cs.tempFileStore(dir);
