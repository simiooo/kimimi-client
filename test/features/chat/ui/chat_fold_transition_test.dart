import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('思考折叠体展开时高度渐进增长，收起立即移除正文', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final thinkingText = List<String>.generate(
      6,
      (i) => '第 $i 行思考推理过程内容，用于测试展开时的高度平滑过渡。',
    ).join('\n');

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(
            turns: <ChatTurn>[
              makeTurn(
                items: <ChatItem>[
                  reasoningItem(itemId: 'r1', text: thinkingText),
                  assistantItem(itemId: 'a1', text: '回复正文'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);

    final bodyFinder = find.byKey(const ValueKey('thinking-body-r1'));
    final visibleHeightBox = find
        .ancestor(of: bodyFinder, matching: find.byType(Align))
        .first;
    expect(bodyFinder, findsNothing);

    await tester.tap(find.byKey(const ValueKey('thinking-toggle-r1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(bodyFinder, findsOneWidget);
    expect(find.text(thinkingText), findsOneWidget);
    final heightDuring = tester.getSize(visibleHeightBox).height;

    await pumpFrames(tester, frames: 20);
    final heightAfter = tester.getSize(visibleHeightBox).height;
    expect(heightDuring, greaterThan(0.0));
    expect(heightDuring, lessThan(heightAfter - 20.0));
    expect(tester.widget<Align>(visibleHeightBox).heightFactor, 1.0);

    await tester.tap(find.byKey(const ValueKey('thinking-toggle-r1')));
    await tester.pump();
    expect(bodyFinder, findsNothing);
    expect(find.text(thinkingText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('工具与聚合折叠体展开后内部再展开保持平滑且正文挂载稳定', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(
            turns: <ChatTurn>[
              makeTurn(
                items: <ChatItem>[
                  toolItem(
                    itemId: 't1',
                    status: 'ended',
                    stage: 'executing',
                    input: const <String, dynamic>{'command': 'echo hi'},
                    output: '输出内容\n第二行输出\n第三行输出',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 5);

    final activityToggle = find.byKey(ValueKey('activity-toggle-activity:t1'));
    if (tester.widgetList(activityToggle).isEmpty) {
      await tester.tap(find.byKey(const ValueKey('tool-toggle-t1')));
      await pumpFrames(tester, frames: 20);
      expect(find.byKey(const ValueKey('tool-body-t1')), findsOneWidget);
    } else {
      await tester.tap(activityToggle);
      await pumpFrames(tester, frames: 2);
      expect(
        find.byKey(const ValueKey('activity-body-activity:t1')),
        findsOneWidget,
      );
      await pumpFrames(tester, frames: 20);

      await tester.tap(find.byKey(const ValueKey('tool-toggle-t1')));
      await tester.pump();
      expect(find.byKey(const ValueKey('tool-body-t1')), findsOneWidget);
      expect(find.text('输出内容\n第二行输出\n第三行输出'), findsOneWidget);
      await pumpFrames(tester, frames: 20);

      await tester.tap(find.byKey(const ValueKey('tool-toggle-t1')));
      await tester.pump();
      expect(find.byKey(const ValueKey('tool-body-t1')), findsNothing);
      expect(find.text('输出内容\n第二行输出\n第三行输出'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
