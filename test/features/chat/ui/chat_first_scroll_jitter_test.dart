import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

ConversationState _messages({int count = 40, bool planMode = false}) {
  return ConversationState(
    agentStatus: 'idle',
    planMode: planMode,
    turns: <ChatTurn>[
      makeTurn(
        turnId: 'turn-1',
        ordinal: 1,
        items: <ChatItem>[
          for (var i = 0; i < count; i++)
            userItem(itemId: 'u-$i', text: '正文消息 $i\n${'阅读行 $i ' * 4}'),
        ],
      ),
    ],
  );
}

ScrollPosition _position(WidgetTester tester) {
  final list = tester.widget<ListView>(
    find.byKey(const ValueKey('chat-history-list')),
  );
  return list.controller!.position;
}

void main() {
  testWidgets('键盘弹起后首次拖拽正文且键盘逐帧收起时，拖拽不被打断且跟手不抖动', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _messages(),
          composer: SizedBox(
            height: 110,
            child: TextField(focusNode: focusNode),
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final dpr = tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 220 * dpr);
    addTearDown(tester.view.resetViewInsets);
    focusNode.requestFocus();
    await pumpFrames(tester, frames: 6);

    final pos = _position(tester);
    pos.jumpTo(pos.maxScrollExtent - 400);
    await pumpFrames(tester, frames: 6);

    final gesture = await tester.startGesture(const Offset(195, 380));
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    expect(pos.activity, isA<DragScrollActivity>());

    final startPixels = pos.pixels;
    for (var i = 1; i <= 10; i++) {
      final inset = 220 * (1 - i / 10);
      tester.view.viewInsets = FakeViewPadding(bottom: inset * dpr);
      await gesture.moveBy(const Offset(0, -8));
      await tester.pump();

      expect(
        pos.activity,
        isA<DragScrollActivity>(),
        reason: '第 $i 帧拖拽手势被程序 jumpTo 取消',
      );
      final expectedPixels = startPixels + 8.0 * i;
      expect(
        (pos.pixels - expectedPixels).abs(),
        lessThan(6.0),
        reason:
            '第 $i 帧补偿逻辑与手指位移叠加导致抖动: pixels=${pos.pixels} expected~=$expectedPixels',
      );
    }

    await gesture.up();
    await pumpFrames(tester, frames: 20);
    expect(tester.takeException(), isNull);
  });

  testWidgets('贴底跟随开启时首次向上拖动途中底部浮层高度变化不触发钉底 jumpTo 抢回滚动', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    late StateSetter setHostState;
    var planMode = false;

    await tester.pumpWidget(
      wrapTestApp(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return ChatDetailPage(
              sessionId: 's1',
              title: 'T',
              state: _messages(planMode: planMode),
              composer: const SizedBox(key: Key('composer-probe'), height: 96),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final pos = _position(tester);
    expect((pos.maxScrollExtent - pos.pixels).abs(), lessThan(2.0));

    final gesture = await tester.startGesture(const Offset(195, 420));
    await gesture.moveBy(const Offset(0, -28));
    await tester.pump();
    expect(pos.activity, isA<DragScrollActivity>());
    final pixelsDuringDrag = pos.pixels;

    setHostState(() => planMode = true);
    await pumpFrames(tester, frames: 10);

    expect(pos.activity, isA<DragScrollActivity>());
    expect(
      (pos.pixels - pixelsDuringDrag).abs(),
      lessThan(5.0),
      reason: '浮层高度变化不应把正在拖拽的位置跳回底部',
    );

    await gesture.up();
    await pumpFrames(tester, frames: 15);
    expect(tester.takeException(), isNull);
  });

  testWidgets('贴底键盘展开时首次拖动触发键盘逐帧收起，钉底不抢回并杀掉拖拽', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _messages(),
          composer: SizedBox(
            height: 110,
            child: TextField(focusNode: focusNode),
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final dpr = tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 260 * dpr);
    addTearDown(tester.view.resetViewInsets);
    focusNode.requestFocus();
    await pumpFrames(tester, frames: 8);

    final pos = _position(tester);
    final gesture = await tester.startGesture(const Offset(195, 360));
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    expect(pos.activity, isA<DragScrollActivity>());

    for (var i = 1; i <= 8; i++) {
      final inset = 260 * (1 - i / 8);
      tester.view.viewInsets = FakeViewPadding(bottom: inset * dpr);
      await gesture.moveBy(const Offset(0, -3));
      await tester.pump();
      expect(
        pos.activity,
        isA<DragScrollActivity>(),
        reason: '键盘收起第 $i 帧拖拽被钉底 jumpTo 打断',
      );
    }

    await gesture.up();
    await pumpFrames(tester, frames: 20);
    expect(tester.takeException(), isNull);
  });
}
