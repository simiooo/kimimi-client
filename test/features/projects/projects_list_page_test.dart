import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';
import 'session_fakes.dart';

Widget _wrapProjects({
  required FakeProjectsDataSource dataSource,
  ValueChanged<ProjectItem>? onOpenProject,
  bool isAdmin = false,
  void Function(ProjectItem? project)? onOpenProjectEditor,
  void Function(ProjectItem project, ProjectMembersTab initialTab)?
  onOpenMembers,
  void Function(String sessionId, ProjectItem project, String? title)?
  onOpenSession,
  void Function(String draftUlid, String workspaceId)? onCreateDraftSession,
  VoidCallback? onOpenArchived,
  VoidCallback? onGoLogin,
  Future<void> Function()? onReconnectRequested,
  void Function(ProjectItem project)? onOpenProjectPermissionRules,
  FakeInlineSessionsDataSource? sessionsDataSource,
  Future<Map<String, String>> Function(String workspaceId)? draftLoader,
}) {
  return ProviderScope(
    overrides: [
      projectsDataSourceProvider.overrideWithValue(dataSource),
      if (sessionsDataSource != null)
        sessionsListDataSourceProvider.overrideWithValue(sessionsDataSource),
      if (draftLoader != null)
        draftSummaryProvider.overrideWithValue(draftLoader),
    ],
    child: MaterialApp(
      home: ProjectsListPage(
        onOpenProject: onOpenProject ?? (_) {},
        isAdmin: isAdmin,
        onOpenProjectEditor: onOpenProjectEditor,
        onOpenMembers: onOpenMembers,
        onOpenSession: onOpenSession,
        onCreateDraftSession: onCreateDraftSession,
        onOpenArchived: onOpenArchived,
        onGoLogin: onGoLogin,
        onReconnectRequested: onReconnectRequested,
        onOpenProjectPermissionRules: onOpenProjectPermissionRules,
      ),
    ),
  );
}

Future<void> _pumpFrames(
  WidgetTester tester, {
  int frames = 12,
  Duration step = const Duration(milliseconds: 30),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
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

SessionListItem _session(
  String id, {
  required String workspaceId,
  String title = '',
  int updatedAtMs = 0,
  bool isBusy = false,
  bool isArchived = false,
}) {
  return SessionListItem(
    id: id,
    workspaceId: workspaceId,
    title: title,
    updatedAtMs: updatedAtMs,
    isBusy: isBusy,
    isArchived: isArchived,
  );
}

void main() {
  group('ProjectsListPage', () {
    testWidgets('首次加载显示骨架，完成后折叠态只显示标题', (tester) async {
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
      expect(
        find.byKey(const ValueKey('project-collapse-ws1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsNothing,
      );
      expect(find.text('/home/u/alpha'), findsNothing);
      expect(find.text('+2 个文件夹'), findsNothing);
      expect(find.text('可编辑'), findsNothing);
      expect(find.text('5 个会话'), findsNothing);
      expect(find.byKey(const Key('toggle-archived-button')), findsNothing);
      expect(find.byKey(const ValueKey('project-root-ws1')), findsNothing);
    });

    testWidgets('未命名项目展示 root basename；活动状态以轻量图标显示', (tester) async {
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
      expect(
        find.byKey(const ValueKey('project-approval-ws1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('project-running-ws1')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-draft-ws1')), findsOneWidget);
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
      expect(find.text('还没有项目'), findsOneWidget);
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

    testWidgets('401 未认证显示登录引导卡片，去登录与重新检查回调正确', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Recovered')]
        ..listError = const ProjectsApiException(
          code: 40101,
          msg: 'unauthorized',
          httpStatus: 401,
        )
        ..failListTimes = 1;
      var goLogin = 0;
      var recheck = 0;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onGoLogin: () => goLogin++,
          onReconnectRequested: () async {
            recheck++;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('projects-load-error-card')), findsOneWidget);
      expect(find.text('需要先登录这台电脑'), findsOneWidget);
      expect(find.text('当前登录已失效或未登录，登录后即可查看项目'), findsOneWidget);
      expect(find.text('加载失败 · 点击重试'), findsNothing);
      expect(
        find.byKey(const ValueKey('projects-go-login-button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('projects-retry-button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('projects-go-login-button')));
      await tester.pump();
      expect(goLogin, 1);

      final recheckFinder = find.byKey(const Key('projects-retry-button'));
      await tester.ensureVisible(recheckFinder);
      await tester.tap(recheckFinder);
      await tester.pumpAndSettle();
      expect(recheck, 1);
      expect(find.text('Recovered'), findsOneWidget);
      expect(find.byKey(const Key('projects-load-error-card')), findsNothing);
    });

    testWidgets('403 权限不足显示说明卡片与重新加载按钮', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Recovered')]
        ..listError = const ProjectsApiException(
          code: 42010,
          msg: 'forbidden',
          httpStatus: 403,
        )
        ..failListTimes = 1;
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('projects-load-error-card')), findsOneWidget);
      expect(find.text('当前账号没有查看项目的权限，可联系电脑管理员邀请你加入'), findsOneWidget);
      final retryFinder = find.byKey(const Key('projects-retry-button'));
      expect(retryFinder, findsOneWidget);
      await tester.ensureVisible(retryFinder);
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();
      expect(find.text('Recovered'), findsOneWidget);
    });

    testWidgets('项目菜单显示权限规则说明并回调当前项目', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha', role: 'owner')];
      ProjectItem? permissionProject;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProjectPermissionRules: (project) =>
              permissionProject = project,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      final permissionFinder = find.byKey(
        const ValueKey('project-action-permissionRules'),
      );
      expect(permissionFinder, findsOneWidget);
      expect(find.text('权限规则说明'), findsOneWidget);
      await tester.ensureVisible(permissionFinder);
      await tester.tap(permissionFinder);
      await tester.pumpAndSettle();
      expect(permissionProject?.workspaceId, 'ws1');
    });

    testWidgets('未传权限规则回调时菜单不显示该项', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-action-permissionRules')),
        findsNothing,
      );
      expect(find.text('权限规则说明'), findsNothing);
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
      expect(
        find.byKey(const Key('projects-stale-retry-button')),
        findsOneWidget,
      );
    });

    testWidgets('顶栏含草稿入口与新建按钮，不展示已归档按钮', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shell-drafts-action')), findsOneWidget);
      expect(find.byKey(const Key('create-project-button')), findsOneWidget);
      expect(find.byKey(const Key('toggle-archived-button')), findsNothing);
      expect(find.text('已归档'), findsNothing);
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

    testWidgets('点击卡片切换展开/折叠，展开后显示内联会话与相对时间', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final now = DateTime.now();
      final s1 = _session(
        's1',
        workspaceId: 'ws1',
        title: 'Fix login bug',
        updatedAtMs: now
            .subtract(const Duration(minutes: 5))
            .millisecondsSinceEpoch,
      );
      final s2 = _session(
        's2',
        workspaceId: 'ws1',
        title: 'A very long running session title that should ellipsize',
        updatedAtMs: now
            .subtract(const Duration(hours: 3))
            .millisecondsSinceEpoch,
        isBusy: true,
      );
      final s3 = _session(
        's3',
        workspaceId: 'ws1',
        title: 'Archived session',
        updatedAtMs: now.millisecondsSinceEpoch,
        isArchived: true,
      );
      final sessions = FakeInlineSessionsDataSource(items: [s1, s2, s3]);
      await tester.pumpWidget(
        _wrapProjects(dataSource: dataSource, sessionsDataSource: sessions),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsOneWidget,
      );
      expect(find.text('Fix login bug'), findsOneWidget);
      expect(
        find.text('A very long running session title that should ellipsize'),
        findsOneWidget,
      );
      expect(find.text('5 分钟前'), findsOneWidget);
      expect(find.text('3 小时前'), findsOneWidget);
      expect(find.text('Archived session'), findsNothing);
      expect(
        find.byKey(const ValueKey('project-session-loading-s2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-session-loading-s1')),
        findsNothing,
      );
      expect(sessions.fetchCalls, 1);

      await tester.tap(find.byKey(const ValueKey('project-collapse-ws1')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('project-session-loading-s2')),
        findsNothing,
      );
    });

    testWidgets('点击会话行触发 onOpenSession 回调参数正确', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final sessions = FakeInlineSessionsDataSource(
        items: [
          _session(
            's1',
            workspaceId: 'ws1',
            title: 'Fix login bug',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ],
      );
      String? openedSessionId;
      ProjectItem? openedProject;
      String? openedTitle;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          sessionsDataSource: sessions,
          onOpenSession: (sessionId, project, title) {
            openedSessionId = sessionId;
            openedProject = project;
            openedTitle = title;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('project-session-row-s1')));
      await _pumpFrames(tester, frames: 4);
      expect(openedSessionId, 's1');
      expect(openedProject?.workspaceId, 'ws1');
      expect(openedTitle, 'Fix login bug');
      expect(sessions.markReadIds, ['s1']);
    });

    testWidgets('未注入会话数据源时展开不抛异常并显示重试入口', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      await tester.pumpWidget(_wrapProjects(dataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('project-sessions-retry-ws1')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('project-sessions-retry-ws1')),
      );
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('project-sessions-retry-ws1')),
        findsOneWidget,
      );
    });

    testWidgets('项目头新建会话按钮与菜单「查看全部会话」回调正确', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final sessions = FakeInlineSessionsDataSource();
      String? draftUlid;
      String? draftWorkspaceId;
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          sessionsDataSource: sessions,
          onCreateDraftSession: (ulid, wsId) {
            draftUlid = ulid;
            draftWorkspaceId = wsId;
          },
          onOpenProject: (project) => opened = project,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      expect(find.text('还没有会话，点击右上角新建对话'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('project-new-session-ws1')));
      await _pumpFrames(tester, frames: 4);
      expect(draftWorkspaceId, 'ws1');
      expect(draftUlid, isNotNull);
      expect(draftUlid!.length, 26);

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('project-view-all-sessions-ws1')),
      );
      await tester.pumpAndSettle();
      expect(opened?.workspaceId, 'ws1');
    });

    testWidgets('无 onOpenSession 时点击会话行回退 onOpenProject', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final sessions = FakeInlineSessionsDataSource(
        items: [_session('s1', workspaceId: 'ws1', title: 'Alpha session')],
      );
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          sessionsDataSource: sessions,
          onOpenProject: (project) => opened = project,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('project-session-row-s1')));
      await _pumpFrames(tester, frames: 4);
      expect(opened?.workspaceId, 'ws1');
    });

    testWidgets('项目菜单通过底部弹层显示路径与「查看全部会话」', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Alpha', root: '/home/u/alpha', role: 'owner'),
        ];
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProject: (project) => opened = project,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('/home/u/alpha'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(find.text('/home/u/alpha'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-action-viewSessions')),
        findsOneWidget,
      );
      expect(find.text('查看全部会话'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('project-action-viewSessions')),
      );
      await tester.pumpAndSettle();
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
      expect(find.text('成员'), findsOneWidget);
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
      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-action-claim')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('project-action-claim')));
      await tester.pumpAndSettle();
      expect(dataSource.claimCalls.single.workspaceId, 'ws1');
      expect(find.text('已认领项目'), findsOneWidget);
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

    testWidgets('手机宽度 390x844 折叠与展开无 overflow', (tester) async {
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
      final sessions = FakeInlineSessionsDataSource(
        items: [
          _session(
            's1',
            workspaceId: 'ws1',
            title: '一个特别特别特别特别特别特别特别长的会话标题用来验证省略号不溢出',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            isBusy: true,
          ),
        ],
      );
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          sessionsDataSource: sessions,
          draftLoader: (_) async => const {'s1': 'draft'},
          isAdmin: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('projects-list')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('平板宽度 1400x1000 渲染两列 Wrap 且展开不溢出', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Tablet One', busy: 1),
          _project('ws2', name: 'Tablet Two', additionalDirs: const ['/x']),
        ];
      final sessions = FakeInlineSessionsDataSource(
        items: [
          _session(
            's1',
            workspaceId: 'ws1',
            title: 'Tablet session',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ],
      );
      await tester.pumpWidget(
        _wrapProjects(dataSource: dataSource, sessionsDataSource: sessions),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('projects-grid')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-card-ws1')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-card-ws2')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Tablet session'), findsOneWidget);
    });
  });
}
