import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/direct_projects_data_source.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'support/assembly_support.dart';

void main() {
  test(
    '默认 overrides 完整可用，host-scoped providers 按 hostId 独立取数据源与命令端口',
    () async {
      final harness = await createTestHarness(
        onboardingCompleted: true,
        hosts: [
          (
            hostId: 'h1',
            name: '协同电脑',
            baseUrl: 'http://127.0.0.1:18800',
            mode: HostMode.gateway,
          ),
          (
            hostId: 'h2',
            name: '直连电脑',
            baseUrl: 'http://127.0.0.1:19900',
            mode: HostMode.direct,
          ),
        ],
      );
      addTearDown(harness.dispose);
      final container = ProviderContainer(
        overrides: appProviderOverrides(harness.services),
      );
      addTearDown(container.dispose);

      await container.read(hostsNotifierProvider.notifier).load();
      expect(container.read(hostsNotifierProvider).activeHostId, isNull);

      expect(
        container.read(hostRepositoryProvider),
        isA<HostProfileRepository>(),
      );
      expect(
        container.read(secureCredentialStoreProvider),
        isA<InMemorySecureCredentialStore>(),
      );
      expect(container.read(hostServiceProvider), isA<HostService>());
      expect(
        container.read(authCredentialStoreProvider),
        isA<InMemoryAuthCredentialStore>(),
      );
      expect(container.read(authTransportSenderProvider), isNotNull);
      expect(container.read(authApiProvider), isA<HttpAuthApi>());
      expect(
        container.read(authSessionManagerProvider),
        isA<AuthSessionManager>(),
      );
      expect(
        container.read(projectsDataSourceProvider),
        isA<HttpProjectsDataSource>(),
      );
      expect(
        container.read(sessionsListDataSourceProvider),
        isA<HttpSessionsListDataSource>(),
      );
      final port1 = container.read(sessionCommandPortProvider);
      expect(port1, isA<GatewayCommandAdapter>());
      expect(container.read(draftSummaryProvider), isNotNull);

      final hub = harness.services.hostHub;
      expect(hub.apiClientFor('h1').baseUrl, 'http://127.0.0.1:18800');

      final projects1 = container.read(projectsDataSourceForHostProvider('h1'));
      final projects2 = container.read(projectsDataSourceForHostProvider('h2'));
      expect(projects1, isA<HttpProjectsDataSource>());
      expect(projects2, isA<DirectProjectsDataSource>());
      final sessions1 = container.read(
        sessionsListDataSourceForHostProvider('h1'),
      );
      final sessions2 = container.read(
        sessionsListDataSourceForHostProvider('h2'),
      );
      expect(sessions1, isA<HttpSessionsListDataSource>());
      expect(sessions2, isA<HttpSessionsListDataSource>());
      expect(identical(sessions1, sessions2), isFalse);
      final port2 = container.read(commandPortForHostProvider('h2'));
      expect(port2, isA<DirectKapCommandAdapter>());
      expect(identical(port1, port2), isFalse);
      expect(hub.apiClientFor('h2').baseUrl, 'http://127.0.0.1:19900');
      expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    },
  );

  test('未添加电脑时读取 providers 不抛 UnimplementedError', () async {
    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    final container = ProviderContainer(
      overrides: appProviderOverrides(harness.services),
    );
    addTearDown(container.dispose);

    await container.read(hostsNotifierProvider.notifier).load();
    expect(container.read(activeHostProvider), isNull);
    expect(container.read(projectsDataSourceProvider), isNotNull);
    expect(container.read(sessionsListDataSourceProvider), isNotNull);
    expect(container.read(sessionCommandPortProvider), isNotNull);
    expect(
      container.read(authSessionManagerProvider),
      isA<AuthSessionManager>(),
    );
  });
}
