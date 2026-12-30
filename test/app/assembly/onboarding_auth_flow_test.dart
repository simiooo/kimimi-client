import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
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

InboxController _emptyInbox() {
  return InboxController(
    hosts: const <InboxHostDescriptor>[],
    fetcher: (host) async => const <Map<String, dynamic>>[],
    autoRefreshInterval: null,
  );
}

Future<void> _goToConnectStep(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('onboarding_start')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.tap(find.byKey(const ValueKey('onboarding_next')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
}

void main() {
  testWidgets('首次初始化融入认证：引导连接成功后未登录落到统一认证页', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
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
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('将连接到 http://192.168.31.47:18800'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
    await pumpUntil(
      tester,
      () => find.byType(AuthFlowPage).evaluate().isNotEmpty,
      reason: '未登录连接成功后进入统一认证页',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('login-username-field'))
          .evaluate()
          .isNotEmpty,
      reason: '默认落在登录分段',
    );
    expect(find.text('Kimi 远程协同'), findsOneWidget);

    final hosts = await HostProfileRepository(harness.db).listHosts();
    expect(hosts, hasLength(1));
    expect(hosts.single.lanBaseUrl, 'http://192.168.31.47:18800');
    final prefs = SettingsOnboardingPrefsStore(SettingsRepository(harness.db));
    expect(await prefs.isCompleted(), isTrue);
  });

  testWidgets('直连模式携带密钥连接成功后直接进入收件箱', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: false,
      hosts: const [],
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('灵感，接着聊').evaluate().isNotEmpty,
      reason: '首启引导可见',
    );
    await _goToConnectStep(tester);
    await tester.tap(find.byKey(const ValueKey('onboarding_advanced_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_key_field')),
      'direct-key-1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('onboarding_address_field')),
      '192.168.1.20:58627',
    );
    await tester.pump();
    await tester.tap(find.text('直连'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('onboarding_primary_action')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '已有会话凭据直接进入收件箱',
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
    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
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
