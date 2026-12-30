import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/session_acl/session_acl_feature.dart';
import 'package:material_ui/material_ui.dart';

class _StubSessionAclApi implements SessionAclApi {
  _StubSessionAclApi({this.acl, this.error});

  SessionAclModel? acl;
  Object? error;

  @override
  Future<SessionAclModel> getSessionAcl(String sessionId) async {
    final failure = error;
    if (failure != null) throw failure;
    return acl ?? SessionAclModel.empty;
  }

  @override
  Future<SessionAclModel> updateSessionAcl(
    String sessionId, {
    required String visibility,
    required List<SessionAclMemberInput> members,
    String? idempotencyKey,
  }) async {
    throw UnimplementedError();
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  group('resolvePermission', () {
    test('系统管理员无视会话与项目限制', () {
      final result = resolvePermission(
        systemRole: 'admin',
        projectRole: 'viewer',
        sessionMode: 'members',
        inSessionMembers: false,
      );
      expect(result.outcome, PermissionOutcome.adminFull);
      expect(result.source, PermissionSource.instanceAdmin);
      expect(result.canRead, isTrue);
      expect(result.canWrite, isTrue);
      expect(result.canManageAcl, isTrue);
      expect(result.isUnknown, isFalse);
    });

    test('继承项目时按项目角色判断', () {
      final owner = resolvePermission(
        systemRole: 'member',
        projectRole: 'owner',
        sessionMode: 'inherited',
      );
      expect(owner.outcome, PermissionOutcome.readWrite);
      expect(owner.canManageAcl, isTrue);
      expect(owner.source, PermissionSource.projectRole);

      final editor = resolvePermission(
        systemRole: 'member',
        projectRole: 'editor',
        sessionMode: 'inherited',
      );
      expect(editor.outcome, PermissionOutcome.readWrite);
      expect(editor.canManageAcl, isFalse);

      final viewer = resolvePermission(
        systemRole: 'member',
        projectRole: 'viewer',
        sessionMode: 'inherited',
      );
      expect(viewer.outcome, PermissionOutcome.readOnly);
      expect(viewer.canRead, isTrue);
      expect(viewer.canWrite, isFalse);

      final none = resolvePermission(
        systemRole: 'member',
        projectRole: 'none',
        sessionMode: 'inherited',
      );
      expect(none.outcome, PermissionOutcome.noAccess);
      expect(none.source, PermissionSource.notJoined);
    });

    test('指定成员模式下名单内角色优先于项目角色', () {
      final editor = resolvePermission(
        systemRole: 'member',
        projectRole: 'viewer',
        sessionMode: 'members',
        inSessionMembers: true,
        sessionMemberRole: 'editor',
      );
      expect(editor.outcome, PermissionOutcome.readWrite);
      expect(editor.source, PermissionSource.sessionMembers);
      expect(editor.canWrite, isTrue);
      expect(editor.canManageAcl, isFalse);

      final owner = resolvePermission(
        systemRole: 'member',
        projectRole: 'viewer',
        sessionMode: 'members',
        inSessionMembers: true,
        sessionMemberRole: 'owner',
      );
      expect(owner.outcome, PermissionOutcome.readWrite);
      expect(owner.canWrite, isTrue);
      expect(owner.canManageAcl, isFalse);

      final viewer = resolvePermission(
        systemRole: 'member',
        projectRole: 'owner',
        sessionMode: 'members',
        inSessionMembers: true,
        sessionMemberRole: 'viewer',
      );
      expect(viewer.outcome, PermissionOutcome.readOnly);
      expect(viewer.canWrite, isFalse);
    });

    test('指定成员模式下不在名单内：项目所有者仅可管理，其余无访问权', () {
      final projectOwner = resolvePermission(
        systemRole: 'member',
        projectRole: 'owner',
        sessionMode: 'members',
        inSessionMembers: false,
      );
      expect(projectOwner.outcome, PermissionOutcome.manageOnly);
      expect(projectOwner.source, PermissionSource.sessionRestricted);
      expect(projectOwner.canRead, isFalse);
      expect(projectOwner.canWrite, isFalse);
      expect(projectOwner.canManageAcl, isTrue);

      final projectEditor = resolvePermission(
        systemRole: 'member',
        projectRole: 'editor',
        sessionMode: 'members',
        inSessionMembers: false,
      );
      expect(projectEditor.outcome, PermissionOutcome.noAccess);
      expect(projectEditor.source, PermissionSource.sessionRestricted);
      expect(projectEditor.canManageAcl, isFalse);
    });

    test('信息不完整时返回未知', () {
      expect(resolvePermission().outcome, PermissionOutcome.unknown);
      expect(resolvePermission().isUnknown, isTrue);
      expect(
        resolvePermission(systemRole: 'member', projectRole: 'editor').outcome,
        PermissionOutcome.unknown,
      );
      expect(
        resolvePermission(
          systemRole: 'member',
          projectRole: 'none',
          sessionMode: 'members',
          inSessionMembers: false,
        ).outcome,
        PermissionOutcome.noAccess,
      );
      expect(
        resolvePermission(
          systemRole: 'member',
          projectRole: 'viewer',
          sessionMode: 'members',
          inSessionMembers: true,
        ).outcome,
        PermissionOutcome.unknown,
      );
    });
  });

  group('PermissionOverviewCard', () {
    testWidgets('完整展示三级规则与最终结论', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PermissionOverviewCard(
            systemRole: 'member',
            projectRole: 'editor',
            sessionMode: 'inherited',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('实例（电脑）'), findsOneWidget);
      expect(find.text('项目权限'), findsOneWidget);
      expect(find.text('会话权限'), findsOneWidget);
      expect(find.text('当前：普通成员'), findsOneWidget);
      expect(find.text('当前：可编辑'), findsOneWidget);
      expect(find.text('当前：继承项目'), findsOneWidget);
      expect(find.text('我当前：可读写 · 来自项目角色'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('permission-overview-conclusion')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('指定成员名单内展示名单来源与成员角色', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PermissionOverviewCard(
            systemRole: 'member',
            projectRole: 'owner',
            sessionMode: 'members',
            inSessionMembers: true,
            sessionMemberRole: 'viewer',
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('当前：指定成员'), findsOneWidget);
      expect(find.textContaining('我的角色：只读'), findsOneWidget);
      expect(find.text('我当前：仅可查看 · 来自会话成员名单'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('系统管理员展示全权结论', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PermissionOverviewCard(
            systemRole: 'admin',
            projectRole: 'viewer',
            sessionMode: 'members',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('当前：管理员'), findsOneWidget);
      expect(find.text('我当前：系统管理员全权 · 来自实例管理员'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('数据未知时展示规则说明而非空白', (tester) async {
      await tester.pumpWidget(_wrap(const PermissionOverviewCard()));
      await tester.pump();
      expect(find.text('当前角色未完整获取，规则如下'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('permission-overview-card')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact 模式展示紧凑摘要', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PermissionOverviewCard(
            systemRole: 'member',
            projectRole: 'viewer',
            sessionMode: 'inherited',
            compact: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('实例（电脑）'), findsOneWidget);
      expect(find.text('项目权限'), findsOneWidget);
      expect(find.text('会话权限'), findsOneWidget);
      expect(find.text('我当前：仅可查看 · 来自项目角色'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showPermissionOverviewSheet 在 390x844 无溢出', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const Key('open-perm-sheet'),
                onPressed: () => showPermissionOverviewSheet(
                  context,
                  systemRole: 'member',
                  projectRole: 'editor',
                  sessionMode: 'inherited',
                  projectName: 'Alpha Project',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-perm-sheet')));
      await tester.pumpAndSettle();
      expect(find.text('权限规则说明'), findsOneWidget);
      expect(find.text('Alpha Project'), findsOneWidget);
      expect(find.text('我当前：可读写 · 来自项目角色'), findsOneWidget);
      expect(find.byKey(const ValueKey('gentle_sheet_handle')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SessionAclPage 挂载权限说明', () {
    testWidgets('加载成功后展示三级说明并按当前用户映射名单角色', (tester) async {
      final api = _StubSessionAclApi(
        acl: const SessionAclModel(
          sessionId: 'sess-1',
          visibility: 'members',
          members: <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'me', role: 'viewer'),
          ],
          updatedAtMs: 1000,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: SessionAclPage(
            api: api,
            sessionId: 'sess-1',
            systemRole: 'member',
            projectRole: 'owner',
            currentUserId: 'me',
            popOnSave: false,
          ),
        ),
      );
      await _pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('permission-overview-card')),
        findsOneWidget,
      );
      expect(find.text('我当前：仅可查看 · 来自会话成员名单'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('加载失败仍展示三级说明与重试', (tester) async {
      final api = _StubSessionAclApi(error: Exception('HTTP 500'));
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: SessionAclPage(
            api: api,
            sessionId: 'sess-1',
            systemRole: 'member',
            projectRole: 'viewer',
            popOnSave: false,
          ),
        ),
      );
      await _pumpFrames(tester, frames: 20);
      expect(
        find.byKey(const ValueKey('permission-overview-card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('session-acl-error')), findsOneWidget);
      expect(find.byKey(const Key('session-acl-retry')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
