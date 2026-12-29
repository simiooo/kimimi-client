import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('ChatViewController', () {
    test('默认 expandedIds 为空且 toggle/set/collapseAll 同步到 state.ui', () {
      final controller = ChatViewController();
      addTearDown(controller.dispose);
      expect(controller.expandedIds, isEmpty);
      expect(controller.isExpanded('thinking:r1'), isFalse);
      expect(controller.state.ui.expandedIds, isEmpty);

      controller.toggleExpanded('thinking:r1');
      expect(controller.isExpanded('thinking:r1'), isTrue);
      expect(controller.state.ui.isExpanded('thinking:r1'), isTrue);

      controller.setExpanded('tool:t1', true);
      expect(controller.expandedIds, {'thinking:r1', 'tool:t1'});
      controller.setExpanded('tool:t1', false);
      expect(controller.isExpanded('tool:t1'), isFalse);

      controller.collapseAll();
      expect(controller.expandedIds, isEmpty);
    });

    test('showModelContextOnly / stickyScrollBottom 写入 state.ui 并通知', () {
      final controller = ChatViewController();
      addTearDown(controller.dispose);
      var notified = 0;
      controller.addListener(() => notified++);
      controller.setShowModelContextOnly(true);
      controller.setStickyScrollBottom(false);
      expect(controller.state.ui.showModelContextOnly, isTrue);
      expect(controller.state.ui.stickyScrollBottom, isFalse);
      expect(notified, 2);
      // 同值不重复通知。
      controller.setShowModelContextOnly(true);
      expect(notified, 2);
    });

    test('updateState 保留用户已展开状态，并在非运行态复位 userHalting', () {
      final controller = ChatViewController(
        initialState: ConversationState(
          agentStatus: 'running',
          turns: <ChatTurn>[
            makeTurn(
              status: 'running',
              outcome: null,
              items: <ChatItem>[reasoningItem(itemId: 'r1', status: 'running')],
            ),
          ],
        ),
      );
      addTearDown(controller.dispose);
      controller.toggleExpanded('thinking:r1');
      controller.setUserHalting(true);

      final updated = ConversationState(
        agentStatus: 'running',
        turns: <ChatTurn>[
          makeTurn(
            status: 'running',
            outcome: null,
            items: <ChatItem>[
              reasoningItem(itemId: 'r1', status: 'running', text: 'STREAMED'),
            ],
          ),
        ],
      );
      controller.updateState(updated);
      expect(controller.isExpanded('thinking:r1'), isTrue);
      expect(controller.state.ui.isExpanded('thinking:r1'), isTrue);
      expect(controller.userHalting, isTrue);

      controller.updateState(const ConversationState());
      expect(controller.userHalting, isFalse);
      expect(controller.isExpanded('thinking:r1'), isTrue);
    });

    test('stateStream 持续更新并在 dispose 后取消订阅', () async {
      final stream = StreamController<ConversationState>.broadcast();
      addTearDown(stream.close);
      final controller = ChatViewController(stateStream: stream.stream);
      final states = <ConversationState>[];
      controller.addListener(() => states.add(controller.state));
      stream.add(ConversationState(agentStatus: 'running'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.agentStatus, 'running');
      expect(states.length, 1);

      controller.dispose();
      controller.dispose();
      stream.add(const ConversationState(agentStatus: 'ended'));
      await Future<void>.delayed(Duration.zero);
      expect(states.length, 1);
      expect(controller.state.agentStatus, 'running');
    });
  });
}
