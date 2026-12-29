import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

void main() {
  group('deriveConversationStatus 优先级', () {
    test('默认空闲 idle', () {
      final status = deriveConversationStatus(const ConversationState());
      expect(status.phase, ConversationPhase.idle);
    });

    test('userHalting 最高优先级（压过审批等待）', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'interaction',
        <String, dynamic>{
          'interaction_id': 'int-1',
          'status': 'pending',
          'kind': 'approval',
          'request': <String, dynamic>{'tool_name': 'Bash', 'action': 'bash'},
        },
      );
      final status = deriveConversationStatus(state, userHalting: true);
      expect(status.phase, ConversationPhase.stopping);
      expect(status.isUserHalting, isTrue);
    });

    test('审批等待优先于普通 running 与 generating', () {
      final state =
          stateWithTurns(<Map<String, dynamic>>[
            turnJson(
              turnId: 't-1',
              ordinal: 0,
              status: 'running',
              outcome: null,
              items: <Map<String, dynamic>>[
                assistantMessageJson(
                  itemId: 'a-1',
                  status: 'running',
                  text: 'x',
                ),
              ],
            ),
          ]).copyWith(
            agentStatus: 'running',
            interactions: <String, Map<String, dynamic>>{
              'int-1': <String, dynamic>{
                'interaction_id': 'int-1',
                'status': 'pending',
                'kind': 'approval',
              },
              'int-2': <String, dynamic>{
                'interaction_id': 'int-2',
                'status': 'pending',
                'kind': 'question',
              },
            },
          );
      final status = deriveConversationStatus(state);
      expect(status.phase, ConversationPhase.awaitingApproval);
      expect(status.pendingInteractionCount, 2);
      expect(status.pendingInteractionKind, 'approval');
    });

    test('工具 stage=awaiting_approval 在无 interaction 记录时也等待审批', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            toolCallJson(
              itemId: 'tool-1',
              name: 'Bash',
              status: 'running',
              stage: 'awaiting_approval',
            ),
          ],
        ),
      ]);
      final status = deriveConversationStatus(state);
      expect(status.phase, ConversationPhase.awaitingApproval);
      expect(status.activeToolName, 'Bash');
      expect(status.pendingInteractionKind, 'approval');
    });

    test('compacting 优先于 generating', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            assistantMessageJson(itemId: 'a-1', status: 'running', text: 'x'),
          ],
        ),
      ]).copyWith(agentStatus: 'running', compacting: true);
      expect(
        deriveConversationStatus(state).phase,
        ConversationPhase.compacting,
      );
    });

    test('预约压缩在空闲时显示 scheduledCompaction', () {
      final state = const ConversationState(
        pendingCompaction: <String, dynamic>{'prompt_id': 'compact-1'},
      );
      expect(
        deriveConversationStatus(state).phase,
        ConversationPhase.scheduledCompaction,
      );
    });

    test('运行中思考/生成/工具阶段区分', () {
      final thinkingNoTurn = const ConversationState(agentStatus: 'running');
      expect(
        deriveConversationStatus(thinkingNoTurn).phase,
        ConversationPhase.thinking,
      );

      final reasoning = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            reasoningJson(itemId: 'r-1', status: 'running', text: 'hmm'),
          ],
        ),
      ]).copyWith(agentStatus: 'running');
      expect(
        deriveConversationStatus(reasoning).phase,
        ConversationPhase.thinking,
      );

      final generating = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            assistantMessageJson(itemId: 'a-1', status: 'running', text: 'x'),
          ],
        ),
      ]).copyWith(agentStatus: 'running');
      final generatingStatus = deriveConversationStatus(generating);
      expect(generatingStatus.phase, ConversationPhase.generating);
      expect(generatingStatus.turnId, 't-1');

      final toolRunning = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            toolCallJson(
              itemId: 'tool-1',
              name: 'Bash',
              status: 'running',
              stage: 'executing',
            ),
          ],
        ),
      ]).copyWith(agentStatus: 'running');
      final toolStatus = deriveConversationStatus(toolRunning);
      expect(toolStatus.phase, ConversationPhase.toolRunning);
      expect(toolStatus.activeToolName, 'Bash');
    });

    test('retrying 携带 attempt/maxAttempts/retryAtMs 并计算剩余秒数 clamp 到 0', () {
      final state =
          stateWithTurns(<Map<String, dynamic>>[
            turnJson(
              turnId: 't-1',
              ordinal: 0,
              status: 'running',
              outcome: null,
            ),
          ]).copyWith(
            agentStatus: 'running',
            retryInfo: const RetryInfo(
              attempt: 2,
              maxAttempts: 4,
              retryAtMs: 10000,
            ),
          );
      final before = deriveConversationStatus(state, nowMs: 4000);
      expect(before.phase, ConversationPhase.retrying);
      expect(before.retryAttempt, 2);
      expect(before.retryMaxAttempts, 4);
      expect(before.retryAtMs, 10000);
      expect(before.retryRemainingMs, 6000);
      expect(before.retryRemainingSeconds, 6);

      final atDeadline = deriveConversationStatus(state, nowMs: 10000);
      expect(atDeadline.retryRemainingMs, 0);
      expect(atDeadline.retryRemainingSeconds, 0);

      final past = deriveConversationStatus(state, nowMs: 25000);
      expect(past.retryRemainingMs, 0);
      expect(past.retryRemainingSeconds, 0);
      expect(past.retryRemainingSecondsAt(25000), 0);
      expect(past.retryRemainingSecondsAt(7500), 3);
    });

    test('失败轮次区分 failedRecoverable 与 failed', () {
      final recoverable = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          outcome: 'failed',
          error: const <String, dynamic>{
            'code': 'provider_timeout',
            'message': 'timeout',
            'retryable': true,
          },
        ),
      ]);
      expect(
        deriveConversationStatus(recoverable).phase,
        ConversationPhase.failedRecoverable,
      );

      final noError = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-1', ordinal: 0, outcome: 'failed'),
      ]);
      expect(
        deriveConversationStatus(noError).phase,
        ConversationPhase.failedRecoverable,
      );

      final nonRecoverable = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          outcome: 'failed',
          error: const <String, dynamic>{
            'code': 'auth',
            'message': '401',
            'retryable': false,
          },
        ),
      ]);
      expect(
        deriveConversationStatus(nonRecoverable).phase,
        ConversationPhase.failed,
      );

      final blocked = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          outcome: 'failed',
          endReason: 'blocked',
        ),
      ]);
      expect(deriveConversationStatus(blocked).phase, ConversationPhase.failed);
    });

    test('中断轮次显示 interrupted', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          outcome: 'interrupted',
          endReason: 'user_cancelled',
        ),
      ]);
      expect(
        deriveConversationStatus(state).phase,
        ConversationPhase.interrupted,
      );
    });

    test('后台任务运行时 backgroundRunning，主 agent running 时不抢占', () {
      final idleWithBackground = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-1', ordinal: 0, outcome: 'completed'),
      ]);
      final status = deriveConversationStatus(
        idleWithBackground,
        activeBackgroundTasks: 2,
      );
      expect(status.phase, ConversationPhase.backgroundRunning);
      expect(status.backgroundTaskCount, 2);

      final running = const ConversationState(agentStatus: 'running');
      expect(
        deriveConversationStatus(running, activeBackgroundTasks: 2).phase,
        ConversationPhase.thinking,
      );
    });

    test('已完成轮次且无后台任务为 idle；运行中带 pendingCompaction 仍显示活动阶段', () {
      final done = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-1', ordinal: 0, outcome: 'completed'),
      ]);
      expect(deriveConversationStatus(done).phase, ConversationPhase.idle);

      final runningWithPending =
          stateWithTurns(<Map<String, dynamic>>[
            turnJson(
              turnId: 't-1',
              ordinal: 0,
              status: 'running',
              outcome: null,
              items: <Map<String, dynamic>>[
                assistantMessageJson(
                  itemId: 'a-1',
                  status: 'running',
                  text: 'x',
                ),
              ],
            ),
          ]).copyWith(
            agentStatus: 'running',
            pendingCompaction: const <String, dynamic>{
              'prompt_id': 'compact-1',
            },
          );
      expect(
        deriveConversationStatus(runningWithPending).phase,
        ConversationPhase.generating,
      );
    });
  });
}
