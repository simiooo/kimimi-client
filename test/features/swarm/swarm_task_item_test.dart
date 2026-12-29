import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';

void main() {
  group('SwarmTaskItem.fromJson', () {
    test('parses upstream flat TaskState fields', () {
      final item = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 'task-1',
        'kind': 'subagent',
        'status': 'running',
        'phase': 'working',
        'detached': true,
        'description': 'Explore repo',
        'child_agent_id': 'agent-42',
        'parent_tool_call_id': 'call-9',
        'swarm_index': 2,
        'started_at': '2026-12-29T10:00:00.000Z',
        'model': 'k2',
        'thinking': 'high',
      });
      expect(item.taskId, 'task-1');
      expect(item.kind, 'subagent');
      expect(item.status, 'running');
      expect(item.phase, 'working');
      expect(item.detached, isTrue);
      expect(item.description, 'Explore repo');
      expect(item.childAgentId, 'agent-42');
      expect(item.parentToolCallId, 'call-9');
      expect(item.swarmIndex, 2);
      expect(item.model, 'k2');
      expect(item.thinking, 'high');
      expect(item.startedAtMs, isNotNull);
      expect(item.isEnded, isFalse);
      expect(item.canStop, isTrue);
      expect(item.isSubagentLike, isTrue);
      expect(item.statusLabel, '运行中');
    });

    test('defaults kind to subagent and parses ended outcomes', () {
      final minimal = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't2',
        'status': 'ended',
        'outcome': 'completed',
        'result_summary': 'all done',
        'ended_at': 1766992800000,
      });
      expect(minimal.kind, 'subagent');
      expect(minimal.isEnded, isTrue);
      expect(minimal.canStop, isFalse);
      expect(minimal.statusLabel, '已完成');
      expect(minimal.endedAtMs, 1766992800000);
      expect(minimal.resultSummary, 'all done');
    });

    test('isEnded strictly checks status == ended', () {
      final runningWithOutcome = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't3',
        'status': 'running',
        'outcome': 'completed',
        'phase': 'working',
      });
      expect(runningWithOutcome.isEnded, isFalse);
      expect(runningWithOutcome.statusLabel, '运行中');

      final endedWithPhase = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't4',
        'status': 'ended',
        'phase': 'working',
      });
      expect(endedWithPhase.isEnded, isTrue);
      expect(endedWithPhase.statusLabel, '已结束');
    });

    test('suspended and outcome labels', () {
      final suspended = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't5',
        'status': 'running',
        'phase': 'suspended',
        'state_reason': 'waiting approval',
      });
      expect(suspended.isSuspended, isTrue);
      expect(suspended.statusLabel, '挂起中');
      expect(suspended.phaseLabel, '已挂起');
      expect(suspended.stateReason, 'waiting approval');

      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't',
          'status': 'ended',
          'outcome': 'failed',
        }).statusLabel,
        '失败',
      );
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't',
          'status': 'ended',
          'outcome': 'timed_out',
        }).statusLabel,
        '已超时',
      );
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't',
          'status': 'ended',
          'outcome': 'killed',
        }).statusLabel,
        '已终止',
      );
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't',
          'status': 'ended',
          'outcome': 'lost',
        }).statusLabel,
        '已丢失',
      );
    });

    test('displayTitle falls back to command, child id then task id', () {
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't1',
          'command': 'ls -la',
        }).displayTitle,
        'ls -la',
      );
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't1',
          'child_agent_id': 'a1',
        }).displayTitle,
        'a1',
      );
      expect(
        SwarmTaskItem.fromJson(<String, dynamic>{'task_id': 't1'}).displayTitle,
        't1',
      );
    });

    test('fromTaskListFrame parses tasks and skips empty ids', () {
      final items = SwarmTaskItem.fromTaskListFrame(<String, dynamic>{
        'type': 'task.list',
        'tasks': <Map<String, dynamic>>[
          <String, dynamic>{
            'task_id': 't1',
            'kind': 'subagent',
            'status': 'running',
          },
          <String, dynamic>{'task_id': ''},
          <String, dynamic>{
            'task_id': 't2',
            'kind': 'shell',
            'status': 'ended',
            'outcome': 'killed',
          },
        ],
      });
      expect(items.map((e) => e.taskId).toList(), <String>['t1', 't2']);
      expect(items[1].isSubagentLike, isFalse);
    });
  });

  group('swarm output utils', () {
    test('latestOutputPreview returns last non-empty line truncated to 80', () {
      expect(latestOutputPreview('first\n\nsecond line\n'), 'second line');
      final long = 'x' * 100;
      final preview = latestOutputPreview(long);
      expect(preview.length, 81);
      expect(preview.endsWith('…'), isTrue);
      expect(latestOutputPreview('   '), '');
    });

    test('formatSwarmDuration', () {
      final now = DateTime.fromMillisecondsSinceEpoch(100000);
      expect(formatSwarmDuration(null, null, now), '');
      expect(formatSwarmDuration(100000 - 45000, null, now), '45s');
      expect(formatSwarmDuration(100000 - 90000, null, now), '1m30s');
      expect(formatSwarmDuration(100000 - 3600000, null, now), '1h');
      expect(formatSwarmDuration(1000, 61000, now), '1m');
    });
  });

  group('parseSwarmTurns', () {
    test('extracts user and assistant texts from items', () {
      final turns = parseSwarmTurns(<Map<String, dynamic>>[
        <String, dynamic>{
          'turn_id': 'turn-1',
          'ordinal': 0,
          'status': 'ended',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'user_message', 'text': 'hello'},
            <String, dynamic>{
              'type': 'assistant_message',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'world'},
              ],
            },
            <String, dynamic>{'type': 'reasoning', 'text': 'hidden'},
          ],
        },
      ]);
      expect(turns, hasLength(1));
      expect(turns.single.turnId, 'turn-1');
      expect(turns.single.userText, 'hello');
      expect(turns.single.assistantText, 'world');
      expect(turns.single.status, 'ended');
    });

    test('falls back to prompt/title fields when items missing', () {
      final turns = parseSwarmTurns(<Map<String, dynamic>>[
        <String, dynamic>{'id': 'x', 'prompt': 'question', 'title': 'answer'},
      ]);
      expect(turns.single.turnId, 'x');
      expect(turns.single.userText, 'question');
      expect(turns.single.assistantText, 'answer');
    });

    test('empty list returns empty', () {
      expect(parseSwarmTurns(const <Map<String, dynamic>>[]), isEmpty);
    });
  });
}
