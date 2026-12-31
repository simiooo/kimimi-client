import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/projects/fakes.dart';
import '../../features/projects/session_fakes.dart';
import '../assembly/support/assembly_support.dart' hide FakeProjectsDataSource;

class _FakeHostsNotifier extends HostsNotifier {
  _FakeHostsNotifier(this._hosts);

  final List<AppHostProfile> _hosts;

  @override
  HostsState build() => HostsState(hosts: _hosts);

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> probeHost(String hostId) async {}
}

Future<void> _pumpSettle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

void main() {
  testWidgets('真实 AppRouter 注册新建/编辑项目路由，无底部导航且系统返回正常 pop', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );
    final router = GoRouter.of(tester.element(find.byType(AppShell).first));

    router.push('/projects/new?hostId=h1');
    await pumpUntil(
      tester,
      () => find.byType(ProjectEditorPage).evaluate().isNotEmpty,
      reason: '新建项目编辑器打开',
    );
    await _pumpSettle(tester);
    expect(router.state.uri.path, '/projects/new');
    expect(
      find.byKey(const ValueKey('shell-bottom-nav')),
      findsNothing,
      reason: '新建项目页不再叠底部悬浮 Tab 导航',
    );
    expect(find.byKey(const Key('save-project-button')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(ProjectEditorPage).evaluate().isEmpty,
      reason: '系统返回关闭新建项目页而非退出应用',
    );
    expect(router.state.uri.path, '/projects');

    const existing = ProjectItem(
      workspaceId: 'wsA',
      hostId: 'h1',
      name: '现有项目',
      root: '/home/u/a',
      myRole: 'owner',
    );
    router.push('/projects/edit?workspaceId=wsA&hostId=h1', extra: existing);
    await pumpUntil(
      tester,
      () => find.byType(ProjectEditorPage).evaluate().isNotEmpty,
      reason: '编辑项目页打开',
    );
    await _pumpSettle(tester);
    expect(router.state.uri.path, '/projects/edit');
    expect(find.byKey(const ValueKey('shell-bottom-nav')), findsNothing);

    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(ProjectEditorPage).evaluate().isEmpty,
      reason: '编辑项目系统返回正常 pop',
    );
    expect(router.state.uri.path, '/projects');
    expect(tester.takeException(), isNull);
  });

  testWidgets('项目列表新建按钮走注册的 GoRoute 进入编辑器，返回回到项目列表', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    final services = AppServices.create(
      db: db,
      secureCredentialStore: InMemorySecureCredentialStore(),
      authCredentialStore: InMemoryAuthCredentialStore(),
      enableNetworkIO: false,
    );
    addTearDown(() async {
      await services.dispose(closeDatabase: true);
      await db.close();
    });

    const host = AppHostProfile(
      hostId: 'h1',
      name: '家中电脑',
      mode: HostMode.gateway,
      lanBaseUrl: 'http://192.168.1.10:18800',
      activeBaseUrl: 'http://192.168.1.10:18800',
      createdAtMs: 1000,
    );
    final fakeDs = FakeProjectsDataSource()
      ..projects = [
        const ProjectItem(
          workspaceId: 'wsA',
          hostId: 'h1',
          name: 'Alpha',
          root: '/home/u/alpha',
          myRole: 'owner',
          claimed: true,
          isMember: true,
        ),
      ];

    final router = GoRouter(
      initialLocation: '/projects',
      routes: <RouteBase>[
        GoRoute(
          path: '/projects/new',
          builder: (context, state) =>
              ProjectEditorPage(hostId: state.uri.queryParameters['hostId']),
        ),
        GoRoute(
          path: '/projects/edit',
          builder: (context, state) =>
              ProjectEditorPage(project: state.extra as ProjectItem?),
        ),
        ShellRoute(
          builder: (context, state, child) =>
              AppShell(location: state.uri.path, child: child),
          routes: <RouteBase>[
            GoRoute(
              path: '/projects',
              builder: (_, _) => const ProjectsTabPage(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(services),
          hostsNotifierProvider.overrideWith(
            () => _FakeHostsNotifier(const [host]),
          ),
          projectsDataSourceForHostProvider.overrideWith(
            (ref, hostId) => fakeDs,
          ),
          draftSummaryForHostProvider.overrideWith(
            (ref, hostId) =>
                (ws) async => const <String, String>{},
          ),
          sessionsListDataSourceForHostProvider.overrideWith(
            (ref, hostId) => FakeInlineSessionsDataSource(),
          ),
        ],
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('create-project-button')).evaluate().isNotEmpty,
      reason: '新建项目按钮渲染',
    );

    final createBtn = find.byKey(const Key('create-project-button'));
    await tester.ensureVisible(createBtn);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(createBtn);
    await pumpUntil(
      tester,
      () => find.byType(ProjectEditorPage).evaluate().isNotEmpty,
      reason: '点击新建项目进入编辑器路由',
    );
    await _pumpSettle(tester);
    await _pumpSettle(tester);
    expect(router.state.uri.path, '/projects/new');
    expect(router.state.uri.queryParameters['hostId'], 'h1');
    expect(find.byKey(const ValueKey('shell-bottom-nav')), findsNothing);

    await tester.binding.handlePopRoute();
    await _pumpSettle(tester);
    expect(router.state.uri.path, '/projects');
    expect(find.byType(ProjectEditorPage), findsNothing);
    expect(find.byKey(const ValueKey('shell-bottom-nav')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
