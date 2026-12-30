import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/account_admin_api.dart';
import 'package:kimi_client/features/auth/ui/account_management_page.dart';
import 'package:kimi_client/l10n/gen/app_localizations_zh.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAccountAdminApi implements AccountAdminApi {
  List<AdminUserAccount> users = <AdminUserAccount>[];
  List<AdminInviteItem> invites = <AdminInviteItem>[];

  Object? listUsersError;
  Object? listInvitesError;
  Object? createUserError;
  Object? updateUserError;
  Object? resetPasswordError;
  Object? createInviteError;
  Object? revokeInviteError;

  int listUsersCalls = 0;
  int listInvitesCalls = 0;
  int createUserCalls = 0;
  int updateUserCalls = 0;
  int resetPasswordCalls = 0;
  int createInviteCalls = 0;
  int revokeInviteCalls = 0;

  String? lastCreateUsername;
  String? lastCreatePassword;
  String? lastCreateRole;
  String? lastUpdateUserId;
  String? lastUpdateRole;
  bool? lastUpdateDisabled;
  String? lastResetUserId;
  String? lastResetPassword;
  String? lastRevokeInviteId;
  String? lastInviteRole;
  int? lastInviteMaxUses;
  int? lastInviteExpiresInSec;

  int _nextUserId = 100;

  @override
  Future<List<AdminUserAccount>> listUsers() async {
    listUsersCalls++;
    final error = listUsersError;
    if (error != null) throw error;
    return List<AdminUserAccount>.of(users);
  }

  @override
  Future<AdminUserAccount> createUser({
    required String username,
    required String password,
    String systemRole = 'member',
  }) async {
    createUserCalls++;
    lastCreateUsername = username;
    lastCreatePassword = password;
    lastCreateRole = systemRole;
    final error = createUserError;
    if (error != null) throw error;
    final created = AdminUserAccount(
      userId: 'u_new_${_nextUserId++}',
      username: username,
      systemRole: systemRole,
      disabled: false,
      createdAtMs: 5000,
      updatedAtMs: 5000,
    );
    users = <AdminUserAccount>[...users, created];
    return created;
  }

  @override
  Future<AdminUserAccount> updateUser({
    required String userId,
    String? systemRole,
    bool? disabled,
  }) async {
    updateUserCalls++;
    lastUpdateUserId = userId;
    lastUpdateRole = systemRole;
    lastUpdateDisabled = disabled;
    final error = updateUserError;
    if (error != null) throw error;
    final index = users.indexWhere((u) => u.userId == userId);
    if (index < 0) throw StateError('unknown user $userId');
    final current = users[index];
    final updated = AdminUserAccount(
      userId: current.userId,
      username: current.username,
      systemRole: systemRole ?? current.systemRole,
      disabled: disabled ?? current.disabled,
      createdAtMs: current.createdAtMs,
      updatedAtMs: 6000,
    );
    final next = List<AdminUserAccount>.of(users);
    next[index] = updated;
    users = next;
    return updated;
  }

  @override
  Future<AdminUserAccount> resetPassword({
    required String userId,
    required String newPassword,
  }) async {
    resetPasswordCalls++;
    lastResetUserId = userId;
    lastResetPassword = newPassword;
    final error = resetPasswordError;
    if (error != null) throw error;
    final index = users.indexWhere((u) => u.userId == userId);
    if (index < 0) throw StateError('unknown user $userId');
    final current = users[index];
    return AdminUserAccount(
      userId: current.userId,
      username: current.username,
      systemRole: current.systemRole,
      disabled: current.disabled,
      createdAtMs: current.createdAtMs,
      updatedAtMs: 7000,
    );
  }

  @override
  Future<List<AdminInviteItem>> listInvites() async {
    listInvitesCalls++;
    final error = listInvitesError;
    if (error != null) throw error;
    return List<AdminInviteItem>.of(invites);
  }

  @override
  Future<AdminInviteItem> createInvite({
    String systemRole = 'member',
    int maxUses = 1,
    int expiresInSec = 72 * 3600,
  }) async {
    createInviteCalls++;
    lastInviteRole = systemRole;
    lastInviteMaxUses = maxUses;
    lastInviteExpiresInSec = expiresInSec;
    final error = createInviteError;
    if (error != null) throw error;
    final created = AdminInviteItem(
      inviteId: 'inv_new',
      code: 'ABCD-1234',
      inviteLink: 'kimiapp://invite?code=ABCD-1234',
      systemRole: systemRole,
      maxUses: maxUses,
      usedCount: 0,
      expiresAtMs: DateTime.now()
          .add(Duration(seconds: expiresInSec))
          .millisecondsSinceEpoch,
      createdBy: 'u_admin',
      revoked: false,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    invites = <AdminInviteItem>[created, ...invites];
    return created;
  }

  @override
  Future<void> revokeInvite(String inviteId) async {
    revokeInviteCalls++;
    lastRevokeInviteId = inviteId;
    final error = revokeInviteError;
    if (error != null) throw error;
    invites = invites
        .map(
          (item) =>
              item.inviteId == inviteId ? item.copyWith(revoked: true) : item,
        )
        .toList(growable: false);
  }

  @override
  Future<void> changeOwnPassword({
    required String oldPassword,
    required String newPassword,
  }) async {}
}

AdminUserAccount _user({
  required String userId,
  required String username,
  String systemRole = 'member',
  bool disabled = false,
}) {
  return AdminUserAccount(
    userId: userId,
    username: username,
    systemRole: systemRole,
    disabled: disabled,
    createdAtMs: 1000,
    updatedAtMs: 1000,
  );
}

AdminInviteItem _invite({
  required String inviteId,
  String systemRole = 'member',
  int maxUses = 1,
  int usedCount = 0,
  int? expiresAtMs,
  bool revoked = false,
}) {
  return AdminInviteItem(
    inviteId: inviteId,
    systemRole: systemRole,
    maxUses: maxUses,
    usedCount: usedCount,
    expiresAtMs:
        expiresAtMs ??
        DateTime.now().add(const Duration(days: 2)).millisecondsSinceEpoch,
    createdBy: 'u_admin',
    revoked: revoked,
    createdAtMs: 1000,
  );
}

GatewayApiException _apiError(
  int code, {
  required int httpStatus,
  String msg = '',
}) {
  return GatewayApiException(
    ApiError.fromEnvelope(code: code, msg: msg, httpStatus: httpStatus),
  );
}

Future<void> _pumpFrames(
  WidgetTester tester, {
  int frames = 8,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

void _setSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpPage(
  WidgetTester tester,
  _FakeAccountAdminApi api, {
  String currentUserId = 'u_admin',
  String baseUrl = '',
}) async {
  _setSurface(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: KimiTheme.light(),
      home: AccountManagementPage(
        api: api,
        currentUserId: currentUserId,
        baseUrl: baseUrl,
      ),
    ),
  );
  await _pumpFrames(tester);
}

Future<void> _tapKey(WidgetTester tester, String key, {int frames = 25}) async {
  final finder = find.byKey(ValueKey(key));
  expect(finder, findsOneWidget, reason: 'missing key $key');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 20));
  await tester.tap(finder);
  await _pumpFrames(tester, frames: frames);
}

void main() {
  setUp(() {
    L10n.current = AppLocalizationsZh();
  });

  tearDown(() {
    L10n.current = AppLocalizationsZh();
  });

  testWidgets('渲染成员列表、当前用户标记、角色停用与邀请码状态', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
        _user(userId: 'u_2', username: 'bob', disabled: true),
        _user(userId: 'u_3', username: 'carol'),
      ]
      ..invites = <AdminInviteItem>[
        _invite(inviteId: 'inv_1', maxUses: 2, usedCount: 1),
        _invite(inviteId: 'inv_2', systemRole: 'admin', revoked: true),
      ];

    await _pumpPage(tester, api);

    expect(api.listUsersCalls, 1);
    expect(api.listInvitesCalls, 1);
    expect(find.text('admin'), findsOneWidget);
    expect(find.text('（我）'), findsOneWidget);
    expect(find.text('bob'), findsOneWidget);
    expect(find.text('carol'), findsOneWidget);
    expect(find.text('成员 · 已停用'), findsOneWidget);
    expect(find.textContaining('已用 1/2 次'), findsOneWidget);
    expect(find.text('成员邀请'), findsOneWidget);
    expect(find.text('管理员邀请'), findsOneWidget);
    expect(find.text('已撤销'), findsOneWidget);
    expect(find.byKey(const ValueKey('invite-revoke-inv_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('invite-revoke-inv_2')), findsNothing);
    expect(find.byKey(const ValueKey('account-user-menu-u_2')), findsOneWidget);
  });

  testWidgets('创建账号：客户端校验、角色选择、提交调用 createUser 并刷新列表', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
      ];

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-create-open');
    expect(find.text('新建账号'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('account-create-submit')));
    await _pumpFrames(tester);
    expect(api.createUserCalls, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('account-create-error')))
          .data,
      '请输入用户名',
    );

    await tester.enterText(
      find.byKey(const ValueKey('account-create-username')),
      'dave',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-create-password')),
      'short',
    );
    await _tapKey(tester, 'account-create-submit', frames: 4);
    expect(api.createUserCalls, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('account-create-error')))
          .data,
      '密码至少 8 位',
    );

    await tester.enterText(
      find.byKey(const ValueKey('account-create-password')),
      'password123',
    );
    await _tapKey(tester, 'account-create-role-option-admin', frames: 4);
    await _tapKey(tester, 'account-create-submit');

    expect(api.createUserCalls, 1);
    expect(api.lastCreateUsername, 'dave');
    expect(api.lastCreatePassword, 'password123');
    expect(api.lastCreateRole, 'admin');
    expect(find.byKey(const ValueKey('account-create-submit')), findsNothing);
    expect(find.text('dave'), findsOneWidget);
    expect(find.text('账号已创建'), findsOneWidget);
    final daveRow = find.byKey(const ValueKey('account-user-row-u_new_100'));
    expect(
      find.descendant(of: daveRow, matching: find.text('管理员')),
      findsOneWidget,
    );
  });

  testWidgets('创建账号 40002 在弹层内显示友好文案且不关闭', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
      ]
      ..createUserError = _apiError(
        40002,
        httpStatus: 409,
        msg: 'username already exists',
      );

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-create-open');
    await tester.enterText(
      find.byKey(const ValueKey('account-create-username')),
      'taken',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-create-password')),
      'password123',
    );
    await _tapKey(tester, 'account-create-submit');

    expect(api.createUserCalls, 1);
    expect(find.byKey(const ValueKey('account-create-submit')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('account-create-error')))
          .data,
      '用户名已被使用',
    );
    expect(find.textContaining('already exists'), findsNothing);
  });

  testWidgets('自己的菜单不提供停用项；他人可二次确认后停用', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
        _user(userId: 'u_2', username: 'bob'),
      ];

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-user-menu-u_admin');
    expect(
      find.byKey(const ValueKey('account-action-reset-password')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('account-action-demote')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-action-promote')), findsNothing);
    expect(find.byKey(const ValueKey('account-action-disable')), findsNothing);
    await _tapKey(tester, 'gentle_sheet_close');

    await _tapKey(tester, 'account-user-menu-u_2');
    expect(
      find.byKey(const ValueKey('account-action-disable')),
      findsOneWidget,
    );
    await _tapKey(tester, 'account-action-disable');
    expect(find.text('停用此账号？'), findsOneWidget);

    await _tapKey(tester, 'account-disable-cancel');
    expect(api.updateUserCalls, 0);
    expect(find.text('成员 · 已停用'), findsNothing);

    await _tapKey(tester, 'account-user-menu-u_2');
    await _tapKey(tester, 'account-action-disable');
    await _tapKey(tester, 'account-disable-confirm');

    expect(api.updateUserCalls, 1);
    expect(api.lastUpdateUserId, 'u_2');
    expect(api.lastUpdateDisabled, isTrue);
    expect(find.text('成员 · 已停用'), findsOneWidget);
    expect(find.text('账号已停用'), findsOneWidget);
  });

  testWidgets('重置密码流程校验并调用 resetPassword', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
        _user(userId: 'u_2', username: 'bob'),
      ];

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-user-menu-u_2');
    await _tapKey(tester, 'account-action-reset-password');
    expect(
      find.byKey(const ValueKey('account-reset-password-field')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('account-reset-password-field')),
      'short',
    );
    await _tapKey(tester, 'account-reset-password-submit', frames: 4);
    expect(api.resetPasswordCalls, 0);

    await tester.enterText(
      find.byKey(const ValueKey('account-reset-password-field')),
      'newpass123',
    );
    await _tapKey(tester, 'account-reset-password-submit');

    expect(api.resetPasswordCalls, 1);
    expect(api.lastResetUserId, 'u_2');
    expect(api.lastResetPassword, 'newpass123');
    expect(
      find.byKey(const ValueKey('account-reset-password-field')),
      findsNothing,
    );
    expect(find.text('密码已重置，该成员需重新登录'), findsOneWidget);
  });

  testWidgets('降级触发 40106 显示保护提示且角色不变', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
        _user(userId: 'u_2', username: 'lina', systemRole: 'admin'),
      ]
      ..updateUserError = _apiError(
        40106,
        httpStatus: 409,
        msg: 'cannot demote the last admin',
      );

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-user-menu-u_2');
    expect(find.byKey(const ValueKey('account-action-demote')), findsOneWidget);
    await _tapKey(tester, 'account-action-demote');

    expect(api.updateUserCalls, 1);
    expect(api.lastUpdateUserId, 'u_2');
    expect(api.lastUpdateRole, 'member');
    expect(find.text('至少需要保留一名管理员'), findsOneWidget);
    final linaRow = find.byKey(const ValueKey('account-user-row-u_2'));
    expect(
      find.descendant(of: linaRow, matching: find.text('管理员')),
      findsOneWidget,
    );
  });

  testWidgets('设为管理员与启用停用账号更新本地列表', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
        _user(userId: 'u_2', username: 'bob'),
        _user(userId: 'u_3', username: 'carol', disabled: true),
      ];

    await _pumpPage(tester, api);
    await _tapKey(tester, 'account-user-menu-u_2');
    await _tapKey(tester, 'account-action-promote');
    expect(api.lastUpdateUserId, 'u_2');
    expect(api.lastUpdateRole, 'admin');
    expect(find.text('已设为管理员'), findsOneWidget);
    final bobRow = find.byKey(const ValueKey('account-user-row-u_2'));
    expect(
      find.descendant(of: bobRow, matching: find.text('管理员')),
      findsOneWidget,
    );

    await _tapKey(tester, 'account-user-menu-u_3');
    expect(find.byKey(const ValueKey('account-action-enable')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-action-disable')), findsNothing);
    await _tapKey(tester, 'account-action-enable');
    expect(api.lastUpdateUserId, 'u_3');
    expect(api.lastUpdateDisabled, isFalse);
    expect(find.text('账号已启用'), findsOneWidget);
    expect(find.text('成员 · 已停用'), findsNothing);
  });

  testWidgets('42010 显示仅管理员提示且不暴露原始报错', (tester) async {
    final api = _FakeAccountAdminApi()
      ..invites = <AdminInviteItem>[_invite(inviteId: 'inv_1')]
      ..listUsersError = _apiError(
        42010,
        httpStatus: 403,
        msg: 'forbidden: admin only',
      );

    await _pumpPage(tester, api);

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('account-forbidden-notice')))
          .data,
      '仅管理员账号可以管理成员',
    );
    expect(find.byKey(const ValueKey('account-list-retry')), findsNothing);
    expect(find.textContaining('forbidden'), findsNothing);
    expect(find.text('成员邀请'), findsOneWidget);
  });

  testWidgets('用户列表失败可重试，邀请失败不影响成员列表', (tester) async {
    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
      ]
      ..listUsersError = _apiError(50001, httpStatus: 500, msg: 'boom')
      ..listInvitesError = _apiError(50001, httpStatus: 500, msg: 'boom');

    await _pumpPage(tester, api);
    expect(find.byKey(const ValueKey('account-list-retry')), findsOneWidget);
    expect(find.byKey(const ValueKey('invite-list-retry')), findsOneWidget);
    expect(find.text('admin'), findsNothing);

    api.listUsersError = null;
    api.listInvitesError = null;
    api.invites = <AdminInviteItem>[_invite(inviteId: 'inv_1')];
    await _tapKey(tester, 'account-list-retry');
    expect(find.text('admin'), findsOneWidget);
    // 邀请码仍为失败态，重试后出现
    await _tapKey(tester, 'invite-list-retry');
    expect(find.text('成员邀请'), findsOneWidget);
  });

  testWidgets('新建邀请展示明文 code、复制链接/邀请码并撤销', (tester) async {
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map) {
          copiedText = args['text']?.toString();
        }
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
      ];

    await _pumpPage(tester, api, baseUrl: 'http://192.168.31.47:18900');
    expect(find.text('暂无邀请码'), findsOneWidget);

    await _tapKey(tester, 'invite-create-open');
    expect(find.byKey(const ValueKey('invite-create-submit')), findsOneWidget);
    await _tapKey(tester, 'invite-create-role-option-admin', frames: 4);
    await tester.enterText(
      find.byKey(const ValueKey('invite-create-max-uses')),
      '3',
    );
    await _tapKey(tester, 'invite-create-expiry-24h', frames: 4);
    await _tapKey(tester, 'invite-create-submit');

    expect(api.createInviteCalls, 1);
    expect(api.lastInviteRole, 'admin');
    expect(api.lastInviteMaxUses, 3);
    expect(api.lastInviteExpiresInSec, 24 * 3600);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('invite-created-code')))
          .data,
      'ABCD-1234',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('invite-created-link')))
          .data,
      'http://192.168.31.47:18900/connect#i=ABCD-1234',
    );

    await _tapKey(tester, 'invite-copy-link');
    expect(copiedText, 'http://192.168.31.47:18900/connect#i=ABCD-1234');
    expect(find.text('已复制'), findsOneWidget);

    await _tapKey(tester, 'invite-copy-code');
    expect(copiedText, 'ABCD-1234');

    await _tapKey(tester, 'gentle_sheet_close');
    expect(find.text('管理员邀请'), findsOneWidget);
    await _tapKey(tester, 'invite-revoke-inv_new');
    expect(api.revokeInviteCalls, 1);
    expect(api.lastRevokeInviteId, 'inv_new');
    expect(find.text('已撤销'), findsOneWidget);
    expect(find.byKey(const ValueKey('invite-revoke-inv_new')), findsNothing);
    expect(find.text('邀请码已撤销'), findsOneWidget);
  });

  testWidgets('无 baseUrl 时复制邀请链接使用 invite_link', (tester) async {
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map) {
          copiedText = args['text']?.toString();
        }
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final api = _FakeAccountAdminApi()
      ..users = <AdminUserAccount>[
        _user(userId: 'u_admin', username: 'admin', systemRole: 'admin'),
      ];

    await _pumpPage(tester, api);
    await _tapKey(tester, 'invite-create-open');
    await _tapKey(tester, 'invite-create-submit');
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('invite-created-link')))
          .data,
      'kimiapp://invite?code=ABCD-1234',
    );
    await _tapKey(tester, 'invite-copy-link');
    expect(copiedText, 'kimiapp://invite?code=ABCD-1234');
  });
}
