import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';
import 'package:kimi_client/features/auth/domain/auth_models.dart';
import 'package:kimi_client/features/auth/ui/login_page.dart';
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

  FilledButton submitButton(WidgetTester tester) {
    return tester.widget<FilledButton>(
      find.byKey(const ValueKey('login-submit-button')),
    );
  }

  testWidgets('renders brand header, fields and secondary entries', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        LoginPage(
          sessionManager: manager,
          initialGatewayUrl: 'http://192.168.31.47:18800',
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Kimi 远程协同'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('login-gateway-url-field')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('login-username-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-password-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-submit-button')), findsOneWidget);
    expect(find.text('首次使用初始化管理员'), findsOneWidget);
    expect(find.text('使用邀请码注册'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('login-submit-button'))).height,
      greaterThanOrEqualTo(40),
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('login-password-field')),
              matching: find.byType(TextField),
            ),
          )
          .obscureText,
      isTrue,
    );
  });

  testWidgets('empty username and password show validation errors', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await settle(tester);
    expect(find.text('请输入用户名'), findsOneWidget);
    expect(find.text('请输入密码'), findsOneWidget);
    expect(api.loginCalls, 0);
  });

  testWidgets('invalid gateway url shows validation error', (tester) async {
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('login-gateway-url-field')),
      'ftp://bad',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-username-field')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'password1',
    );
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await settle(tester);
    expect(find.text('仅支持 http:// 或 https:// 地址'), findsOneWidget);
    expect(api.loginCalls, 0);
  });

  testWidgets('wrong password displays inline 401 message', (tester) async {
    api.onLogin = () async => throw unauthorizedException();
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('login-username-field')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'wrong-password',
    );
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await settle(tester);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('login-error-text')),
    );
    expect(error.data, '用户名或密码错误');
    expect(api.loginCalls, 1);
    expect(submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('429 rate limit shows countdown text and disables button', (
    tester,
  ) async {
    api.onLogin = () async =>
        throw rateLimitException(retryAfter: const Duration(seconds: 10));
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('login-username-field')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'password1',
    );
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.textContaining('尝试过于频繁，请 10 秒后重试'), findsWidgets);
    expect(submitButton(tester).onPressed, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('请 9 秒后重试'), findsWidgets);
    // 卸载页面以取消倒计时 Timer，避免遗留 pending timer。
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'loading state disables button and success calls onAuthenticated',
    (tester) async {
      final completer = Completer<AuthSessionData>();
      api.onLogin = () => completer.future;
      AuthSessionData? authenticated;
      await tester.pumpWidget(
        wrap(
          LoginPage(
            hostId: 'h1',
            initialGatewayUrl: 'http://192.168.31.47:18800',
            sessionManager: manager,
            onAuthenticated: (session) => authenticated = session,
          ),
        ),
      );
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('login-username-field')),
        'alice',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password-field')),
        'password1',
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('login-submit-button')),
      );
      await tester.pump();
      expect(submitButton(tester).onPressed, isNull);
      expect(find.text('登录中…'), findsOneWidget);
      completer.complete(sampleSession(userId: 'u_42', systemRole: 'member'));
      await settle(tester);
      expect(authenticated, isNotNull);
      expect(authenticated!.userId, 'u_42');
      expect(authenticated!.systemRole, 'member');
      expect(await store.read('access_token:h1'), 'access-1');
      expect(
        await store.read('gateway_base_url:h1'),
        'http://192.168.31.47:18800',
      );
    },
  );

  testWidgets('network error displays connection hint', (tester) async {
    api.onLogin = () async => throw networkException();
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('login-username-field')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'password1',
    );
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await settle(tester);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('login-error-text')),
    );
    expect(error.data, '无法连接服务器，请检查连接地址与网络');
  });

  testWidgets('secondary entries call callbacks', (tester) async {
    var openedBootstrap = 0;
    var openedInvite = 0;
    await tester.pumpWidget(
      wrap(
        LoginPage(
          sessionManager: manager,
          onOpenBootstrap: () => openedBootstrap++,
          onOpenInvite: () => openedInvite++,
        ),
      ),
    );
    await tester.pump();
    final bootstrap = find.byKey(const ValueKey('login-open-bootstrap-button'));
    await tester.ensureVisible(bootstrap);
    await tester.pump();
    await tester.tap(bootstrap);
    await tester.pump();
    final invite = find.byKey(const ValueKey('login-open-invite-button'));
    await tester.tap(invite);
    await tester.pump();
    expect(openedBootstrap, 1);
    expect(openedInvite, 1);
  });

  testWidgets('dispose while login pending completes without exception', (
    tester,
  ) async {
    final completer = Completer<AuthSessionData>();
    api.onLogin = () => completer.future;
    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('login-username-field')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'password1',
    );
    await tapVisible(tester, find.byKey(const ValueKey('login-submit-button')));
    await tester.pump();
    expect(api.loginCalls, 1);
    await tester.pumpWidget(const SizedBox());
    completer.complete(sampleSession());
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  });
}
