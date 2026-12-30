import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/os_deep_link_bridge.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:go_router/go_router.dart';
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

  testWidgets('初始化深链打开统一认证页初始化分段并预填地址与初始化码', (tester) async {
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
      'kimiapp://bootstrap?url=http%3A%2F%2F127.0.0.1%3A18800&token=K7M9-2Q4X',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '初始化深链打开初始化分段',
    );
    expect(find.byType(AuthFlowPage), findsOneWidget);
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields.contains('K7M9-2Q4X'), isTrue);
    expect(fields.contains('http://127.0.0.1:18800'), isTrue);
  });

  testWidgets('旧 /bootstrap 与 /invite 路由重定向到唯一 /login 认证页', (tester) async {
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

    final router = GoRouter.of(
      tester.element(find.byKey(const ValueKey('shell-bottom-nav'))),
    );
    router.go(
      Uri(
        path: '/bootstrap',
        queryParameters: const <String, String>{
          'hostId': 'h1',
          'baseUrl': 'http://127.0.0.1:18800',
        },
      ).toString(),
    );
    await pumpUntil(
      tester,
      () => find.byType(AuthFlowPage).evaluate().isNotEmpty,
      reason: '/bootstrap 重定向到 /login',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '/bootstrap 落到初始化分段',
    );
    final location = router.routerDelegate.currentConfiguration.uri;
    expect(location.path, '/login');
    expect(location.queryParameters['tab'], 'bootstrap');
    expect(location.queryParameters['hostId'], 'h1');

    router.go(
      Uri(
        path: '/invite',
        queryParameters: const <String, String>{
          'baseUrl': 'http://127.0.0.1:18800',
          'code': 'INV-777',
        },
      ).toString(),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('invite-code-field')).evaluate().isNotEmpty,
      reason: '/invite 落到邀请分段',
    );
    final inviteLocation = router.routerDelegate.currentConfiguration.uri;
    expect(inviteLocation.path, '/login');
    expect(inviteLocation.queryParameters['tab'], 'invite');
    final inviteField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('invite-code-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(inviteField.controller.text, 'INV-777');
    expect(find.byType(InviteRegisterPage), findsOneWidget);
  });

  testWidgets('HTTP /connect#b= 深链打开初始化分段并预填地址与初始化码', (tester) async {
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
      'http://127.0.0.1:18800/connect#b=K7M9-2Q4X',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '/connect#b= 打开初始化分段',
    );
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields.contains('K7M9-2Q4X'), isTrue);
    expect(fields.contains('http://127.0.0.1:18800'), isTrue);
  });

  testWidgets('HTTP /connect#i= 深链打开邀请分段并预填邀请码', (tester) async {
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
      'http://127.0.0.1:18800/connect#i=ABCD1234efgh',
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('invite-code-field')).evaluate().isNotEmpty,
      reason: '/connect#i= 打开邀请分段',
    );
    final inviteField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('invite-code-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(inviteField.controller.text, 'ABCD1234efgh');
    expect(find.byType(InviteRegisterPage), findsOneWidget);
  });

  testWidgets('原生 onDeepLink 消息经桥接打开 HTTP 初始化链接', (tester) async {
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

    const codec = StandardMethodCodec();
    unawaited(
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        kDeepLinkChannelName,
        codec.encodeMethodCall(
          const MethodCall(
            'onDeepLink',
            'http://127.0.0.1:18800/connect#b=K7M9-2Q4X',
          ),
        ),
        (_) {},
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '原生回调打开初始化分段',
    );
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields.contains('K7M9-2Q4X'), isTrue);
  });

  testWidgets('冷启动 getInitialLink 只消费一次并打开初始化分段', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    const platformSide = MethodChannel(kDeepLinkChannelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var initialCalls = 0;
    messenger.setMockMethodCallHandler(platformSide, (call) async {
      if (call.method == 'getInitialLink') {
        initialCalls++;
        return initialCalls == 1
            ? 'http://127.0.0.1:18800/connect#b=K7M9-2Q4X'
            : null;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platformSide, null));

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        onboardingCompleted: true,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '冷启动深链打开初始化分段',
    );
    expect(initialCalls, 1);
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields.contains('K7M9-2Q4X'), isTrue);
  });
}
