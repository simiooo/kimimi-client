import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';
import 'package:kimi_client/features/auth/ui/auth_flow_page.dart';
import 'package:kimi_client/features/auth/ui/invite_register_page.dart';
import 'package:kimi_client/features/hosts/ui/gateway_address_field.dart';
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
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  Future<void> setPhoneSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  EditableText editableOf(WidgetTester tester, Key key) {
    return tester.widget<EditableText>(
      find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
    );
  }

  Future<void> fillBootstrapForm(
    WidgetTester tester, {
    String username = 'admin',
    String password = 'password1',
  }) async {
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
      password,
    );
  }

  testWidgets('单页分段切换登录 / 初始化 / 邀请，不展示旧的多分支跳转按钮', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialGatewayUrl: 'http://192.168.31.47:18800',
          needsBootstrapLoader: (_) async => false,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Kimi 远程协同'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('login-gateway-url-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('login-open-bootstrap-button')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('login-open-invite-button')),
      findsNothing,
    );

    await tester.tap(find.text('初始化'));
    await settle(tester);
    expect(find.text('初始化这台电脑'), findsOneWidget);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-username-field')), findsNothing);

    await tester.tap(find.text('邀请'));
    await settle(tester);
    expect(find.text('使用邀请码注册'), findsOneWidget);
    expect(find.byKey(const ValueKey('invite-code-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsNothing);

    await tester.tap(find.text('登录'));
    await settle(tester);
    expect(find.byKey(const ValueKey('login-username-field')), findsOneWidget);
  });

  testWidgets('自动探测 needs_bootstrap=true 时进入初始化面板', (tester) async {
    await setPhoneSize(tester);
    final loaderCalls = <String>[];
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialGatewayUrl: '192.168.31.47',
          needsBootstrapLoader: (baseUrl) async {
            loaderCalls.add(baseUrl);
            return true;
          },
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('auth-flow-probe-loading')),
      findsOneWidget,
    );
    await settle(tester);
    expect(loaderCalls, ['http://192.168.31.47:18800']);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsOneWidget);
    expect(find.text('初始化这台电脑'), findsOneWidget);
  });

  testWidgets('自动探测 false 或异常都落到登录面板', (tester) async {
    await setPhoneSize(tester);
    final completers = <Completer<bool>>[];
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialGatewayUrl: 'http://192.168.31.47:18800',
          needsBootstrapLoader: (_) {
            final c = Completer<bool>();
            completers.add(c);
            return c.future;
          },
        ),
      ),
    );
    await tester.pump();
    completers.single.completeError(StateError('offline'));
    await settle(tester);
    expect(find.byKey(const ValueKey('login-username-field')), findsOneWidget);
  });

  testWidgets('用户手动切换分段后，迟到的探测结果不会覆盖用户选择', (tester) async {
    await setPhoneSize(tester);
    final completer = Completer<bool>();
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialGatewayUrl: 'http://192.168.31.47:18800',
          needsBootstrapLoader: (_) => completer.future,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('邀请'));
    await settle(tester);
    expect(find.byKey(const ValueKey('invite-code-field')), findsOneWidget);

    completer.complete(true);
    await settle(tester);
    expect(find.byKey(const ValueKey('invite-code-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsNothing);
  });

  testWidgets('邀请链接参数预填邀请码与连接地址', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialInviteCodeOrLink: 'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-777',
        ),
      ),
    );
    await settle(tester);
    expect(find.byType(InviteRegisterPage), findsOneWidget);
    expect(
      editableOf(tester, const ValueKey('invite-code-field')).controller.text,
      'INV-777',
    );
    expect(
      editableOf(
        tester,
        const ValueKey('invite-gateway-url-field'),
      ).controller.text,
      'http://192.168.31.47:18800',
    );
  });

  testWidgets('初始化码小写无横线提交成功且长 token 粘贴不被截断', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialBootstrapToken: 'k7m92q4x',
          initialGatewayUrl: '192.168.31.47',
        ),
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('bootstrap-token-field')), findsOneWidget);
    expect(
      editableOf(
        tester,
        const ValueKey('bootstrap-token-field'),
      ).controller.text,
      'k7m92q4x',
    );
    final tokenField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('bootstrap-token-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(tokenField.maxLength, isNull);
    expect(tokenField.textCapitalization, TextCapitalization.characters);
    expect(tokenField.autocorrect, isFalse);
    expect(tokenField.enableSuggestions, isFalse);

    await fillBootstrapForm(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(api.bootstrapCalls, 1);
    expect(api.lastBootstrapToken, 'k7m92q4x');
    expect(await store.read('access_token:default'), 'access-1');
    expect(
      await store.read('gateway_base_url:default'),
      'http://192.168.31.47:18800',
    );

    // 清空管理器后验证旧长 token 粘贴不被截断。
    manager.dispose();
    api = FakeAuthApi();
    store = InMemoryAuthCredentialStore();
    manager = AuthSessionManager(api: api, credentialStore: store);
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialTab: 'bootstrap',
          initialGatewayUrl: 'http://192.168.31.47:18800',
        ),
      ),
    );
    await settle(tester);
    const legacyToken = 'LEGACY-LONG-TOKEN-0123456789-ABCDEF';
    await tester.enterText(
      find.byKey(const ValueKey('bootstrap-token-field')),
      legacyToken,
    );
    await fillBootstrapForm(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    expect(api.bootstrapCalls, 1);
    expect(api.lastBootstrapToken, legacyToken);
  });

  testWidgets('扫码填入初始化码：支持初始化链接（带地址）与纯短码', (tester) async {
    await setPhoneSize(tester);
    String? scanResult;
    var scanCalls = 0;
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialTab: 'bootstrap',
          onScanCode: (context) async {
            scanCalls++;
            return scanResult;
          },
        ),
      ),
    );
    await settle(tester);
    final scanButton = find.byKey(
      const ValueKey('bootstrap-token-scan-button'),
    );
    expect(scanButton, findsOneWidget);

    scanResult = 'kimiapp://bootstrap?url=http%3A%2F%2F192.168.31.47%3A18800&token=K7M9-2Q4X';
    await tapVisible(tester, scanButton);
    await settle(tester);
    expect(scanCalls, 1);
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

    scanResult = 'q2w3e4r5';
    await tapVisible(tester, scanButton);
    await settle(tester);
    expect(scanCalls, 2);
    expect(
      editableOf(
        tester,
        const ValueKey('bootstrap-token-field'),
      ).controller.text,
      'q2w3e4r5',
    );
  });

  testWidgets('未提供 onScanCode 时不展示扫码按钮', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      wrap(AuthFlowPage(sessionManager: manager, initialTab: 'bootstrap')),
    );
    await settle(tester);
    expect(
      find.byKey(const ValueKey('bootstrap-token-scan-button')),
      findsNothing,
    );
  });

  testWidgets('认证页地址输入实时补全预览并在不传 probe 时不发网络请求', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      wrap(AuthFlowPage(sessionManager: manager, initialTab: 'login')),
    );
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('login-gateway-url-field')),
      '192.168.31.47',
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byKey(const ValueKey('login-gateway-url-preview')),
      findsOneWidget,
    );
    expect(find.text('将连接到 http://192.168.31.47:18800'), findsOneWidget);
    expect(find.byType(GatewayAddressField), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('401 初始化错误显示中文提示且不泄露初始化码', (tester) async {
    await setPhoneSize(tester);
    api.onBootstrap = () async => throw unauthorizedException();
    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialTab: 'bootstrap',
          initialBootstrapToken: 'K7M9-2Q4X',
          initialGatewayUrl: 'http://192.168.31.47:18800',
        ),
      ),
    );
    await settle(tester);
    await fillBootstrapForm(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('bootstrap-submit-button')),
    );
    await settle(tester);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('bootstrap-error-text')),
    );
    expect(error.data, '初始化码不对或已失效');
  });

  testWidgets('三段面板在 320x640 与 390x844 下无 overflow', (tester) async {
    for (final size in const [Size(320, 640), Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        wrap(
          AuthFlowPage(
            sessionManager: manager,
            initialTab: 'bootstrap',
            initialGatewayUrl: 'http://192.168.31.47:18800',
            initialBootstrapToken: 'K7M9-2Q4X',
            onScanCode: (context) async => null,
          ),
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'bootstrap $size');
      await tester.tap(find.text('邀请'));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'invite $size');
      await tester.tap(find.text('登录'));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'login $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });
}
