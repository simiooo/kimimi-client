import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/assembly_support.dart';

Future<void> _setPhoneSize(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _goToConnectStep(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('onboarding_start')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
}

class _FakeOnboardingAuthApi implements AuthApi {
  int loginCalls = 0;

  @override
  Future<AuthSessionData> login({
    required String username,
    required String password,
    String? deviceName,
  }) async {
    loginCalls++;
    if (password != 'password123') {
      throw StateError('bad credentials');
    }
    return const AuthSessionData(
      accessToken: 'acc-onb-test',
      refreshToken: 'ref-onb-test',
      userId: 'u-admin',
      username: 'admin',
      systemRole: 'admin',
      expiresIn: 3600,
    );
  }

  @override
  Future<AuthSessionData> bootstrap({
    required String token,
    required String username,
    required String password,
    String? deviceName,
  }) async =>
      login(username: username, password: password, deviceName: deviceName);

  @override
  Future<AuthSessionData> registerWithInvite({
    required String inviteCode,
    required String username,
    required String password,
    String? deviceName,
  }) async =>
      login(username: username, password: password, deviceName: deviceName);

  @override
  Future<AuthUser> me(String accessToken) async =>
      const AuthUser(userId: 'u-admin', username: 'admin', systemRole: 'admin');

  @override
  Future<AuthSessionData> refresh({
    required String refreshToken,
    String? deviceName,
  }) async => login(username: 'admin', password: 'password123');

  @override
  Future<void> logout({String? accessToken, String? refreshToken}) async {}
}

void main() {
  testWidgets('手动输入在引导第二步内一步完成账号密码登录并直达项目页', (tester) async {
    await _setPhoneSize(tester);
    final fakeAuth = _FakeOnboardingAuthApi();
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
      authApiBuilder: (_) => fakeAuth,
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () => find.text('灵感，接着聊').evaluate().isNotEmpty,
      reason: '首启引导可见',
    );
    await _goToConnectStep(tester);

    await tester.enterText(
      find.byKey(const ValueKey('onboarding_address_field')),
      '192.168.31.47',
    );
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_username_field')),
      'admin',
    );
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_password_field')),
      'password123',
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '一步登录成功直达项目页',
    );
    expect(fakeAuth.loginCalls, 1);
    expect(find.byType(AuthFlowPage), findsNothing);
    final hosts = await HostProfileRepository(harness.db).listHosts();
    expect(hosts, hasLength(1));
    expect(hosts.single.lanBaseUrl, 'http://192.168.31.47:18800');
    final prefs = SettingsOnboardingPrefsStore(SettingsRepository(harness.db));
    expect(await prefs.isCompleted(), isTrue);
  });

  testWidgets('引导第二步保留跳过入口，跳过完成引导并进入项目页', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () => find.text('灵感，接着聊').evaluate().isNotEmpty,
      reason: '首启引导可见',
    );
    await _goToConnectStep(tester);
    expect(find.byKey(const ValueKey('onboarding_skip')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding_skip')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '跳过后进入项目页',
    );
    final prefs = SettingsOnboardingPrefsStore(SettingsRepository(harness.db));
    expect(await prefs.isCompleted(), isTrue);
  });

  testWidgets('直连模式携带密钥连接成功后直接进入项目页', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () => find.text('灵感，接着聊').evaluate().isNotEmpty,
      reason: '首启引导可见',
    );
    await _goToConnectStep(tester);
    await tester.tap(find.byKey(const ValueKey('onboarding_advanced_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('直连'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_key_field')),
      'direct-key-1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_address_field')),
      '192.168.1.20:58627',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '已有会话凭据直接进入项目页',
    );
    expect(find.byType(AuthFlowPage), findsNothing);
    final hosts = await HostProfileRepository(harness.db).listHosts();
    expect(hosts, hasLength(1));
    expect(hosts.single.mode, HostModes.direct);
    expect(
      await harness.secureStore.read('host_token:${hosts.single.hostId}'),
      'direct-key-1',
    );
  });

  testWidgets('未完成引导时的初始化深链也落到统一认证初始化面板并预填', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () => find.text('灵感，接着聊').evaluate().isNotEmpty,
      reason: '首启引导可见',
    );
    // 直接通过公开深链进入初始化深链（等价于引导内扫码/粘贴回调）。
    await harness.services.handleDeepLink(
      'kimiapp://bootstrap?url=http%3A%2F%2F127.0.0.1%3A18800&token=K7M9-2Q4X',
    );
    await pumpUntil(
      tester,
      () => find.byType(AuthFlowPage).evaluate().isNotEmpty,
      reason: '初始化深链落到统一认证页',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '直接进入初始化分段并预填初始化码',
    );
    final tokenField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('bootstrap-token-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(tokenField.controller.text, 'K7M9-2Q4X');
    expect(find.text('初始化这台电脑'), findsOneWidget);
  });
}
