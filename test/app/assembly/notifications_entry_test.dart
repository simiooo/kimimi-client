import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/assembly_support.dart';

class _FakeNotificationsDataSource implements NotificationsDataSource {
  _FakeNotificationsDataSource(this.items);

  final List<AppNotificationItem> items;

  @override
  Future<List<AppNotificationItem>> fetchItems() async => items;
}

void main() {
  testWidgets('底部悬浮铃铛进入通知页，点开某条通知后角标立刻减 1 且重启后仍已读', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final now = DateTime.now().millisecondsSinceEpoch;
    final fake = _FakeNotificationsDataSource(<AppNotificationItem>[
      AppNotificationItem(
        id: 'n1',
        hostId: 'h1',
        sessionId: 's_n1',
        workspaceId: 'ws1',
        title: '第一条待确认',
        body: '有个操作在等你确认',
        kind: AppNotificationKinds.approval,
        updatedAtMs: now,
      ),
      AppNotificationItem(
        id: 'n2',
        hostId: 'h1',
        sessionId: 's_n2',
        workspaceId: 'ws1',
        title: '第二条待回复',
        body: '有个问题等你回复',
        kind: AppNotificationKinds.question,
        updatedAtMs: now - 60000,
      ),
    ]);

    List<Override> overrides() => <Override>[
      notificationsDataSourceProvider.overrideWithValue(fake),
    ];

    await tester.pumpWidget(
      KimimiApp(services: harness.services, providerOverrides: overrides()),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('shell-notifications-fab'))
          .evaluate()
          .isNotEmpty,
      reason: '底栏铃铛可见',
    );
    await pumpUntil(
      tester,
      () => find
          .descendant(
            of: find.byKey(const ValueKey('shell-notifications-fab')),
            matching: find.text('2'),
          )
          .evaluate()
          .isNotEmpty,
      reason: '初始未读角标为 2',
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const ValueKey('shell-notifications-fab')));
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('notifications-heading'))
          .evaluate()
          .isNotEmpty,
      reason: '进入通知页',
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('notification-item-n1')));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );
    expect(container.read(notificationsUnreadCountProvider), 1);
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      KimimiApp(services: harness.services, providerOverrides: overrides()),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('shell-notifications-fab'))
          .evaluate()
          .isNotEmpty,
      reason: '重启后底栏铃铛可见',
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 200));

    final container2 = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );
    expect(container2.read(notificationsUnreadCountProvider), 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('shell-notifications-fab')),
        matching: find.text('2'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('shell-notifications-fab')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
