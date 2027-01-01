import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

List<ChatTurn> _longTurns(int count) {
  return <ChatTurn>[
    for (var i = 0; i < count; i++)
      makeTurn(
        turnId: 't-$i',
        ordinal: i,
        items: <ChatItem>[
          userItem(itemId: 'u-$i', text: '第 $i 条消息，${'内容用于撑开滚动高度。' * 6}'),
        ],
      ),
  ];
}

Finder get _thumbBox => find.byKey(const Key('chat-scroll-thumb'));
Finder get _list => find.byKey(const ValueKey('chat-history-list'));

double _thumbTargetOpacity(WidgetTester tester) {
  if (_thumbBox.evaluate().isEmpty) return 0.0;
  final opacityFinder = find.ancestor(
    of: _thumbBox,
    matching: find.byType(AnimatedOpacity),
  );
  expect(opacityFinder, findsOneWidget);
  return tester.widget<AnimatedOpacity>(opacityFinder).opacity;
}

bool _thumbIgnoresPointer(WidgetTester tester) {
  if (_thumbBox.evaluate().isEmpty) return true;
  final ignoreFinder = find.ancestor(
    of: _thumbBox,
    matching: find.byType(IgnorePointer),
  );
  return tester.widget<IgnorePointer>(ignoreFinder.first).ignoring;
}

Future<void> _continuousScroll(
  WidgetTester tester,
  ScrollPosition position,
  int steps, {
  double delta = -30,
}) async {
  for (var i = 0; i < steps; i++) {
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(target.toDouble());
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('连续滚动延迟出现、停止后延迟消失且不占正文宽度，短促轻滑不出现', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(turns: _longTurns(80)),
        ),
      ),
    );
    await pumpFrames(tester, frames: 15);
    final position = tester.widget<ListView>(_list).controller!.position;

    expect(_thumbTargetOpacity(tester), 0.0);
    expect(_thumbIgnoresPointer(tester), isTrue);
    final widthBefore = tester.getSize(_list).width;

    // 短促轻滑（约 60ms）后立刻停住，跨过 showDelay 也不应闪出。
    position.jumpTo(position.pixels - 40);
    await tester.pump(const Duration(milliseconds: 16));
    position.jumpTo(position.pixels - 30);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_thumbTargetOpacity(tester), 0.0);

    // 连续滚动超过 showDelay（260ms）后淡入。
    await _continuousScroll(tester, position, 24, delta: -35);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_thumbTargetOpacity(tester), 1.0);
    expect(_thumbIgnoresPointer(tester), isFalse);
    expect(tester.getSize(_list).width, widthBefore);

    // 停止滚动后未到 hideDelay 仍保留；超过延迟后淡出。
    await tester.pump(const Duration(milliseconds: 450));
    expect(_thumbTargetOpacity(tester), 1.0);

    await tester.pump(const Duration(milliseconds: 600));
    expect(_thumbTargetOpacity(tester), 0.0);
    expect(_thumbIgnoresPointer(tester), isTrue);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('拖拽浮动块按比例快速滚动正文，且隐藏时右侧边缘触摸穿透', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(turns: _longTurns(80)),
        ),
      ),
    );
    await pumpFrames(tester, frames: 15);
    final position = tester.widget<ListView>(_list).controller!.position;

    // 隐藏时直接在屏幕最右侧边缘拖动，事件穿透浮动覆盖层正常滚动正文。
    final beforeEdgeDrag = position.pixels;
    await tester.dragFrom(const Offset(384, 460), const Offset(0, 160));
    await pumpFrames(tester, frames: 15);
    expect(position.pixels, lessThan(beforeEdgeDrag - 80));
    position.jumpTo(100);
    await pumpFrames(tester, frames: 10);

    await _continuousScroll(tester, position, 22, delta: 45);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_thumbTargetOpacity(tester), 1.0);

    position.jumpTo(600);
    await tester.pump(const Duration(milliseconds: 50));
    final beforeThumbDrag = position.pixels;
    expect(_thumbBox, findsOneWidget);
    await tester.drag(_thumbBox, const Offset(0, 140));
    await tester.pump(const Duration(milliseconds: 16));
    final afterThumbDrag = position.pixels;
    expect(afterThumbDrag, greaterThan(beforeThumbDrag + 300));

    // 拖拽松手后仍在 hideDelay 内保持可见，过后消失。
    await tester.pump(const Duration(milliseconds: 400));
    expect(_thumbTargetOpacity(tester), 1.0);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_thumbTargetOpacity(tester), 0.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('内容不足一屏不可滚动时不显示浮动拖拽块', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(
            turns: <ChatTurn>[
              makeTurn(items: <ChatItem>[userItem(text: '只有一条短消息')]),
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 15);
    await tester.drag(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, -200),
    );
    await pumpFrames(tester, frames: 40);
    expect(_thumbTargetOpacity(tester), 0.0);
    expect(_thumbIgnoresPointer(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('变高历史滚动时胶囊尺寸恒定且位置平滑无抖动回跳', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final turns = <ChatTurn>[
      for (var i = 0; i < 120; i++)
        makeTurn(
          turnId: 't-$i',
          ordinal: i,
          items: <ChatItem>[
            userItem(
              itemId: 'u-$i',
              text: i % 4 == 0
                  ? '短消息 $i'
                  : '消息 $i：${'不同长度段落让 maxScrollExtent 估算产生波动。' * (2 + i % 15)}',
            ),
          ],
        ),
    ];
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: ConversationState(turns: turns),
        ),
      ),
    );
    await pumpFrames(tester, frames: 15);
    final position = tester.widget<ListView>(_list).controller!.position;
    position.jumpTo(position.maxScrollExtent * 0.7);
    await pumpFrames(tester, frames: 5);

    await _continuousScroll(tester, position, 24, delta: -40);
    await tester.pump(const Duration(milliseconds: 220));
    expect(_thumbTargetOpacity(tester), 1.0);

    final iconFinder = find.byKey(const Key('chat-scroll-thumb-icon'));
    final containerFinder = find.ancestor(
      of: iconFinder,
      matching: find.byType(AnimatedContainer),
    );
    final deltas = <double>[-30, -12, -75, -18, -45, -22, -60, -15];
    final tops = <double>[tester.getTopLeft(_thumbBox).dy];
    for (var i = 0; i < 48; i++) {
      position.jumpTo(position.pixels + deltas[i % deltas.length]);
      await tester.pump(const Duration(milliseconds: 16));
      tops.add(tester.getTopLeft(_thumbBox).dy);
      final size = tester.getSize(containerFinder.first);
      expect(size.width, closeTo(46, 0.01));
      expect(size.height, closeTo(48, 0.01));
    }
    // 由于固定胶囊尺寸+范围平滑，相邻帧 top 不应出现明显反向跳动（阈值 < 2px）。
    var maxRebound = 0.0;
    for (var i = 1; i < tops.length; i++) {
      final step = tops[i] - tops[i - 1];
      if (step > maxRebound) maxRebound = step;
    }
    expect(maxRebound, lessThan(2.0));
    expect(tester.takeException(), isNull);
  });
}
