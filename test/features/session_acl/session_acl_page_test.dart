import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/session_acl/session_acl_feature.dart';
import 'package:material_ui/material_ui.dart';

class FakeSessionAclApi implements SessionAclApi {
  FakeSessionAclApi({required this.acl});

  SessionAclModel acl;
  Object? getError;
  Object? updateError;
  Completer<void>? updateGate;
  int getCalls = 0;
  int updateCalls = 0;
  final List<
    ({
      String sessionId,
      String visibility,
      List<SessionAclMemberInput> members,
      String? idempotencyKey,
    })
  >
  updates = [];

  @override
  Future<SessionAclModel> getSessionAcl(String sessionId) async {
    getCalls++;
    final error = getError;
    if (error != null) throw error;
    return acl;
  }

  @override
  Future<SessionAclModel> updateSessionAcl(
    String sessionId, {
    required String visibility,
    required List<SessionAclMemberInput> members,
    String? idempotencyKey,
  }) async {
    updateCalls++;
    updates.add((
      sessionId: sessionId,
      visibility: visibility,
      members: List<SessionAclMemberInput>.of(members),
      idempotencyKey: idempotencyKey,
    ));
    final gate = updateGate;
    if (gate != null) await gate.future;
    final error = updateError;
    if (error != null) throw error;
    final response = SessionAclModel(
      sessionId: sessionId,
      visibility: normalizeSessionAclVisibility(visibility),
      members: <SessionAclMemberModel>[
        for (final member in members)
          SessionAclMemberModel(
            userId: member.userId,
            username: member.username,
            displayName: member.displayName,
            role: member.role,
          ),
      ],
      updatedAtMs: acl.updatedAtMs + 50,
    );
    acl = response;
    return response;
  }
}

SessionAclModel _membersAcl([List<SessionAclMemberModel>? members]) {
  return SessionAclModel(
    sessionId: 'sess-1',
    visibility: 'members',
    members:
        members ??
        const <SessionAclMemberModel>[
          SessionAclMemberModel(
            userId: 'owner-1',
            username: 'alice',
            displayName: 'Alice',
            role: 'owner',
          ),
          SessionAclMemberModel(
            userId: 'u2',
            username: 'bob',
            displayName: 'Bob',
            role: 'viewer',
          ),
        ],
    updatedAtMs: 1000,
  );
}

GatewayApiException _forbidden() {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 42010,
      msg: 'forbidden',
      httpStatus: 403,
      details: <String, dynamic>{'reason': 'TENANT_FORBIDDEN'},
    ),
  );
}

Future<void> setTallSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxSteps = 100,
  String reason = 'condition',
}) async {
  for (var i = 0; i < maxSteps; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (condition()) return;
  }
  fail('Timed out waiting for: $reason');
}

Widget wrapPage(
  FakeSessionAclApi api, {
  bool? canManage = true,
  VoidCallback? onClose,
  UserSearchLoader? userSearchLoader,
  bool popOnSave = false,
}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: SessionAclPage(
      api: api,
      sessionId: 'sess-1',
      canManage: canManage,
      onClose: onClose,
      userSearchLoader: userSearchLoader,
      popOnSave: popOnSave,
    ),
  );
}

void main() {
  group('SessionAclPage 渲染与编辑', () {
    testWidgets('渲染访问方式与成员列表；owner 只读不可删；改角色标脏并可放弃', (tester) async {
      await setTallSurface(tester);
      final api = FakeSessionAclApi(acl: _membersAcl());
      await tester.pumpWidget(wrapPage(api));
      await pumpFrames(tester);

      expect(find.text('访问方式'), findsOneWidget);
      expect(find.text('跟随项目权限'), findsOneWidget);
      expect(find.text('继承所属项目成员与角色'), findsOneWidget);
      expect(find.text('指定成员可见'), findsOneWidget);
      expect(find.text('仅添加的成员与管理员可访问此会话'), findsOneWidget);

      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('owner-1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-member-owner-role-owner-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('acl-member-remove-owner-1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('acl-member-role-owner-1')),
        findsNothing,
      );

      expect(find.text('Bob'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u2')),
        findsOneWidget,
      );
      final dropdownFinder = find.byKey(const ValueKey('acl-member-role-u2'));
      expect(dropdownFinder, findsOneWidget);
      expect(
        tester.widget<DropdownButton<String>>(dropdownFinder).value,
        'viewer',
      );

      // 设计选择：!isDirty 时禁用保存按钮（测试显式断言 onPressed == null）。
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('acl-save-button')))
            .onPressed,
        isNull,
      );
      expect(find.byKey(const Key('acl-dirty-indicator')), findsNothing);

      await tester.tap(dropdownFinder);
      await pumpUntil(
        tester,
        () => find.text('编辑者（可发消息）').evaluate().isNotEmpty,
        reason: 'role dropdown menu',
      );
      await tester.tap(find.text('编辑者（可发消息）').last);
      await pumpFrames(tester);

      expect(
        tester.widget<DropdownButton<String>>(dropdownFinder).value,
        'editor',
      );
      expect(find.byKey(const Key('acl-dirty-indicator')), findsOneWidget);
      expect(find.text('有未保存更改'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('acl-save-button')))
            .onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(const Key('acl-discard-button')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('acl-dirty-indicator')), findsNothing);
      expect(
        tester.widget<DropdownButton<String>>(dropdownFinder).value,
        'viewer',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('切换 inherited 折叠成员区并提示，切回 members 保留本地成员', (tester) async {
      final api = FakeSessionAclApi(acl: _membersAcl());
      await tester.pumpWidget(wrapPage(api));
      await pumpFrames(tester);
      expect(find.text('Bob'), findsOneWidget);

      await tester.tap(find.byKey(const Key('acl-visibility-inherited')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('acl-inherited-hint')), findsOneWidget);
      expect(find.text('当前继承项目权限，成员由所属项目决定'), findsOneWidget);
      expect(find.byKey(const ValueKey('acl-member-remove-u2')), findsNothing);

      await tester.tap(find.byKey(const Key('acl-visibility-members')));
      await pumpFrames(tester);
      expect(find.text('Bob'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u2')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存成功：popOnSave=false 留在页面、SnackBar 提示、isDirty 清除、调 onClose', (
      tester,
    ) async {
      await setTallSurface(tester);
      final api = FakeSessionAclApi(acl: _membersAcl());
      var closed = 0;
      await tester.pumpWidget(wrapPage(api, onClose: () => closed++));
      await pumpFrames(tester);

      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'u3',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u3')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('acl-save-button')));
      await pumpUntil(tester, () => api.updateCalls == 1, reason: 'save PUT');
      await pumpFrames(tester);

      expect(find.text('权限已保存'), findsOneWidget);
      expect(closed, 1);
      expect(find.byType(SessionAclPage), findsOneWidget);
      expect(find.byKey(const Key('acl-dirty-indicator')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('acl-save-button')))
            .onPressed,
        isNull,
      );
      expect(api.updates.single.visibility, 'members');
      expect(
        api.updates.single.members.map((m) => '${m.userId}:${m.role}').toList(),
        <String>['u2:viewer', 'u3:editor'],
      );
      expect(
        find.byKey(const ValueKey('acl-member-remove-u3')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存 403：内联中文错误、成员不丢、canManage=null 自动切只读提示', (tester) async {
      await setTallSurface(tester);
      final api = FakeSessionAclApi(acl: _membersAcl())
        ..updateError = _forbidden();
      await tester.pumpWidget(wrapPage(api, canManage: null));
      await pumpFrames(tester);

      final dropdownFinder = find.byKey(const ValueKey('acl-member-role-u2'));
      await tester.tap(dropdownFinder);
      await pumpUntil(
        tester,
        () => find.text('编辑者（可发消息）').evaluate().isNotEmpty,
        reason: 'role dropdown menu',
      );
      await tester.tap(find.text('编辑者（可发消息）').last);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('acl-save-button')));
      await pumpUntil(tester, () => api.updateCalls == 1, reason: 'save PUT');
      await pumpFrames(tester);

      expect(find.text('没有权限修改会话权限（需要会话所有者或项目所有者权限）'), findsOneWidget);
      expect(find.byKey(const Key('acl-save-error')), findsOneWidget);
      expect(
        find.byKey(const Key('session-acl-readonly-hint')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('acl-save-button')), findsNothing);
      // 表单编辑内容保留，未丢成员。
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('u2'), findsOneWidget);
      expect(find.text('编辑者（可发消息）'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-member-owner-role-owner-1')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('只读模式 canManage=false：无保存按钮、控件禁用、提示文案', (tester) async {
      final api = FakeSessionAclApi(acl: _membersAcl());
      await tester.pumpWidget(wrapPage(api, canManage: false));
      await pumpFrames(tester);

      expect(
        find.byKey(const Key('session-acl-readonly-hint')),
        findsOneWidget,
      );
      expect(find.text('仅会话所有者或项目管理员可修改会话权限'), findsOneWidget);
      expect(find.byKey(const Key('acl-bottom-bar')), findsNothing);
      expect(find.byKey(const Key('acl-save-button')), findsNothing);
      expect(find.byKey(const Key('acl-add-member-field')), findsNothing);
      expect(find.byKey(const Key('acl-add-member-button')), findsNothing);
      expect(find.byKey(const ValueKey('acl-member-remove-u2')), findsNothing);
      expect(find.byKey(const ValueKey('acl-member-role-u2')), findsNothing);
      expect(
        find.byKey(const ValueKey('acl-member-role-readonly-u2')),
        findsOneWidget,
      );
      expect(find.text('查看者（只读）'), findsOneWidget);
      final membersRadio = tester.widget<RadioListTile<String>>(
        find.byKey(const Key('acl-visibility-members')),
      );
      expect(membersRadio.enabled, isFalse);
      final inheritedRadio = tester.widget<RadioListTile<String>>(
        find.byKey(const Key('acl-visibility-inherited')),
      );
      expect(inheritedRadio.enabled, isFalse);

      // 点击被禁用的 radio 不切换。
      await tester.tap(find.byKey(const Key('acl-visibility-inherited')));
      await pumpFrames(tester);
      expect(find.text('Bob'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SessionAclPage 添加成员与候选搜索', () {
    testWidgets('手动输入：空输入不添加提示、重复 userId 不产生两行、角色 chip 生效', (tester) async {
      await setTallSurface(tester);
      final api = FakeSessionAclApi(acl: _membersAcl());
      await tester.pumpWidget(wrapPage(api));
      await pumpFrames(tester);

      // 空输入。
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('acl-add-member-error')), findsOneWidget);
      expect(find.text('请输入用户 ID'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u2')),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is IconButton && w.key is ValueKey<String>,
        ),
        findsWidgets,
      );

      // 默认 editor 添加 u3。
      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'u3',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u3')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<DropdownButton<String>>(
              find.byKey(const ValueKey('acl-member-role-u3')),
            )
            .value,
        'editor',
      );
      expect(find.byKey(const Key('acl-add-member-error')), findsNothing);

      // 重复添加 u3：仍只有一行并提示已存在。
      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'u3',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u3')),
        findsOneWidget,
      );
      expect(find.text('该成员已在列表中'), findsOneWidget);

      // 先选 viewer chip 再添加 u4。
      await tester.tap(find.byKey(const Key('acl-add-role-viewer')));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'u4',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(
        tester
            .widget<DropdownButton<String>>(
              find.byKey(const ValueKey('acl-member-role-u4')),
            )
            .value,
        'viewer',
      );
      expect(
        find.byKey(const ValueKey('acl-member-remove-u4')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('候选搜索防抖 300ms（连续输入只请求最后一次）、选中候选填入用户', (tester) async {
      await setTallSurface(tester);
      final queries = <String>[];
      final api = FakeSessionAclApi(acl: _membersAcl());
      Future<List<SessionAclMemberModel>> loader(String query) async {
        queries.add(query);
        return <SessionAclMemberModel>[
          const SessionAclMemberModel(
            userId: 'u_carol',
            username: 'carol',
            displayName: 'Carol',
            role: 'editor',
          ),
        ];
      }

      await tester.pumpWidget(wrapPage(api, userSearchLoader: loader));
      await pumpFrames(tester);

      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'al',
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'ali',
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(queries, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      await pumpFrames(tester);
      expect(queries, <String>['ali']);
      expect(find.byKey(const Key('acl-suggestions')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acl-suggestion-u_carol')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('acl-suggestion-u_carol')));
      await pumpFrames(tester);
      final field = tester.widget<TextField>(
        find.byKey(const Key('acl-add-member-field')),
      );
      expect(field.controller?.text, 'u_carol');
      expect(find.byKey(const Key('acl-suggestions')), findsNothing);

      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('acl-member-remove-u_carol')),
        findsOneWidget,
      );
      expect(find.text('Carol'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SessionAclPage 加载、错误与响应式', () {
    testWidgets('加载 500 失败显示占位与重试，点重试恢复', (tester) async {
      final api = FakeSessionAclApi(acl: _membersAcl())
        ..getError = Exception('HTTP 500');
      await tester.pumpWidget(wrapPage(api));
      await pumpUntil(
        tester,
        () => find.byKey(const Key('session-acl-error')).evaluate().isNotEmpty,
        reason: 'load error state',
      );
      expect(find.textContaining('HTTP 500'), findsOneWidget);
      expect(find.byKey(const Key('session-acl-retry')), findsOneWidget);

      api.getError = null;
      await tester.tap(find.byKey(const Key('session-acl-retry')));
      await pumpUntil(
        tester,
        () => find.text('Bob').evaluate().isNotEmpty,
        reason: 'retry recovers',
      );
      expect(find.byKey(const Key('session-acl-error')), findsNothing);
      expect(api.getCalls, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('手机 390×844 与平板 1400×1000 无 overflow', (tester) async {
      final api = FakeSessionAclApi(
        acl: _membersAcl(const <SessionAclMemberModel>[
          SessionAclMemberModel(
            userId: 'owner-1',
            username: 'very_long_owner_username_1234567890',
            displayName: '超长显示名称所有者管理员账号',
            role: 'owner',
          ),
          SessionAclMemberModel(
            userId: 'u2',
            username: 'bob',
            displayName: 'Bob',
            role: 'viewer',
          ),
          SessionAclMemberModel(
            userId: 'u3',
            username: 'charlie_long_name',
            displayName: 'Charlie Long Display Name',
            role: 'editor',
          ),
        ]),
      );
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(wrapPage(api));
      await pumpFrames(tester);
      expect(find.text('Bob'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      await pumpFrames(tester);
      expect(find.text('Bob'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存中显示 loading 控件并禁用保存按钮', (tester) async {
      await setTallSurface(tester);
      final api = FakeSessionAclApi(acl: _membersAcl())
        ..updateGate = Completer<void>();
      await tester.pumpWidget(wrapPage(api));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('acl-add-member-field')),
        'u8',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('acl-add-member-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('acl-save-button')));
      await pumpUntil(
        tester,
        () => api.updateCalls == 1,
        reason: 'save started',
      );
      await pumpFrames(tester);
      expect(find.text('保存中...'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('acl-save-button')))
            .onPressed,
        isNull,
      );
      api.updateGate!.complete();
      await pumpUntil(
        tester,
        () => find.text('权限已保存').evaluate().isNotEmpty,
        reason: 'save finished',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
