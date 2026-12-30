import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/host_runtime.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/gateway_socket.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';

class _FakeGatewaySocket extends GatewaySocket {
  _FakeGatewaySocket()
    : super(
        urlBuilder: () => Uri.parse('ws://127.0.0.1:1/api/v1/ws'),
        listenConnectivity: false,
        autoReconnect: false,
      );

  int connectCalls = 0;
  int reconnectNowCalls = 0;
  bool disposed = false;

  @override
  Stream<ConnectionSnapshot> get connectionSnapshots =>
      const Stream<ConnectionSnapshot>.empty();

  @override
  Stream<Map<String, dynamic>> get frames =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  bool get isConnected => false;

  @override
  Future<void> connect() async {
    connectCalls++;
  }

  @override
  void reconnectNow() {
    reconnectNowCalls++;
  }

  @override
  void updateDigestPayloadProvider(
    FutureOr<Map<String, dynamic>> Function() provider,
  ) {}

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

void main() {
  late AppDatabase db;
  late List<FakeHttpClientAdapter> adapters;
  late HostSessionHub hub;
  late Map<String, _FakeGatewaySocket> socketsByBaseUrl;
  late AppServices services;

  Future<AppHostProfile> seedHost(
    String hostId, {
    required String name,
    required String baseUrl,
    required HostMode mode,
    bool enabled = true,
  }) async {
    await HostProfileRepository(db).upsertHost(
      hostId: hostId,
      name: name,
      mode: mode.wireValue,
      nowMs: 1,
      lanBaseUrl: baseUrl,
      activeBaseUrl: baseUrl,
      enabled: enabled,
    );
    final row = await HostProfileRepository(db).getHost(hostId);
    return AppHostProfile.fromRow(row!);
  }

  Future<AppServices> createServices({bool enableNetworkIO = true}) async {
    db = AppDatabase(NativeDatabase.memory());
    adapters = <FakeHttpClientAdapter>[];
    socketsByBaseUrl = <String, _FakeGatewaySocket>{};
    hub = HostSessionHub(
      db: db,
      adapterFactory: () {
        final adapter = FakeHttpClientAdapter();
        adapter.fallback = (request) =>
            FakeHttpClientAdapter.responseJson(<String, dynamic>{
              'code': 0,
              'msg': 'ok',
              'data': <String, dynamic>{'ok': true},
            });
        adapters.add(adapter);
        return adapter;
      },
    );
    final runtimeManager = HostRuntimeManager(
      db: db,
      hub: hub,
      socketFactory: (baseUrl) =>
          socketsByBaseUrl.putIfAbsent(baseUrl, _FakeGatewaySocket.new),
    );
    final authStore = InMemoryAuthCredentialStore();
    final secure = InMemorySecureCredentialStore();
    final created = AppServices.create(
      db: db,
      secureCredentialStore: secure,
      authCredentialStore: authStore,
      hostHub: hub,
      runtimeManager: runtimeManager,
      enableNetworkIO: enableNetworkIO,
    );
    addTearDown(() async {
      await created.dispose();
      await db.close();
    });
    return created;
  }

  test('reconnectHostNow 在 runtime 尚未创建时启动 runtime、触发重连与探活', () async {
    services = await createServices();
    await seedHost(
      'h1',
      name: '家中电脑',
      baseUrl: 'http://127.0.0.1:18800',
      mode: HostMode.gateway,
    );
    await services.authCredentialStore.write(
      AuthCredentialKeys.accessToken('h1'),
      'token-1',
    );
    await services.authCredentialStore.write(
      AuthCredentialKeys.activeUserId('h1'),
      'u_1',
    );
    await services.readAccessToken('h1');
    expect(services.runtimeManager.runtimeFor('h1'), isNull);

    await services.reconnectHostNow('h1');

    final runtime = services.runtimeManager.runtimeFor('h1');
    expect(runtime, isNotNull);
    final socket = socketsByBaseUrl['http://127.0.0.1:18800'];
    expect(socket, isNotNull);
    expect(socket!.connectCalls, 1);
    expect(socket.reconnectNowCalls, 1);
    expect(adapters.single.requests, hasLength(1));
    expect(adapters.single.requests.single.uri.path, '/api/v1/meta');
    expect(adapters.single.requests.single.authorization, 'Bearer token-1');

    // 幂等：再次调用不重复创建 runtime 或重复 connect。
    await services.reconnectHostNow('h1');
    expect(
      identical(services.runtimeManager.runtimeFor('h1'), runtime),
      isTrue,
    );
    expect(socket.connectCalls, 1);
    expect(socket.reconnectNowCalls, 2);
  });

  test('ensureAllHostsRuntimes 只启动启用中的 gateway 主机，多主机互不影响', () async {
    services = await createServices();
    final h1 = await seedHost(
      'h1',
      name: '网关电脑',
      baseUrl: 'http://127.0.0.1:18800',
      mode: HostMode.gateway,
    );
    final h2 = await seedHost(
      'h2',
      name: '直连电脑',
      baseUrl: 'http://127.0.0.1:19900',
      mode: HostMode.direct,
    );
    final h3 = await seedHost(
      'h3',
      name: '停用电脑',
      baseUrl: 'http://127.0.0.1:20000',
      mode: HostMode.gateway,
      enabled: false,
    );
    await services.readAccessToken('h1');
    await services.readAccessToken('h2');
    await services.readAccessToken('h3');

    await services.ensureAllHostsRuntimes(<AppHostProfile>[h1, h2, h3]);
    expect(services.runtimeManager.runtimeFor('h1'), isNotNull);
    expect(services.runtimeManager.runtimeFor('h2'), isNull);
    expect(services.runtimeManager.runtimeFor('h3'), isNull);
    final h1Socket = socketsByBaseUrl['http://127.0.0.1:18800'];
    expect(h1Socket, isNotNull);
    expect(h1Socket!.connectCalls, 1);
    expect(h1Socket.reconnectNowCalls, 0);

    // direct 主机走 configureHost + 探测 apiClient，不创建 socket。
    await services.reconnectHostNow('h2');
    final h2Runtime = services.runtimeManager.runtimeFor('h2');
    expect(h2Runtime, isNotNull);
    expect(h2Runtime!.socket, isNull);
    expect(
      services.hostHub.apiClientFor('h2').baseUrl,
      'http://127.0.0.1:19900',
    );
    expect(
      identical(
        services.hostHub.apiClientFor('h1'),
        services.hostHub.apiClientFor('h2'),
      ),
      isFalse,
    );
    expect(
      adapters
          .expand((a) => a.requests)
          .where((r) => r.uri.path == '/api/v1/meta'),
      hasLength(1),
    );

    // 再次重连 h1 只影响 h1 自己的 socket 与客户端。
    await services.reconnectHostNow('h1');
    expect(h1Socket.reconnectNowCalls, 1);
    expect(
      adapters
          .expand((a) => a.requests)
          .where((r) => r.uri.path == '/api/v1/meta'),
      hasLength(2),
    );
  });

  test(
    'enableNetworkIO=false 时 reconnectHostNow / ensureAllHostsRuntimes 跳过网络请求',
    () async {
      services = await createServices(enableNetworkIO: false);
      final h1 = await seedHost(
        'h1',
        name: '家中电脑',
        baseUrl: 'http://127.0.0.1:18800',
        mode: HostMode.gateway,
      );
      await services.readAccessToken('h1');

      await services.reconnectHostNow('h1');
      await services.ensureAllHostsRuntimes(<AppHostProfile>[h1]);

      expect(services.runtimeManager.runtimeFor('h1'), isNull);
      expect(adapters.expand((a) => a.requests), isEmpty);
      expect(socketsByBaseUrl, isEmpty);

      final runtime = await services.ensureHostRuntimeStarted(h1);
      expect(runtime, isA<HostRuntime>());
      expect(runtime.isGateway, isTrue);
      expect(socketsByBaseUrl['http://127.0.0.1:18800']!.connectCalls, 0);
      expect(adapters.expand((a) => a.requests), isEmpty);
    },
  );

  test('ensureHostRuntimeStarted 对缺地址主机抛可预期 StateError', () async {
    services = await createServices();
    await HostProfileRepository(db).upsertHost(
      hostId: 'h-empty',
      name: '无地址',
      mode: HostMode.gateway.wireValue,
      nowMs: 1,
    );
    final row = await HostProfileRepository(db).getHost('h-empty');
    final profile = AppHostProfile.fromRow(row!);
    await expectLater(
      services.ensureHostRuntimeStarted(profile),
      throwsA(isA<StateError>()),
    );
  });
}
