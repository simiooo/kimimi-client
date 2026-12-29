import 'package:kimi_client/core/connection/connection_state.dart';

/// 同步层与连接层之间的最小传输抽象：
/// - 生产由 [GatewaySocket] 实现；
/// - 单测可注入 fake transport 直接驱动帧与在线/离线事件。
abstract interface class SyncTransport {
  bool get isConnected;

  /// 发送一帧 JSON 消息；未连接或已释放时返回 false。
  bool sendFrame(Map<String, dynamic> frame);

  Stream<ConnectionSnapshot> get connectionSnapshots;

  /// 已解码的服务端帧流（广播）。
  Stream<Map<String, dynamic>> get frames;

  /// 立即发送一次 `sync.digest` 并开始 ack 超时计时；未连接时为 no-op。
  void requestDigest();
}
