import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';

import '../auth/auth_test_support.dart';
import '../../core/api/fake_http_client_adapter.dart';
import 'host_test_support.dart';

Future<HostAuthSummary> _readSummary(
  ProviderContainer container,
  String hostId,
) async {
  final sub = container.listen(hostAuthSummaryProvider(hostId), (_, _) {});
  addTearDown(sub.close);
  return container.read(hostAuthSummaryProvider(hostId).future);
}

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedHost({
    String hostId = 'h1',
    String mode = HostModes.gateway,
    String lan = 'http://192.168.31.47:18800',
  }) {
    return repo.upsertHost(
      hostId: hostId,
      name: '家里电脑',
      mode: mode,
      lanBaseUrl: lan,
      activeBaseUrl: lan,
      gatewayInstanceId: 'gw-instance-123456',
      nowMs: 100,
    );
  }

  test('未注入 appServices 时不发网络请求，返回确定性的未连接状态', () async {
    await seedHost();
    final container = ProviderContainer(
      overrides: [hostRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final summary = await _readSummary(container, 'h1');
    expect(summary.hostId, 'h1');
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
    expect(probe.callCount, 0);
  });

  test('hostAuthSummaryLoaderProvider 可 override 注入三态结果', () async {
    final container = ProviderContainer(
      overrides: [
        hostAuthSummaryLoaderProvider.overrideWithValue(
          (hostId) async => HostAuthSummary(
            hostId: hostId,
            connectionState: HostAuthConnectionState.connectedUnauthenticated,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final summary = await _readSummary(container, 'h1');
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedUnauthenticated,
    );
  });

  test('enableNetworkIO=false 时只读本地内存凭据，不发任何网络请求', () async {
    await seedHost();
    final authStore = InMemoryAuthCredentialStore();
    await authStore.write(AuthCredentialKeys.accessToken('h1'), 'local-token');
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      enableNetworkIO: false,
    );
    services.broker.tokensByHost['h1'] = 'local-token';
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);
    final summary = await _readSummary(container, 'h1');
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedAuthenticated,
    );
    expect(probe.callCount, 0);
  });

  test('enableNetworkIO=false 且无本地凭据时返回未连接', () async {
    await seedHost();
    final authStore = InMemoryAuthCredentialStore();
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      enableNetworkIO: false,
    );
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);
    final summary = await _readSummary(container, 'h1');
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
    expect(probe.callCount, 0);
  });

  test('直连模式：可达且带凭据为已认证，缺少凭据为已连接未认证，不可达为未连接', () async {
    await seedHost(
      hostId: 'h1',
      mode: HostModes.direct,
      lan: 'http://192.168.1.20:58627',
    );
    final authStore = InMemoryAuthCredentialStore();
    await authStore.write(AuthCredentialKeys.accessToken('h1'), 'direct-token');
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      enableNetworkIO: true,
    );
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);

    probe.onProbe = (url, token, timeout) async =>
        const HostProbeResult(reachable: true, latencyMs: 9);
    var summary = await _readSummary(container, 'h1');
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedAuthenticated,
    );

    probe.onProbe = (url, token, timeout) async =>
        HostProbeResult.unreachable('连接超时');
    container.invalidate(hostAuthSummaryProvider('h1'));
    summary = await _readSummary(container, 'h1');
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
  });

  test('网关模式：/auth/me 成功解析平铺与嵌套用户信息，401 为未认证', () async {
    await seedHost();
    final authStore = InMemoryAuthCredentialStore();
    await authStore.write(AuthCredentialKeys.accessToken('h1'), 'gw-token');
    final adapters = <FakeHttpClientAdapter>[];
    Object? meEnvelope = <String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'user_id': 'u_1',
        'username': 'alice',
        'system_role': 'admin',
      },
    };
    var meStatus = 200;
    final hub = HostSessionHub(
      db: db,
      apiClientFactory:
          ({
            required String baseUrl,
            required String? Function()? accessTokenProvider,
            required LinkQualityMonitor qualityMonitor,
            required String hostKey,
          }) {
            final adapter = FakeHttpClientAdapter()
              ..fallback = (_) => FakeHttpClientAdapter.responseJson(
                meEnvelope,
                statusCode: meStatus,
              );
            adapters.add(adapter);
            return HostApiClient(
              baseUrl: baseUrl,
              accessTokenProvider: accessTokenProvider,
              linkQualityProvider: qualityMonitor,
              httpClientAdapter: adapter,
              hostKey: hostKey,
            );
          },
    );
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      hostHub: hub,
      enableNetworkIO: true,
    );
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);

    probe.onProbe = (url, token, timeout) async => const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-instance-123456',
      latencyMs: 12,
    );
    final sub = container.listen(hostAuthSummaryProvider('h1'), (_, _) {});
    addTearDown(sub.close);
    var summary = await container.read(hostAuthSummaryProvider('h1').future);
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedAuthenticated,
    );
    expect(summary.userName, 'alice');
    expect(summary.systemRole, 'admin');
    expect(summary.userId, 'u_1');
    expect(adapters.single.requests.last.uri.path, '/api/v1/auth/me');

    meEnvelope = <String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'user': <String, dynamic>{
          'user_id': 'u_2',
          'username': 'bob',
          'system_role': 'member',
        },
      },
    };
    container.invalidate(hostAuthSummaryProvider('h1'));
    summary = await container.read(hostAuthSummaryProvider('h1').future);
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedAuthenticated,
    );
    expect(summary.userName, 'bob');
    expect(summary.systemRole, 'member');

    meEnvelope = <String, dynamic>{'code': 40101, 'msg': 'invalid token'};
    meStatus = 401;
    container.invalidate(hostAuthSummaryProvider('h1'));
    summary = await container.read(hostAuthSummaryProvider('h1').future);
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedUnauthenticated,
    );
    expect(summary.userName, isNull);

    probe.onProbe = (url, token, timeout) async =>
        HostProbeResult.unreachable('连接超时');
    container.invalidate(hostAuthSummaryProvider('h1'));
    summary = await container.read(hostAuthSummaryProvider('h1').future);
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
  });

  test('网关模式：403 权限不足不算未认证，返回未连接', () async {
    await seedHost();
    final authStore = InMemoryAuthCredentialStore();
    await authStore.write(AuthCredentialKeys.accessToken('h1'), 'gw-token');
    final hub = HostSessionHub(
      db: db,
      apiClientFactory:
          ({
            required String baseUrl,
            required String? Function()? accessTokenProvider,
            required LinkQualityMonitor qualityMonitor,
            required String hostKey,
          }) {
            final adapter = FakeHttpClientAdapter()
              ..fallback = (_) => FakeHttpClientAdapter.responseJson(
                <String, dynamic>{'code': 40301, 'msg': 'forbidden'},
                statusCode: 403,
              );
            return HostApiClient(
              baseUrl: baseUrl,
              accessTokenProvider: accessTokenProvider,
              linkQualityProvider: qualityMonitor,
              httpClientAdapter: adapter,
              hostKey: hostKey,
            );
          },
    );
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      hostHub: hub,
      enableNetworkIO: true,
    );
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);
    probe.onProbe = (url, token, timeout) async =>
        const HostProbeResult(reachable: true, isGateway: true, latencyMs: 5);

    final summary = await _readSummary(container, 'h1');
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
  });

  test('网关模式：401 后刷新遇弱网/重启不清凭据、显示未连接，恢复后自动认证', () async {
    await seedHost();
    final authStore = InMemoryAuthCredentialStore();
    await authStore.write(AuthCredentialKeys.accessToken('h1'), 'a-stored');
    await authStore.write(AuthCredentialKeys.refreshToken('h1'), 'r-stored');
    final fakeApi = FakeAuthApi();
    var refreshHealthy = false;
    fakeApi.onRefresh = () async {
      if (!refreshHealthy) throw networkException(msg: 'gateway restarting');
      return sampleSession(
        accessToken: 'a-new',
        refreshToken: 'r-new',
        username: 'alice',
      );
    };

    final hub = HostSessionHub(
      db: db,
      apiClientFactory:
          ({
            required String baseUrl,
            required String? Function()? accessTokenProvider,
            required LinkQualityMonitor qualityMonitor,
            required String hostKey,
          }) {
            final adapter = FakeHttpClientAdapter()
              ..fallback = (request) {
                final auth = request.headers['Authorization']?.toString() ?? '';
                final ok = refreshHealthy && auth.contains('a-new');
                return FakeHttpClientAdapter.responseJson(
                  ok
                      ? <String, dynamic>{
                          'code': 0,
                          'msg': 'ok',
                          'data': <String, dynamic>{
                            'user_id': 'u_1',
                            'username': 'alice',
                          },
                        }
                      : <String, dynamic>{'code': 40101, 'msg': 'expired'},
                  statusCode: ok ? 200 : 401,
                );
              };
            return HostApiClient(
              baseUrl: baseUrl,
              accessTokenProvider: accessTokenProvider,
              linkQualityProvider: qualityMonitor,
              httpClientAdapter: adapter,
              hostKey: hostKey,
            );
          },
    );
    final services = AppServices.create(
      db: db,
      secureCredentialStore: credentials,
      authCredentialStore: authStore,
      hostProbeClient: probe,
      hostHub: hub,
      authApiBuilder: (_) => fakeApi,
      enableNetworkIO: true,
    );
    addTearDown(services.dispose);
    final container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        appServicesProvider.overrideWithValue(services),
      ],
    );
    addTearDown(container.dispose);
    probe.onProbe = (url, token, timeout) async =>
        const HostProbeResult(reachable: true, isGateway: true, latencyMs: 5);

    var summary = await _readSummary(container, 'h1');
    expect(summary.connectionState, HostAuthConnectionState.disconnected);
    expect(
      await authStore.read(AuthCredentialKeys.refreshToken('h1')),
      'r-stored',
    );
    expect(services.tokenFor('h1'), 'a-stored');

    refreshHealthy = true;
    container.invalidate(hostAuthSummaryProvider('h1'));
    summary = await container.read(hostAuthSummaryProvider('h1').future);
    expect(
      summary.connectionState,
      HostAuthConnectionState.connectedAuthenticated,
    );
    expect(summary.userName, 'alice');
    expect(services.tokenFor('h1'), 'a-new');
  });
}
