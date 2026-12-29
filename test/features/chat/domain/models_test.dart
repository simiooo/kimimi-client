import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

void main() {
  group('ChatTurn / models', () {
    test('ChatTurn parses upstream conversationTurnSchema fields', () {
      final raw = turnJson(
        turnId: 'turn-42',
        ordinal: 7,
        kind: 'agent',
        status: 'ended',
        outcome: 'completed',
        endReason: 'max_steps',
        turnNumber: 12,
        promptIds: const <String>['p1', 'p2'],
        endedAt: '2026-12-29T10:00:14.000Z',
        durationMs: 14000,
        error: const <String, dynamic>{
          'code': 'provider_error',
          'message': 'boom',
          'retryable': true,
        },
        steps: const <Map<String, dynamic>>[
          <String, dynamic>{
            'index': 1,
            'outcome': 'completed',
            'started_at': kIso,
          },
        ],
        items: <Map<String, dynamic>>[userMessageJson()],
      );
      final turn = ChatTurn.fromJson(raw);

      expect(turn.turnId, 'turn-42');
      expect(turn.ordinal, 7);
      expect(turn.kind, 'agent');
      expect(turn.status, 'ended');
      expect(turn.outcome, 'completed');
      expect(turn.endReason, 'max_steps');
      expect(turn.turnNumber, 12);
      expect(turn.promptIds, <String>['p1', 'p2']);
      expect(turn.startedAt, kIso);
      expect(turn.endedAt, '2026-12-29T10:00:14.000Z');
      expect(turn.durationMs, 14000);
      expect(turn.error?['code'], 'provider_error');
      expect(turn.steps.single['index'], 1);
      expect(turn.items.single, isA<UserMessageItem>());
      expect(turn.items.single.itemId, 'item-u1');
      expect(turn.isEnded, isTrue);
      expect(turn.isCompleted, isTrue);
    });

    test('ChatTurn toJson round-trips core fields', () {
      final turn = ChatTurn.fromJson(
        turnJson(
          turnId: 'turn-9',
          ordinal: 3,
          turnNumber: 9,
          promptIds: const <String>['pid-9'],
          items: <Map<String, dynamic>>[
            userMessageJson(promptIds: const <String>['pid-9']),
            assistantMessageJson(status: 'ended', text: 'Done'),
          ],
        ),
      );
      final encoded = turn.toJson();
      final decoded = ChatTurn.fromJson(encoded);
      expect(encoded['turn_id'], 'turn-9');
      expect(encoded['turn_number'], 9);
      expect(encoded['prompt_ids'], <String>['pid-9']);
      expect(decoded.ordinal, 3);
      expect(decoded.items.length, 2);
      expect((decoded.items[1] as AssistantMessageItem).text, 'Done');
    });

    test('ChatTurn missing turn_id falls back deterministically', () {
      final missing = ChatTurn.fromJson(<String, dynamic>{
        'ordinal': 5,
        'status': 'ended',
      });
      expect(missing.turnId, 'turn-5');

      final alias = ChatTurn.fromJson(<String, dynamic>{
        'id': 'turn-alias',
        'ordinal': 6,
      });
      expect(alias.turnId, 'turn-alias');
    });

    test('ChatItem.fromJson dispatches all upstream item types', () {
      expect(ChatItem.fromJson(userMessageJson()), isA<UserMessageItem>());
      expect(
        ChatItem.fromJson(assistantMessageJson()),
        isA<AssistantMessageItem>(),
      );
      expect(ChatItem.fromJson(reasoningJson()), isA<ReasoningItem>());
      expect(ChatItem.fromJson(toolCallJson()), isA<ToolCallItem>());
      expect(
        ChatItem.fromJson(<String, dynamic>{
          'type': 'notification',
          'item_id': 'n1',
          'status': 'ended',
          'notification_id': 'notif-1',
          'title': 'Task finished',
          'body': 'background task done',
          'severity': 'info',
          'notification_type': 'task',
          'source': <String, dynamic>{'kind': 'tool', 'id': 't1'},
        }),
        isA<NotificationItem>(),
      );
      expect(ChatItem.fromJson(compactionSystemJson()), isA<SystemItem>());
      expect(
        ChatItem.fromJson(<String, dynamic>{
          'type': 'system',
          'kind': 'fork_boundary',
          'item_id': 'sys-fork',
          'status': 'ended',
          'source': 'btw',
          'forked_from': <String, dynamic>{'agent_id': 'main'},
        }),
        isA<SystemItem>(),
      );
      expect(
        ChatItem.fromJson(<String, dynamic>{
          'type': 'model_context',
          'item_id': 'mc1',
          'status': 'ended',
          'source': 'reminder',
          'name': 'goal',
          'text': 'reminder body',
        }),
        isA<ModelContextItem>(),
      );
    });

    test('unknown item type keeps full raw JSON in UnknownItem', () {
      final raw = <String, dynamic>{
        'type': 'future_widget',
        'item_id': 'x-1',
        'status': 'ended',
        'created_at': kIso,
        'payload': <String, dynamic>{
          'nested': <int>[1, 2, 3],
        },
        'flag': true,
      };
      final item = ChatItem.fromJson(raw);
      expect(item, isA<UnknownItem>());
      expect(item.type, 'future_widget');
      expect(item.itemId, 'x-1');
      final encoded = item.toJson();
      expect(encoded['payload']['nested'], <int>[1, 2, 3]);
      expect(encoded['flag'], isTrue);
    });

    test('SystemItem compaction parses top-level upstream fields', () {
      final item = SystemItem.fromJson(
        compactionSystemJson(
          itemId: 'cmp-1',
          trigger: 'manual',
          instruction: 'keep file paths',
          tokensBefore: 180000,
          tokensAfter: 32000,
          compactedCount: 12,
          summary: 'Earlier work summary',
          error: const <String, dynamic>{'code': 'e', 'message': 'm'},
        ),
      );
      expect(item.isCompaction, isTrue);
      expect(item.kind, 'compaction');
      expect(item.trigger, 'manual');
      expect(item.instruction, 'keep file paths');
      expect(item.tokensBefore, 180000);
      expect(item.tokensAfter, 32000);
      expect(item.compactedCount, 12);
      expect(item.summary, 'Earlier work summary');
      expect(item.error?['code'], 'e');
    });

    test('SystemItem compaction also tolerates nested compaction object', () {
      final item = SystemItem.fromJson(<String, dynamic>{
        'type': 'system',
        'kind': 'compaction',
        'item_id': 'cmp-2',
        'status': 'ended',
        'compaction': <String, dynamic>{
          'trigger': 'auto',
          'summary': 'nested summary',
          'tokens_before': 90000,
          'tokens_after': 10000,
        },
      });
      expect(item.summary, 'nested summary');
      expect(item.tokensBefore, 90000);
      expect(item.tokensAfter, 10000);
      expect(item.trigger, 'auto');
    });

    test('ToolCallItem exposes callId/toolCallId aliases and duration', () {
      final item = ToolCallItem.fromJson(
        toolCallJson(
          itemId: 'call-1',
          name: 'Bash',
          stage: 'executing',
          fields: <String, dynamic>{'task_id': 'task-9'},
          startedAt: '2026-12-29T10:00:00.000Z',
          endedAt: '2026-12-29T10:00:14.000Z',
        ),
      );
      expect(item.callId, 'call-1');
      expect(item.toolCallId, 'call-1');
      expect(item.effectiveTaskId, 'task-9');
      expect(item.durationMs, 14000);
      expect(item.isExecuting, isTrue);
      expect(item.isError, isFalse);
    });

    test('ToolCallItem prefers fields duration_ms over timestamps', () {
      final item = ToolCallItem.fromJson(
        toolCallJson(
          fields: <String, dynamic>{'duration_ms': 2500},
          endedAt: '2026-12-29T10:01:00.000Z',
        ),
      );
      expect(item.durationMs, 2500);
    });

    test('immutability: parsed lists and maps are unmodifiable', () {
      final item = UserMessageItem.fromJson(
        userMessageJson(
          promptIds: const <String>['p1'],
          metadata: const <String, dynamic>{
            'gateway_event': 'recovery_feedback',
            'nested': <String, dynamic>{'k': 'v'},
          },
        ),
      );
      expect(() => item.promptIds.add('p2'), throwsUnsupportedError);
      expect(() => item.metadata!['x'] = 1, throwsUnsupportedError);
      expect(
        () => (item.metadata!['nested'] as Map<String, dynamic>)['k'] = 'w',
        throwsUnsupportedError,
      );
      final turn = ChatTurn.fromJson(
        turnJson(items: <Map<String, dynamic>>[userMessageJson()]),
      );
      expect(() => turn.items.add(item), throwsUnsupportedError);
    });

    test('UserMessageItem.isRecoveryFeedback requires gateway_event', () {
      final recovery = UserMessageItem.fromJson(
        userMessageJson(
          metadata: const <String, dynamic>{
            'gateway_event': 'recovery_feedback',
          },
        ),
      );
      expect(recovery.isRecoveryFeedback, isTrue);

      final normal = UserMessageItem.fromJson(
        userMessageJson(
          metadata: const <String, dynamic>{'gateway_event': 'other'},
        ),
      );
      expect(normal.isRecoveryFeedback, isFalse);
      expect(recovery.originKind, 'user');
    });

    test('UserMessageItem parses steer placement and skill origin', () {
      final item = UserMessageItem.fromJson(
        userMessageJson(
          placement: 'steer',
          origin: const <String, dynamic>{
            'kind': 'skill',
            'name': 'review',
            'args': '--strict',
          },
          skills: const <Map<String, dynamic>>[
            <String, dynamic>{'name': 'review', 'args': '--strict'},
          ],
        ),
      );
      expect(item.isSteer, isTrue);
      expect(item.originKind, 'skill');
      expect(item.skills.single['name'], 'review');
    });

    test('safe parsing tolerates wrong types and missing fields', () {
      final item = ChatItem.fromJson(<String, dynamic>{
        'type': 'assistant_message',
        'item_id': 123,
        'status': 42,
        'text': null,
        'created_at': '',
      });
      expect(item, isA<AssistantMessageItem>());
      expect(item.itemId, '');
      expect(item.status, 'ended');
      expect((item as AssistantMessageItem).text, '');

      final tool = ToolCallItem.fromJson(<String, dynamic>{
        'type': 'tool_call',
        'item_id': 't',
        'status': 'running',
        'name': null,
        'output': 7,
        'agent_refs': 'not-a-list',
        'fields': 'not-a-map',
      });
      expect(tool.name, '');
      expect(tool.output, '');
      expect(tool.agentRefs, isEmpty);
      expect(tool.fields, isNull);
    });

    test('item toJson round-trips through fromJson without losing data', () {
      final items = <ChatItem>[
        ChatItem.fromJson(
          userMessageJson(metadata: const <String, dynamic>{'trace': 'abc'}),
        ),
        ChatItem.fromJson(assistantMessageJson(text: 'hi')),
        ChatItem.fromJson(reasoningJson(text: 'think', durationMs: 1200)),
        ChatItem.fromJson(
          toolCallJson(
            name: 'Read',
            stage: 'executing',
            input: const <String, dynamic>{'file_path': 'lib/main.dart'},
            output: 'file content',
            display: const <String, dynamic>{'kind': 'plan_review'},
          ),
        ),
        ChatItem.fromJson(compactionSystemJson()),
      ];
      for (final item in items) {
        final reparsed = ChatItem.fromJson(item.toJson());
        expect(reparsed.type, item.type);
        expect(reparsed.itemId, item.itemId);
        expect(reparsed.status, item.status);
      }
    });

    test('RetryInfo parses upstream RetryState and derives retryAtMs', () {
      final retry = RetryInfo.fromJson(<String, dynamic>{
        'attempt': 2,
        'next_attempt': 3,
        'max_attempts': 5,
        'delay_ms': 5000,
        'error': <String, dynamic>{
          'name': 'APIStatusError',
          'message': 'HTTP 503 upstream overloaded',
          'status_code': 503,
        },
      }, eventCreatedAt: '2026-12-29T10:00:00.000Z');
      final base = DateTime.parse('2026-12-29T10:00:00.000Z')
          .millisecondsSinceEpoch;
      expect(retry.attempt, 2);
      expect(retry.nextAttempt, 3);
      expect(retry.maxAttempts, 5);
      expect(retry.delayMs, 5000);
      expect(retry.retryAtMs, base + 5000);
      expect(retry.statusCode, 503);
      expect(retry.reason, 'HTTP 503 upstream overloaded');
      expect(retry.errorName, 'APIStatusError');
    });

    test('RetryInfo parses flat notice retry fields', () {
      final retry = RetryInfo.fromJson(<String, dynamic>{
        'attempt': 1,
        'max_attempts': 3,
        'retry_at_ms': 1767002405000,
        'reason': 'rate limited',
      });
      expect(retry.attempt, 1);
      expect(retry.maxAttempts, 3);
      expect(retry.retryAtMs, 1767002405000);
      expect(retry.reason, 'rate limited');
    });

    test('QueueSnapshot parses upstream queue frame inputs/canceled ids', () {
      final snapshot = QueueSnapshot.fromJson(<String, dynamic>{
        'type': 'queue',
        'session_id': 's1',
        'agent_id': 'main',
        'inputs': <Map<String, dynamic>>[
          <String, dynamic>{
            'prompt_id': 'p1',
            'content': <Map<String, dynamic>>[
              <String, dynamic>{'type': 'text', 'text': 'first line'},
              <String, dynamic>{'type': 'text', 'text': 'second line'},
            ],
            'skills': <Map<String, dynamic>>[
              <String, dynamic>{'name': 'review'},
            ],
            'created_at': kIso,
            'steer': 'checking',
          },
          <String, dynamic>{
            'prompt_id': 'p2',
            'user_message_id': 'um-2',
            'content': <Map<String, dynamic>>[
              <String, dynamic>{'type': 'text', 'text': 'queued two'},
            ],
            'created_at': kIso,
            'steer': 'refused',
          },
        ],
        'canceled_prompt_ids': <String>['p0'],
      });
      expect(snapshot.queued.length, 2);
      final first = snapshot.queued.first;
      expect(first.promptId, 'p1');
      expect(first.textPreview, 'first line\nsecond line');
      expect(first.skills.single['name'], 'review');
      expect(first.steer, 'checking');
      expect(first.createdAtMs, DateTime.parse(kIso).millisecondsSinceEpoch);
      expect(snapshot.queued[1].steer, 'refused');
      expect(snapshot.queued[1].userMessageId, 'um-2');
      expect(snapshot.positionOf('p1'), 1);
      expect(snapshot.positionOf('p2'), 2);
      expect(snapshot.positionOf('missing'), isNull);
      expect(snapshot.canceledPromptIds, contains('p0'));
    });

    test(
      'QueueSnapshot locks primary key inputs over REST queued fallback',
      () {
        final snapshot = QueueSnapshot.fromJson(<String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'from-inputs', 'created_at': kIso},
          ],
          'queued': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'from-queued', 'created_at': kIso},
          ],
        });
        expect(snapshot.queued.single.promptId, 'from-inputs');

        final restShape = QueueSnapshot.fromJson(<String, dynamic>{
          'queued': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'rest-item', 'created_at': kIso},
          ],
        });
        expect(restShape.queued.single.promptId, 'rest-item');
      },
    );

    test('PromptCommitAck parses upstream ack shape', () {
      final ack = PromptCommitAck.fromJson(<String, dynamic>{
        'prompt_id': 'p1',
        'accepted_as': 'queue',
        'status': 'queued',
        'submitted': true,
        'aborted': false,
        'job_id': 'job-7',
      });
      expect(ack.promptId, 'p1');
      expect(ack.acceptedAs, 'queue');
      expect(ack.status, 'queued');
      expect(ack.submitted, isTrue);
      expect(ack.aborted, isFalse);
      expect(ack.jobId, 'job-7');
    });
  });
}
