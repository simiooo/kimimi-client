import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/di/host_scoped_providers.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:material_ui/material_ui.dart';

import '../hosts/host_test_support.dart';
import '../projects/fakes.dart';

class _FixedNotificationsController extends NotificationsController {
  _FixedNotificationsController(this._initial);

  final NotificationsState _initial;

  @override
  NotificationsState build() => _initial;
}

class _FakeHostsNotifier extends HostsNotifier {
  _FakeHostsNotifier(this.hosts);

  final List<AppHostProfile> hosts;

  @override
  HostsState build() => HostsState(hosts: hosts);

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> probeHost(String hostId) async {}
}

AppHostProfile _host(String hostId, String name) {
  const baseUrl = 'http://192.168.1.10:18800';
  return AppHostProfile(
    hostId: hostId,
    name: name,
    mode: HostMode.gateway,
    lanBaseUrl: baseUrl,
    activeBaseUrl: baseUrl,
    createdAtMs: 1000,
  );
}

ProjectItem _project(String workspaceId, String hostId, String name) {
  return ProjectItem(
    workspaceId: workspaceId,
    hostId: hostId,
    projectId: workspaceId,
    name: name,
    root: '/home/u/$workspaceId',
    myRole: 'owner',
    claimed: true,
    isMember: true,
    sessionCount: 1,
  );
}

AppNotificationItem _item(
  String id, {
  String hostId = 'h1',
  String workspaceId = 'ws1',
  String sessionId = 's1',
  String kind = AppNotificationKinds.approval,
  bool isRead = false,
  int updatedAtMs = 5000,
}) {
  return AppNotificationItem(
    id: id,
    hostId: hostId,
    sessionId: sessionId,
    workspaceId: workspaceId,
    title: '项目通知',
    body: '有个操作在等你确认',
    kind: kind,
    updatedAtMs: updatedAtMs,
    isRead: isRead,
  );
}

Widget _wrapProjects({
  required List<AppHostProfile> hosts,
  required Map<String, FakeProjectsDataSource> sources,
  required NotificationsState notifications,
}) {
  return ProviderScope(
    overrides: [
      hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
      projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
        final source = sources[hostId];
        if (source != null) return source;
        throw StateError('unexpected host $hostId');
      }),
      draftSummaryForHostProvider.overrideWith(
        (ref, hostId) =>
            (workspaceId) async => const <String, String>{},
      ),
      notificationsControllerProvider.overrideWith(
        () => _FixedNotificationsController(notifications),
      ),
    ],
    child: MaterialApp(
      theme: KimiTheme.light(),
      home: ProjectsListPage(onOpenProject: (_) {}),
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('未读通知租户匹配纯函数', () {
    test('电脑维度按非空 hostId 匹配未读', () {
      final items = <AppNotificationItem>[
        _item('n1', hostId: 'h1', workspaceId: 'ws1'),
        _item('n2', hostId: 'h2', workspaceId: 'ws1', isRead: true),
        _item(
          'n3',
          hostId: 'h3',
          workspaceId: 'ws1',
          kind: AppNotificationKinds.running,
        ),
      ];
      expect(hasUnreadNotificationForHost(items, 'h1'), isTrue);
      expect(hasUnreadNotificationForHost(items, 'h2'), isFalse);
      expect(hasUnreadNotificationForHost(items, 'h3'), isFalse);
      expect(hasUnreadNotificationForHost(items, ''), isFalse);
    });

    test('项目维度同 workspaceId 不同 hostId 不串，空 hostId 不匹配', () {
      final items = <AppNotificationItem>[
        _item('n1', hostId: 'h1', workspaceId: 'ws1'),
        _item('n2', hostId: '', workspaceId: 'ws1'),
      ];
      expect(hasUnreadNotificationForProject(items, 'h1', 'ws1'), isTrue);
      expect(hasUnreadNotificationForProject(items, 'h2', 'ws1'), isFalse);
      expect(hasUnreadNotificationForProject(items, 'h1', 'ws2'), isFalse);
      expect(hasUnreadNotificationForProject(items, '', 'ws1'), isFalse);
      expect(hasUnreadNotificationForProject(items, 'h1', ''), isFalse);
    });

    test('已读与 running 条目不算未读变化', () {
      final items = <AppNotificationItem>[
        _item('n1', isRead: true),
        _item('n2', kind: AppNotificationKinds.running),
      ];
      expect(hasUnreadNotificationForHost(items, 'h1'), isFalse);
      expect(hasUnreadNotificationForProject(items, 'h1', 'ws1'), isFalse);
    });
  });

  group('ProjectsListPage 未读蓝点', () {
    final hosts = <AppHostProfile>[_host('h1', '我的电脑'), _host('h2', '书房电脑')];

    testWidgets('电脑分组头与项目卡按未读通知显示蓝点，已读后消失', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', 'h1', 'Alpha'),
          _project('ws2', 'h1', 'Gamma'),
        ];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws3', 'h2', 'Beta')];
      await tester.pumpWidget(
        _wrapProjects(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          notifications: NotificationsState(
            items: <AppNotificationItem>[
              _item('h1:s1:approval:5000', hostId: 'h1', workspaceId: 'ws1'),
            ],
          ),
        ),
      );
      await _pumpFrames(tester, frames: 16);

      expect(
        find.byKey(const ValueKey('host-group-unread-dot-h1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('host-group-unread-dot-h2')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-unread-dot-h1-ws1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-unread-dot-h1-ws2')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-unread-dot-h2-ws3')),
        findsNothing,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProjectsListPage)),
      );
      container
          .read(notificationsControllerProvider.notifier)
          .markSessionRead('h1', 's1');
      await _pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('host-group-unread-dot-h1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-unread-dot-h1-ws1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('无未读通知时不显示任何蓝点', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws1', 'h1', 'Alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws3', 'h2', 'Beta')];
      await tester.pumpWidget(
        _wrapProjects(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          notifications: const NotificationsState(),
        ),
      );
      await _pumpFrames(tester, frames: 16);
      expect(
        find.byKey(const ValueKey('host-group-unread-dot-h1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-unread-dot-h1-ws1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('HostsPage 未读蓝点', () {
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

    Future<void> seedHost(String hostId, String name, String baseUrl) {
      return repo.upsertHost(
        hostId: hostId,
        name: name,
        mode: HostModes.gateway,
        lanBaseUrl: baseUrl,
        activeBaseUrl: baseUrl,
        gatewayInstanceId: 'gw-instance-abcdef123456',
        nowMs: 100,
      );
    }

    Widget wrap(Widget child, NotificationsState notifications) {
      return ProviderScope(
        overrides: [
          hostRepositoryProvider.overrideWithValue(repo),
          secureCredentialStoreProvider.overrideWithValue(credentials),
          hostProbeClientProvider.overrideWithValue(probe),
          hostAuthSummaryLoaderProvider.overrideWithValue(
            (hostId) async => HostAuthSummary(
              hostId: hostId,
              connectionState: HostAuthConnectionState.disconnected,
            ),
          ),
          notificationsControllerProvider.overrideWith(
            () => _FixedNotificationsController(notifications),
          ),
        ],
        child: MaterialApp(theme: KimiTheme.light(), home: child),
      );
    }

    testWidgets('有未读通知的电脑卡片显示蓝点，已读后消失，其他电脑不显示', (tester) async {
      await seedHost('h1', '家里电脑', 'http://192.168.31.47:18800');
      await seedHost('h2', '书房电脑', 'http://192.168.31.48:18800');
      await tester.pumpWidget(
        wrap(
          const HostsPage(autoLoad: false),
          NotificationsState(
            items: <AppNotificationItem>[
              _item('h1:s1:approval:5000', hostId: 'h1', workspaceId: 'ws1'),
            ],
          ),
        ),
      );
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const ValueKey('host-card-unread-dot-h1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('host-card-unread-dot-h2')),
        findsNothing,
      );

      container
          .read(notificationsControllerProvider.notifier)
          .markSessionRead('h1', 's1');
      await _pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('host-card-unread-dot-h1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('无未读通知时不显示电脑蓝点', (tester) async {
      await seedHost('h1', '家里电脑', 'http://192.168.31.47:18800');
      await tester.pumpWidget(
        wrap(const HostsPage(autoLoad: false), const NotificationsState()),
      );
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('host-card-unread-dot-h1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
