import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';
import 'package:kimi_client/features/hosts/ui/add_or_edit_host_page.dart';
import 'package:kimi_client/features/hosts/ui/host_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import 'host_test_support.dart';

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
    String name = '家里电脑',
    String mode = HostModes.gateway,
    String? lan = 'http://192.168.31.47:18800',
  }) {
    return repo.upsertHost(
      hostId: hostId,
      name: name,
      mode: mode,
      lanBaseUrl: lan,
      activeBaseUrl: lan,
      gatewayInstanceId: 'gw-instance-abcdef123456',
      nowMs: 100,
    );
  }

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
      ],
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  testWidgets(
    'loads host and renders overview with network, latency and status',
    (tester) async {
      await seedHost();
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-instance-abcdef123456',
        latencyMs: 18,
      );
      await tester.pumpWidget(wrap(const HostDetailPage(hostId: 'h1')));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostDetailPage)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('host-detail-name')))
            .data,
        '家里电脑',
      );
      expect(find.text('本机网络'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-host-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('delete-host-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('set-active-host-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('refresh-host-h1')), findsOneWidget);

      await container.read(hostsNotifierProvider.notifier).probeHost('h1');
      await tester.pump();
      expect(find.text('18 ms'), findsOneWidget);
      expect(find.text('已连接'), findsOneWidget);
    },
  );

  testWidgets('missing host shows not-found message', (tester) async {
    await tester.pumpWidget(wrap(const HostDetailPage(hostId: 'missing')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('host-detail-not-found')))
          .data,
      '这台电脑已不存在',
    );
  });

  testWidgets('edit row invokes onOpenEditor callback', (tester) async {
    await seedHost();
    AppHostProfile? opened;
    await tester.pumpWidget(
      wrap(HostDetailPage(hostId: 'h1', onOpenEditor: (host) => opened = host)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-host-h1')));
    await tester.pump();
    expect(opened?.hostId, 'h1');
  });

  testWidgets('edit row without callback opens editor page', (tester) async {
    await seedHost();
    await tester.pumpWidget(wrap(const HostDetailPage(hostId: 'h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-host-h1')));
    await tester.pumpAndSettle();
    expect(find.byType(AddOrEditHostPage), findsOneWidget);
  });

  testWidgets('delete row confirms and invokes onDeleted callback', (
    tester,
  ) async {
    await seedHost();
    var deleted = 0;
    await tester.pumpWidget(
      wrap(HostDetailPage(hostId: 'h1', onDeleted: () => deleted++)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-host-h1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-host-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-host-button')));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls.single.purgeDrafts, isFalse);
    expect(deleted, 1);
    expect(await repo.listHosts(), isEmpty);
  });

  testWidgets('refresh row re-probes host', (tester) async {
    await seedHost();
    await tester.pumpWidget(wrap(const HostDetailPage(hostId: 'h1')));
    await tester.pumpAndSettle();
    final before = probe.callCount;
    await tester.tap(find.byKey(const ValueKey('refresh-host-h1')));
    await tester.pumpAndSettle();
    expect(probe.callCount, greaterThan(before));
  });
}
