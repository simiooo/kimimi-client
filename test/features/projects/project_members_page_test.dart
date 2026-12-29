import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

ProjectItem _project({String role = 'owner'}) {
  return ProjectItem(
    workspaceId: 'ws1',
    projectId: 'ws1',
    name: 'Alpha Project',
    root: '/home/u/alpha',
    myRole: role,
    claimed: true,
    isMember: role != 'none',
  );
}

Widget _wrapMembers(
  FakeProjectsDataSource dataSource, {
  ProjectItem? project,
  ProjectMembersTab initialTab = ProjectMembersTab.members,
  bool? canManage,
}) {
  return ProviderScope(
    overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
    child: MaterialApp(
      home: ProjectMembersPage(
        project: project ?? _project(),
        initialTab: initialTab,
        canManage: canManage,
      ),
    ),
  );
}

void main() {
  group('ProjectMembersPage 成员 Tab', () {
    testWidgets('渲染成员列表、角色选择与添加/移除按钮', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            displayName: 'Alice',
            role: 'owner',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'bob',
            role: 'viewer',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('@alice · u1'), findsOneWidget);
      expect(find.text('bob'), findsOneWidget);
      expect(find.text('@bob · u2'), findsOneWidget);
      expect(find.byKey(const Key('add-member-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('member-role-u1')), findsOneWidget);
      expect(find.byKey(const ValueKey('remove-member-u1')), findsOneWidget);
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byKey(const ValueKey('member-role-u1')),
      );
      expect(dropdown.value, 'owner');
    });

    testWidgets('viewer 角色成员页只读：无添加、无下拉、无移除按钮', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(
        _wrapMembers(dataSource, project: _project(role: 'viewer')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-member-button')), findsNothing);
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(find.byKey(const ValueKey('remove-member-u1')), findsNothing);
      expect(find.byKey(const ValueKey('member-role-chip-u1')), findsOneWidget);
      expect(find.text('所有者'), findsOneWidget);
    });

    testWidgets('owner 暂存成员角色变化，点底部保存才批量提交', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'bob',
            role: 'viewer',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls, isEmpty);
      expect(find.byKey(const ValueKey('members-pending-bar')), findsOneWidget);
      expect(find.text('保存 1 项更改'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-members-button')));
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls.single.workspaceId, 'ws1');
      expect(dataSource.putMemberCalls.single.userId, 'u2');
      expect(dataSource.putMemberCalls.single.role, 'editor');
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byKey(const ValueKey('member-role-u2')),
      );
      expect(dropdown.value, 'editor');
      expect(find.byKey(const ValueKey('members-pending-bar')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('member-role-u1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('所有者').last);
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls, hasLength(1));
      expect(find.text('保存 2 项更改'), findsOneWidget);
    });

    testWidgets('降级最后 owner 本地拦截禁止保存，撤销后恢复原角色', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      expect(find.text('至少需要保留一位项目所有者'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('members-owner-warning')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('member-owner-dot-u1')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('save-members-button')),
            )
            .onPressed,
        isNull,
      );
      expect(dataSource.putMemberCalls, isEmpty);
      await tester.tap(find.byKey(const ValueKey('discard-members-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('members-pending-bar')), findsNothing);
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byKey(const ValueKey('member-role-u1')),
      );
      expect(dropdown.value, 'owner');
      expect(dataSource.putMemberCalls, isEmpty);
    });

    testWidgets('移除成员本地暂存，点保存才删除；保存失败保留待移除项', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'bob',
            role: 'viewer',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('remove-member-u2')));
      await tester.pumpAndSettle();
      expect(dataSource.removeMemberCalls, isEmpty);
      expect(find.byKey(const ValueKey('member-row-u2')), findsNothing);
      expect(
        find.byKey(const ValueKey('member-pending-remove-u2')),
        findsOneWidget,
      );
      expect(find.text('保存 1 项更改'), findsOneWidget);

      dataSource.removeMemberError = const ProjectsApiException(
        code: 50001,
        msg: 'remove failed',
      );
      await tester.tap(find.byKey(const ValueKey('save-members-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dataSource.removeMemberCalls.single.userId, 'u2');
      expect(
        find.byKey(const ValueKey('member-pending-remove-u2')),
        findsOneWidget,
      );

      dataSource.removeMemberError = null;
      await tester.tap(find.byKey(const ValueKey('save-members-button')));
      await tester.pumpAndSettle();
      expect(dataSource.removeMemberCalls, hasLength(2));
      expect(find.text('bob'), findsNothing);
      expect(find.byKey(const ValueKey('member-row-u2')), findsNothing);
      expect(find.byKey(const ValueKey('members-pending-bar')), findsNothing);
    });

    testWidgets('移除最后 owner 本地拦截，不发起删除请求并可撤销', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('remove-member-u1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('至少需要保留一位项目所有者'), findsOneWidget);
      expect(dataSource.removeMemberCalls, isEmpty);
      expect(
        find.byKey(const ValueKey('member-pending-remove-u1')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('save-members-button')),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('discard-members-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('member-row-u1')), findsOneWidget);
      expect(dataSource.removeMemberCalls, isEmpty);
    });

    testWidgets('修改 2 个成员角色中间 0 次写入，点保存后批量提交 2 次', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'bob',
            role: 'viewer',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u3',
            username: 'carol',
            role: 'viewer',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u3')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls, isEmpty);
      expect(find.text('保存 2 项更改'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-members-button')));
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls, hasLength(2));
      expect(dataSource.putMemberCalls.map((c) => c.userId).toSet(), {
        'u2',
        'u3',
      });
      expect(
        dataSource.putMemberCalls.every((c) => c.role == 'editor'),
        isTrue,
      );
      expect(find.byKey(const ValueKey('members-pending-bar')), findsNothing);
    });

    testWidgets('添加成员对话框：空输入校验；合法输入调用 putMember 并刷新列表', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-member-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-member-confirm-button')));
      await tester.pump();
      expect(find.byKey(const Key('add-member-error')), findsOneWidget);
      expect(dataSource.putMemberCalls, isEmpty);

      await tester.enterText(
        find.byKey(const Key('add-member-userid-field')),
        'newuser',
      );
      await tester.tap(find.byKey(const Key('add-member-confirm-button')));
      await tester.pumpAndSettle();
      expect(dataSource.putMemberCalls.single.userId, 'newuser');
      expect(dataSource.putMemberCalls.single.role, 'viewer');
      expect(find.byKey(const ValueKey('member-row-newuser')), findsOneWidget);
    });
  });

  group('ProjectMembersPage 未保存更改离开保护', () {
    testWidgets('离开时弹出确认，放弃更改后离开且不写入；重新进入恢复原角色', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u2',
            username: 'bob',
            role: 'viewer',
          ),
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const Key('open-members'),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => ProjectMembersPage(project: _project()),
                      ),
                    ),
                    child: const Text('打开'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-members')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('可编辑').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('members-pending-bar')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('还有未保存的更改'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('keep-editing-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('members-pending-bar')), findsOneWidget);
      expect(find.byKey(const Key('add-member-button')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-and-leave-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-member-button')), findsNothing);
      expect(dataSource.putMemberCalls, isEmpty);

      await tester.tap(find.byKey(const Key('open-members')));
      await tester.pumpAndSettle();
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byKey(const ValueKey('member-role-u2')),
      );
      expect(dropdown.value, 'viewer');
    });
  });

  group('ProjectMembersPage 加入申请 Tab', () {
    testWidgets('owner 查看 pending 申请并同意：移除该项且刷新成员列表', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ]
        ..joinRequests = const [
          JoinRequestItem(
            id: 'req1',
            workspaceId: 'ws1',
            requesterUserId: 'u9',
            username: 'bob',
            requestedRole: 'editor',
            message: '请让我加入',
            status: 'pending',
            createdAtMs: 1760000000000,
          ),
          JoinRequestItem(
            id: 'req2',
            workspaceId: 'ws1',
            requesterUserId: 'u10',
            username: 'carol',
            requestedRole: 'viewer',
            status: 'approved',
          ),
        ];
      await tester.pumpWidget(
        _wrapMembers(dataSource, initialTab: ProjectMembersTab.joinRequests),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('join-request-req1')), findsOneWidget);
      expect(find.byKey(const ValueKey('join-request-req2')), findsNothing);
      expect(find.text('bob'), findsOneWidget);
      expect(find.text('请让我加入'), findsOneWidget);
      expect(find.text('可编辑'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('approve-request-req1')));
      await tester.pumpAndSettle();
      expect(dataSource.approveCalls, ['req1']);
      expect(find.byKey(const ValueKey('join-request-req1')), findsNothing);
      expect(find.text('暂无待处理的加入申请'), findsOneWidget);

      await tester.tap(find.text('成员'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('member-row-u9')), findsOneWidget);
      expect(find.text('bob'), findsOneWidget);
    });

    testWidgets('拒绝申请移除该项且不加入成员', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ]
        ..joinRequests = const [
          JoinRequestItem(
            id: 'req1',
            workspaceId: 'ws1',
            requesterUserId: 'u9',
            username: 'bob',
            status: 'pending',
          ),
        ];
      await tester.pumpWidget(
        _wrapMembers(dataSource, initialTab: ProjectMembersTab.joinRequests),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reject-request-req1')));
      await tester.pumpAndSettle();
      expect(dataSource.rejectCalls, ['req1']);
      expect(find.byKey(const ValueKey('join-request-req1')), findsNothing);
      expect(find.text('暂无待处理的加入申请'), findsOneWidget);
    });

    testWidgets('同意申请失败保留该项并提示', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..joinRequests = const [
          JoinRequestItem(
            id: 'req1',
            workspaceId: 'ws1',
            requesterUserId: 'u9',
            username: 'bob',
            status: 'pending',
          ),
        ]
        ..approveError = const ProjectsApiException(
          code: 40901,
          msg: 'already decided',
        );
      await tester.pumpWidget(
        _wrapMembers(dataSource, initialTab: ProjectMembersTab.joinRequests),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('approve-request-req1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('join-request-req1')), findsOneWidget);
      expect(find.textContaining('already decided'), findsOneWidget);
    });

    testWidgets('非 owner 查看加入申请 Tab 显示无权限且不发起请求', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(
        _wrapMembers(
          dataSource,
          project: _project(role: 'viewer'),
          initialTab: ProjectMembersTab.joinRequests,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('仅项目所有者可查看加入申请'), findsOneWidget);
      expect(dataSource.listJoinRequestsCalls, isEmpty);
    });

    testWidgets('空申请显示空态文案', (tester) async {
      final dataSource = FakeProjectsDataSource();
      await tester.pumpWidget(
        _wrapMembers(dataSource, initialTab: ProjectMembersTab.joinRequests),
      );
      await tester.pumpAndSettle();
      expect(find.text('暂无待处理的加入申请'), findsOneWidget);
    });

    testWidgets('手机宽度 390x844 成员与申请页无 overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'a-very-long-user-id-1234567890',
            username: 'a_very_long_username_for_testing',
            displayName: '很长的成员显示名称用于测试布局',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('add-member-button')), findsOneWidget);
    });

    testWidgets('平板宽度 1400x1000 成员页无 overflow', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..members = const [
          ProjectMemberItem(
            workspaceId: 'ws1',
            userId: 'u1',
            username: 'alice',
            role: 'owner',
          ),
        ];
      await tester.pumpWidget(_wrapMembers(dataSource));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Alpha Project · 成员'), findsOneWidget);
    });
  });
}
