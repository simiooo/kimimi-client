import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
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

  @override
  void setActiveHost(String hostId) {}
}

AppHostProfile _host(
  String hostId,
  String name, {
  HostMode mode = HostMode.gateway,
  String baseUrl = 'http://192.168.1.10:18800',
}) {
  return AppHostProfile(
    hostId: hostId,
    name: name,
    mode: mode,
    lanBaseUrl: baseUrl,
    activeBaseUrl: baseUrl,
    createdAtMs: 1000,
  );
}

ProjectItem _project(
  String workspaceId, {
  required String name,
  String hostId = '',
  String root = '/home/u/project',
  String role = 'owner',
  bool archived = false,
}) {
  return ProjectItem(
    workspaceId: workspaceId,
    hostId: hostId,
    projectId: workspaceId,
    name: name,
    root: root,
    myRole: role,
    archived: archived,
    claimed: true,
    isMember: true,
  );
}

Widget _wrapMulti({
  required List<AppHostProfile> hosts,
  required Map<String, FakeProjectsDataSource> sources,
  required Widget home,
  FakeProjectsDataSource? globalSource,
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
      if (globalSource != null)
        projectsDataSourceProvider.overrideWithValue(globalSource),
    ],
    child: MaterialApp(home: home),
  );
}

void main() {
  final hosts = <AppHostProfile>[
    _host('h1', '我的电脑'),
    _host('h2', '书房电脑', baseUrl: 'http://192.168.1.20:18800'),
  ];

  group('ProjectsListPage 多电脑聚合', () {
    testWidgets('两台电脑同时展示各自分组项目且来源可辨', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha', root: '/h1/alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Beta', root: '/h2/beta')];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('project-group-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-group-h2')), findsOneWidget);
      expect(find.text('我的电脑'), findsOneWidget);
      expect(find.text('书房电脑'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      final group1 = find.byKey(const ValueKey('project-group-h1'));
      final group2 = find.byKey(const ValueKey('project-group-h2'));
      expect(
        find.descendant(of: group1, matching: find.text('Alpha')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: group1, matching: find.text('Beta')),
        findsNothing,
      );
      expect(
        find.descendant(of: group2, matching: find.text('Beta')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: group2, matching: find.text('Alpha')),
        findsNothing,
      );
    });

    testWidgets('一台电脑 401 不影响另一台，失败组去登录回调正确 hostId 与地址', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Beta')]
        ..listError = const ProjectsApiException(
          code: 40101,
          msg: 'unauthorized',
          httpStatus: 401,
        )
        ..failListTimes = 1;
      String? loginHostId;
      String? loginBaseUrl;
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(
            onOpenProject: (_) {},
            onGoLoginForHost: (hostId, baseUrl) {
              loginHostId = hostId;
              loginBaseUrl = baseUrl;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);
      expect(
        find.byKey(const ValueKey('project-group-login-h2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-group-login-h1')),
        findsNothing,
      );
      expect(find.text('需要登录'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('project-group-login-h2')));
      await tester.pump();
      expect(loginHostId, 'h2');
      expect(loginBaseUrl, 'http://192.168.1.20:18800');
    });

    testWidgets('失败组网络错误显示重试，触发按台重连后再刷新', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Beta')]
        ..listError = Exception('network down')
        ..failListTimes = 1;
      String? reconnectedHostId;
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(
            onOpenProject: (_) {},
            onReconnectHostRequested: (hostId) async {
              reconnectedHostId = hostId;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-group-retry-h2')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('project-group-retry-h2')));
      await tester.pumpAndSettle();
      expect(reconnectedHostId, 'h2');
      expect(find.text('Beta'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-group-retry-h2')),
        findsNothing,
      );
      expect(fake2.listCalls, 2);
    });

    testWidgets('所有电脑都失败且无缓存时显示全局登录引导', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..listError = const ProjectsApiException(
          code: 40101,
          msg: 'unauthorized',
          httpStatus: 401,
        )
        ..failListTimes = 1;
      final fake2 = FakeProjectsDataSource()
        ..listError = const ProjectsApiException(
          code: 40101,
          msg: 'unauthorized',
          httpStatus: 401,
        )
        ..failListTimes = 1;
      String? loginHostId;
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(
            onOpenProject: (_) {},
            onGoLoginForHost: (hostId, baseUrl) => loginHostId = hostId,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('projects-load-error-card')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('projects-go-login-button')));
      await tester.pump();
      expect(loginHostId, 'h1');
    });

    testWidgets('两台电脑相同 workspaceId 互不混淆：归档 B 只打到 B 的 repo', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Home')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Study')];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('On Home'), findsOneWidget);
      expect(find.text('On Study'), findsOneWidget);

      final group2 = find.byKey(const ValueKey('project-group-h2'));
      await tester.tap(
        find.descendant(
          of: group2,
          matching: find.byKey(const ValueKey('project-menu-shared')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-archive')));
      await tester.pumpAndSettle();

      expect(fake2.archiveCalls, ['shared']);
      expect(fake1.archiveCalls, isEmpty);
      expect(find.text('On Study'), findsNothing);
      expect(find.text('On Home'), findsOneWidget);
    });

    testWidgets('编辑 B 项目进入编辑页并保存到 B 的 dataSource', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Home')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Study')];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      final group2 = find.byKey(const ValueKey('project-group-h2'));
      await tester.tap(
        find.descendant(
          of: group2,
          matching: find.byKey(const ValueKey('project-menu-shared')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-edit')));
      await tester.pumpAndSettle();

      final editor = tester.widget<ProjectEditorPage>(
        find.byType(ProjectEditorPage),
      );
      expect(editor.hostId, 'h2');
      expect(editor.project?.hostId, 'h2');

      await tester.enterText(
        find.byKey(const Key('project-name-field')),
        'Renamed On Study',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();

      expect(fake2.updateCalls, 1);
      expect(fake2.updateArgs.single.workspaceId, 'shared');
      expect(fake2.updateArgs.single.name, 'Renamed On Study');
      expect(fake1.updateCalls, 0);
      expect(find.text('Renamed On Study'), findsOneWidget);
    });

    testWidgets('成员页从 B 的 dataSource 加载并可添加成员', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Home')]
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'shared',
            userId: 'u-home',
            username: 'home-only',
            role: 'owner',
          ),
        ];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('shared', name: 'On Study')]
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'shared',
            userId: 'u-study',
            username: 'alice',
            displayName: 'Alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      final group2 = find.byKey(const ValueKey('project-group-h2'));
      await tester.tap(
        find.descendant(
          of: group2,
          matching: find.byKey(const ValueKey('project-menu-shared')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-members')));
      await tester.pumpAndSettle();

      final membersPage = tester.widget<ProjectMembersPage>(
        find.byType(ProjectMembersPage),
      );
      expect(membersPage.hostId, 'h2');
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('home-only'), findsNothing);

      await tester.tap(find.byKey(const Key('add-member-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('add-member-userid-field')),
        'u-new',
      );
      await tester.tap(find.byKey(const Key('add-member-confirm-button')));
      await tester.pumpAndSettle();

      expect(fake2.putMemberCalls.single.userId, 'u-new');
      expect(fake1.putMemberCalls, isEmpty);
    });

    testWidgets('多台电脑新建项目先选择电脑，目录浏览走所选电脑', (tester) async {
      final fake1 = FakeProjectsDataSource();
      fake1.browseHandler = (path) async =>
          DirectoryBrowseResult(path: path ?? '/h1/home');
      final fake2 = FakeProjectsDataSource();
      fake2.browseHandler = (path) async =>
          DirectoryBrowseResult(path: path ?? '/h2/home');
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('create-project-button')));
      await tester.pumpAndSettle();
      expect(find.text('选择电脑'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-host-picker-h1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-host-picker-h2')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('project-host-picker-h2')));
      await tester.pumpAndSettle();

      final editor = tester.widget<ProjectEditorPage>(
        find.byType(ProjectEditorPage),
      );
      expect(editor.hostId, 'h2');

      await tester.tap(find.byKey(const Key('pick-root-button')));
      await tester.pumpAndSettle();
      expect(find.text('/h2/home'), findsWidgets);
      expect(fake2.browseCalls, isNotEmpty);
      expect(fake1.browseCalls, isEmpty);
    });

    testWidgets('只有一台电脑时新建项目直接用该电脑 hostId', (tester) async {
      final fake1 = FakeProjectsDataSource();
      await tester.pumpWidget(
        _wrapMulti(
          hosts: [_host('h1', '我的电脑')],
          sources: {'h1': fake1},
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-project-button')));
      await tester.pumpAndSettle();
      final editor = tester.widget<ProjectEditorPage>(
        find.byType(ProjectEditorPage),
      );
      expect(editor.hostId, 'h1');
    });

    testWidgets('不外泄到全局 dataSource：多电脑模式不读取全局单数据源', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Beta')];
      final global = FakeProjectsDataSource()
        ..projects = [_project('ws-global', name: 'Global')];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          globalSource: global,
          home: ProjectsListPage(onOpenProject: (_) {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Global'), findsNothing);
      expect(global.listCalls, 0);
    });
  });

  group('按 hostId 精确取数的页面', () {
    testWidgets('ProjectMembersPage(hostId) 成员与加入申请走对应电脑 dataSource', (
      tester,
    ) async {
      final fake1 = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'home-only',
            role: 'owner',
          ),
        ];
      final fake2 = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'alice',
            role: 'owner',
          ),
        ]
        ..joinRequests = const [
          JoinRequestItem(
            id: 'req1',
            workspaceId: 'ws1',
            requesterUserId: 'u9',
            username: 'carol',
            requestedRole: 'viewer',
            status: 'pending',
          ),
        ];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectMembersPage(
            project: _project('ws1', name: 'Alpha'),
            hostId: 'h2',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('alice'), findsOneWidget);
      expect(find.text('home-only'), findsNothing);

      await tester.tap(find.byKey(const Key('join-requests-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('approve-request-req1')));
      await tester.pumpAndSettle();
      expect(fake2.approveCalls, ['req1']);
      expect(fake1.approveCalls, isEmpty);
      expect(fake2.listJoinRequestsCalls.single.workspaceId, 'ws1');
      expect(fake1.listJoinRequestsCalls, isEmpty);
    });

    testWidgets('ArchivedProjectsPage(hostId) 只读对应电脑并恢复其项目', (tester) async {
      final fake1 = FakeProjectsDataSource()
        ..projects = [_project('ws-home', name: 'Home Old', archived: true)];
      final fake2 = FakeProjectsDataSource()
        ..projects = [_project('ws-study', name: 'Study Old', archived: true)];
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: const ArchivedProjectsPage(hostId: 'h2'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Study Old'), findsOneWidget);
      expect(find.text('Home Old'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('archived-restore-ws-study')));
      await tester.pumpAndSettle();
      expect(fake2.restoreCalls, ['ws-study']);
      expect(fake1.restoreCalls, isEmpty);
      expect(fake1.listCalls, 0);
    });

    testWidgets('ProjectEditorPage(hostId) 目录选择、新建与保存到对应电脑', (tester) async {
      final fake1 = FakeProjectsDataSource();
      fake1.browseHandler = (path) async =>
          DirectoryBrowseResult(path: path ?? '/h1/home');
      fake1.createdProjectResult = _project(
        'ws-created',
        name: 'New On Home',
        root: '/h1/home',
      );
      final fake2 = FakeProjectsDataSource();
      fake2.browseHandler = (path) async =>
          DirectoryBrowseResult(path: path ?? '/h2/home');
      ProjectItem? saved;
      await tester.pumpWidget(
        _wrapMulti(
          hosts: hosts,
          sources: {'h1': fake1, 'h2': fake2},
          home: ProjectEditorPage(
            hostId: 'h1',
            onSaved: (project) => saved = project,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pick-root-button')));
      await tester.pumpAndSettle();
      expect(find.text('/h1/home'), findsWidgets);
      expect(fake1.browseCalls, isNotEmpty);
      expect(fake1.homeCalls, 1);
      expect(fake2.browseCalls, isEmpty);
      expect(fake2.homeCalls, 0);

      await tester.tap(find.byKey(const Key('picker-confirm-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();

      expect(fake1.createCalls, 1);
      expect(fake2.createCalls, 0);
      expect(saved?.hostId, 'h1');
      expect(saved?.workspaceId, 'ws-created');
    });
  });
}
