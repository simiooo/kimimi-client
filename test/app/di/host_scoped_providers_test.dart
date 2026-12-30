import 'dart:typed_data';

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

import '../assembly/support/assembly_support.dart';

void main() {
  test('*ForHostProvider family 按 hostId 独立返回，不受 activeHostId 切换影响', () async {
    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: [
        (
          hostId: 'h1',
          name: '网关电脑',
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
    container.read(hostsNotifierProvider.notifier).setActiveHost('h1');
    await Future<void>.delayed(Duration.zero);

    expect(container.read(hostProfileProvider('h1'))?.hostId, 'h1');
    expect(container.read(hostProfileProvider('h2'))?.hostId, 'h2');
    expect(container.read(hostProfileProvider('missing')), isNull);

    final api1 = container.read(hostApiClientForHostProvider('h1'));
    final api2 = container.read(hostApiClientForHostProvider('h2'));
    expect(api1.baseUrl, 'http://127.0.0.1:18800');
    expect(api2.baseUrl, 'http://127.0.0.1:19900');
    expect(identical(api1, api2), isFalse);
    expect(
      identical(api1, harness.services.hostHub.apiClientFor('h1')),
      isTrue,
    );
    expect(
      identical(api2, harness.services.hostHub.apiClientFor('h2')),
      isTrue,
    );

    final port1 = container.read(commandPortForHostProvider('h1'));
    final port2 = container.read(commandPortForHostProvider('h2'));
    expect(port1, isA<GatewayCommandAdapter>());
    expect(port2, isA<DirectKapCommandAdapter>());

    final projects1 = container.read(projectsDataSourceForHostProvider('h1'));
    final projects2 = container.read(projectsDataSourceForHostProvider('h2'));
    expect(projects1, isA<HttpProjectsDataSource>());
    expect(projects2, isA<DirectProjectsDataSource>());
    final repo1 = container.read(projectsRepositoryForHostProvider('h1'));
    final repo2 = container.read(projectsRepositoryForHostProvider('h2'));
    expect(identical(repo1, repo2), isFalse);

    final sessions1 = container.read(
      sessionsListDataSourceForHostProvider('h1'),
    );
    final sessions2 = container.read(
      sessionsListDataSourceForHostProvider('h2'),
    );
    expect(sessions1, isA<HttpSessionsListDataSource>());
    expect(sessions2, isA<HttpSessionsListDataSource>());
    expect(identical(sessions1, sessions2), isFalse);

    final auth1 = container.read(authSessionManagerForHostProvider('h1'));
    final auth2 = container.read(authSessionManagerForHostProvider('h2'));
    expect(auth1, isA<AuthSessionManager>());
    expect(auth2, isA<AuthSessionManager>());
    expect(identical(auth1, auth2), isFalse);

    // 切换 activeHostId 后 family 结果保持各自电脑不变。
    container.read(hostsNotifierProvider.notifier).setActiveHost('h2');
    await Future<void>.delayed(Duration.zero);
    expect(
      identical(container.read(hostApiClientForHostProvider('h1')), api1),
      isTrue,
    );
    expect(
      identical(container.read(hostApiClientForHostProvider('h2')), api2),
      isTrue,
    );
    expect(
      identical(container.read(commandPortForHostProvider('h1')), port1),
      isTrue,
    );
    expect(
      identical(container.read(commandPortForHostProvider('h2')), port2),
      isTrue,
    );
    expect(
      identical(
        container.read(projectsDataSourceForHostProvider('h2')),
        projects2,
      ),
      isTrue,
    );
    expect(
      identical(
        container.read(sessionsListDataSourceForHostProvider('h1')),
        sessions1,
      ),
      isTrue,
    );
    expect(
      identical(container.read(authSessionManagerForHostProvider('h1')), auth1),
      isTrue,
    );
    expect(
      () => container.read(hostApiClientForHostProvider('missing')),
      throwsA(
        predicate(
          (e) => e.toString().contains('Host missing is not configured'),
        ),
      ),
    );
  });

  test(
    'draftSummaryForHostProvider 固定用 hostId 与 owner 查询，不读 activeHost',
    () async {
      final harness = await createTestHarness(
        onboardingCompleted: true,
        hosts: [
          (
            hostId: 'h1',
            name: '网关电脑',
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
      final drafts = DraftRepository(harness.db);
      await drafts.saveDraftSnapshot(
        hostId: 'h1',
        ownerUserKey: 'device',
        scopeKey: 's:sess-h1:a:main',
        roomKey: 'room-h1',
        plainTextPreview: 'h1 preview',
        snapshotBlob: Uint8List.fromList(<int>[1]),
        nowMs: 1,
      );
      await drafts.saveDraftSnapshot(
        hostId: 'h2',
        ownerUserKey: 'device',
        scopeKey: 's:sess-h2:a:main',
        roomKey: 'room-h2',
        plainTextPreview: 'h2 preview',
        snapshotBlob: Uint8List.fromList(<int>[2]),
        nowMs: 2,
      );
      final container = ProviderContainer(
        overrides: appProviderOverrides(harness.services),
      );
      addTearDown(container.dispose);
      await container.read(hostsNotifierProvider.notifier).load();
      container.read(hostsNotifierProvider.notifier).setActiveHost('h1');
      await Future<void>.delayed(Duration.zero);

      final h1Loader = container.read(draftSummaryForHostProvider('h1'));
      final h2Loader = container.read(draftSummaryForHostProvider('h2'));
      expect(await h1Loader('ws'), <String, String>{'sess-h1': 'h1 preview'});
      expect(await h2Loader('ws'), <String, String>{'sess-h2': 'h2 preview'});
    },
  );
}
