import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_view_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

List<ChatTurn> _turns(int start, int end) {
  return <ChatTurn>[
    for (var i = start; i < end; i++)
      makeTurn(
        turnId: 't-$i',
        ordinal: i,
        items: <ChatItem>[
          userItem(
            itemId: 'u-$i',
            text: '第 $i 条历史消息，包含足够长度的正文用于撑开列表高度并验证滚动锚点稳定性。',
          ),
        ],
      ),
  ];
}

void _jumpListToTop(WidgetTester tester) {
  final listView = tester.widget<ListView>(
    find.byKey(const ValueKey('chat-history-list')),
  );
  listView.controller?.jumpTo(0);
}

void main() {
  testWidgets('顶部手动入口前插旧消息后保持当前可见锚点位置不跳动', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controller = ChatViewController(
      initialState: ConversationState(
        turns: _turns(40, 100),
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
            final next = ConversationReducer.prependOlderPage(
              controller.state,
              _turns(0, 40),
              false,
            );
            controller.updateState(next);
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    _jumpListToTop(tester);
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
    final dyBefore = tester.getTopLeft(anchorFinder!).dy;
    final buttonFinder = find.byKey(const Key('chat-load-older-button'));
    expect(buttonFinder, findsOneWidget);

    await tester.tap(buttonFinder);
    await pumpFrames(tester, frames: 25);

    expect(calls, 1);
    expect(controller.state.turns, hasLength(100));
    expect(anchorFinder.evaluate(), isNotEmpty);
    final dyAfter = tester.getTopLeft(anchorFinder).dy;
    expect((dyAfter - dyBefore).abs(), lessThan(2.0));
    expect(buttonFinder, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上翻到顶部附近自动触发加载更早历史', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final controller = ChatViewController(
      initialState: ConversationState(
        turns: _turns(40, 100),
        hasMoreHistory: true,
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
              controller.state.copyWith(hasMoreHistory: false),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    _jumpListToTop(tester);
    await pumpFrames(tester, frames: 5);

    await tester.drag(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, 400),
    );
    await pumpFrames(tester, frames: 20);
    expect(calls, greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('更早历史加载失败卡片重试走 onLoadOlderHistory 而非全量刷新', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    var olderCalls = 0;
    var refreshCalls = 0;
    final state = ConversationState(
      turns: _turns(40, 100),
      hasMoreHistory: true,
      historyError: '网络连接异常，请稍后重试',
    );

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '历史分页',
          state: state,
          onLoadOlderHistory: () async {
            olderCalls++;
          },
          onRefreshHistory: () {
            refreshCalls++;
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);
    _jumpListToTop(tester);
    await pumpFrames(tester, frames: 10);

    final retry = find.byKey(const Key('history-retry-button'));
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await pumpFrames(tester, frames: 5);
    expect(olderCalls, 1);
    expect(refreshCalls, 0);
    expect(tester.takeException(), isNull);
  });
}
