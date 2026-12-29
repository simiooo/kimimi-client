import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

ConversationState _runningTurnState({
  List<Map<String, dynamic>> items = const <Map<String, dynamic>>[],
}) {
  return stateWithTurns(<Map<String, dynamic>>[
    turnJson(
      turnId: 't-1',
      ordinal: 0,
      status: 'running',
      outcome: null,
      items: items,
    ),
  ]);
}

void main() {
  group('乐观消息增删与去重', () {
    test('addOptimistic 同 promptId 替换不重复添加', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(
          promptId: 'p1',
          text: 'first',
          createdAtMs: 1000,
        ),
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'first edited',
          createdAtMs: 1001,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );
      expect(state.optimistic.length, 1);
      expect(state.optimistic.single.text, 'first edited');
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.sendingToGateway,
      );
    });

    test('addOptimistic 在 promptId 已 settled 时忽略', () {
      final base = _runningTurnState(
        items: <Map<String, dynamic>>[
          userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
        ],
      );
      final settled = ConversationReducer.applyUpstreamFrame(
        base,
        'item.started',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': userMessageJson(
            itemId: 'u-1',
            promptIds: const <String>['p1'],
          ),
        },
      );
      expect(settled.settledPromptIds, contains('p1'));

      final ignored = ConversationReducer.addOptimistic(
        settled,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'late optimistic',
          createdAtMs: 2000,
        ),
      );
      expect(ignored.optimistic, isEmpty);
      expect(identical(ignored, settled), isTrue);
    });

    test('removeOptimistic 删除指定项，缺失时无操作', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(promptId: 'p1', text: 'a', createdAtMs: 1),
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(promptId: 'p2', text: 'b', createdAtMs: 2),
      );
      final removed = ConversationReducer.removeOptimistic(state, 'p1');
      expect(removed.optimistic.single.promptId, 'p2');
      final noop = ConversationReducer.removeOptimistic(removed, 'ghost');
      expect(identical(noop, removed), isTrue);
    });

    test('markOptimisticSending 只迁移非终态 queued_local', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(promptId: 'p1', text: 'a', createdAtMs: 1),
      );
      state = ConversationReducer.markOptimisticSending(state, 'p1');
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.sendingToGateway,
      );

      var failed = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(
          promptId: 'p2',
          text: 'b',
          createdAtMs: 1,
          deliveryState: OptimisticDeliveryState.failed,
        ),
      );
      failed = ConversationReducer.markOptimisticSending(failed, 'p2');
      expect(
        failed.optimistic.single.deliveryState,
        OptimisticDeliveryState.failed,
      );
    });
  });

  group('applyCommitResult 状态机', () {
    ConversationState baseWithOptimistic() {
      return ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(
          promptId: 'p1',
          text: 'hello',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );
    }

    test('submitted == false 转为 withdrawn（绝不当作成功）', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'turn',
          submitted: false,
        ),
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.withdrawn,
      );
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.withdrawn);
      expect(entry.isTerminal, isTrue);
    });

    test('aborted == true 转为 withdrawn 并带撤回原因', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          aborted: true,
          errorMessage: 'intake aborted',
        ),
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.withdrawn,
      );
      expect(state.optimistic.single.errorMessage, 'intake aborted');
    });

    test('accepted_as queue 或 status queued 进入排队卡片态并带队位', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'p0', 'created_at': kIso},
            <String, dynamic>{'prompt_id': 'p1', 'created_at': kIso},
          ],
        },
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'hello',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );
      state = ConversationReducer.applyCommitResult(
        state,
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'queue',
          status: 'queued',
        ),
      );
      final message = state.optimistic.single;
      expect(message.deliveryState, OptimisticDeliveryState.submitted);
      expect(message.acceptedAs, 'queue');
      expect(message.queuePosition, 2);

      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.queued);
      expect(entry.queuePosition, 2);
      expect(entry.canSteer, isTrue);
      expect(entry.canWithdraw, isTrue);
    });

    test('status queued 但无 accepted_as 也按排队卡片处理', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(promptId: 'p1', status: 'queued'),
      );
      expect(state.optimistic.single.acceptedAs, 'queue');
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.submitted,
      );
    });

    test('accepted_as turn 进入跟踪态', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'turn',
          status: 'submitted',
          submitted: true,
          jobId: 'job-1',
        ),
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.submitted,
      );
      expect(state.optimistic.single.acceptedAs, 'turn');
      expect(state.optimistic.single.gatewayJobId, 'job-1');
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.submitted);
    });

    test('accepted_as steer 显示已发送引导徽标', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'steer',
          submitted: true,
        ),
      );
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.steer);
      expect(state.optimistic.single.acceptedAs, 'steer');
    });

    test('202 dispatching 保持投递中转圈', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          status: 'dispatching',
          jobId: 'j2',
        ),
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.dispatching,
      );
      expect(state.optimistic.single.gatewayJobId, 'j2');
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.dispatching);
    });

    test('status failed 转为 failed 并保留错误码与消息', () {
      final state = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          status: 'failed',
          errorCode: 42001,
          errorMessage: 'room locked',
        ),
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.failed,
      );
      expect(state.optimistic.single.errorCode, 42001);
      expect(state.optimistic.single.errorMessage, 'room locked');
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.failed);
      expect(entry.canRetry, isTrue);
      expect(entry.errorMessage, 'room locked');
    });

    test('找不到对应乐观气泡或无 accepted_as 的保守迁移', () {
      const empty = ConversationState();
      final noop = ConversationReducer.applyCommitResult(
        empty,
        'ghost',
        const PromptCommitAck(promptId: 'ghost', acceptedAs: 'turn'),
      );
      expect(identical(noop, empty), isTrue);

      final conservative = ConversationReducer.applyCommitResult(
        baseWithOptimistic(),
        'p1',
        const PromptCommitAck(promptId: 'p1'),
      );
      expect(
        conservative.optimistic.single.deliveryState,
        OptimisticDeliveryState.dispatching,
      );
    });
  });

  group('乱序去重核心场景（§20.3(D)）', () {
    test('场景①：乐观 → commit ack(queue) → queue 帧 → user_message 只留 1 条正式气泡', () {
      var state = _runningTurnState();
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'hello world',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );
      state = ConversationReducer.applyCommitResult(
        state,
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'queue',
          status: 'queued',
        ),
      );
      expect(
        projectTimeline(state).whereType<OptimisticBubbleEntry>().single.phase,
        OptimisticBubblePhase.queued,
      );

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{
              'prompt_id': 'p1',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'hello world'},
              ],
              'created_at': kIso,
            },
          ],
        },
      );
      expect(
        projectTimeline(state)
            .whereType<OptimisticBubbleEntry>()
            .single
            .queuePosition,
        1,
      );

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.started',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': userMessageJson(
            itemId: 'u-1',
            promptIds: const <String>['p1'],
            text: 'hello world',
          ),
        },
      );
      expect(state.optimistic, isEmpty);
      expect(state.settledPromptIds, contains('p1'));
      final entries = projectTimeline(state);
      final userBubbles = entries.whereType<TurnMessageEntry>().where(
        (e) => e.isUser,
      );
      expect(userBubbles.length, 1);
      expect(userBubbles.single.itemId, 'u-1');
      expect(entries.whereType<OptimisticBubbleEntry>(), isEmpty);
    });

    test('场景②：WS user_message 先到 → 迟到 HTTP commit ack 绝不复活乐观气泡', () {
      var state = _runningTurnState();
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.started',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': userMessageJson(
            itemId: 'u-1',
            promptIds: const <String>['p1'],
            text: 'hello world',
          ),
        },
      );
      expect(state.settledPromptIds, contains('p1'));

      final afterAck = ConversationReducer.applyCommitResult(
        state,
        'p1',
        const PromptCommitAck(
          promptId: 'p1',
          acceptedAs: 'turn',
          submitted: true,
        ),
      );
      expect(identical(afterAck, state), isTrue);
      expect(afterAck.optimistic, isEmpty);

      final afterLocalAdd = ConversationReducer.addOptimistic(
        afterAck,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'hello world',
          createdAtMs: 5000,
        ),
      );
      expect(afterLocalAdd.optimistic, isEmpty);

      final entries = projectTimeline(afterLocalAdd);
      expect(entries.whereType<TurnMessageEntry>().length, 1);
      expect(entries.whereType<OptimisticBubbleEntry>(), isEmpty);
    });

    test('场景③：60 秒对账只命中非终态，终态 submitted 不命中', () {
      var state = const ConversationState();
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'non-terminal',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p2',
          text: 'terminal submitted',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.submitted,
          acceptedAs: 'turn',
        ),
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p3',
          text: 'terminal failed',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.failed,
        ),
      );
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p4',
          text: 'recently updated',
          createdAtMs: 1000,
          updatedAtMs: 50000,
          deliveryState: OptimisticDeliveryState.sendingToGateway,
        ),
      );

      expect(ConversationReducer.shouldReconcilePrompts(state, 60999), isEmpty);
      final hits = ConversationReducer.shouldReconcilePrompts(state, 61000);
      expect(hits.map((m) => m.promptId), <String>['p1']);

      final marked = ConversationReducer.markOptimisticReconcileRequested(
        state,
        'p1',
        nowMs: 61000,
      );
      expect(marked.optimistic.first.reconcileAttempts, 1);
      expect(marked.optimistic.first.lastReconcileAtMs, 61000);
      expect(
        ConversationReducer.shouldReconcilePrompts(marked, 61000),
        isEmpty,
      );
      expect(
        ConversationReducer.shouldReconcilePrompts(
          marked,
          120999,
        ).where((m) => m.promptId == 'p1'),
        isEmpty,
      );
      expect(
        ConversationReducer.shouldReconcilePrompts(
          marked,
          121000,
        ).map((m) => m.promptId),
        contains('p1'),
      );
    });
  });

  group('乐观状态迁移辅助', () {
    test('markOptimisticLateDelivered 标记取消前已送达并展示', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(
          promptId: 'p1',
          text: 'late',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.withdrawn,
        ),
      );
      state = ConversationReducer.markOptimisticLateDelivered(state, 'p1');
      final message = state.optimistic.single;
      expect(message.lateDelivered, isTrue);
      expect(message.deliveryState, OptimisticDeliveryState.submitted);
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.lateDelivered);
      expect(entry.lateDelivered, isTrue);
    });

    test('markOptimisticFailed 展示失败与重试入口', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(promptId: 'p1', text: 'x', createdAtMs: 1),
      );
      state = ConversationReducer.markOptimisticFailed(
        state,
        'p1',
        errorMessage: 'network down',
        errorCode: 50001,
      );
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.failed);
      expect(entry.errorMessage, 'network down');
      expect(entry.errorCode, 50001);
      expect(entry.canRetry, isTrue);
    });

    test('markOptimisticWithdrawn 支持已撤回与已停止两种标签', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(promptId: 'p1', text: 'x', createdAtMs: 1),
      );
      final withdrawn = ConversationReducer.markOptimisticWithdrawn(
        state,
        'p1',
        reason: 'removed',
      );
      expect(
        withdrawn.optimistic.single.deliveryState,
        OptimisticDeliveryState.withdrawn,
      );
      expect(
        projectTimeline(withdrawn)
            .whereType<OptimisticBubbleEntry>()
            .single
            .phase,
        OptimisticBubblePhase.withdrawn,
      );

      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(promptId: 'p2', text: 'y', createdAtMs: 1),
      );
      final stopped = ConversationReducer.markOptimisticWithdrawn(
        state,
        'p2',
        stopped: true,
      );
      final entry = projectTimeline(stopped)
          .whereType<OptimisticBubbleEntry>()
          .firstWhere((e) => e.promptId == 'p2');
      expect(entry.phase, OptimisticBubblePhase.stopped);
    });

    test('markOptimisticExpiredToDraft 展示转回草稿态', () {
      var state = ConversationReducer.addOptimistic(
        const ConversationState(),
        const OptimisticMessage(promptId: 'p1', text: 'x', createdAtMs: 1),
      );
      state = ConversationReducer.markOptimisticExpiredToDraft(state, 'p1');
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.expiredToDraft,
      );
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.expiredToDraft);
      expect(entry.canRetry, isTrue);
    });

    test('OptimisticDeliveryState.fromWire 可逆解析', () {
      expect(
        OptimisticDeliveryState.fromWire('queued_local'),
        OptimisticDeliveryState.queuedLocal,
      );
      expect(
        OptimisticDeliveryState.fromWire('expired_to_draft'),
        OptimisticDeliveryState.expiredToDraft,
      );
      expect(OptimisticDeliveryState.fromWire('bogus'), isNull);
      expect(
        OptimisticDeliveryState.sendingToGateway.wireValue,
        'sending_to_gateway',
      );
    });
  });
}
