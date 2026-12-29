import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/sessions/sessions_feature.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('SessionActivityIcon 优先级', () {
    testWidgets('待授权优先于运行中，显示琥珀盾牌与数量徽标', (tester) async {
      const session = SessionListItem(
        id: 's1',
        workspaceId: 'ws',
        isBusy: true,
        hasPendingApproval: true,
        pendingApprovalCount: 3,
      );
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-approval')), findsOneWidget);
      expect(find.byKey(const Key('badge-running')), findsNothing);
      expect(find.byKey(const Key('badge-error')), findsNothing);
      expect(find.text('3'), findsOneWidget);
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('badge-approval')),
          matching: find.byType(Icon),
        ),
      );
      expect(icon.icon, KimiLucideIcons.shieldAlert);
      expect(icon.color, kSessionAmber);
    });

    testWidgets('待回答优先于运行中且显示蓝色问号徽标', (tester) async {
      const session = SessionListItem(
        id: 's1',
        workspaceId: 'ws',
        isBusy: true,
        hasPendingQuestion: true,
        pendingQuestionCount: 2,
      );
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-question')), findsOneWidget);
      expect(find.byKey(const Key('badge-running')), findsNothing);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('运行中显示细弧 CircularProgressIndicator(strokeWidth: 2)', (
      tester,
    ) async {
      const session = SessionListItem(
        id: 's1',
        workspaceId: 'ws',
        isBusy: true,
      );
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-running')), findsOneWidget);
      final spinner = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(spinner.strokeWidth, 2);
      expect(find.byKey(const Key('badge-idle')), findsNothing);
    });

    testWidgets('失败显示红色错误图标', (tester) async {
      const session = SessionListItem(
        id: 's1',
        workspaceId: 'ws',
        hasError: true,
      );
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-error')), findsOneWidget);
      final icon = tester.widget<Icon>(find.byKey(const Key('badge-error')));
      expect(icon.icon, KimiLucideIcons.alertCircle);
      expect(
        icon.color,
        Theme.of(tester.element(find.byType(SessionActivityIcon)))
            .colorScheme
            .error,
      );
    });

    testWidgets('无活动状态显示默认会话气泡图标', (tester) async {
      const session = SessionListItem(id: 's1', workspaceId: 'ws');
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-idle')), findsOneWidget);
      final icon = tester.widget<Icon>(find.byKey(const Key('badge-idle')));
      expect(icon.icon, KimiLucideIcons.messageCircle);
    });

    testWidgets('运行中 + 失败同时存在时运行中优先', (tester) async {
      const session = SessionListItem(
        id: 's1',
        workspaceId: 'ws',
        isBusy: true,
        hasError: true,
      );
      await tester.pumpWidget(
        _wrap(const SessionActivityIcon(session: session)),
      );
      expect(find.byKey(const Key('badge-running')), findsOneWidget);
      expect(find.byKey(const Key('badge-error')), findsNothing);
    });
  });
}
