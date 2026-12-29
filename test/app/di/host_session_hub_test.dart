import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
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
}
