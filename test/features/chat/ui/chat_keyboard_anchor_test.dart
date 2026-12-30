import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

ConversationState _conversation({int count = 40, bool planMode = false}) {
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

String _messageTextNear(WidgetTester tester, double targetY) {
  final finder = find.textContaining('正文消息');
  String? best;
  double bestDist = double.infinity;
  for (final element in finder.evaluate()) {
    final render = element.findRenderObject();
    if (render is! RenderBox || !render.attached) continue;
    final top = render.localToGlobal(Offset.zero).dy;
    final dist = (top + 20 - targetY).abs();
    if (dist < bestDist) {
      bestDist = dist;
      best = (element.widget as Text).data;
    }
  }
  return best!;
}

void main() {
  testWidgets('贴底时键盘弹起首帧即同步顶起正文，底部距离与相对位置不变', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _conversation(),
          composer: const SizedBox(key: Key('composer-probe'), height: 96),
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final before = _position(tester);
    final distanceBefore = before.maxScrollExtent - before.pixels;
    final pixelsBefore = before.pixels;
    final maxBefore = before.maxScrollExtent;

    final lastMsgFinder = find.textContaining('正文消息 39');
    final msgTopBefore = tester.getTopLeft(lastMsgFinder).dy;
    final composerTopBefore = tester
        .getTopLeft(find.byKey(const Key('composer-probe')))
        .dy;
    final relBefore = composerTopBefore - msgTopBefore;

    final dpr = tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 320 * dpr);
    addTearDown(tester.view.resetViewInsets);

    // 仅 pump 一帧（不做后续补偿 pump），验证布局当帧补偿无闪烁。
    await tester.pump();

    final after = _position(tester);
    final keyboardTop = 844 - 320.0;
    final composerTopAfter = tester
        .getTopLeft(find.byKey(const Key('composer-probe')))
        .dy;
    expect(composerTopAfter + 96, closeTo(keyboardTop, 2));
    expect(after.maxScrollExtent - maxBefore, closeTo(320, 2));
    expect(after.pixels - pixelsBefore, closeTo(320, 2));
    expect(after.maxScrollExtent - after.pixels, closeTo(distanceBefore, 1.5));
    final msgTopAfter = tester.getTopLeft(lastMsgFinder).dy;
    expect(composerTopAfter - msgTopAfter, closeTo(relBefore, 2));
  });

  testWidgets('非贴底阅读时键盘弹收往返，当前可见正文随输入框顶起并保持锚点不漂', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: _conversation(),
          composer: const SizedBox(key: Key('composer-probe'), height: 96),
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final pos = _position(tester);
    pos.jumpTo(pos.maxScrollExtent * 0.45);
    await pumpFrames(tester, frames: 8);
    expect(
      tester.getTopLeft(find.byKey(const Key('chat-jump-to-bottom'))).dy,
      greaterThan(0),
    );

    final anchorText = _messageTextNear(tester, 560);
    final anchorBefore = tester.getTopLeft(find.text(anchorText)).dy;
    final composerTopBefore = tester
        .getTopLeft(find.byKey(const Key('composer-probe')))
        .dy;

    final dpr = tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 320 * dpr);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    final anchorOpen = tester.getTopLeft(find.text(anchorText)).dy;
    final composerTopOpen = tester
        .getTopLeft(find.byKey(const Key('composer-probe')))
        .dy;
    expect(
      anchorBefore - anchorOpen,
      closeTo(320, 2),
      reason: '正文应与键盘/输入框同步上移 320px',
    );
    expect(composerTopBefore - composerTopOpen, closeTo(320, 2));
    expect(
      composerTopOpen - anchorOpen,
      closeTo(composerTopBefore - anchorBefore, 2),
    );

    final pixelsOpen = _position(tester).pixels;
    // 收起键盘后一帧内回到原阅读位置。
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    final anchorClose = tester.getTopLeft(find.text(anchorText)).dy;
    expect(anchorClose, closeTo(anchorBefore, 2));
    expect(_position(tester).pixels, closeTo(pixelsOpen - 320, 1.5));
  });

  testWidgets('底部浮层胶囊增减不改变当前阅读偏移，不出现硬 clamp 拽动', (tester) async {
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
              state: _conversation(planMode: planMode),
              composer: const SizedBox(key: Key('composer-probe'), height: 96),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 25);

    final pos = _position(tester);
    pos.jumpTo(pos.maxScrollExtent * 0.5);
    await pumpFrames(tester, frames: 8);
    final pixelsBefore = _position(tester).pixels;

    setHostState(() => planMode = true);
    await pumpFrames(tester, frames: 10);
    expect(_position(tester).pixels, closeTo(pixelsBefore, 1));

    setHostState(() => planMode = false);
    await pumpFrames(tester, frames: 10);
    final settledPixels = _position(tester).pixels;
    expect(settledPixels, closeTo(pixelsBefore, 1));
    await pumpFrames(tester, frames: 10);
    expect(_position(tester).pixels, closeTo(settledPixels, 0.1));
  });

  testWidgets('弱网断连提示悬浮显示，不插入消息列表改变 itemCount 与正文位置', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    Widget buildWith(ConnectionBannerData banner) => wrapTestApp(
      ChatDetailPage(
        sessionId: 's1',
        title: 'T',
        state: _conversation(),
        connectionBanner: banner,
        composer: const SizedBox(key: Key('composer-probe'), height: 96),
      ),
    );

    await tester.pumpWidget(
      buildWith(const ConnectionBannerData(kind: ConnectionBannerKind.online)),
    );
    await pumpFrames(tester, frames: 25);
    final onlineList = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    final onlineCount =
        (onlineList.childrenDelegate as SliverChildBuilderDelegate).childCount;
    final pixelsOnline = _position(tester).pixels;

    await tester.pumpWidget(
      buildWith(
        const ConnectionBannerData(
          kind: ConnectionBannerKind.reconnecting,
          message: '网络连接中',
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);

    final offlineList = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    final offlineCount =
        (offlineList.childrenDelegate as SliverChildBuilderDelegate).childCount;
    expect(offlineCount, onlineCount);
    expect(_position(tester).pixels, closeTo(pixelsOnline, 0.5));
    expect(find.byKey(const Key('connection-banner')), findsOneWidget);
  });
}
