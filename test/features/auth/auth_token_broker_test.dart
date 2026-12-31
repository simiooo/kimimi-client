import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';

import 'auth_test_support.dart';

void main() {
  AuthTokenBroker createBroker(
    AuthApi Function(String baseUrl) factory,
    InMemoryAuthCredentialStore store,
  ) {
    return AuthTokenBroker(
      hostCredentials: InMemorySecureCredentialStore(),
      authCredentials: store,
      authApiBuilder: factory,
    );
  }

  group('AuthTokenBroker 单飞刷新与按 hostId 缓存', () {
    test('refreshAccessTokenFor 并发与 manager 入口共享单飞', () async {
      final api = FakeAuthApi();
      final gate = Completer<AuthSessionData>();
      api.onRefresh = () => gate.future;
      final store = InMemoryAuthCredentialStore();
      await store.write(AuthCredentialKeys.refreshToken('h1'), 'r-old');
      final broker = createBroker((_) => api, store);
      broker.baseUrlsByHost['h1'] = 'http://h1:18800';
      broker.tokensByHost['h1'] = 'access-old';
      final manager = broker.managerFor(
        hostId: 'h1',
        baseUrl: 'http://h1:18800',
      );

      final futures = <Future<String>>[
        broker.refreshAccessTokenFor('h1'),
        broker.refreshAccessTokenFor('h1'),
        broker.refreshAccessTokenFor('h1'),
        manager.refreshAccessToken(hostId: 'h1').then((t) => t!),
      ];
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(api.refreshCalls, 1);

      gate.complete(
        sampleSession(accessToken: 'access-new', refreshToken: 'refresh-new'),
      );
      expect(await Future.wait(futures), everyElement('access-new'));
      expect(api.refreshCalls, 1);
      expect(broker.tokenSync('h1'), 'access-new');
      broker.dispose();
    });

    test('两台主机刷新互不影响', () async {
      final apis = <String, FakeAuthApi>{};
      final gates = <String, Completer<AuthSessionData>>{};
      final store = InMemoryAuthCredentialStore();
      await store.write(AuthCredentialKeys.refreshToken('h1'), 'r1');
      await store.write(AuthCredentialKeys.refreshToken('h2'), 'r2');
      final broker = createBroker((baseUrl) {
        final api = FakeAuthApi();
        api.onRefresh = () => gates[baseUrl]!.future;
        apis[baseUrl] = api;
        return api;
      }, store);
      broker.baseUrlsByHost['h1'] = 'http://h1:18800';
      broker.baseUrlsByHost['h2'] = 'http://h2:18800';
      gates['http://h1:18800'] = Completer<AuthSessionData>();
      gates['http://h2:18800'] = Completer<AuthSessionData>();

      final f1 = broker.refreshAccessTokenFor('h1');
      final f2 = broker.refreshAccessTokenFor('h2');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(apis['http://h1:18800']!.refreshCalls, 1);
      expect(apis['http://h2:18800']!.refreshCalls, 1);

      gates['http://h1:18800']!.complete(
        sampleSession(accessToken: 'access-h1', refreshToken: 'refresh-h1'),
      );
      gates['http://h2:18800']!.complete(
        sampleSession(accessToken: 'access-h2', refreshToken: 'refresh-h2'),
      );
      expect(await f1, 'access-h1');
      expect(await f2, 'access-h2');
      expect(broker.tokenSync('h1'), 'access-h1');
      expect(broker.tokenSync('h2'), 'access-h2');
      broker.dispose();
    });

    test('弱网刷新失败保留 tokensByHost，401 才清空内存 token', () async {
      final api = FakeAuthApi();
      final store = InMemoryAuthCredentialStore();
      await store.write(AuthCredentialKeys.accessToken('h1'), 'access-old');
      await store.write(AuthCredentialKeys.refreshToken('h1'), 'r-old');
      final broker = createBroker((_) => api, store);
      broker.baseUrlsByHost['h1'] = 'http://h1:18800';
      broker.tokensByHost['h1'] = 'access-old';

      api.onRefresh = () async => throw networkException();
      await expectLater(
        broker.refreshAccessTokenFor('h1'),
        throwsA(isA<TransientAuthRefreshException>()),
      );
      expect(broker.tokenSync('h1'), 'access-old');
      expect(await store.read(AuthCredentialKeys.refreshToken('h1')), 'r-old');

      api.onRefresh = () async => throw unauthorizedException();
      await expectLater(
        broker.refreshAccessTokenFor('h1'),
        throwsA(
          isA<Object>().having(
            isHardAuthFailureError,
            'isHardAuthFailureError',
            isTrue,
          ),
        ),
      );
      expect(broker.tokenSync('h1'), isNull);
      expect(await store.read(AuthCredentialKeys.refreshToken('h1')), isNull);
      broker.dispose();
    });

    test('同一 hostId 地址变更重建 manager，不同 host 各自独立', () async {
      final store = InMemoryAuthCredentialStore();
      final broker = createBroker((_) => FakeAuthApi(), store);
      final h1a = broker.managerFor(hostId: 'h1', baseUrl: 'http://h1:1');
      final h1aAgain = broker.managerFor(hostId: 'h1', baseUrl: 'http://h1:1/');
      expect(identical(h1a, h1aAgain), isTrue);
      final h2 = broker.managerFor(hostId: 'h2', baseUrl: 'http://h2:2');
      expect(identical(h1a, h2), isFalse);
      expect(broker.baseUrlsByHost['h1'], 'http://h1:1');
      expect(broker.baseUrlsByHost['h2'], 'http://h2:2');

      final h1b = broker.managerFor(hostId: 'h1', baseUrl: 'http://h1:9');
      expect(identical(h1a, h1b), isFalse);
      expect(broker.baseUrlsByHost['h1'], 'http://h1:9');
      broker.dispose();
    });
  });
}
