import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpFab(
  WidgetTester tester, {
  required int unreadCount,
  required VoidCallback onPressed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: KimiTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: buildNotificationsBellFab(
              context,
              unreadCount: unreadCount,
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('buildNotificationsBellFab', () {
    testWidgets('零未读不显示角标数字', (tester) async {
      var tapped = 0;
      await _pumpFab(tester, unreadCount: 0, onPressed: () => tapped++);

      expect(
        find.byKey(const ValueKey('shell-notifications-fab')),
        findsOneWidget,
      );
      expect(find.byType(Badge), findsNothing);
      expect(find.text('0'), findsNothing);
      expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shell-notifications-fab')));
      expect(tapped, 1);
    });

    testWidgets('三个未读显示 3 并响应点击; 超过 99 显示 99+', (tester) async {
      var tapped = 0;
      await _pumpFab(tester, unreadCount: 3, onPressed: () => tapped++);

      expect(find.byType(Badge), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shell-notifications-fab')));
      expect(tapped, 1);

      await _pumpFab(tester, unreadCount: 150, onPressed: () => tapped++);
      expect(find.text('99+'), findsOneWidget);
    });
  });
}
