import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_view_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

List<ChatTurn> _variedTurns(int start, int end) {
  return <ChatTurn>[
    for (var i = start; i < end; i++)
      makeTurn(
        turnId: 't-$i',
        ordinal: i,
        items: <ChatItem>[
          userItem(
            itemId: 'u-$i',
            text: i % 3 == 0
                ? '第 $i 条短消息'
                : '第 $i 条历史消息：${'这是一段用于模拟不同消息高度的正文内容。' * (4 + i % 12)}',
          ),
        ],
      ),
  ];
}

double? _anchorViewportOffset(WidgetTester tester, Finder finder) {
  final f = find.byKey(const ValueKey('chat-history-list'));
  if (finder.evaluate().isEmpty || f.evaluate().isEmpty) return null;
  final anchorTop = tester.getTopLeft(finder).dy;
  final listTop = tester.getTopLeft(f).dy;
  return anchorTop - listTop;
}

void main() {
  testWidgets('异步加载更早历史并切换 loading 行时锚点在每一帧都保持不飘', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controller = ChatViewController(
      initialState: ConversationState(
        turns: _variedTurns(40, 100),
        hasMoreHistory: false,
      ),
    );
    addTearDown(controller.dispose);
    var calls = 0;

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '历史分页',
          controller: controller,
          onLoadOlderHistory: () async {
            calls++;
            controller.updateState(
              controller.state.copyWith(isLoadingOlder: true),
            );
            await Future<void>.delayed(const Duration(milliseconds: 120));
            controller.updateState(
              ConversationReducer.prependOlderPage(
                controller.state,
                _variedTurns(0, 40),
                true,
              ).copyWith(isLoadingOlder: false),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    final listView = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    listView.controller?.jumpTo(0);
    await pumpFrames(tester, frames: 10);
    controller.updateState(controller.state.copyWith(hasMoreHistory: true));
    await pumpFrames(tester, frames: 5);

    Finder? anchorFinder;
    for (var i = 40; i < 60; i++) {
      final f = find.byKey(ValueKey('user-message-text-u-$i'));
      if (f.evaluate().isNotEmpty) {
        anchorFinder = f;
        break;
      }
    }
    expect(anchorFinder, isNotNull);
    final buttonFinder = find.byKey(const Key('chat-load-older-button'));
    expect(buttonFinder, findsOneWidget);

    final dyAtTap = _anchorViewportOffset(tester, anchorFinder!)!;
    await tester.tap(buttonFinder);

    var maxDeviation = 0.0;
    var prependApplied = false;
    var missingFrames = 0;
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (controller.state.turns.length == 100) {
        prependApplied = true;
      }
      if (prependApplied) {
        final off = _anchorViewportOffset(tester, anchorFinder);
        if (off == null) {
          missingFrames++;
        } else {
          final dev = (off - dyAtTap).abs();
          if (dev > maxDeviation) maxDeviation = dev;
        }
      }
    }

    final finalOffset = _anchorViewportOffset(tester, anchorFinder)!;
    expect(calls, 1);
    expect(controller.state.turns, hasLength(100));
    expect((finalOffset - dyAtTap).abs(), lessThan(2.0));
    expect(maxDeviation, lessThan(2.0));
    expect(missingFrames, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上翻自动触发加载后用户继续微调停住，前插以当前停留内容为准不飘', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controller = ChatViewController(
      initialState: ConversationState(
        turns: _variedTurns(40, 100),
        hasMoreHistory: true,
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '历史分页',
          controller: controller,
          onLoadOlderHistory: () async {
            controller.updateState(
              controller.state.copyWith(isLoadingOlder: true),
            );
            await Future<void>.delayed(const Duration(milliseconds: 240));
            controller.updateState(
              ConversationReducer.prependOlderPage(
                controller.state,
                _variedTurns(0, 40),
                true,
              ).copyWith(isLoadingOlder: false),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    final listView = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    listView.controller?.jumpTo(380);
    await pumpFrames(tester, frames: 6);

    await tester.drag(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, 290),
    );
    await pumpFrames(tester, frames: 5);
    await tester.drag(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, -35),
    );

    await tester.pump(const Duration(milliseconds: 16));
    String? anchorTextKey;
    for (var i = 40; i < 80; i++) {
      final k = 'user-message-text-u-$i';
      if (find.byKey(ValueKey(k)).evaluate().isNotEmpty) {
        anchorTextKey = k;
        break;
      }
    }
    expect(anchorTextKey, isNotNull);
    final anchorFinder = find.byKey(ValueKey(anchorTextKey!));
    var dyBeforePrepend = _anchorViewportOffset(tester, anchorFinder)!;
    var maxDev = 0.0;
    var missingAfterPrepend = 0;
    var sawPrepend = false;
    for (var frame = 0; frame < 100; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final off = _anchorViewportOffset(tester, anchorFinder);
      if (controller.state.turns.length < 100) {
        if (off != null) dyBeforePrepend = off;
      } else {
        sawPrepend = true;
        if (off == null) {
          missingAfterPrepend++;
        } else if (dyBeforePrepend.isFinite) {
          maxDev = math.max(maxDev, (off - dyBeforePrepend).abs());
        }
      }
    }

    expect(sawPrepend, isTrue);
    expect(controller.state.turns, hasLength(100));
    expect(dyBeforePrepend.isFinite, isTrue);
    expect(anchorFinder.evaluate(), isNotEmpty);
    final finalOff = _anchorViewportOffset(tester, anchorFinder)!;
    expect(missingAfterPrepend, 0);
    expect((finalOff - dyBeforePrepend).abs(), lessThan(2.0));
    expect(maxDev, lessThan(2.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('加载更早历史返回后用户惯性滑动不被旧锚点拉回', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controller = ChatViewController(
      initialState: ConversationState(
        turns: _variedTurns(40, 100),
        hasMoreHistory: true,
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '历史分页',
          controller: controller,
          onLoadOlderHistory: () async {
            controller.updateState(
              controller.state.copyWith(isLoadingOlder: true),
            );
            await Future<void>.delayed(const Duration(milliseconds: 60));
            controller.updateState(
              ConversationReducer.prependOlderPage(
                controller.state,
                _variedTurns(0, 40),
                false,
              ).copyWith(isLoadingOlder: false),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    final listView = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    listView.controller?.jumpTo(400);
    await pumpFrames(tester, frames: 5);
    final position = listView.controller!.position;
    position.jumpTo(120);
    await pumpFrames(tester, frames: 8);

    final beforeFling = position.pixels;
    await tester.fling(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, -400),
      2200,
    );
    await pumpFrames(tester, frames: 6);
    final earlyFling = position.pixels;
    await pumpFrames(tester, frames: 50);
    final afterFling = position.pixels;

    expect(earlyFling, greaterThan(beforeFling + 150));
    expect(afterFling, greaterThan(beforeFling + 150));
    expect(tester.takeException(), isNull);
  });
}
