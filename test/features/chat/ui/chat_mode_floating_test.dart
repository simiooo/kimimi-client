import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('Swarm 与 Tower 模式悬浮胶囊无边框无蓝图标，点击展开详情并关闭模式', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final swarmChanges = <bool>[];
    final towerChanges = <bool>[];

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: const ConversationState(swarmMode: true, towerMode: true),
          onSwarmModeChanged: swarmChanges.add,
          onTowerModeChanged: towerChanges.add,
        ),
      ),
    );
    await pumpFrames(tester, frames: 12);

    final swarmPill = find.byKey(const ValueKey('chat-mode-floating-swarm'));
    final towerPill = find.byKey(const ValueKey('chat-mode-floating-tower'));
    expect(swarmPill, findsOneWidget);
    expect(towerPill, findsOneWidget);

    for (final finder in <Finder>[swarmPill, towerPill]) {
      final material = tester.widget<Material>(finder);
      expect(
        (material.shape! as RoundedSuperellipseBorder).side,
        BorderSide.none,
      );
      expect(tester.getSize(finder).width, lessThan(240.0));
      expect(
        find.descendant(of: find.byType(ListView).first, matching: finder),
        findsNothing,
      );
    }

    final swarmIcon = tester.widget<Icon>(find.byIcon(Icons.hub_outlined));
    expect(swarmIcon.color, KimiTokens.light().textPrimary);

    // 默认收缩态不显示关闭按钮。
    expect(find.byKey(const Key('chat-mode-turn-off-swarm')), findsNothing);

    await tester.tap(find.byKey(const Key('chat-mode-floating-toggle-swarm')));
    await pumpFrames(tester, frames: 4);
    await tester.tap(find.byKey(const Key('chat-mode-turn-off-swarm')));
    await pumpFrames(tester, frames: 4);
    expect(swarmChanges, <bool>[false]);

    await tester.tap(find.byKey(const Key('chat-mode-floating-toggle-tower')));
    await pumpFrames(tester, frames: 4);
    await tester.tap(find.byKey(const Key('chat-mode-turn-off-tower')));
    await pumpFrames(tester, frames: 4);
    expect(towerChanges, <bool>[false]);
    expect(tester.takeException(), isNull);
  });
}
