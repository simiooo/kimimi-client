import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('键盘打开时横向滑表格到最右不抢输入框焦点也不拉动正文', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final wideHeader = List<String>.generate(10, (i) => '列标题长文本$i').join(' | ');
    final rows = List<String>.generate(8, (r) {
      return List<String>.generate(10, (c) => '单元格内容第$r 行第$c 列长文本').join(' | ');
    }).join('\n');
    final md =
        '| $wideHeader |\n|${List.filled(10, ' --- ').join('|')}|\n'
        '${rows.split('\n').map((r) => '| $r |').join('\n')}';

    final turns = <ChatTurn>[
      for (var t = 0; t < 10; t++)
        makeTurn(
          turnId: 'turn-$t',
          ordinal: t + 1,
          items: <ChatItem>[
            userItem(itemId: 'u-$t', text: '问题 $t：请用表格说明内容'),
            assistantItem(itemId: 'a-$t', text: md),
          ],
        ),
    ];

    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(turns: turns),
          composer: SizedBox(
            height: 80,
            child: TextField(focusNode: focusNode),
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 30);

    final outerPos = tester
        .widget<ListView>(find.byKey(const ValueKey('chat-history-list')))
        .controller!
        .position;
    final horizontals = find.byWidgetPredicate(
      (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
    );

    focusNode.requestFocus();
    await pumpFrames(tester, frames: 5);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 280 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await pumpFrames(tester, frames: 15);

    var targetIdx = -1;
    for (var i = 0; i < tester.widgetList(horizontals).length; i++) {
      final r = tester.getRect(horizontals.at(i));
      if (r.top > 80 && r.center.dy > 100 && r.center.dy < 430) {
        targetIdx = i;
        break;
      }
    }
    expect(targetIdx, isNonNegative);
    final target = horizontals.at(targetIdx);
    final innerPos = tester
        .state<ScrollableState>(
          find.ancestor(of: target, matching: find.byType(Scrollable)).first,
        )
        .position;
    innerPos.jumpTo(innerPos.maxScrollExtent - 40);
    await pumpFrames(tester, frames: 2);

    final beforeOuterPixels = outerPos.pixels;
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 32));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(-120, -1));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await pumpFrames(tester, frames: 20);

    expect(focusNode.hasFocus, isTrue, reason: '横滑表格不应导致输入框失焦收起键盘');
    expect(
      (outerPos.pixels - beforeOuterPixels).abs(),
      lessThan(1.0),
      reason: '横滑表格到最右后正文垂直滚动位置不应跳变',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('键盘逐帧收起时贴底跟随保持底部距离不变且不双重补偿', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final messages = <ChatItem>[
      for (var i = 0; i < 30; i++) userItem(itemId: 'u-$i', text: '正文消息 $i'),
    ];
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(
            turns: <ChatTurn>[makeTurn(items: messages)],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    tester.view.viewInsets = FakeViewPadding(
      bottom: 280 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await pumpFrames(tester, frames: 15);

    final outerPos = tester
        .widget<ListView>(find.byKey(const ValueKey('chat-history-list')))
        .controller!
        .position;
    expect((outerPos.maxScrollExtent - outerPos.pixels).abs(), lessThan(1.5));

    for (var i = 1; i <= 12; i++) {
      final inset = 280.0 * (1 - i / 12);
      tester.view.viewInsets = FakeViewPadding(
        bottom: inset * tester.view.devicePixelRatio,
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        (outerPos.maxScrollExtent - outerPos.pixels).abs(),
        lessThan(1.5),
        reason: '键盘收起第 $i 帧底部距离应保持稳定',
      );
    }
    expect(tester.takeException(), isNull);
  });
}
