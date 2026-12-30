import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/os_deep_link_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const platformSide = MethodChannel(kDeepLinkChannelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformSide, null);
  });

  test('冷启动 getInitialLink 只消费一次，热启动 onDeepLink 正常转发', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var initialCalls = 0;
    messenger.setMockMethodCallHandler(platformSide, (call) async {
      if (call.method == 'getInitialLink') {
        initialCalls++;
        // 原生侧读取后立即置空：后续调用返回 null。
        return initialCalls == 1
            ? 'http://192.168.1.8:18800/connect#b=K7M9-2Q4X'
            : null;
      }
      return null;
    });

    final links = <String>[];
    final bridge = OsDeepLinkBridge(
      onLink: (raw) async {
        links.add(raw);
      },
    );
    await bridge.start();
    await bridge.start();
    expect(initialCalls, 1);
    expect(links, ['http://192.168.1.8:18800/connect#b=K7M9-2Q4X']);

    const codec = StandardMethodCodec();
    await messenger.handlePlatformMessage(
      kDeepLinkChannelName,
      codec.encodeMethodCall(
        const MethodCall(
          'onDeepLink',
          'kimiapp://invite?url=http%3A%2F%2F192.168.1.8%3A18800&code=ABC123',
        ),
      ),
      (_) {},
    );
    expect(links, hasLength(2));
    expect(links.last, startsWith('kimiapp://invite'));

    bridge.dispose();
    await messenger.handlePlatformMessage(
      kDeepLinkChannelName,
      codec.encodeMethodCall(
        const MethodCall('onDeepLink', 'kimiapp://invite?code=XYZ'),
      ),
      (_) {},
    );
    expect(links, hasLength(2));
  });

  test('无原生实现时 start 安全忽略，onLink 异常不回抛平台', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final links = <String>[];
    final bridge = OsDeepLinkBridge(
      onLink: (raw) async {
        links.add(raw);
        throw StateError('boom');
      },
    );
    await bridge.start();
    expect(links, isEmpty);

    const codec = StandardMethodCodec();
    await messenger.handlePlatformMessage(
      kDeepLinkChannelName,
      codec.encodeMethodCall(
        const MethodCall('onDeepLink', 'kimiapp://bootstrap?token=K7M9-2Q4X'),
      ),
      (_) {},
    );
    expect(links, hasLength(1));
    expect(links.single, 'kimiapp://bootstrap?token=K7M9-2Q4X');

    // 非字符串参数与未知方法不应触发回调。
    await messenger.handlePlatformMessage(
      kDeepLinkChannelName,
      codec.encodeMethodCall(const MethodCall('onDeepLink', 42)),
      (_) {},
    );
    await messenger.handlePlatformMessage(
      kDeepLinkChannelName,
      codec.encodeMethodCall(const MethodCall('unknownMethod', 'x')),
      (_) {},
    );
    expect(links, hasLength(1));
    bridge.dispose();
  });
}
