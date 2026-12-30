import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';
import 'package:kimi_client/features/auth/domain/auth_models.dart';
import 'package:kimi_client/features/auth/ui/bootstrap_admin_page.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_test_support.dart';

void main() {
  late FakeAuthApi api;
  late InMemoryAuthCredentialStore store;
  late AuthSessionManager manager;

  setUp(() {
    api = FakeAuthApi();
    store = InMemoryAuthCredentialStore();
    manager = AuthSessionManager(api: api, credentialStore: store);
  });

  tearDown(() {
    manager.dispose();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pumpAndSettle();
  }

  EditableText editableOf(WidgetTester tester, Key key) {
    return tester.widget<EditableText>(
      find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
    );
  }

  Future<void> fillForm(
    WidgetTester tester, {
    String token = 'BT-SECRET-123',
    String username = 'admin',
    String password = 'password1',
    String? confirm,
  }) async {
    await tester.enterText(
      find.byKey(const ValueKey('bootstrap-token-field')),
      token,
    );
    await tester.enterText(
      find.byKey(const ValueKey('bootstrap-username-field')),
      username,
    );
    await tester.enterText(
      find.byKey(const ValueKey('bootstrap-password-field')),
      password,
    );
    await tester.enterText(
      find.byKey(const ValueKey('bootstrap-confirm-password-field')),
      confirm ?? password,
    );
  }

  testWidgets('renders bootstrap admin form with notice text', (tester) async {
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    expect(find.text('初始化这台电脑'), findsOneWidget);
    expect(find.textContaining('首次使用需要设置一个管理员账号'), findsOneWidget);
    expect(find.text('初始化码'), findsOneWidget);
    expect(find.text('电脑屏幕上显示的 8 位码，如 K7M9-2Q4X'), findsOneWidget);
    expect(find.byKey(const ValueKey('bootstrap-token-hint')), findsOneWidget);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('bootstrap-username-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bootstrap-password-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bootstrap-confirm-password-field')),
      findsOneWidget,
    );
  });

  testWidgets('empty fields show validation messages', (tester) async {
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(find.text('请输入初始化码'), findsOneWidget);
    expect(find.text('请输入管理员用户名'), findsOneWidget);
    expect(find.text('请输入密码'), findsOneWidget);
    expect(find.text('请再次输入密码'), findsOneWidget);
    expect(api.bootstrapCalls, 0);
  });

  testWidgets('password shorter than 8 chars is rejected', (tester) async {
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    await fillForm(tester, password: '1234567');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(find.text('密码至少需要 8 位'), findsOneWidget);
    expect(api.bootstrapCalls, 0);
  });

  testWidgets('mismatched confirm password is rejected', (tester) async {
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    await fillForm(tester, password: 'password1', confirm: 'password2');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(find.text('两次输入的密码不一致'), findsOneWidget);
    expect(api.bootstrapCalls, 0);
  });

  testWidgets('token field is obscured by default and can toggle', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    expect(
      editableOf(tester, const ValueKey('bootstrap-token-field')).obscureText,
      isTrue,
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-token-visibility-toggle')),
    );
    await tester.pump();
    expect(
      editableOf(tester, const ValueKey('bootstrap-token-field')).obscureText,
      isFalse,
    );
  });

  testWidgets('paste HTTP /connect#b= link fills address and bootstrap code', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        BootstrapAdminPage(
          sessionManager: manager,
          readClipboard: () async =>
              'http://192.168.31.47:18800/connect#b=K7M9-2Q4X',
          onScanCode: (context) async => null,
        ),
      ),
    );
    await tester.pump();
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-token-paste-button')),
    );
    await settle(tester);
    expect(
      editableOf(
        tester,
        const ValueKey('bootstrap-token-field'),
      ).controller.text,
      'K7M9-2Q4X',
    );
    expect(
      editableOf(
        tester,
        const ValueKey('bootstrap-gateway-url-field'),
      ).controller.text,
      'http://192.168.31.47:18800',
    );
  });

  testWidgets('successful bootstrap authenticates and never renders token', (
    tester,
  ) async {
    AuthSessionData? authenticated;
    await tester.pumpWidget(
      wrap(
        BootstrapAdminPage(
          hostId: 'h1',
          initialGatewayUrl: 'http://192.168.31.47:18800',
          sessionManager: manager,
          onAuthenticated: (session) => authenticated = session,
        ),
      ),
    );
    await tester.pump();
    await fillForm(tester, token: 'BT-SECRET-777');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(api.bootstrapCalls, 1);
    expect(api.lastBootstrapToken, 'BT-SECRET-777');
    expect(authenticated, isNotNull);
    expect(authenticated!.userId, 'u_1');
    expect(find.textContaining('BT-SECRET-777'), findsNothing);
    // 成功后立即清空一次性 token 输入框。
    expect(
      editableOf(
        tester,
        const ValueKey('bootstrap-token-field'),
      ).controller.text,
      isEmpty,
    );
    expect(await store.read('access_token:h1'), 'access-1');
    expect(store.snapshot().values.contains('BT-SECRET-777'), isFalse);
  });

  testWidgets('401 error displays bootstrap code invalid message inline', (
    tester,
  ) async {
    api.onBootstrap = () async => throw unauthorizedException();
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    await fillForm(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('bootstrap-error-text')),
    );
    expect(error.data, '初始化码不对或已失效');
    final visibleTexts = tester
        .widgetList<Text>(find.byType(Text))
        .where(
          (t) => (t.data ?? t.textSpan?.toPlainText() ?? '').contains(
            'BT-SECRET-123',
          ),
        )
        .toList();
    expect(visibleTexts, isEmpty);
  });

  testWidgets('dispose while bootstrap pending completes without exception', (
    tester,
  ) async {
    final completer = Completer<AuthSessionData>();
    api.onBootstrap = () => completer.future;
    await tester.pumpWidget(wrap(BootstrapAdminPage(sessionManager: manager)));
    await tester.pump();
    await fillForm(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await tester.pump();
    expect(api.bootstrapCalls, 1);
    await tester.pumpWidget(const SizedBox());
    completer.complete(sampleSession());
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  });
}
