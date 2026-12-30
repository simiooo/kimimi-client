import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/pages/route_pages.dart';
import 'package:kimi_client/app/pages/session_workspace_page.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/fake_http_client_adapter.dart';
import 'support/assembly_support.dart';

List<({String hostId, String name, String baseUrl, HostMode mode})>
_twoHosts() => <({String hostId, String name, String baseUrl, HostMode mode})>[
  (
    hostId: 'h1',
    name: '家中电脑',
    baseUrl: 'http://127.0.0.1:18800',
    mode: HostMode.gateway,
  ),
  (
    hostId: 'h2',
    name: '书房电脑',
    baseUrl: 'http://127.0.0.1:19900',
    mode: HostMode.gateway,
  ),
];

HostApiClient _fakeHostApiClient(String baseUrl) {
  final adapter = FakeHttpClientAdapter();
  adapter.fallback = (request) => FakeHttpClientAdapter.responseJson(
    <String, dynamic>{'code': 0, 'msg': 'ok', 'data': <String, dynamic>{}},
  );
  return HostApiClient(baseUrl: baseUrl, httpClientAdapter: adapter);
}

FakeSessionsListDataSource _sessionsWith(String id, String title) {
  return FakeSessionsListDataSource()
    ..items = <SessionListItem>[
      SessionListItem(id: id, workspaceId: 'ws1', title: title),
    ];
}

void main() {
  testWidgets('SessionRoutePage 显式 hostId=h2 使用 h2 的 apiClient/commandPort', (
    tester,
  ) async {
    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    final apiClientReads = <String>[];
    final commandPortReads = <String>[];
    final containers = <String, HostApiClient>{};
    final ports = <String, FakeCommandPort>{};
    for (final host in _twoHosts()) {
      containers[host.hostId] = _fakeHostApiClient(host.baseUrl);
      ports[host.hostId] = FakeCommandPort();
    }
    final container = ProviderContainer(
      overrides: appProviderOverrides(
        harness.services,
        extra: [
          hostApiClientForHostProvider.overrideWith((ref, hostId) {
            apiClientReads.add(hostId);
            return containers[hostId]!;
          }),
          commandPortForHostProvider.overrideWith((ref, hostId) {
            commandPortReads.add(hostId);
            return ports[hostId]!;
          }),
        ],
      ),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KimiTheme.light(),
          home: const SessionRoutePage(
            hostId: 'h2',
            sessionId: 's1',
            workspaceId: 'ws1',
          ),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(SessionWorkspacePage).evaluate().isNotEmpty,
      reason: 'SessionWorkspacePage 渲染',
    );
    final page = tester.widget<SessionWorkspacePage>(
      find.byType(SessionWorkspacePage),
    );
    expect(page.hostId, 'h2');
    expect(apiClientReads, contains('h2'));
    expect(apiClientReads, isNot(contains('h1')));
    expect(commandPortReads, contains('h2'));
    expect(commandPortReads, isNot(contains('h1')));
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('NewSessionRoutePage 显式 hostId=h2 传递到 SessionWorkspacePage', (
    tester,
  ) async {
    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    final apiClientReads = <String>[];
    final commandPortReads = <String>[];
    final container = ProviderContainer(
      overrides: appProviderOverrides(
        harness.services,
        extra: [
          hostApiClientForHostProvider.overrideWith((ref, hostId) {
            apiClientReads.add(hostId);
            return _fakeHostApiClient(
              'http://127.0.0.1:${hostId == 'h2' ? 19900 : 18800}',
            );
          }),
          commandPortForHostProvider.overrideWith((ref, hostId) {
            commandPortReads.add(hostId);
            return FakeCommandPort();
          }),
        ],
      ),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KimiTheme.light(),
          home: const NewSessionRoutePage(
            hostId: 'h2',
            workspaceId: 'ws1',
            draftUlid: 'draft-1',
          ),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(SessionWorkspacePage).evaluate().isNotEmpty,
      reason: 'NewSessionRoutePage 渲染工作台',
    );
    final page = tester.widget<SessionWorkspacePage>(
      find.byType(SessionWorkspacePage),
    );
    expect(page.hostId, 'h2');
    expect(page.draftUlid, 'draft-1');
    expect(apiClientReads, contains('h2'));
    expect(apiClientReads, isNot(contains('h1')));
    expect(commandPortReads, contains('h2'));
    expect(commandPortReads, isNot(contains('h1')));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('ProjectSessionsRoutePage 按显式 hostId 选数据源且跳转带 hostId', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    final dataSourceReads = <String>[];
    final h1Source = _sessionsWith('s_h1', 'H1 会话');
    final h2Source = _sessionsWith('s_h2', 'H2 会话');
    final container = ProviderContainer(
      overrides: appProviderOverrides(
        harness.services,
        extra: [
          sessionsListDataSourceForHostProvider.overrideWith((ref, hostId) {
            dataSourceReads.add(hostId);
            return hostId == 'h2' ? h2Source : h1Source;
          }),
          draftSummaryForHostProvider.overrideWith(
            (ref, hostId) =>
                (_) async => const <String, String>{},
          ),
          commandPortForHostProvider.overrideWith(
            (ref, hostId) => FakeCommandPort(),
          ),
        ],
      ),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    GoRouter buildRouter() => GoRouter(
      initialLocation: '/projects/ws1/sessions?hostId=h2',
      routes: <RouteBase>[
        GoRoute(
          path: '/projects/:workspaceId/sessions',
          builder: (context, state) => ProjectSessionsRoutePage(
            workspaceId: state.pathParameters['workspaceId'] ?? '',
            hostId: state.uri.queryParameters['hostId'],
          ),
        ),
        GoRoute(
          path: '/session/new',
          builder: (context, state) => Scaffold(
            body: Text(
              'new-${state.uri.queryParameters['hostId']}-'
              '${state.uri.queryParameters['draftUlid']}',
            ),
          ),
        ),
        GoRoute(
          path: '/session/:sessionId',
          builder: (context, state) => Scaffold(
            body: Text(
              'session-${state.pathParameters['sessionId']}-'
              '${state.uri.queryParameters['hostId']}',
            ),
          ),
        ),
        GoRoute(
          path: '/projects',
          builder: (context, state) =>
              const Scaffold(body: Text('projects-page')),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: buildRouter(),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('session-row-s_h2')).evaluate().isNotEmpty,
      reason: 'h2 会话列表加载',
    );
    expect(find.byKey(const ValueKey('session-row-s_h1')), findsNothing);
    expect(find.text('H1 会话'), findsNothing);
    expect(dataSourceReads, contains('h2'));
    expect(dataSourceReads, isNot(contains('h1')));

    await tester.tap(find.byKey(const ValueKey('session-row-s_h2')));
    await pumpUntil(
      tester,
      () => find.text('session-s_h2-h2').evaluate().isNotEmpty,
      reason: '打开会话 URL 带 hostId=h2',
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: buildRouter(),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const Key('new-session-draft-button'))
          .hitTestable()
          .evaluate()
          .isNotEmpty,
      reason: '会话列表重新可见',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-session-draft-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('new-h2-'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('AppRouter.handleDeepLink 会话深链携带 hostId 且不改变全局激活态', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );
    expect(container.read(hostsNotifierProvider).hosts, hasLength(2));
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);

    await harness.services.handleDeepLink(
      'kimiapp://session/s_dl?host_id=h2&workspace_id=ws1',
    );
    await pumpUntil(
      tester,
      () => find.byType(ChatDetailPage).evaluate().isNotEmpty,
      reason: '深链进入会话详情',
    );
    final location = GoRouterState.of(
      tester.element(find.byType(ChatDetailPage)),
    ).uri;
    expect(location.path, '/session/s_dl');
    expect(location.queryParameters['hostId'], 'h2');
    final workspace = tester.widget<SessionWorkspacePage>(
      find.byType(SessionWorkspacePage),
    );
    expect(workspace.hostId, 'h2');
    final state = container.read(hostsNotifierProvider);
    expect(state.activeHostId, isNull);
    expect(state.hosts.map((host) => host.hostId).toList(), ['h1', 'h2']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HostDetailRoutePage 管理员维护入口带显式 hostId 跳转', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    final container = ProviderContainer(
      overrides: appProviderOverrides(
        harness.services,
        extra: [
          hostAuthSummaryLoaderProvider.overrideWithValue(
            (hostId) async => HostAuthSummary(
              hostId: hostId,
              connectionState: HostAuthConnectionState.connectedAuthenticated,
              userName: 'alice',
              systemRole: 'admin',
              userId: 'u_2',
            ),
          ),
        ],
      ),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    final router = GoRouter(
      initialLocation: '/hosts/detail/h2',
      routes: <RouteBase>[
        GoRoute(
          path: '/hosts/detail/:hostId',
          builder: (context, state) =>
              HostDetailRoutePage(hostId: state.pathParameters['hostId'] ?? ''),
        ),
        GoRoute(
          path: '/settings/admin',
          builder: (context, state) => Scaffold(
            body: Text('admin-${state.uri.queryParameters['hostId'] ?? ''}'),
          ),
        ),
        GoRoute(
          path: '/settings/accounts',
          builder: (context, state) => Scaffold(
            body: Text('accounts-${state.uri.queryParameters['hostId'] ?? ''}'),
          ),
        ),
        GoRoute(
          path: '/hosts/edit/:hostId',
          builder: (context, state) =>
              const Scaffold(body: Text('host-editor')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('login-page')),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('host-detail-maintenance'))
          .evaluate()
          .isNotEmpty,
      reason: '管理员维护入口可见',
    );
    final maintenance = find.byKey(const ValueKey('host-detail-maintenance'));
    await tester.ensureVisible(maintenance);
    await tester.pump();
    await tester.tap(maintenance);
    await pumpUntil(
      tester,
      () => find.text('admin-h2').evaluate().isNotEmpty,
      reason: '维护后台 URL 携带 hostId=h2',
    );
    expect(find.text('admin-h1'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LoginRoutePage 登录成功不切全局激活电脑，合法 returnTo 回到指定页', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    await harness.authStore.write(
      AuthCredentialKeys.accessToken('h2'),
      'access-2',
    );
    await harness.authStore.write(AuthCredentialKeys.activeUserId('h2'), 'u_2');
    final container = ProviderContainer(
      overrides: appProviderOverrides(harness.services),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    final router = GoRouter(
      initialLocation: '/hosts',
      routes: <RouteBase>[
        GoRoute(
          path: '/hosts',
          builder: (context, state) => const Scaffold(body: Text('hosts-page')),
        ),
        GoRoute(
          path: '/projects',
          builder: (context, state) =>
              const Scaffold(body: Text('projects-page')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginRoutePage(
            hostId: state.uri.queryParameters['hostId'],
            baseUrl: state.uri.queryParameters['baseUrl'] ?? '',
            tab: state.uri.queryParameters['tab'],
            returnTo: state.uri.queryParameters['returnTo'],
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('hosts-page').evaluate().isNotEmpty,
      reason: '初始页面',
    );
    router.push('/login?hostId=h2&returnTo=%2Fprojects');
    await pumpUntil(
      tester,
      () => find.byType(AuthFlowPage).evaluate().isNotEmpty,
      reason: '进入登录页',
    );
    final authFlow = tester.widget<AuthFlowPage>(find.byType(AuthFlowPage));
    expect(authFlow.hostId, 'h2');
    authFlow.onAuthenticated!(
      const AuthSessionData(
        accessToken: 'access-2',
        refreshToken: 'refresh-2',
        userId: 'u_2',
        username: 'alice',
        systemRole: 'admin',
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('projects-page').evaluate().isNotEmpty,
      reason: '登录后回到 returnTo',
    );
    final location = router.routerDelegate.currentConfiguration.uri;
    expect(location.path, '/projects');
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    expect(harness.services.tokenFor('h2'), 'access-2');
    expect(harness.services.ownerUserKeyFor('h2'), 'u_2');
    expect(harness.services.tokenFor('h1'), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LoginRoutePage 拒绝非法外部 returnTo，回退到应用内页面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      hosts: _twoHosts(),
    );
    addTearDown(harness.dispose);
    final container = ProviderContainer(
      overrides: appProviderOverrides(harness.services),
    );
    addTearDown(container.dispose);
    await container.read(hostsNotifierProvider.notifier).load();

    final router = GoRouter(
      initialLocation:
          '/login?hostId=h2&returnTo=https%3A%2F%2Fevil.example.com%2Fsteal',
      routes: <RouteBase>[
        GoRoute(
          path: '/projects',
          builder: (context, state) =>
              const Scaffold(body: Text('projects-page')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginRoutePage(
            hostId: state.uri.queryParameters['hostId'],
            baseUrl: state.uri.queryParameters['baseUrl'] ?? '',
            tab: state.uri.queryParameters['tab'],
            returnTo: state.uri.queryParameters['returnTo'],
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(AuthFlowPage).evaluate().isNotEmpty,
      reason: '进入登录页',
    );
    tester.widget<AuthFlowPage>(find.byType(AuthFlowPage)).onAuthenticated!(
      const AuthSessionData(
        accessToken: 'access-2',
        refreshToken: 'refresh-2',
        userId: 'u_2',
        username: 'alice',
        systemRole: 'member',
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('projects-page').evaluate().isNotEmpty,
      reason: '非法 returnTo 回退应用内',
    );
    final location = router.routerDelegate.currentConfiguration.uri;
    expect(location.toString(), isNot(contains('evil.example.com')));
    expect(location.path, '/projects');
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
