import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';
import 'package:kimi_client/features/hosts/ui/host_detail_page.dart';
import 'package:kimi_client/features/hosts/ui/hosts_page.dart';
import 'package:material_ui/material_ui.dart';

import 'host_test_support.dart';

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;
  late DraftRepository drafts;
  final summaryStates = <String, HostAuthConnectionState>{};

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
    drafts = DraftRepository(db);
    summaryStates.clear();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedHost({
    String hostId = 'h1',
    String name = '家里电脑',
    String mode = HostModes.gateway,
    String? lan = 'http://192.168.31.47:18800',
    String? pub,
    String? gatewayInstanceId = 'gw-instance-abcdef123456',
  }) {
    return repo.upsertHost(
      hostId: hostId,
      name: name,
      mode: mode,
      lanBaseUrl: lan,
      publicBaseUrl: pub,
      activeBaseUrl: lan ?? pub,
      gatewayInstanceId: gatewayInstanceId,
      nowMs: 100,
    );
  }

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
        hostAuthSummaryLoaderProvider.overrideWithValue(
          (hostId) async => HostAuthSummary(
            hostId: hostId,
            connectionState:
                summaryStates[hostId] ?? HostAuthConnectionState.disconnected,
          ),
        ),
      ],
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester tester, String hostId) async {
    await tester.tap(find.byKey(ValueKey('host-card-$hostId')));
    await tester.pumpAndSettle();
  }

  testWidgets('shows empty state and add button with >= 40dp height', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const HostsPage(onAddHost: _noop)));
    await settle(tester);
    expect(find.byKey(const ValueKey('hosts-empty-state')), findsOneWidget);
    expect(find.text('还没有电脑'), findsOneWidget);
    final addFinder = find.byKey(const ValueKey('add-host-button'));
    expect(addFinder, findsOneWidget);
    expect(tester.getSize(addFinder).height, greaterThanOrEqualTo(40));
    expect(find.text('添加电脑'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping add invokes onAddHost callback', (tester) async {
    var added = 0;
    await tester.pumpWidget(wrap(HostsPage(onAddHost: () => added++)));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('add-host-button')));
    await tester.pump();
    expect(added, 1);
  });

  testWidgets('non-empty list uses floating add button, no bottom button', (
    tester,
  ) async {
    await seedHost();
    var added = 0;
    await tester.pumpWidget(
      wrap(HostsPage(autoLoad: false, onAddHost: () => added++)),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    expect(find.byKey(const ValueKey('add-host-button')), findsNothing);
    final addButton = find.byKey(const ValueKey('hosts-add-button'));
    expect(addButton, findsOneWidget);
    await tester.tap(addButton);
    await tester.pump();
    expect(added, 1);
  });

  testWidgets(
    'host card shows name, merged status, network label and latency',
    (tester) async {
      await seedHost();
      summaryStates['h1'] = HostAuthConnectionState.connectedAuthenticated;
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-instance-abcdef123456',
        latencyMs: 22,
      );
      await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await container.read(hostsNotifierProvider.notifier).probeHost('h1');
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('host-card-h1')), findsOneWidget);
      expect(find.text('家里电脑'), findsOneWidget);
      expect(find.text('本机网络'), findsOneWidget);
      expect(find.text('已连接 · 已认证'), findsOneWidget);
      expect(find.text('22ms'), findsOneWidget);
      expect(find.text('http://192.168.31.47:18800'), findsNothing);
      expect(find.textContaining('gw-insta'), findsNothing);
      expect(find.text('协同'), findsNothing);
      expect(find.byKey(const ValueKey('edit-host-h1')), findsNothing);
      expect(find.byKey(const ValueKey('delete-host-h1')), findsNothing);
      expect(find.byKey(const ValueKey('connect-host-h1')), findsNothing);
    },
  );

  testWidgets('public network shows 外网 label and latency', (tester) async {
    await seedHost(lan: null, pub: 'https://home.example.com');
    summaryStates['h1'] = HostAuthConnectionState.connectedUnauthenticated;
    probe.onProbe = (url, token, timeout) async => const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-instance-abcdef123456',
      latencyMs: 40,
    );
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await container.read(hostsNotifierProvider.notifier).probeHost('h1');
    await tester.pump();
    expect(find.text('外网'), findsOneWidget);
    expect(find.text('已连接 · 未认证'), findsOneWidget);
    expect(find.text('40ms'), findsOneWidget);
    expect(find.text('https://home.example.com'), findsNothing);
  });

  testWidgets('offline host card shows 离线 and dash latency', (tester) async {
    await seedHost();
    probe.onProbe = (url, token, timeout) async =>
        HostProbeResult.unreachable('连接超时');
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await container.read(hostsNotifierProvider.notifier).probeHost('h1');
    await tester.pump();
    expect(find.text('离线'), findsOneWidget);
    expect(find.text('未连接'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('direct host card never displays token or address', (
    tester,
  ) async {
    await seedHost(
      mode: HostModes.direct,
      lan: 'http://192.168.1.20:58627',
      gatewayInstanceId: null,
    );
    await credentials.write('host_token:h1', 'TOKEN-SHOULD-NOT-APPEAR');
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    expect(find.text('家里电脑'), findsOneWidget);
    expect(find.text('http://192.168.1.20:58627'), findsNothing);
    expect(find.textContaining('TOKEN-SHOULD-NOT-APPEAR'), findsNothing);
    expect(find.text('直连'), findsNothing);
    expect(find.text('未连接'), findsOneWidget);
  });

  testWidgets(
    'tapping host card opens detail page without any current-computer marker',
    (tester) async {
      await seedHost(hostId: 'h1', name: 'A');
      await seedHost(
        hostId: 'h2',
        name: 'B',
        lan: 'http://192.168.31.48:18800',
      );
      await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await tester.pump();
      expect(find.text('当前'), findsNothing);
      await openDetail(tester, 'h2');
      expect(find.byType(HostDetailPage), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('host-detail-name')))
            .data,
        'B',
      );
      expect(container.read(hostsNotifierProvider).activeHostId, isNull);
      expect(find.byKey(const ValueKey('set-active-host-h2')), findsNothing);
      expect(find.text('设为当前电脑'), findsNothing);
      expect(find.byKey(const ValueKey('edit-host-h2')), findsOneWidget);
      expect(find.byKey(const ValueKey('refresh-host-h2')), findsOneWidget);
    },
  );

  testWidgets(
    'card tap falls back to onHostSelected when detail callback null',
    (tester) async {
      await seedHost();
      AppHostProfile? selected;
      await tester.pumpWidget(
        wrap(
          HostsPage(autoLoad: false, onHostSelected: (host) => selected = host),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('host-card-h1')));
      await tester.pump();
      expect(selected?.hostId, 'h1');
      expect(find.byType(HostDetailPage), findsNothing);
    },
  );

  testWidgets('card tap prefers onOpenHostDetail over onHostSelected', (
    tester,
  ) async {
    await seedHost();
    AppHostProfile? opened;
    var selected = 0;
    await tester.pumpWidget(
      wrap(
        HostsPage(
          autoLoad: false,
          onOpenHostDetail: (host) => opened = host,
          onHostSelected: (_) => selected++,
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-card-h1')));
    await tester.pump();
    expect(opened?.hostId, 'h1');
    expect(selected, 0);
  });

  testWidgets('onOpenHostDetail overrides default detail navigation', (
    tester,
  ) async {
    await seedHost();
    AppHostProfile? opened;
    await tester.pumpWidget(
      wrap(
        HostsPage(autoLoad: false, onOpenHostDetail: (host) => opened = host),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-card-h1')));
    await tester.pump();
    expect(opened?.hostId, 'h1');
    expect(find.byType(HostDetailPage), findsNothing);
  });

  testWidgets('online state shows green dot and offline shows grey dot', (
    tester,
  ) async {
    await seedHost(hostId: 'h1', name: 'A');
    await seedHost(hostId: 'h2', name: 'B', lan: 'http://192.168.31.48:18800');
    summaryStates['h1'] = HostAuthConnectionState.connectedAuthenticated;
    summaryStates['h2'] = HostAuthConnectionState.disconnected;
    probe.onProbe = (url, token, timeout) async {
      if (url.contains('31.47')) {
        return const HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: 'gw-instance-abcdef123456',
          latencyMs: 15,
        );
      }
      return HostProbeResult.unreachable('连接超时');
    };
    await tester.pumpWidget(wrap(const HostsPage()));
    await settle(tester);
    final onlineDot = tester.widget<Container>(
      find.byKey(const ValueKey('host-online-dot-h1')),
    );
    final onlineDecoration = onlineDot.decoration! as BoxDecoration;
    expect(onlineDecoration.color, KimiTokens.light().success);
    final offlineDot = tester.widget<Container>(
      find.byKey(const ValueKey('host-online-dot-h2')),
    );
    final offlineDecoration = offlineDot.decoration! as BoxDecoration;
    expect(offlineDecoration.color, KimiTokens.light().textTertiary);
  });

  testWidgets('shows spinner while probe is pending', (tester) async {
    await seedHost();
    final completer = Completer<HostProbeResult>();
    probe.onProbe = (url, token, timeout) => completer.future;
    await tester.pumpWidget(wrap(const HostsPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const ValueKey('host-probing-h1')), findsOneWidget);
    completer.complete(const HostProbeResult(reachable: true, latencyMs: 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('host-probing-h1')), findsNothing);
    expect(find.byKey(const ValueKey('host-online-dot-h1')), findsOneWidget);
  });

  testWidgets('refresh button re-probes hosts', (tester) async {
    await seedHost();
    await tester.pumpWidget(wrap(const HostsPage()));
    await settle(tester);
    final before = probe.callCount;
    await tester.tap(find.byKey(const ValueKey('hosts-refresh-button')));
    await settle(tester);
    expect(probe.callCount, greaterThan(before));
  });

  testWidgets('delete dialog defaults to keeping drafts (purgeDrafts=false)', (
    tester,
  ) async {
    await seedHost();
    await drafts.saveDraftSnapshot(
      hostId: 'h1',
      ownerUserKey: 'u_alice',
      scopeKey: 's:sess-1:a:main',
      roomKey: 'personal:u_alice:s:sess-1:a:main',
      plainTextPreview: '别删我',
      snapshotBlob: Uint8List.fromList([1, 2]),
      nowMs: 1000,
    );
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await openDetail(tester, 'h1');
    final deleteFinder = find.byKey(const ValueKey('delete-host-h1'));
    await tester.ensureVisible(deleteFinder);
    await tester.pump();
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-host-dialog')), findsOneWidget);
    expect(find.textContaining('本机未发送的草稿会默认保留'), findsOneWidget);
    final checkbox = tester.widget<Checkbox>(
      find.byKey(const ValueKey('purge-drafts-checkbox')),
    );
    expect(checkbox.value, isFalse);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-host-button')));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls.single.purgeDrafts, isFalse);
    final draft = await drafts.getDraftState(
      hostId: 'h1',
      ownerUserKey: 'u_alice',
      scopeKey: 's:sess-1:a:main',
    );
    expect(draft, isNotNull);
    expect(find.byType(HostDetailPage), findsNothing);
    expect(find.byKey(const ValueKey('host-card-h1')), findsNothing);
  });

  testWidgets('checking purgeDrafts passes purgeDrafts=true', (tester) async {
    await seedHost();
    await drafts.saveDraftSnapshot(
      hostId: 'h1',
      ownerUserKey: 'u_alice',
      scopeKey: 's:sess-1:a:main',
      roomKey: 'personal:u_alice:s:sess-1:a:main',
      plainTextPreview: '一起删除',
      snapshotBlob: Uint8List.fromList([1, 2]),
      nowMs: 1000,
    );
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await openDetail(tester, 'h1');
    final deleteFinder = find.byKey(const ValueKey('delete-host-h1'));
    await tester.ensureVisible(deleteFinder);
    await tester.pump();
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('purge-drafts-checkbox')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('confirm-delete-host-button')));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls.single.purgeDrafts, isTrue);
    final draft = await drafts.getDraftState(
      hostId: 'h1',
      ownerUserKey: 'u_alice',
      scopeKey: 's:sess-1:a:main',
    );
    expect(draft, isNull);
  });

  testWidgets('canceling delete dialog keeps host untouched', (tester) async {
    await seedHost();
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await openDetail(tester, 'h1');
    final deleteFinder = find.byKey(const ValueKey('delete-host-h1'));
    await tester.ensureVisible(deleteFinder);
    await tester.pump();
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cancel-delete-host-button')));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, isEmpty);
    expect(find.byKey(const ValueKey('host-detail-name')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('host-card-h1')), findsOneWidget);
  });

  testWidgets(
    'dispose while probe pending completes cleanly without exception',
    (tester) async {
      await seedHost();
      final completer = Completer<HostProbeResult>();
      probe.onProbe = (url, token, timeout) => completer.future;
      await tester.pumpWidget(wrap(const HostsPage()));
      for (var i = 0; i < 20 && probe.callCount == 0; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(probe.callCount, 1);
      await tester.pumpWidget(const SizedBox());
      completer.complete(const HostProbeResult(reachable: true, latencyMs: 9));
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('卡片状态文案统一为合并三态', (tester) async {
    await seedHost(hostId: 'h1', name: '已认证电脑');
    await seedHost(
      hostId: 'h2',
      name: '未认证电脑',
      lan: 'http://192.168.31.48:18800',
    );
    await seedHost(
      hostId: 'h3',
      name: '离线电脑',
      lan: 'http://192.168.31.49:18800',
    );
    summaryStates['h1'] = HostAuthConnectionState.connectedAuthenticated;
    summaryStates['h2'] = HostAuthConnectionState.connectedUnauthenticated;
    summaryStates['h3'] = HostAuthConnectionState.disconnected;
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('已连接 · 已认证'), findsOneWidget);
    expect(find.text('已连接 · 未认证'), findsOneWidget);
    expect(find.text('未连接'), findsOneWidget);
    expect(find.text('已连接'), findsNothing);
    expect(find.byKey(const ValueKey('host-card-status-h1')), findsOneWidget);
  });

  testWidgets('手机 390x844 与平板 1400x1000 设备页无 overflow 且 dispose 干净', (
    tester,
  ) async {
    await seedHost(
      hostId: 'h1',
      name: '一个很长很长很长的电脑名称用于检查溢出',
      lan: 'http://192.168.31.47:18800/very/long/path/prefix/for/layout',
    );
    await seedHost(
      hostId: 'h2',
      name: '直连电脑',
      mode: HostModes.direct,
      lan: 'http://192.168.1.20:58627',
      gatewayInstanceId: null,
    );
    for (final size in const [Size(390, 844), Size(1400, 1000)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('tablet width renders two-column host cards', (tester) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await seedHost(hostId: 'h1', name: '电脑一');
    await seedHost(
      hostId: 'h2',
      name: '电脑二',
      lan: 'http://192.168.31.48:18800',
    );
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump();
    final c1 = tester.getTopLeft(find.byKey(const ValueKey('host-card-h1')));
    final c2 = tester.getTopLeft(find.byKey(const ValueKey('host-card-h2')));
    expect((c1.dy - c2.dy).abs(), lessThan(1));
    expect(c2.dx, greaterThan(c1.dx));
  });
}

void _noop() {}
