import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/db/database.dart';

import '../../core/api/fake_http_client_adapter.dart';

void main() {
  test('HostSessionHub reuses clients by config, isolates removal, never closes global DB', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final adapters = <FakeHttpClientAdapter>[];
    final hub = HostSessionHub(
      db: db,
      apiClientFactory:
          ({
            required String baseUrl,
            required String? Function()? accessTokenProvider,
            required LinkQualityMonitor qualityMonitor,
            required String hostKey,
          }) {
            final adapter = FakeHttpClientAdapter();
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

    final c1 = hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:1111',
    );
    final c1again = hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:1111',
    );
    expect(identical(c1, c1again), isTrue);
    expect(hub.commandPortFor('h1'), isA<GatewayCommandAdapter>());
    expect(adapters.length, 1);

    final c2 = hub.configureHost(
      hostId: 'h2',
      mode: 'direct',
      baseUrl: 'http://127.0.0.1:2222',
    );
    expect(hub.commandPortFor('h2'), isA<DirectKapCommandAdapter>());
    expect(c2.baseUrl, 'http://127.0.0.1:2222');
    expect(adapters.length, 2);

    // Remove h2 must not affect h1 or global db.
    hub.removeHost('h2');
    expect(hub.hasHost('h2'), isFalse);
    expect(hub.hasHost('h1'), isTrue);
    final countBefore = adapters[0].requestCount;
    adapters[0].enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{'ok': true},
    });
    final resp = await c1.get('/api/v1/meta');
    expect(resp.code, 0);
    expect(adapters[0].requestCount, countBefore + 1);

    // baseUrl change for h1 closes old client and creates a fresh one, db stays open.
    final c1new = hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:3333',
    );
    expect(identical(c1, c1new), isFalse);
    expect(adapters.length, 3);

    // Hub dispose never closes global db.
    hub.dispose();
    await db.customSelect('SELECT 1').get();
    await db.close();
  });

  test('同 baseUrl+mode 复用 apiClient 且热更新回调，401 触发新回调 B', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final adapter = FakeHttpClientAdapter();
    final hub = HostSessionHub(db: db, adapterFactory: () => adapter);
    var token = 'old-token';
    final callsA = <String>[];
    final callsB = <String>[];
    Future<String> refreshA() async {
      callsA.add('refresh');
      token = 'new-a';
      return 'new-a';
    }

    Future<String> refreshB() async {
      callsB.add('refresh');
      token = 'new-b';
      return 'new-b';
    }

    final clientA = hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:4444',
      tokenProvider: () => token,
      refreshToken: refreshA,
      onAuthFailed: () => callsA.add('failed'),
    );
    final clientB = hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:4444',
      tokenProvider: () => token,
      refreshToken: refreshB,
      onAuthFailed: () => callsB.add('failed'),
    );
    expect(identical(clientA, clientB), isTrue);
    expect(adapter.closed, isFalse);

    adapter.fallback = (request) {
      if (request.authorization == 'Bearer new-b') {
        return FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'ok': true},
        });
      }
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 40101,
        'msg': 'expired',
      }, statusCode: 401);
    };
    final resp = await clientB.get('/api/v1/meta');
    expect(resp.code, 0);
    expect(callsB, <String>['refresh']);
    expect(callsA, isEmpty);
    expect(adapter.requestCount, 2);
    expect(adapter.requests.last.authorization, 'Bearer new-b');
    hub.dispose();
    expect(adapter.closed, isTrue);
    await db.close();
  });

  test('configureHost 复用 entry 时重置失败通知闩锁并替换 onAuthFailed', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final adapter = FakeHttpClientAdapter()
      ..fallback = (_) => FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 40101,
        'msg': 'expired',
      }, statusCode: 401);
    final hub = HostSessionHub(db: db, adapterFactory: () => adapter);
    var failedA = 0;
    var failedB = 0;
    Future<String> failingRefresh() async => throw hardAuthRefreshError();

    hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:5555',
      tokenProvider: () => 'tok',
      refreshToken: failingRefresh,
      onAuthFailed: () => failedA++,
    );
    await expectLater(
      hub.apiClientFor('h1').get('/api/v1/meta'),
      throwsA(anything),
    );
    expect(failedA, 1);
    await expectLater(
      hub.apiClientFor('h1').get('/api/v1/meta'),
      throwsA(anything),
    );
    expect(failedA, 1);

    hub.configureHost(
      hostId: 'h1',
      mode: 'gateway',
      baseUrl: 'http://127.0.0.1:5555',
      tokenProvider: () => 'tok',
      refreshToken: failingRefresh,
      onAuthFailed: () => failedB++,
    );
    await expectLater(
      hub.apiClientFor('h1').get('/api/v1/meta'),
      throwsA(anything),
    );
    expect(failedB, 1);
    expect(failedA, 1);
    hub.dispose();
    await db.close();
  });
}
