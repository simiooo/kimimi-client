import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

void main() {
  const runningPromptId = '01mb8b663ycd27xaw3vq1v6fth';

  ConversationState stateWithRunningTurn() {
    var state = const ConversationState();
    state = ConversationReducer.applyUpstreamFrame(state, 'turn.started', {
      'turn': {'turn_id': 't_6d8cb14a54dc', 'ordinal': 1, 'status': 'running'},
    });
    state = ConversationReducer.applyUpstreamFrame(state, 'item.ended', {
      'turn_id': 't_6d8cb14a54dc',
      'item': {
        'type': 'user_message',
        'item_id': 'um_1',
        'status': 'completed',
        'text': '我希望我们来制作一个新的游戏，叫做蓝色车票。借鉴我们之前冒险岛的结构与技术栈。',
        'prompt_ids': [runningPromptId],
      },
    });
    return state;
  }

  group('队列快照过滤已启动/正式轮次的 prompt（上游 HTTP /prompts 拼接 inFlight 导致）', () {
    test('真实复现：HTTP queued 混入正在运行的 prompt 时不计入排队', () {
      var state = stateWithRunningTurn();
      // 先收到 WS queue 帧：真实排队为空。
      state = ConversationReducer.applyUpstreamFrame(state, 'queue', {
        'type': 'queue',
        'inputs': <Map<String, dynamic>>[],
      });
      expect(state.queue.queued, isEmpty);
      expect(state.formalPromptIds, contains(runningPromptId));

      // 随后 HTTP GET /prompts 水合（上游 queued = inbox.normal + pendingTurns）。
      state = ConversationReducer.applyUpstreamFrame(state, 'queue', {
        'active': {
          'prompt_id': runningPromptId,
          'status': 'running',
          'content': [
            {'type': 'text', 'text': '我希望我们来制作一个新的游戏'},
          ],
        },
        'queued': [
          {
            'prompt_id': runningPromptId,
            'status': 'running',
            'content': [
              {'type': 'text', 'text': '我希望我们来制作一个新的游戏'},
            ],
          },
        ],
      });

      expect(state.queue.queued, isEmpty);
      expect(state.queue.positionOf(runningPromptId), isNull);
      // 底部胶囊直接读 state.queue.queued.length，过滤后为 0 即不再显示。
      expect(state.queue.queued.length, 0);
    });

    test('HTTP queued 没有 status 字段但 promptId 已在正式 turn 中也过滤', () {
      final state = ConversationReducer.applyUpstreamFrame(
        stateWithRunningTurn(),
        'queue',
        {
          'queued': [
            {
              'prompt_id': runningPromptId,
              'content': [
                {'type': 'text', 'text': '我希望我们来制作一个新的游戏'},
              ],
            },
          ],
        },
      );
      expect(state.queue.queued, isEmpty);
    });

    test('真排队项保留且位置连续，乐观气泡 positionOf 按真实位置回填', () {
      var state = stateWithRunningTurn();
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'q-real',
          text: '下一条真实排队消息',
          createdAtMs: 100,
          deliveryState: OptimisticDeliveryState.submitted,
          acceptedAs: 'queue',
        ),
      );
      state = ConversationReducer.applyUpstreamFrame(state, 'queue', {
        'queued': [
          {
            'prompt_id': runningPromptId,
            'status': 'running',
            'content': [
              {'type': 'text', 'text': '正在执行的消息'},
            ],
          },
          {
            'prompt_id': 'q-real',
            'status': 'queued',
            'content': [
              {'type': 'text', 'text': '下一条真实排队消息'},
            ],
          },
        ],
      });

      expect(state.queue.queued.map((q) => q.promptId), ['q-real']);
      expect(state.queue.positionOf('q-real'), 1);
      final opt = state.optimistic.singleWhere((o) => o.promptId == 'q-real');
      expect(opt.queuePosition, 1);
    });

    test('QueueSnapshot.fromJson 剔除 active 项与 status=running 项', () {
      final snap = QueueSnapshot.fromJson({
        'active': {'prompt_id': 'p-active'},
        'queued': [
          {'prompt_id': 'p-active', 'content': []},
          {'prompt_id': 'p-steered', 'status': 'running', 'content': []},
          {'prompt_id': 'p-waiting', 'status': 'queued', 'content': []},
        ],
      });
      expect(snap.queued.map((q) => q.promptId), ['p-waiting']);
    });
  });
}
