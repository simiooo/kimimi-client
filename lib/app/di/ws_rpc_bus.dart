import 'dart:async';

import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:ulid/ulid.dart';

import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

/// 把 Gateway WSS 上的 RPC 式请求（发送带 `request_id` 信封，收 `type == 'response'`）
/// 与按 `request_id` 匹配的响应关联起来。用于 Swarm 的 `task.watch`/`task.stop` 等命令。
class WsRpcBus {
  WsRpcBus({
    required this.transport,
    this.timeout = const Duration(seconds: 10),
    String Function()? idGenerator,
  }) : _idGenerator = idGenerator ?? (() => Ulid().toString()) {
    _frameSub = transport.frames.listen(_onFrame, onError: (_) {});
    _connSub = transport.connectionSnapshots.listen(_onConnection);
  }

  final SyncTransport transport;
  final Duration timeout;
  final String Function() _idGenerator;

  final Map<String, _PendingRpc> _pending = <String, _PendingRpc>{};
  StreamSubscription<Map<String, dynamic>>? _frameSub;
  StreamSubscription<ConnectionSnapshot>? _connSub;
  bool _disposed = false;

  int get pendingCount => _pending.length;

  void _onFrame(Map<String, dynamic> frame) {
    if (_disposed || frame['type'] != 'response') return;
    final requestId = frame['request_id'];
    if (requestId is! String || requestId.isEmpty) return;
    final entry = _pending.remove(requestId);
    if (entry == null) return;
    entry.timer?.cancel();
    final rawPayload = frame['payload'];
    final payload = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : const <String, dynamic>{};
    final rawCode = payload['code'];
    final code = rawCode is int
        ? rawCode
        : (rawCode is num ? rawCode.toInt() : -1);
    final msg = (payload['msg'] ?? '').toString();
    final details = payload['details'] is Map
        ? Map<String, dynamic>.from(payload['details'] as Map)
        : null;
    if (code != 0) {
      entry.completer.completeError(
        CommandException(
          code: code,
          message: msg,
          httpStatus: 200,
          details: details,
        ),
      );
      return;
    }
    final rawData = payload['data'];
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : (rawData != null
              ? <String, dynamic>{'value': rawData}
              : <String, dynamic>{});
    entry.completer.complete(data);
  }

  void _onConnection(ConnectionSnapshot snapshot) {
    if (_disposed) return;
    if (snapshot.phase == ConnectionPhase.disconnected ||
        snapshot.phase == ConnectionPhase.offline) {
      _failAll('connection lost before response');
    }
  }

  void _failAll(String message) {
    final entries = _pending.values.toList(growable: false);
    _pending.clear();
    for (final e in entries) {
      e.timer?.cancel();
      if (!e.completer.isCompleted) {
        e.completer.completeError(CommandException(code: -1, message: message));
      }
    }
  }

  /// 发送一条 WS 命令并等待同 `request_id` 的 `response`。
  Future<Map<String, dynamic>> sendCommand(
    String type,
    Map<String, dynamic> payload, {
    String channel = 'sync',
    Duration? timeout,
  }) {
    if (_disposed) {
      return Future<Map<String, dynamic>>.error(
        StateError('WsRpcBus is disposed'),
      );
    }
    if (!transport.isConnected) {
      return Future<Map<String, dynamic>>.error(
        const CommandException(code: -1, message: 'not connected'),
      );
    }
    final requestId = _idGenerator();
    final completer = Completer<Map<String, dynamic>>();
    final timer = Timer(timeout ?? this.timeout, () {
      final entry = _pending.remove(requestId);
      if (entry != null && !entry.completer.isCompleted) {
        entry.completer.completeError(
          TimeoutException(
            'WS command timed out: $type',
            timeout ?? this.timeout,
          ),
        );
      }
    });
    _pending[requestId] = _PendingRpc(completer: completer, timer: timer);

    final sent = transport.sendFrame(<String, dynamic>{
      'type': type,
      'request_id': requestId,
      'channel': channel,
      'payload': payload,
    });
    if (!sent) {
      timer.cancel();
      _pending.remove(requestId);
      if (!completer.isCompleted) {
        completer.completeError(
          const CommandException(code: -1, message: 'sendFrame returned false'),
        );
      }
    }
    return completer.future;
  }

  /// 直接匹配 Swarm `TaskCommandSender` 类型签名的方法。
  Future<Map<String, dynamic>> taskCommand(
    String type,
    Map<String, dynamic> payload,
  ) {
    return sendCommand(type, payload, channel: 'sync');
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _frameSub?.cancel();
    _frameSub = null;
    _connSub?.cancel();
    _connSub = null;
    _failAll('WsRpcBus disposed');
  }
}

class _PendingRpc {
  _PendingRpc({required this.completer, this.timer});

  final Completer<Map<String, dynamic>> completer;
  final Timer? timer;
}

/// 从 `SyncEngine.eventBus` 过滤出指定会话的上游扁平帧流（供 Swarm 控制器使用）。
/// `agentId` 为空时不过滤 agent_id（子 agent 相关帧全部转发，由 Swarm 控制器自己筛类型）。
Stream<Map<String, dynamic>> swarmEventsForSession(
  Stream<SessionEvent> sessionEvents,
  String sessionId, {
  String? agentId,
}) {
  return sessionEvents
      .where((e) => e is SessionStreamEvent && e.sessionId == sessionId)
      .map((e) => (e as SessionStreamEvent).payload)
      .where((payload) {
        if (agentId == null) return true;
        final aid = payload['agent_id'];
        return aid == null || aid == agentId;
      });
}
