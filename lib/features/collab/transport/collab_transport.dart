import 'dart:async';

import '../../../core/connection/gateway_socket.dart';

/// 协同会话依赖的窄传输接口（便于单测注入）。
///
/// 实现只需要提供：当前是否在线、同步发送一个 WS 信封、以及入站帧流。
/// 入站帧可以是全量帧（包含 system/sync/presence 等），会话与管理器按 `type`
/// 自行过滤。
abstract class CollabTransport {
  /// 底层连接当前是否可写。
  bool get isConnected;

  /// 同步发送一帧 WS 信封；返回是否成功写入底层通道。
  bool sendEnvelope(Map<String, dynamic> envelope);

  /// 入站帧流（建议广播流）。
  Stream<Map<String, dynamic>> get frames;

  /// 可选：连接在线状态变化（true=在线）。默认不提供，由上层显式调用
  /// `CollabSessionManager.onTransportConnected()` 驱动重连恢复。
  Stream<bool>? get connectionChanges => null;
}

/// 把 [GatewaySocket] 适配为 [CollabTransport]。
///
/// `GatewaySocket.frames` 是广播流，`sendFrame` 同步返回是否写入。
/// `connectionSnapshots` 被映射为在线状态流，供管理器自动触发重连双向补齐。
class GatewaySocketCollabTransport implements CollabTransport {
  GatewaySocketCollabTransport(this.socket);

  final GatewaySocket socket;

  Stream<bool>? _connectionChanges;

  @override
  bool get isConnected => socket.isConnected;

  @override
  bool sendEnvelope(Map<String, dynamic> envelope) =>
      socket.sendFrame(envelope);

  @override
  Stream<Map<String, dynamic>> get frames => socket.frames;

  @override
  Stream<bool>? get connectionChanges =>
      _connectionChanges ??= socket.connectionSnapshots.map((s) => s.isOnline);
}
