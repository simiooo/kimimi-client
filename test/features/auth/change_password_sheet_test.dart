import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/account_admin_api.dart';
import 'package:kimi_client/features/auth/ui/change_password_sheet.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAccountAdminApi implements AccountAdminApi {
  int changeCalls = 0;
  String? lastOldPassword;
  String? lastNewPassword;
  Object? changeError;

  @override
  Future<void> changeOwnPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    changeCalls++;
    lastOldPassword = oldPassword;
    lastNewPassword = newPassword;
    final error = changeError;
    if (error != null) throw error;
  }

  @override
  Future<List<AdminUserAccount>> listUsers() async =>
      const <AdminUserAccount>[];

  @override
  Future<AdminUserAccount> createUser({
    required String username,
    required String password,
    String systemRole = 'member',
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AdminUserAccount> updateUser({
    required String userId,
    String? systemRole,
    bool? disabled,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AdminUserAccount> resetPassword({
    required String userId,
    required String newPassword,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<AdminInviteItem>> listInvites() async =>
      const <AdminInviteItem>[];

  @override
  Future<AdminInviteItem> createInvite({
    String systemRole = 'member',
    int maxUses = 1,
    int expiresInSec = 72 * 3600,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> revokeInvite(String inviteId) {
    throw UnimplementedError();
  }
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

GatewayApiException _oldPasswordMismatch() {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 40001,
      msg: 'old password is incorrect',
      httpStatus: 400,
      details: <String, dynamic>{'reason': 'OLD_PASSWORD_MISMATCH'},
    ),
  );
}

void main() {
  testWidgets('校验不通过时不调用接口并显示内联提示', (tester) async {
    _setSurface(tester);
    final fake = _FakeAccountAdminApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(body: ChangePasswordSheet(api: fake)),
      ),
    );
    await _pumpFrames(tester);

    Future<void> fill({
      required String oldPassword,
      required String newPassword,
      required String confirm,
    }) async {
      await tester.enterText(
        find.byKey(const ValueKey('change-password-old')),
        oldPassword,
      );
      await tester.enterText(
        find.byKey(const ValueKey('change-password-new')),
        newPassword,
      );
      await tester.enterText(
        find.byKey(const ValueKey('change-password-confirm')),
        confirm,
      );
    }

    Future<void> submit() async {
      await tester.ensureVisible(
        find.byKey(const ValueKey('change-password-submit')),
      );
      await tester.tap(find.byKey(const ValueKey('change-password-submit')));
      await _pumpFrames(tester);
    }

    await fill(oldPassword: '', newPassword: 'password1', confirm: 'password1');
    await submit();
    expect(fake.changeCalls, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('change-password-error')))
          .data,
      '请输入当前密码',
    );

    await fill(oldPassword: 'oldpass1', newPassword: 'short', confirm: 'short');
    await submit();
    expect(fake.changeCalls, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('change-password-error')))
          .data,
      '密码至少 8 位',
    );

    await fill(
      oldPassword: 'oldpass1',
      newPassword: 'password1',
      confirm: 'password2',
    );
    await submit();
    expect(fake.changeCalls, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('change-password-error')))
          .data,
      '两次输入的新密码不一致',
    );
  });

  testWidgets('旧密码错误显示当前密码不正确', (tester) async {
    _setSurface(tester);
    final fake = _FakeAccountAdminApi()..changeError = _oldPasswordMismatch();
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(body: ChangePasswordSheet(api: fake)),
      ),
    );
    await _pumpFrames(tester);

    await tester.enterText(
      find.byKey(const ValueKey('change-password-old')),
      'wrongpass',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-new')),
      'newpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-confirm')),
      'newpass123',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('change-password-submit')),
    );
    await tester.tap(find.byKey(const ValueKey('change-password-submit')));
    await _pumpFrames(tester);

    expect(fake.changeCalls, 1);
    expect(fake.lastOldPassword, 'wrongpass');
    expect(fake.lastNewPassword, 'newpass123');
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('change-password-error')))
          .data,
      '当前密码不正确',
    );
  });

  testWidgets('成功后触发 onSuccess 并关闭弹层返回 true', (tester) async {
    _setSurface(tester);
    final fake = _FakeAccountAdminApi();
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                key: const ValueKey('open-change-password'),
                onPressed: () async {
                  result = await showChangePasswordSheet(context, api: fake);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('open-change-password')));
    await _pumpFrames(tester, frames: 25);
    expect(find.byType(ChangePasswordSheet), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('change-password-old')),
      'oldpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-new')),
      'newpass456',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-confirm')),
      'newpass456',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('change-password-submit')),
    );
    await tester.tap(find.byKey(const ValueKey('change-password-submit')));
    await _pumpFrames(tester, frames: 25);

    expect(fake.changeCalls, 1);
    expect(fake.lastOldPassword, 'oldpass123');
    expect(fake.lastNewPassword, 'newpass456');
    expect(result, isTrue);
    expect(find.byType(ChangePasswordSheet), findsNothing);
  });

  testWidgets('独立展示时成功后回调 onSuccess', (tester) async {
    _setSurface(tester);
    final fake = _FakeAccountAdminApi();
    var successCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: ChangePasswordSheet(api: fake, onSuccess: () => successCalls++),
        ),
      ),
    );
    await _pumpFrames(tester);

    await tester.enterText(
      find.byKey(const ValueKey('change-password-old')),
      'oldpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-new')),
      'newpass456',
    );
    await tester.enterText(
      find.byKey(const ValueKey('change-password-confirm')),
      'newpass456',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('change-password-submit')),
    );
    await tester.tap(find.byKey(const ValueKey('change-password-submit')));
    await _pumpFrames(tester);

    expect(fake.changeCalls, 1);
    expect(successCalls, 1);
  });
}
