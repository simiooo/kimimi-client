import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

Widget _wrapProjects({
  required FakeProjectsDataSource dataSource,
  ValueChanged<ProjectItem>? onOpenProject,
  bool isAdmin = false,
  void Function(ProjectItem? project)? onOpenProjectEditor,
  void Function(ProjectItem project, ProjectMembersTab initialTab)?
  onOpenMembers,
  Future<Map<String, String>> Function(String workspaceId)? draftLoader,
}) {
  return ProviderScope(
    overrides: [
      projectsDataSourceProvider.overrideWithValue(dataSource),
      if (draftLoader != null)
        draftSummaryProvider.overrideWithValue(draftLoader),
    ],
    child: MaterialApp(
      home: ProjectsListPage(
        onOpenProject: onOpenProject ?? (_) {},
        isAdmin: isAdmin,
        onOpenProjectEditor: onOpenProjectEditor,
        onOpenMembers: onOpenMembers,
      ),
    ),
  );
}

ProjectItem _project(
  String id, {
  String? name,
  String root = '/home/u/project',
  List<String> additionalDirs = const [],
  String role = 'owner',
  bool archived = false,
  bool claimed = true,
  int busy = 0,
  int pending = 0,
  int sessionCount = 3,
}) {
  return ProjectItem(
    workspaceId: id,
    projectId: id,
    name: name ?? id,
    root: root.startsWith('/') ? root : '/home/u/$root',
    additionalDirs: additionalDirs,
    myRole: role,
    archived: archived,
    claimed: claimed,
    isMember: claimed,
    unclaimed: !claimed,
    busySessionCount: busy,
    pendingInteractionCount: pending,
    sessionCount: sessionCount,
  );
}

void main() {
  group('ProjectsListPage', () {
    testWidgets('首次加载显示骨架，完成后渲染项目卡片字段', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project(
            'ws1',
            name: 'Alpha',
            root: '/home/u/alpha',
            additionalDirs: const ['/home/u/a2', '/home/u/a3'],
            role: 'editor',
            sessionCount: 5,
          ),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      expect(find.byKey(const Key('projects-skeleton')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('projects-skeleton')), findsNothing);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('/home/u/alpha'), findsOneWidget);
      expect(find.text('+2 附加目录'), findsOneWidget);
      expect(find.text('editor'), findsOneWidget);
      expect(find.text('5 个会话'), findsOneWidget);
    });

    testWidgets('未命名项目展示 root basename；聚合活动与草稿图标显示', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project(
            'ws1',
            name: '',
            root: '/home/u/demo-dir/',
            busy: 3,
            pending: 2,
          ),
        ];
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          draftLoader: (ws) async => ws == 'ws1'
              ? <String, String>{'s1': 'draft'}
              : <String, String>{},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('demo-dir'), findsOneWidget);
      expect(find.byKey(const Key('project-approval-ws1')), findsOneWidget);
      expect(find.byKey(const Key('project-running-ws1')), findsOneWidget);
      expect(find.byKey(const Key('project-draft-ws1')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('project-approval-ws1')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('project-running-ws1')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('空项目态显示提示与新建按钮', (tester) async {
      final dataSource = FakeProjectsDataSource();
      String? editedProjectId;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProjectEditor: (project) =>
              editedProjectId = project?.workspaceId ?? 'new',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('还没有项目，点击右上角新建'), findsOneWidget);
      expect(find.byKey(const Key('projects-empty')), findsOneWidget);
      await tester.tap(find.byKey(const Key('empty-create-project-button')));
      await tester.pump();
      expect(editedProjectId, 'new');
    });

    testWidgets('错误态显示「加载失败 · 点击重试」，重试成功渲染列表', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Recovered')]
        ..failListTimes = 1;
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.text('加载失败 · 点击重试'), findsOneWidget);
      expect(find.byKey(const Key('projects-retry-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('projects-retry-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('projects-skeleton')), findsNothing);
      expect(find.text('Recovered'), findsOneWidget);
      expect(find.text('加载失败 · 点击重试'), findsNothing);
      expect(dataSource.listCalls, 2);
    });

    testWidgets('有缓存数据刷新失败保留旧列表并显示顶部细提示', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Cached Project')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.text('Cached Project'), findsOneWidget);

      dataSource.failListTimes = 1;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProjectsListPage)),
        listen: false,
      );
      await container.read(projectsListProvider.notifier).refresh();
      await tester.pump();
      expect(find.text('Cached Project'), findsOneWidget);
      expect(find.byKey(const Key('projects-stale-banner')), findsOneWidget);
    });

    testWidgets('显示已归档开关切换并重新请求 includeArchived=true', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Active'),
          _project('ws2', name: 'Archived', archived: true),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsNothing);
      await tester.tap(find.byKey(const Key('toggle-archived-button')));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget);
      expect(dataSource.listArgs.last.includeArchived, isTrue);
      expect(find.text('隐藏已归档'), findsOneWidget);
    });

    testWidgets('搜索框 150ms 防抖过滤名称与路径', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Alpha', root: '/home/u/alpha'),
          _project('ws2', name: 'Beta', root: '/home/u/beta-path'),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('projects-search-field')),
        'beta',
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Alpha'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('Beta'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('projects-search-field')),
        'zzz',
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('没有匹配的项目'), findsOneWidget);
    });

    testWidgets('搜索防抖 Timer 在销毁时取消，无异常抛出', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('projects-search-field')),
        'alp',
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('点击项目卡片回调 onOpenProject', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Clicked')];
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProject: (project) => opened = project,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pump();
      expect(opened?.workspaceId, 'ws1');
    });

    testWidgets('owner 菜单包含编辑/成员管理/加入申请/归档', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Owned', role: 'owner')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('project-action-edit')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-action-members')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-action-joinRequests')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-action-archive')),
        findsOneWidget,
      );
      expect(find.text('成员管理'), findsOneWidget);
      expect(find.text('加入申请'), findsOneWidget);
    });

    testWidgets('viewer 菜单只读：不显示编辑/归档/加入申请/认领，显示查看成员', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Viewed', role: 'viewer', claimed: true),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(find.text('查看成员'), findsOneWidget);
      expect(find.byKey(const ValueKey('project-action-edit')), findsNothing);
      expect(
        find.byKey(const ValueKey('project-action-archive')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-action-joinRequests')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('project-action-claim')), findsNothing);
    });

    testWidgets('admin 对未认领项目显示认领项目入口并调 claimProject', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Unclaimed', role: 'admin', claimed: false),
        ];
      await tester.pumpWidget(
        _wrapProjects(dataSource: dataSource, isAdmin: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('owner'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-action-claim')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('project-action-claim')));
      await tester.pumpAndSettle();
      expect(dataSource.claimCalls.single.workspaceId, 'ws1');
      expect(find.text('owner'), findsOneWidget);
    });

    testWidgets('普通成员（isAdmin=false）不显示认领项目入口', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Unclaimed', role: 'viewer', claimed: false),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('project-action-claim')), findsNothing);
    });

    testWidgets('菜单归档成功移除卡片；编辑与成员入口回调参数正确', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Owned', role: 'owner'),
          _project('ws2', name: 'Second', role: 'owner'),
        ];
      ProjectItem? edited;
      ProjectItem? memberProject;
      ProjectMembersTab? memberTab;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProjectEditor: (project) => edited = project,
          onOpenMembers: (project, tab) {
            memberProject = project;
            memberTab = tab;
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-edit')));
      await tester.pumpAndSettle();
      expect(edited?.workspaceId, 'ws1');

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-members')));
      await tester.pumpAndSettle();
      expect(memberProject?.workspaceId, 'ws1');
      expect(memberTab, ProjectMembersTab.members);

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('project-action-joinRequests')),
      );
      await tester.pumpAndSettle();
      expect(memberTab, ProjectMembersTab.joinRequests);

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-action-archive')));
      await tester.pumpAndSettle();
      expect(dataSource.archiveCalls, ['ws1']);
      expect(find.text('Owned'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('手机宽度 390x844 多字段卡片无 overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project(
            'ws1',
            name: '一个很长很长很长很长很长的项目名称用于检查溢出',
            root: '/home/user/very/long/project/root/path/for/overflow/check',
            additionalDirs: const ['/a', '/b', '/c'],
            role: 'owner',
            busy: 4,
            pending: 5,
            sessionCount: 12,
          ),
          _project('ws2', name: '', root: '/home/u/unnamed', role: 'viewer'),
        ];
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          draftLoader: (_) async => const {'s1': 'draft'},
          isAdmin: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('projects-list')), findsOneWidget);
    });

    testWidgets('平板宽度 1400x1000 渲染两列网格不溢出', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Tablet One', busy: 1),
          _project('ws2', name: 'Tablet Two', additionalDirs: const ['/x']),
        ];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('projects-grid')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-card-ws1')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-card-ws2')), findsOneWidget);
    });
  });
}
