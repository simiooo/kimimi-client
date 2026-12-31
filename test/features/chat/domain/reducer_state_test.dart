import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

void main() {
  group('queue 帧', () {
    test('更新队列快照并回填排队乐观气泡的 queuePosition', () {
      var state = const ConversationState();
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'queued msg',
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
      expect(state.optimistic.single.acceptedAs, 'queue');
      expect(state.optimistic.single.queuePosition, isNull);

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'type': 'queue',
          'session_id': 's1',
          'agent_id': 'main',
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{
              'prompt_id': 'p0',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'first'},
              ],
              'created_at': kIso,
            },
            <String, dynamic>{
              'prompt_id': 'p1',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'queued msg'},
              ],
              'created_at': kIso,
            },
          ],
        },
      );
      expect(state.queue.queued.length, 2);
      expect(state.optimistic.single.queuePosition, 2);
    });

    test('canceled_prompt_ids 将未进正式 turn 的乐观气泡收敛为 withdrawn', () {
      var state = const ConversationState();
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'p1',
          text: 'queued msg',
          createdAtMs: 1000,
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
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[],
          'canceled_prompt_ids': <String>['p1'],
        },
      );
      expect(
        state.optimistic.single.deliveryState,
        OptimisticDeliveryState.withdrawn,
      );
      expect(state.optimistic.single.queuePosition, isNull);
      final entry = projectTimeline(state)
          .whereType<OptimisticBubbleEntry>()
          .single;
      expect(entry.phase, OptimisticBubblePhase.withdrawn);
    });

    test('queue 帧不会误删或改动正式 turn 气泡', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          promptIds: const <String>['p1'],
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[],
          'canceled_prompt_ids': <String>['p1'],
        },
      );
      expect(state.turns.single.items.length, 1);
      expect(state.settledPromptIds, contains('p1'));
      final entries = projectTimeline(state);
      expect(entries.length, 1);
      expect(entries.single, isA<TurnMessageEntry>());
    });
  });

  group('agent 帧', () {
    test('解析 upstream agentStateSchema 全字段', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'agent',
        <String, dynamic>{
          'type': 'agent',
          'session_id': 's1',
          'agent_id': 'main',
          'event_created_at': kIso,
          'status': 'running',
          'compacting': true,
          'pending_compaction': <String, dynamic>{
            'prompt_id': 'compact-1',
            'instruction': 'keep plans',
          },
          'model': 'k2.5',
          'thinking': 'high',
          'permission_mode': 'auto',
          'plan_mode': true,
          'swarm_mode': true,
          'tower_mode': false,
          'profile_revision': 7,
        },
      );
      expect(state.agentStatus, 'running');
      expect(state.compacting, isTrue);
      expect(state.pendingCompaction?['prompt_id'], 'compact-1');
      expect(state.pendingCompaction?['instruction'], 'keep plans');
      expect(state.model, 'k2.5');
      expect(state.thinking, 'high');
      expect(state.permissionMode, 'auto');
      expect(state.planMode, isTrue);
      expect(state.swarmMode, isTrue);
      expect(state.towerMode, isFalse);
      expect(state.profileRevision, 7);
    });

    test('agent 帧更新状态：省略 model/thinking/permission 保留，pending 字段省略即清空', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'agent',
        <String, dynamic>{
          'status': 'running',
          'compacting': true,
          'pending_compaction': <String, dynamic>{'prompt_id': 'c1'},
          'model': 'k2.5',
          'thinking': 'low',
          'permission_mode': 'yolo',
          'plan_mode': true,
          'swarm_mode': true,
          'profile_revision': 2,
        },
      );
      state = state.copyWith(
        retryInfo: const RetryInfo(attempt: 1, maxAttempts: 3),
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'agent',
        <String, dynamic>{
          'status': 'idle',
          'compacting': false,
          'plan_mode': false,
          'swarm_mode': false,
        },
      );
      expect(state.agentStatus, 'idle');
      expect(state.compacting, isFalse);
      expect(state.pendingCompaction, isNull);
      expect(state.model, 'k2.5');
      expect(state.thinking, 'low');
      expect(state.permissionMode, 'yolo');
      expect(state.planMode, isFalse);
      expect(state.swarmMode, isFalse);
      expect(state.profileRevision, isNull);
      expect(state.retryInfo, isNull);
    });
  });

  group('context 帧', () {
    test('更新 context_tokens / max_context_tokens', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'context',
        <String, dynamic>{
          'type': 'context',
          'session_id': 's1',
          'agent_id': 'main',
          'context_tokens': 45200,
          'max_context_tokens': 200000,
        },
      );
      expect(state.contextTokens, 45200);
      expect(state.maxContextTokens, 200000);
    });

    test('可选 max_context_tokens 缺失时保留旧值', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'context',
        <String, dynamic>{'context_tokens': 1000, 'max_context_tokens': 200000},
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'context',
        <String, dynamic>{'context_tokens': 2000},
      );
      expect(state.contextTokens, 2000);
      expect(state.maxContextTokens, 200000);
    });
  });

  group('interaction 帧', () {
    test('pending approval upsert 并从中统计 pendingInteractionCount', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'interaction',
        <String, dynamic>{
          'type': 'interaction',
          'session_id': 's1',
          'agent_id': 'main',
          'event_created_at': kIso,
          'interaction_id': 'int-1',
          'status': 'pending',
          'kind': 'approval',
          'tool_call_id': 'tool-1',
          'request': <String, dynamic>{
            'tool_name': 'Bash',
            'action': 'bash',
            'expires_at': '2026-12-29T10:05:00.000Z',
          },
        },
      );
      expect(state.pendingInteractionCount, 1);
      expect(state.interactions['int-1']?['kind'], 'approval');
      expect(state.interactions['int-1']?['tool_call_id'], 'tool-1');

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'interaction',
        <String, dynamic>{
          'interaction_id': 'int-2',
          'status': 'pending',
          'kind': 'question',
          'request': <String, dynamic>{
            'questions': <Map<String, dynamic>>[
              <String, dynamic>{
                'question': 'Continue?',
                'options': <Map<String, dynamic>>[],
              },
            ],
          },
        },
      );
      expect(state.pendingInteractionCount, 2);
      expect(state.interactions['int-2']?['kind'], 'question');
    });

    test('interaction ended 移除终态交互', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'interaction',
        <String, dynamic>{
          'interaction_id': 'int-1',
          'status': 'pending',
          'kind': 'approval',
          'request': <String, dynamic>{'tool_name': 'Bash', 'action': 'bash'},
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'interaction',
        <String, dynamic>{
          'interaction_id': 'int-1',
          'status': 'ended',
          'kind': 'approval',
          'outcome': 'approved',
          'ended_at': kIso,
        },
      );
      expect(state.pendingInteractionCount, 0);
      expect(state.interactions, isEmpty);

      final noop = ConversationReducer.applyUpstreamFrame(
        state,
        'interaction',
        <String, dynamic>{'interaction_id': 'ghost', 'status': 'ended'},
      );
      expect(identical(noop, state), isTrue);
    });

    test('同一 interaction_id 重复 pending 帧幂等不新增计数', () {
      final frame = <String, dynamic>{
        'interaction_id': 'int-1',
        'status': 'pending',
        'kind': 'question',
        'request': <String, dynamic>{
          'questions': <Map<String, dynamic>>[
            <String, dynamic>{'question': 'Q?'},
          ],
        },
      };
      final once = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'interaction',
        frame,
      );
      final twice = ConversationReducer.applyUpstreamFrame(
        once,
        'interaction',
        frame,
      );
      expect(twice.pendingInteractionCount, 1);
    });
  });

  group('goal / todo 帧', () {
    test('goal 帧缓存与清除', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'goal',
        <String, dynamic>{
          'type': 'goal',
          'session_id': 's1',
          'agent_id': 'main',
          'goal': <String, dynamic>{
            'objective': 'Ship FL-R1',
            'status': 'active',
            'completion_criterion': 'tests pass',
            'turns_used': 2,
            'tokens_used': 12000,
            'wall_clock_ms': 60000,
          },
        },
      );
      expect(state.goal?['objective'], 'Ship FL-R1');
      expect(state.goal?['status'], 'active');

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'goal',
        <String, dynamic>{'type': 'goal', 'session_id': 's1'},
      );
      expect(state.goal, isNull);
    });

    test('todo 帧整体替换列表', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'todo',
        <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'title': 'Read code', 'status': 'done'},
            <String, dynamic>{'title': 'Write tests', 'status': 'in_progress'},
          ],
        },
      );
      expect(state.todos.length, 2);
      expect(state.todos[1]['status'], 'in_progress');

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'todo',
        <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'title': 'Finished all', 'status': 'done'},
          ],
        },
      );
      expect(state.todos.length, 1);
      expect(state.todos.single['title'], 'Finished all');
    });
  });

  group('notice 帧与 tickExpiry', () {
    test('notice 帧缓存并可提取扁平 retry 倒计时', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'notice',
        <String, dynamic>{
          'type': 'notice',
          'session_id': 's1',
          'agent_id': 'main',
          'event_created_at': kIso,
          'level': 'warning',
          'title': '模型请求失败，正在重试',
          'detail': 'provider timeout',
          'code': 'model.retry',
          'retry_at_ms': 1767002405000,
          'retry_at': '2026-12-29T10:00:05.000Z',
          'attempt': 1,
          'max_attempts': 3,
          'delay_ms': 5000,
        },
      );
      expect(state.lastNotice?['title'], '模型请求失败，正在重试');
      expect(state.lastNotice?['level'], 'warning');
      expect(state.retryInfo?.attempt, 1);
      expect(state.retryInfo?.maxAttempts, 3);
      expect(state.retryInfo?.retryAtMs, 1767002405000);
    });

    test('notice 嵌套 retry 对象可解析', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'notice',
        <String, dynamic>{
          'event_created_at': kIso,
          'level': 'warning',
          'title': 'retrying',
          'retry': <String, dynamic>{
            'attempt': 2,
            'next_attempt': 3,
            'max_attempts': 5,
            'delay_ms': 4000,
          },
        },
      );
      final base = DateTime.parse(kIso).millisecondsSinceEpoch;
      expect(state.retryInfo?.attempt, 2);
      expect(state.retryInfo?.maxAttempts, 5);
      expect(state.retryInfo?.retryAtMs, base + 4000);
    });

    test('非 retry notice 不清除已有 retryInfo', () {
      var state = const ConversationState(
        retryInfo: RetryInfo(attempt: 1, maxAttempts: 3, retryAtMs: 5000),
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'notice',
        <String, dynamic>{
          'level': 'info',
          'title': 'Temporary warning',
          'code': 'model.not_configured',
        },
      );
      expect(state.retryInfo?.attempt, 1);
      expect(state.lastNotice?['code'], 'model.not_configured');
    });

    test('tickExpiry 到达过期时间后清除 lastNotice', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'notice',
        <String, dynamic>{
          'level': 'warning',
          'title': 'stale warning',
          'expires_at_ms': 10000,
        },
      );
      final before = ConversationReducer.tickExpiry(state, 9999);
      expect(before.lastNotice, isNotNull);
      final after = ConversationReducer.tickExpiry(state, 10000);
      expect(after.lastNotice, isNull);
    });

    test('无过期时间的 notice 不被 tickExpiry 清除', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'notice',
        <String, dynamic>{'level': 'error', 'title': 'persistent'},
      );
      final after = ConversationReducer.tickExpiry(state, 999999999);
      expect(identical(after, state), isTrue);
    });
  });

  group('agent 部分状态帧保留配置', () {
    test('缺字段或空字符串的 agent 帧不清掉模型、思考、权限与模式', () {
      var state = const ConversationState();
      state = ConversationReducer.applyUpstreamFrame(state, 'agent', {
        'status': 'idle',
        'model': 'k3.2-flash',
        'thinking': 'high',
        'permission_mode': 'auto',
        'plan_mode': true,
        'swarm_mode': true,
      });
      expect(state.model, 'k3.2-flash');
      expect(state.thinking, 'high');
      expect(state.permissionMode, 'auto');
      expect(state.planMode, isTrue);

      state = ConversationReducer.applyUpstreamFrame(state, 'agent', {
        'status': 'running',
        'model': null,
        'thinking': '',
      });
      expect(state.agentStatus, 'running');
      expect(state.model, 'k3.2-flash');
      expect(state.thinking, 'high');
      expect(state.permissionMode, 'auto');
      expect(state.planMode, isTrue);
      expect(state.swarmMode, isTrue);

      state = ConversationReducer.applyUpstreamFrame(state, 'agent', {
        'model': 'k3.1-pro',
        'thinking': 'max',
        'permission_mode': 'manual',
        'plan_mode': false,
      });
      expect(state.model, 'k3.1-pro');
      expect(state.thinking, 'max');
      expect(state.permissionMode, 'manual');
      expect(state.planMode, isFalse);
    });
  });
}
