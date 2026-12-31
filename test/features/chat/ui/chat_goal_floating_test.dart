import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_goal_floating.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('目标悬浮胶囊无边框无蓝色图标、收缩态显示摘要与状态，点击展开详情再折叠', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controls = <String>[];
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: ChatGoalFloatingWidget(
            goal: const <String, dynamic>{
              'objective': '完成多实例协同功能开发',
              'completion_criterion': '测试全部通过并发布新版本',
              'status': 'active',
              'turns_used': 3,
              'tokens_used': 12500,
              'wall_clock_ms': 65000,
            },
            onGoalControl: controls.add,
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 6);

    final pill = find.byKey(const ValueKey('chat-goal-floating'));
    expect(pill, findsOneWidget);
    final rect = tester.getRect(pill);
    expect(rect.width, lessThan(300.0));
    final shape =
        (tester.widget<Material>(pill).shape! as RoundedSuperellipseBorder);
    expect(shape.side, BorderSide.none);

    final tokens = KimiTokens.light();
    final flagIcon = tester.widget<Icon>(find.byIcon(Icons.flag_outlined));
    expect(flagIcon.color, tokens.textPrimary);
    expect(flagIcon.color, isNot(tokens.brand));

    expect(find.byKey(const Key('goal-floating-pause-button')), findsOneWidget);
    expect(
      find.byKey(const Key('goal-floating-cancel-button')),
      findsOneWidget,
    );
    expect(find.text('进行中'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goal-floating-expand-toggle')));
    await pumpFrames(tester, frames: 6);
    expect(
      find.byKey(const Key('goal-floating-detail-objective')),
      findsOneWidget,
    );
    expect(find.text('测试全部通过并发布新版本'), findsOneWidget);
    expect(find.textContaining('轮次 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goal-floating-collapse-toggle')));
    await pumpFrames(tester, frames: 6);
    expect(
      find.byKey(const Key('goal-floating-detail-objective')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
