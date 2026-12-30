import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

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

class _AuthAwareProjectsSource extends FakeProjectsDataSource {
  _AuthAwareProjectsSource(this.hostId);

  final String hostId;
  bool authenticated = false;
  int fetchCount = 0;

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    fetchCount++;
    if (!authenticated) {
      throw const ProjectsApiException(
        code: 40101,
        msg: 'unauthorized',
        httpStatus: 401,
      );
    }
    return [
      ProjectItem(
        workspaceId: 'ws-$hostId',
        hostId: hostId,
        projectId: 'ws-$hostId',
        name: 'Project-$hostId',
        root: '/data/$hostId',
        myRole: 'owner',
        archived: false,
        claimed: true,
        isMember: true,
      ),
    ];
  }
}

AppHostProfile _host(String hostId, String name) {
  return AppHostProfile(
    hostId: hostId,
    name: name,
    mode: HostMode.gateway,
    lanBaseUrl: 'http://192.168.1.10:18800',
    activeBaseUrl: 'http://192.168.1.10:18800',
    createdAtMs: 1000,
  );
}

void main() {
  testWidgets('登录成功返回项目页后无需切 Tab 或点重试，分组自动消除未认证态并加载项目', (tester) async {
    final hosts = [_host('h1', '电脑甲'), _host('h2', '电脑乙')];
    final src1 = _AuthAwareProjectsSource('h1');
    final src2 = _AuthAwareProjectsSource('h2')..authenticated = true;
    final authStates = <String, HostAuthConnectionState>{
      'h1': HostAuthConnectionState.connectedUnauthenticated,
      'h2': HostAuthConnectionState.connectedAuthenticated,
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
          hostAuthSummaryLoaderProvider.overrideWithValue((hostId) async {
            final state = authStates[hostId]!;
            return HostAuthSummary(
              hostId: hostId,
              connectionState: state,
              userId: state == HostAuthConnectionState.connectedAuthenticated
                  ? 'user-$hostId'
                  : null,
            );
          }),
          projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
            return hostId == 'h1' ? src1 : src2;
          }),
          draftSummaryForHostProvider.overrideWith(
            (ref, hostId) =>
                (workspaceId) async => const <String, String>{},
          ),
        ],
        child: MaterialApp(
          home: ProjectsListPage(
            onOpenProject: (_) {},
            onGoLoginForHost: (hostId, baseUrl) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('project-group-login-h1')),
      findsOneWidget,
      reason: '初始电脑甲未登录应显示分组登录提示',
    );
    expect(find.text('Project-h2'), findsOneWidget);

    final element = tester.element(
      find.byKey(const ValueKey('project-group-login-h1')),
    );
    final container = ProviderScope.containerOf(element, listen: false);
    final rootNavigator = Navigator.of(element, rootNavigator: true);

    // 模拟真实 push 登录页流程：项目页留在栈底不销毁。
    rootNavigator.push(
      MaterialPageRoute<void>(
        builder: (loginCtx) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('fake-do-login'),
              onPressed: () {
                src1.authenticated = true;
                authStates['h1'] =
                    HostAuthConnectionState.connectedAuthenticated;
                container.invalidate(hostAuthSummaryProvider('h1'));
                Navigator.of(loginCtx).pop();
              },
              child: const Text('登录'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fake-do-login')));
    await tester.pumpAndSettle();

    expect(find.text('Project-h1'), findsOneWidget, reason: '登录返回后项目应自动加载出来');
    expect(find.byKey(const ValueKey('project-group-login-h1')), findsNothing);
    expect(find.text('Project-h2'), findsOneWidget);
  });

  testWidgets('登出后认证摘要变为未认证，项目页自动重拉并隐藏旧账号项目', (tester) async {
    final hosts = [_host('h1', '电脑甲')];
    final src1 = _AuthAwareProjectsSource('h1')..authenticated = true;
    var summaryState = HostAuthConnectionState.connectedAuthenticated;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
          hostAuthSummaryLoaderProvider.overrideWithValue((hostId) async {
            return HostAuthSummary(
              hostId: hostId,
              connectionState: summaryState,
              userId:
                  summaryState == HostAuthConnectionState.connectedAuthenticated
                  ? 'u1'
                  : null,
            );
          }),
          projectsDataSourceForHostProvider.overrideWith((ref, hostId) => src1),
          draftSummaryForHostProvider.overrideWith(
            (ref, hostId) =>
                (workspaceId) async => const <String, String>{},
          ),
        ],
        child: MaterialApp(home: ProjectsListPage(onOpenProject: (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Project-h1'), findsOneWidget);

    final element = tester.element(find.text('Project-h1'));
    final container = ProviderScope.containerOf(element, listen: false);
    summaryState = HostAuthConnectionState.connectedUnauthenticated;
    src1.authenticated = false;
    container.invalidate(hostAuthSummaryProvider('h1'));
    await tester.pumpAndSettle();

    expect(find.text('Project-h1'), findsNothing);
    expect(
      find.byKey(const ValueKey('projects-go-login-button')),
      findsOneWidget,
    );
  });
}
