import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/gateway_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'support/fake_websocket_channel.dart';

GatewaySocket buildSocket(
  FakeChannelFactory factory, {
  WebSocketTokenProvider? tokenProvider,
  WsAuthMode authMode = WsAuthMode.header,
  Duration pingInterval = const Duration(hours: 1),
  Duration staleTimeout = const Duration(hours: 1),
  Duration digestInterval = const Duration(hours: 1),
  Duration digestAckTimeout = const Duration(seconds: 5),
  Duration connectTimeout = const Duration(seconds: 2),
  bool autoReconnect = true,
  Duration backoffBase = const Duration(milliseconds: 20),
  Duration backoffCap = const Duration(milliseconds: 100),
  FixedRandom? random,
  FutureOr<bool> Function()? onAuthRequired,
  Stream<List<ConnectivityResult>>? connectivityStream,
  FutureOr<Map<String, dynamic>> Function()? digestPayloadProvider,
}) {
  return GatewaySocket(
    urlBuilder: () => Uri.parse('wss://example.test/api/v1/ws'),
    tokenProvider: tokenProvider,
    authMode: authMode,
    channelFactory: factory.call,
    pingInterval: pingInterval,
    staleTimeout: staleTimeout,
    digestInterval: digestInterval,
    digestAckTimeout: digestAckTimeout,
    connectTimeout: connectTimeout,
    autoReconnect: autoReconnect,
    backoffBase: backoffBase,
    backoffCap: backoffCap,
    random: random ?? FixedRandom(doubleValue: 0.5),
    onAuthRequired: onAuthRequired,
    digestPayloadProvider: digestPayloadProvider,
    connectivityStream: connectivityStream,
    listenConnectivity: false,
  );
}

void main() {
  test('并发 connect 幂等只建一条连接，dispose 幂等', () async {
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) => FakeWebSocketChannel(completeReady: false),
    );
    final socket = buildSocket(factory);
    final f1 = socket.connect();
    final f2 = socket.connect();
    await waitUntil(() => factory.channels.length == 1);
    expect(factory.channels.length, 1);
    factory.channels.first.markReady();
    await Future.wait([f1, f2]);
    expect(socket.isConnected, isTrue);
    expect(socket.current.phase, ConnectionPhase.online);
    expect(factory.channels.length, 1);

    socket.dispose();
    socket.dispose();
    expect(socket.isDisposed, isTrue);
    expect(factory.channels.first.closeCalls, greaterThanOrEqualTo(1));
    await expectLater(socket.connect(), throwsA(isA<StateError>()));
  });

  test('connect 进行中 dispose 不产生孤儿 socket 或异常', () async {
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) => FakeWebSocketChannel(completeReady: false),
    );
    final socket = buildSocket(factory);
    final phases = <ConnectionPhase>[];
    final sub = socket.snapshots.listen((s) => phases.add(s.phase));
    final pending = socket.connect();
    await waitUntil(() => factory.channels.length == 1);
    socket.dispose();
    socket.dispose();
    expect(factory.channels.first.closeCalls, greaterThanOrEqualTo(1));
    factory.channels.first.markReady();
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(phases.contains(ConnectionPhase.online), isFalse);
    expect(socket.isConnected, isFalse);
    await sub.cancel();
  });

  test('鉴权头使用 Bearer token，子协议模式使用 kimi-code.bearer.<token>', () async {
    final headerFactory = FakeChannelFactory();
    final headerSocket = buildSocket(
      headerFactory,
      tokenProvider: () => 'secret-token',
    );
    await headerSocket.connect();
    expect(
      headerFactory.headers.first?['Authorization'],
      'Bearer secret-token',
    );
    headerSocket.dispose();

    final protocolFactory = FakeChannelFactory();
    final protocolSocket = buildSocket(
      protocolFactory,
      tokenProvider: () => 'secret-token',
      authMode: WsAuthMode.subprotocol,
    );
    await protocolSocket.connect();
    expect(
      protocolFactory.protocols.first,
      contains('kimi-code.bearer.secret-token'),
    );
    expect(protocolFactory.headers.first?['Authorization'], isNull);
    protocolSocket.dispose();
  });

  test('心跳 ping/pong 更新 RTT 与 lastSeen', () async {
    final factory = FakeChannelFactory();
    final socket = buildSocket(
      factory,
      pingInterval: const Duration(milliseconds: 40),
    );
    await socket.connect();
    await waitUntil(
      () => factory.channels.first.sentFramesOfType('ping').isNotEmpty,
    );
    final ping = factory.channels.first.sentFramesOfType('ping').first;
    expect(ping['channel'], 'system');
    final ts = (ping['payload'] as Map)['ts_ms'] as int;
    factory.channels.first.pushFrame({
      'type': 'pong',
      'channel': 'system',
      'payload': {'ts_ms': ts},
    });
    await waitUntil(() => socket.current.rttMs != null);
    expect(socket.current.rttMs!, greaterThanOrEqualTo(0));
    expect(socket.current.phase, ConnectionPhase.online);
    socket.dispose();
  });

  test('超时未收到任何服务端帧判定 stale 主动断开并重连', () async {
    final factory = FakeChannelFactory();
    final socket = buildSocket(
      factory,
      staleTimeout: const Duration(milliseconds: 80),
    );
    await socket.connect();
    expect(factory.channels.length, 1);
    await waitUntil(() => factory.channels.length >= 2);
    expect(socket.current.phase, ConnectionPhase.online);
    socket.dispose();
  });

  test('sync.digest 5s 未收到 digest_ack 判定半开强制重连', () async {
    final factory = FakeChannelFactory();
    var digestSeen = 0;
    final socket = buildSocket(
      factory,
      digestInterval: const Duration(milliseconds: 40),
      digestAckTimeout: const Duration(milliseconds: 25),
      digestPayloadProvider: () {
        digestSeen++;
        return {
          'items': [
            {'session_id': 's1', 'agent_id': 'main', 'cursor': 'opaque-1'},
          ],
          'list_rev': 7,
        };
      },
    );
    await socket.connect();
    await waitUntil(() => factory.channels.length >= 2);
    expect(digestSeen, greaterThanOrEqualTo(1));
    final firstDigest = factory.channels.first.sentFramesOfType('sync.digest');
    expect(firstDigest, isNotEmpty);
    expect(firstDigest.first['channel'], 'sync');
    final payload = firstDigest.first['payload'] as Map;
    expect(payload['list_rev'], 7);
    socket.dispose();
  });

  test('收到 digest_ack 取消 ack 超时，不触发重连', () async {
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) {
        final channel = FakeWebSocketChannel();
        channel.onClientAdded = (data) {
          final decoded = jsonDecode(data as String) as Map<String, dynamic>;
          if (decoded['type'] == 'sync.digest') {
            scheduleMicrotask(() {
              channel.pushFrame({
                'type': 'digest_ack',
                'channel': 'sync',
                'payload': {'ok': true, 'list_rev': 0},
              });
            });
          }
        };
        return channel;
      },
    );
    final socket = buildSocket(
      factory,
      digestInterval: const Duration(milliseconds: 30),
      digestAckTimeout: const Duration(milliseconds: 25),
    );
    await socket.connect();
    await waitUntil(
      () => factory.channels.first.sentFramesOfType('sync.digest').length >= 2,
    );
    expect(factory.channels.length, 1);
    expect(socket.current.phase, ConnectionPhase.online);
    socket.dispose();
  });

  test('断网→联网立即重连并取消退避计时器', () async {
    final controller = StreamController<List<ConnectivityResult>>();
    final factory = FakeChannelFactory(
      builder: (index, _, _, _) => index == 0
          ? FakeWebSocketChannel(completeReady: false)
          : FakeWebSocketChannel(),
    );
    final socket = buildSocket(
      factory,
      connectivityStream: controller.stream,
      backoffBase: const Duration(seconds: 10),
      backoffCap: const Duration(seconds: 10),
    );
    final connectFuture = socket.connect();
    await waitUntil(() => factory.channels.length == 1);
    factory.channels.first.markReadyError(WebSocketChannelException('offline'));
    await connectFuture;
    await waitUntil(() => socket.current.phase == ConnectionPhase.reconnecting);
    final nextRetryAt = socket.current.nextRetryAtMs;
    expect(nextRetryAt, isNotNull);
    expect(socket.current.attempt, 1);

    controller.add(<ConnectivityResult>[ConnectivityResult.wifi]);
    await waitUntil(() => factory.channels.length == 2);
    await waitUntil(() => socket.current.phase == ConnectionPhase.online);
    expect(socket.current.attempt, 0);
    socket.dispose();
    await controller.close();
  });

  test('后台→前台 resumed 未在线立即重连，在线立即发 ping/digest', () async {
    final controller = StreamController<List<ConnectivityResult>>();
    final factory = FakeChannelFactory(
      builder: (index, _, _, _) => index == 0
          ? FakeWebSocketChannel(completeReady: false)
          : FakeWebSocketChannel(),
    );
    final socket = buildSocket(
      factory,
      connectivityStream: controller.stream,
      backoffBase: const Duration(seconds: 10),
      backoffCap: const Duration(seconds: 10),
    );
    final connectFuture = socket.connect();
    await waitUntil(() => factory.channels.length == 1);
    factory.channels.first.markReadyError(Exception('closed'));
    await connectFuture;
    await waitUntil(() => socket.current.phase == ConnectionPhase.reconnecting);
    socket.onAppResumed();
    await waitUntil(() => factory.channels.length == 2);
    await waitUntil(() => socket.current.phase == ConnectionPhase.online);
    final online = factory.channels[1];
    online.rawSent.clear();
    socket.onAppResumed();
    await waitUntil(
      () =>
          online.sentFramesOfType('ping').isNotEmpty &&
          online.sentFramesOfType('sync.digest').isNotEmpty,
    );
    socket.dispose();
    await controller.close();
  });

  test('4401 鉴权关闭触发单飞 onAuthRequired 后重连', () async {
    var authCalls = 0;
    final factory = FakeChannelFactory();
    final socket = buildSocket(
      factory,
      onAuthRequired: () async {
        authCalls++;
        return true;
      },
    );
    await socket.connect();
    expect(factory.channels.length, 1);
    factory.channels.first.simulateServerClose(code: 4401, reason: 'unauth');
    await waitUntil(() => factory.channels.length >= 2);
    await waitUntil(() => socket.current.phase == ConnectionPhase.online);
    expect(authCalls, 1);
    socket.dispose();
  });

  test('reconnectNow 突破鉴权冷却锁，在凭据恢复后立即重连成功', () async {
    var tokenValid = false;
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) {
        final c = FakeWebSocketChannel(completeReady: false);
        if (tokenValid) {
          Future<void>.microtask(() => c.markReady());
        } else {
          Future<void>.microtask(
            () => c.markReadyError(Exception('401 Unauthorized')),
          );
        }
        return c;
      },
    );
    final socket = GatewaySocket(
      urlBuilder: () => Uri.parse('wss://example.test/api/v1/ws'),
      tokenProvider: () async => tokenValid ? 'good-token' : 'expired-token',
      channelFactory: factory.call,
      pingInterval: const Duration(hours: 1),
      staleTimeout: const Duration(hours: 1),
      digestInterval: const Duration(hours: 1),
      onAuthRequired: () async => true,
      listenConnectivity: false,
    );

    unawaited(socket.connect());
    await waitUntil(
      () =>
          socket.current.phase == ConnectionPhase.offline &&
          socket.current.authRequired,
    );
    expect(factory.channels.length, greaterThanOrEqualTo(2));

    final countAtLock = factory.channels.length;
    socket.onAppResumed();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(factory.channels.length, countAtLock);

    tokenValid = true;
    socket.reconnectNow();
    await waitUntil(() => socket.current.phase == ConnectionPhase.online);
    expect(factory.channels.length, greaterThan(countAtLock));
    expect(socket.current.authRequired, isFalse);

    socket.dispose();
  });

  test('临时刷新失败不进入鉴权冷却锁，Gateway 恢复后自动重连上线', () async {
    var serviceReady = false;
    var authCalls = 0;
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) {
        final c = FakeWebSocketChannel(completeReady: false);
        if (serviceReady) {
          Future<void>.microtask(() => c.markReady());
        } else {
          Future<void>.microtask(
            () => c.markReadyError(Exception('401 Unauthorized')),
          );
        }
        return c;
      },
    );
    final socket = GatewaySocket(
      urlBuilder: () => Uri.parse('wss://example.test/api/v1/ws'),
      tokenProvider: () async => 'token',
      channelFactory: factory.call,
      pingInterval: const Duration(hours: 1),
      staleTimeout: const Duration(hours: 1),
      digestInterval: const Duration(hours: 1),
      backoffBase: const Duration(milliseconds: 10),
      backoffCap: const Duration(milliseconds: 30),
      onAuthRequired: () async {
        authCalls++;
        if (!serviceReady) throw const TransientAuthRefreshException();
        return true;
      },
      listenConnectivity: false,
    );

    unawaited(socket.connect());
    // 连续经历多轮临时失败（超过 maxAuthRefreshAttempts=2）仍不得进入 offline 冷却锁。
    await waitUntil(() => authCalls >= 4);
    expect(socket.current.authRequired, isFalse);
    expect(socket.current.phase, isNot(ConnectionPhase.offline));

    serviceReady = true;
    await waitUntil(
      () => socket.current.phase == ConnectionPhase.online,
      timeout: const Duration(seconds: 3),
    );
    expect(socket.current.authRequired, isFalse);
    socket.dispose();
  });

  test('42901 上游冷却通知不影响本 WS 连接', () async {
    final factory = FakeChannelFactory();
    final socket = buildSocket(factory);
    await socket.connect();
    factory.channels.first.pushFrame({
      'type': 'gateway.notice',
      'channel': 'system',
      'payload': {
        'code': 42901,
        'severity': 'warning',
        'message': 'upstream cooling down',
        'upstream_status': 'degraded',
      },
    });
    await waitUntil(() => socket.current.upstreamDegraded);
    expect(socket.isConnected, isTrue);
    expect(factory.channels.length, 1);
    socket.dispose();
  });

  test('Full Jitter 退避范围（base*2^attempt 上限）且重连成功 attempt 清零', () async {
    var now = 1000;
    final factory = FakeChannelFactory(
      builder: (_, _, _, _) => FakeWebSocketChannel(completeReady: false),
    );
    final socket = GatewaySocket(
      urlBuilder: () => Uri.parse('wss://example.test/api/v1/ws'),
      channelFactory: factory.call,
      pingInterval: const Duration(hours: 1),
      staleTimeout: const Duration(hours: 1),
      digestInterval: const Duration(hours: 1),
      backoffBase: const Duration(milliseconds: 100),
      backoffCap: const Duration(milliseconds: 300),
      random: FixedRandom(doubleValue: 0.5),
      nowMs: () => now,
      listenConnectivity: false,
    );

    Future<void> failCurrent(int expectedAttempt) async {
      final connectFuture = socket.connect();
      await waitUntil(() => factory.channels.length == expectedAttempt);
      factory.channels.last.markReadyError(
        WebSocketChannelException('connect failed'),
      );
      await connectFuture;
      await waitUntil(() => socket.current.attempt == expectedAttempt);
    }

    await failCurrent(1);
    // attempt index 0: uniform(0, 100ms) * 0.5 = 50ms
    expect(socket.current.phase, ConnectionPhase.reconnecting);
    expect(socket.current.isWeakNetwork, isTrue);
    expect(socket.current.nextRetryAtMs, 1050);

    now = 2000;
    await failCurrent(2);
    // attempt index 1: uniform(0, 200ms) * 0.5 = 100ms
    expect(socket.current.nextRetryAtMs, 2100);

    now = 3000;
    await failCurrent(3);
    // attempt index 2: uniform(0, min(300ms, 400ms)) * 0.5 = 150ms
    expect(socket.current.nextRetryAtMs, 3150);

    now = 4000;
    final successFuture = socket.connect();
    await waitUntil(() => factory.channels.length == 4);
    factory.channels.last.markReady();
    await successFuture;
    await waitUntil(() => socket.current.phase == ConnectionPhase.online);
    expect(socket.current.attempt, 0);
    expect(socket.current.nextRetryAtMs, isNull);
    expect(socket.current.isWeakNetwork, isFalse);
    socket.dispose();
  });
}
