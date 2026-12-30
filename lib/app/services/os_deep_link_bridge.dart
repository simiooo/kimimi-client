import 'package:flutter/services.dart';

/// 原生深链通道名（与 Android `MainActivity` 保持一致）。
const String kDeepLinkChannelName = 'kimimi/deep_links';

/// 把 Android 原生收到的 `VIEW` 深链（冷启动 + 热启动 `onNewIntent`）
/// 桥接到 Dart 侧的深链处理回调。
///
/// 冷启动的 `getInitialLink` 在原生侧只消费一次（读取后置空），热启动通过
/// `onDeepLink` 回调转发。测试可注入自定义 [channel]。
class OsDeepLinkBridge {
  OsDeepLinkBridge({required this.onLink, MethodChannel? channel})
    : channel = channel ?? const MethodChannel(kDeepLinkChannelName);

  final Future<void> Function(String raw) onLink;
  final MethodChannel channel;

  bool _started = false;
  bool _disposed = false;

  /// 注册原生回调并拉取冷启动链接；重复调用幂等。
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    channel.setMethodCallHandler(_handleMethodCall);
    try {
      final initial = await channel.invokeMethod<String>('getInitialLink');
      if (_disposed) return;
      final trimmed = initial?.trim() ?? '';
      if (trimmed.isNotEmpty) await _dispatch(trimmed);
    } catch (_) {
      // 测试环境或无原生实现时安全忽略。
    }
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (_disposed) return null;
    if (call.method == 'onDeepLink') {
      final args = call.arguments;
      if (args is String && args.trim().isNotEmpty) {
        await _dispatch(args);
      }
    }
    return null;
  }

  Future<void> _dispatch(String raw) async {
    if (_disposed) return;
    try {
      await onLink(raw);
    } catch (_) {
      // 深链回调异常不得回抛给平台。
    }
  }

  /// 释放原生回调；幂等。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    channel.setMethodCallHandler(null);
  }
}
