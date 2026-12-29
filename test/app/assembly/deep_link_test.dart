import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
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

void main() {
  testWidgets('已知电脑会话深链进入会话详情，未知电脑与非法链接被拒并提示', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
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
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );

    await harness.services.handleDeepLink(
      'kimiapp://session/s_test?host_id=h1&workspace_id=ws1',
    );
    await pumpUntil(
      tester,
      () => find.byType(ChatDetailPage).evaluate().isNotEmpty,
      reason: '已知电脑深链进入会话详情',
    );
    expect(find.byKey(const Key('chat-title')), findsOneWidget);

    await harness.services.handleDeepLink(
      'kimiapp://session/s_unknown?host_id=ghost_host',
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('该链接指向的电脑尚未添加'), findsWidgets);
    expect(find.byType(ChatDetailPage), findsOneWidget);

    await harness.services.handleDeepLink(
      'https://example.com/not-a-deep-link',
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('链接无效或已损坏'), findsWidgets);
  });

  testWidgets('邀请深链打开邀请注册页并预填邀请码', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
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
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );

    await harness.services.handleDeepLink(
      'kimiapp://invite?url=http%3A%2F%2F127.0.0.1%3A18800&code=C123',
    );
    await pumpUntil(
      tester,
      () => find.byType(InviteRegisterPage).evaluate().isNotEmpty,
      reason: '邀请注册页打开',
    );
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((field) => field.controller?.text ?? '')
        .toList();
    expect(fields.any((text) => text.contains('C123')), isTrue);
  });

  testWidgets('平板 1200x900 深链打开会话：左列保持收件箱、右侧双栏显示会话', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createTestHarness(onboardingCompleted: true);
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
      () => find
          .byKey(const ValueKey('shell-navigation-rail'))
          .evaluate()
          .isNotEmpty,
      reason: '平板 Rail 可见',
    );
    await harness.services.handleDeepLink(
      'kimiapp://session/s_tablet?host_id=h1&workspace_id=ws1',
    );
    await pumpUntil(
      tester,
      () => find.byType(ChatDetailPage).evaluate().isNotEmpty,
      reason: '平板右侧会话详情打开',
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('shell-navigation-rail')), findsOneWidget);
    expect(find.byType(ChatDetailPage), findsOneWidget);
    expect(find.byType(InboxPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('冷启动 initialDeepLink 深链直接打开会话', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        initialDeepLink: 'kimiapp://session/s_cold?host_id=h1',
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(ChatDetailPage).evaluate().isNotEmpty,
      reason: '冷启动深链进入会话详情',
    );
  });
}
