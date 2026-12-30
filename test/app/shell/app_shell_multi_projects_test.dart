import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import '../../features/projects/fakes.dart';
import '../../features/projects/session_fakes.dart';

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

  @override
  void setActiveHost(String hostId) {}
}

AppHostProfile _host(
  String hostId,
  String name, {
  String baseUrl = 'http://192.168.1.10:18800',
}) {
  return AppHostProfile(
    hostId: hostId,
    name: name,
    mode: HostMode.gateway,
    lanBaseUrl: baseUrl,
    activeBaseUrl: baseUrl,
    createdAtMs: 1000,
  );
}

ProjectItem _project(
  String workspaceId, {
  required String name,
  String root = '/home/u/project',
}) {
  return ProjectItem(
    workspaceId: workspaceId,
    projectId: workspaceId,
    name: name,
    root: root,
    myRole: 'owner',
    claimed: true,
    isMember: true,
  );
}

GoRouter _buildRouter({
  required String initialLocation,
  required void Function(Uri uri) onRoute,
}) {
  Widget capture(GoRouterState state) {
    onRoute(state.uri);
    return Scaffold(body: Text('route:${state.uri}'));
  }

  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/projects',
        builder: (context, state) => const ProjectsTabPage(),
      ),
      GoRoute(
        path: '/projects/archived',
        builder: (context, state) => capture(state),
      ),
      GoRoute(
        path: '/projects/:workspaceId/sessions',
        builder: (context, state) => capture(state),
      ),
      GoRoute(
        path: '/session/new',
        builder: (context, state) => capture(state),
      ),
      GoRoute(
        path: '/session/:sessionId',
        builder: (context, state) => capture(state),
      ),
      GoRoute(path: '/login', builder: (context, state) => capture(state)),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsTabPage(),
      ),
      GoRoute(
        path: '/hosts',
        builder: (context, state) => const HostsTabPage(),
      ),
      GoRoute(
        path: '/hosts/detail/:hostId',
        builder: (context, state) => capture(state),
      ),
      GoRoute(path: '/hosts/add', builder: (context, state) => capture(state)),
      GoRoute(
        path: '/hosts/edit/:hostId',
        builder: (context, state) => capture(state),
      ),
    ],
  );
}

Future<AppServices> _createServices() async {
  return AppServices.create(
    db: AppDatabase(NativeDatabase.memory()),
    secureCredentialStore: InMemorySecureCredentialStore(),
    authCredentialStore: InMemoryAuthCredentialStore(),
    enableNetworkIO: false,
  );
}

void main() {
  group('ProjectsTabPage 多电脑路由', () {
    testWidgets('打开项目会话与新建草稿会话均带上所属电脑 hostId', (tester) async {
      final services = await _createServices();
      addTearDown(() => services.dispose(closeDatabase: true));
      final hosts = [
        _host('h1', '我的电脑'),
        _host('h2', '书房电脑', baseUrl: 'http://192.168.1.20:18800'),
      ];
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('wsA', name: 'Alpha', root: '/h1/alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('wsB', name: 'Beta', root: '/h2/beta')];
      final sessions1 = FakeInlineSessionsDataSource(
        items: [
          SessionListItem(
            id: 's1',
            workspaceId: 'wsA',
            title: 'Chat 1',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ],
      );
      Uri? captured;
      final router = _buildRouter(
        initialLocation: '/projects',
        onRoute: (uri) => captured = uri,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
            projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
              return hostId == 'h1' ? fake1 : fake2;
            }),
            draftSummaryForHostProvider.overrideWith(
              (ref, hostId) =>
                  (ws) async => const <String, String>{},
            ),
            sessionsListDataSourceForHostProvider.overrideWith(
              (ref, hostId) => sessions1,
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('project-menu-wsA')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('project-action-viewSessions')),
      );
      await tester.pumpAndSettle();
      expect(captured?.path, '/projects/wsA/sessions');
      expect(captured?.queryParameters['hostId'], 'h1');
      expect(captured?.queryParameters['name'], 'Alpha');
      expect(captured?.queryParameters['root'], '/h1/alpha');

      router.go('/projects');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-wsA')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Chat 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('project-session-row-s1')));
      await tester.pumpAndSettle();
      expect(captured?.path, '/session/s1');
      expect(captured?.queryParameters['hostId'], 'h1');
      expect(captured?.queryParameters['workspaceId'], 'wsA');
    });

    testWidgets('展开面板新建草稿会话带 hostId 与 workspaceId', (tester) async {
      final services = await _createServices();
      addTearDown(() => services.dispose(closeDatabase: true));
      final hosts = [_host('h1', '我的电脑')];
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('wsA', name: 'Alpha')];
      Uri? captured;
      final router = _buildRouter(
        initialLocation: '/projects',
        onRoute: (uri) => captured = uri,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
            projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
              return fake1;
            }),
            draftSummaryForHostProvider.overrideWith(
              (ref, hostId) =>
                  (ws) async => const <String, String>{},
            ),
            sessionsListDataSourceForHostProvider.overrideWith(
              (ref, hostId) => FakeInlineSessionsDataSource(),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-wsA')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('project-new-session-wsA')));
      await tester.pumpAndSettle();
      expect(captured?.path, '/session/new');
      expect(captured?.queryParameters['hostId'], 'h1');
      expect(captured?.queryParameters['workspaceId'], 'wsA');
      expect(captured?.queryParameters['draftUlid']?.length, 26);
    });

    testWidgets('失败电脑分组去登录拼接 hostId/baseUrl/returnTo 且不切 activeHost', (
      tester,
    ) async {
      final services = await _createServices();
      addTearDown(() => services.dispose(closeDatabase: true));
      final hosts = [
        _host('h1', '我的电脑'),
        _host('h2', '书房电脑', baseUrl: 'http://192.168.1.20:18800'),
      ];
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('wsA', name: 'Alpha')];
      final fake2 = FakeProjectsDataSource()
        ..listError = const ProjectsApiException(
          code: 40101,
          msg: 'unauthorized',
          httpStatus: 401,
        )
        ..failListTimes = 1;
      Uri? captured;
      final router = _buildRouter(
        initialLocation: '/projects',
        onRoute: (uri) => captured = uri,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
            projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
              return hostId == 'h1' ? fake1 : fake2;
            }),
            draftSummaryForHostProvider.overrideWith(
              (ref, hostId) =>
                  (ws) async => const <String, String>{},
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('project-group-login-h2')));
      await tester.pumpAndSettle();
      expect(captured?.path, '/login');
      expect(captured?.queryParameters['hostId'], 'h2');
      expect(captured?.queryParameters['baseUrl'], 'http://192.168.1.20:18800');
      expect(captured?.queryParameters['returnTo'], '/projects');
    });

    testWidgets('没有任何电脑时显示去添加引导', (tester) async {
      final services = await _createServices();
      addTearDown(() => services.dispose(closeDatabase: true));
      final router = _buildRouter(
        initialLocation: '/projects',
        onRoute: (_) {},
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(
              () => _FakeHostsNotifier(const <AppHostProfile>[]),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('先在「电脑」里添加一台电脑'), findsOneWidget);
      expect(find.text('去添加'), findsOneWidget);
    });
  });

  group('SettingsTabPage / HostsTabPage', () {
    testWidgets('SettingsTabPage 仅使用全局参数并跳转已归档页', (tester) async {
      Uri? captured;
      final router = _buildRouter(
        initialLocation: '/settings',
        onRoute: (uri) => captured = uri,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final tile = find.byKey(const ValueKey('archived-projects-tile'));
      expect(tile, findsOneWidget);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(captured?.path, '/projects/archived');
    });

    testWidgets('HostsTabPage 点击电脑卡片进入该电脑详情', (tester) async {
      final services = await _createServices();
      addTearDown(() => services.dispose(closeDatabase: true));
      final hosts = [
        _host('h1', '我的电脑'),
        _host('h2', '书房电脑', baseUrl: 'http://192.168.1.20:18800'),
      ];
      Uri? captured;
      final router = _buildRouter(
        initialLocation: '/hosts',
        onRoute: (uri) => captured = uri,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('host-card-h2')));
      await tester.pumpAndSettle();
      expect(captured?.path, '/hosts/detail/h2');
    });
  });
}
