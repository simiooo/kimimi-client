import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

void main() {
  group('turns 页帧幂等合并', () {
    test('重复 turns 帧两次不产生重复 turn/item', () {
      final frame = <String, dynamic>{
        'turns': <Map<String, dynamic>>[
          turnJson(
            turnId: 'turn-1',
            ordinal: 0,
            promptIds: const <String>['p1'],
            items: <Map<String, dynamic>>[
              userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
              assistantMessageJson(itemId: 'a-1', status: 'ended', text: 'hi'),
            ],
          ),
          turnJson(
            turnId: 'turn-2',
            ordinal: 1,
            items: <Map<String, dynamic>>[
              userMessageJson(itemId: 'u-2', promptIds: const <String>['p2']),
            ],
          ),
        ],
        'has_more': true,
      };
      final once = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'turns',
        frame,
      );
      final twice = ConversationReducer.applyUpstreamFrame(
        once,
        'turns',
        frame,
      );
      expect(once.turns.length, 2);
      expect(twice.turns.length, 2);
      expect(twice.turns.map((t) => t.turnId), <String>['turn-1', 'turn-2']);
      expect(twice.turns[0].items.map((i) => i.itemId), <String>['u-1', 'a-1']);
      expect(twice.turns[0].items.length, 2);
      expect(twice.hasMoreHistory, isTrue);
      expect(once.hasMoreHistory, isTrue);
    });

    test('最新页按锚点 turn_id 替换锚点之后并保留本地旧页前缀', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-5', ordinal: 5),
        turnJson(turnId: 't-6', ordinal: 6),
      ]);
      state = ConversationReducer.prependOlderPage(state, <ChatTurn>[
        ChatTurn.fromJson(turnJson(turnId: 't-3', ordinal: 3)),
        ChatTurn.fromJson(turnJson(turnId: 't-4', ordinal: 4)),
      ], true);
      expect(state.turns.map((t) => t.turnId), <String>[
        't-3',
        't-4',
        't-5',
        't-6',
      ]);

      final next = ConversationReducer.applyUpstreamFrame(
        state,
        'turns',
        <String, dynamic>{
          'turns': <Map<String, dynamic>>[
            turnJson(
              turnId: 't-5',
              ordinal: 5,
              outcome: 'failed',
              items: <Map<String, dynamic>>[
                userMessageJson(itemId: 'u-5', promptIds: const <String>['p5']),
              ],
            ),
            turnJson(turnId: 't-6', ordinal: 6),
          ],
          'has_more': false,
        },
      );
      expect(next.turns.map((t) => t.turnId), <String>[
        't-3',
        't-4',
        't-5',
        't-6',
      ]);
      expect(next.turns[2].outcome, 'failed');
      expect(next.turns[2].items.length, 1);
      expect(next.hasMoreHistory, isFalse);

      final duplicate = ConversationReducer.applyUpstreamFrame(
        next,
        'turns',
        <String, dynamic>{
          'turns': <Map<String, dynamic>>[
            turnJson(turnId: 't-5', ordinal: 5, outcome: 'failed'),
            turnJson(turnId: 't-6', ordinal: 6),
          ],
          'has_more': false,
        },
      );
      expect(duplicate.turns.length, 4);
      expect(duplicate.turns.map((t) => t.turnId).toSet().length, 4);
    });

    test('找不到锚点时按 turn_id 并集去重并按 ordinal 排序', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-10', ordinal: 10),
      ]);
      final next = ConversationReducer.applyUpstreamFrame(
        state,
        'turns',
        <String, dynamic>{
          'turns': <Map<String, dynamic>>[
            turnJson(turnId: 't-9', ordinal: 9),
            turnJson(turnId: 't-10', ordinal: 10, outcome: 'interrupted'),
            turnJson(turnId: 't-11', ordinal: 11),
          ],
          'has_more': true,
        },
      );
      expect(next.turns.map((t) => t.turnId), <String>['t-9', 't-10', 't-11']);
      expect(next.turns[1].outcome, 'interrupted');
    });

    test('turns 帧内重复 turn_id 去重（后者覆盖）', () {
      final next = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'turns',
        <String, dynamic>{
          'turns': <Map<String, dynamic>>[
            turnJson(turnId: 't-1', ordinal: 0, outcome: 'failed'),
            turnJson(turnId: 't-1', ordinal: 0, outcome: 'completed'),
          ],
          'has_more': false,
        },
      );
      expect(next.turns.length, 1);
      expect(next.turns.single.outcome, 'completed');
    });
  });

  group('turn 帧', () {
    test('turn.started 按 ordinal 插入而非盲目 append', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-0', ordinal: 0),
        turnJson(turnId: 't-2', ordinal: 2),
      ]);
      final next = ConversationReducer.applyUpstreamFrame(
        state,
        'turn.started',
        <String, dynamic>{
          'type': 'turn.started',
          'turn': turnJson(
            turnId: 't-1',
            ordinal: 1,
            status: 'running',
            outcome: null,
          ),
        },
      );
      expect(next.turns.map((t) => t.turnId), <String>['t-0', 't-1', 't-2']);
      expect(next.turns[1].status, 'running');
    });

    test('turn.ended 更新 outcome/endedAt 并保留本地 items', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1'),
            assistantMessageJson(itemId: 'a-1', status: 'ended', text: 'ok'),
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'turn.ended',
        <String, dynamic>{
          'turn': turnJson(
            turnId: 't-1',
            ordinal: 0,
            status: 'ended',
            outcome: 'interrupted',
            endReason: 'user_cancelled',
            endedAt: '2026-12-29T10:00:05.000Z',
          ),
        },
      );
      expect(state.turns.single.status, 'ended');
      expect(state.turns.single.outcome, 'interrupted');
      expect(state.turns.single.endReason, 'user_cancelled');
      expect(state.turns.single.endedAt, '2026-12-29T10:00:05.000Z');
      expect(state.turns.single.items.length, 2);
    });

    test('turn 别名帧与 turn.started 等价', () {
      final next = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'turn',
        <String, dynamic>{
          'turn': turnJson(
            turnId: 't-alias',
            ordinal: 0,
            status: 'running',
            outcome: null,
          ),
        },
      );
      expect(next.turns.single.turnId, 't-alias');
      expect(next.turns.single.status, 'running');
    });

    test('turn.updated 按 index upsert step 并更新 retryInfo', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-1', ordinal: 0, status: 'running', outcome: null),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'turn.updated',
        <String, dynamic>{
          'turn_id': 't-1',
          'event_created_at': kIso,
          'step': <String, dynamic>{
            'index': 1,
            'outcome': 'failed',
            'started_at': kIso,
          },
          'retry': <String, dynamic>{
            'attempt': 1,
            'next_attempt': 2,
            'max_attempts': 4,
            'delay_ms': 3000,
            'error': <String, dynamic>{
              'name': 'APIStatusError',
              'message': 'HTTP 502',
              'status_code': 502,
            },
          },
        },
      );
      expect(state.turns.single.steps.length, 1);
      expect(state.turns.single.steps.single['index'], 1);
      final base = DateTime.parse(kIso).millisecondsSinceEpoch;
      expect(state.retryInfo?.attempt, 1);
      expect(state.retryInfo?.maxAttempts, 4);
      expect(state.retryInfo?.retryAtMs, base + 3000);
      expect(state.turns.single.retry?.attempt, 1);

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'turn.updated',
        <String, dynamic>{
          'turn_id': 't-1',
          'step': <String, dynamic>{
            'index': 0,
            'outcome': 'completed',
            'started_at': kIso,
          },
        },
      );
      expect(state.turns.single.steps.map((s) => s['index']), <int>[0, 1]);
      expect(state.retryInfo, isNull);
      expect(state.turns.single.retry, isNull);
    });
  });

  group('item 帧与流式 delta', () {
    test('item.started/ended 按 item_id 原位 upsert', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-1', ordinal: 0, status: 'running', outcome: null),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.started',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': userMessageJson(
            itemId: 'u-1',
            promptIds: const <String>['p1'],
          ),
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.started',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': assistantMessageJson(itemId: 'a-1', text: 'part'),
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.ended',
        <String, dynamic>{
          'turn_id': 't-1',
          'item': assistantMessageJson(
            itemId: 'a-1',
            status: 'ended',
            text: 'final',
          ),
        },
      );
      expect(state.turns.single.items.length, 2);
      expect(state.turns.single.items[1].itemId, 'a-1');
      expect(
        (state.turns.single.items[1] as AssistantMessageItem).text,
        'final',
      );
      expect(state.turns.single.items[1].status, 'ended');
    });

    test('item 帧 target turn 未知时忽略（与上游 reducer.ts 一致）', () {
      const state = ConversationState();
      final next = ConversationReducer.applyUpstreamFrame(
        state,
        'item.started',
        <String, dynamic>{
          'turn_id': 'missing-turn',
          'item': assistantMessageJson(itemId: 'a-1', text: 'x'),
        },
      );
      expect(identical(next, state), isTrue);
    });

    test('assistant_message 多条 item.delta text 按序拼接且旧 state 不变', () {
      final state = ConversationReducer.applyUpstreamFrame(
        stateWithTurns(<Map<String, dynamic>>[
          turnJson(
            turnId: 't-1',
            ordinal: 0,
            status: 'running',
            outcome: null,
            items: <Map<String, dynamic>>[
              assistantMessageJson(itemId: 'a-1', text: ''),
            ],
          ),
        ]),
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'a-1',
          'field': 'text',
          'delta': 'Hel',
        },
      );
      final afterSecond = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'a-1',
          'field': 'text',
          'delta': 'lo',
        },
      );
      expect(
        (state.turns.single.items.single as AssistantMessageItem).text,
        'Hel',
      );
      expect(
        (afterSecond.turns.single.items.single as AssistantMessageItem).text,
        'Hello',
      );
      expect(
        () =>
            state.turns.single.items.add(ChatItem.fromJson(userMessageJson())),
        throwsUnsupportedError,
      );
    });

    test('reasoning item.delta text 流式追加', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[reasoningJson(itemId: 'r-1', text: '')],
        ),
      ]);
      for (final chunk in <String>['step ', 'by ', 'step']) {
        state = ConversationReducer.applyUpstreamFrame(
          state,
          'item.delta',
          <String, dynamic>{
            'turn_id': 't-1',
            'item_id': 'r-1',
            'field': 'text',
            'delta': chunk,
          },
        );
      }
      expect(
        (state.turns.single.items.single as ReasoningItem).text,
        'step by step',
      );
    });

    test('tool_call item.delta 区分 input_text 与 output', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            toolCallJson(itemId: 'tool-1', name: 'Bash', stage: 'input'),
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'field': 'input_text',
          'delta': '{"command":"ls',
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'field': 'input_text',
          'delta': '"}',
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'field': 'output',
          'delta': 'a.txt\n',
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'field': 'output',
          'delta': 'b.txt\n',
        },
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'field': 'text',
          'delta': 'ignored',
        },
      );
      final tool = state.turns.single.items.single as ToolCallItem;
      expect(tool.inputText, '{"command":"ls"}');
      expect(tool.output, 'a.txt\nb.txt\n');
      final entries = projectTimeline(state).whereType<ActivityRunGroupEntry>();
      expect(entries.single.tools.single.output, 'a.txt\nb.txt\n');
      expect(entries.single.tools.single.expanded, isFalse);
    });

    test('item.delta 忽略未知 field 与未知 item_id（不建占位 item）', () {
      final base = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            assistantMessageJson(itemId: 'a-1', text: 'x'),
          ],
        ),
      ]);
      final unknownField = ConversationReducer.applyUpstreamFrame(
        base,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'a-1',
          'field': 'custom',
          'delta': 'y',
        },
      );
      expect(identical(unknownField, base), isTrue);

      final unknownItem = ConversationReducer.applyUpstreamFrame(
        base,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'ghost',
          'field': 'text',
          'delta': 'y',
        },
      );
      expect(identical(unknownItem, base), isTrue);
      expect(base.turns.single.items.length, 1);

      final badDelta = ConversationReducer.applyUpstreamFrame(
        base,
        'item.delta',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'a-1',
          'field': 'text',
          'delta': 42,
        },
      );
      expect(identical(badDelta, base), isTrue);
    });

    test('item.updated 对 set 浅合并并保留未知字段', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            <String, dynamic>{
              ...toolCallJson(itemId: 'tool-1', name: 'Edit', stage: 'input'),
              'custom_extra': 'keep-me',
            },
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.updated',
        <String, dynamic>{
          'turn_id': 't-1',
          'item_id': 'tool-1',
          'set': <String, dynamic>{
            'stage': 'executing',
            'output': 'partial',
            'fields': <String, dynamic>{'lines_added': 3, 'lines_removed': 1},
          },
        },
      );
      final tool = state.turns.single.items.single as ToolCallItem;
      expect(tool.stage, 'executing');
      expect(tool.output, 'partial');
      expect(tool.fields?['lines_added'], 3);
      expect(tool.raw['custom_extra'], 'keep-me');
    });

    test('item.removed 按 item_id 删除 item', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          status: 'running',
          outcome: null,
          items: <Map<String, dynamic>>[
            assistantMessageJson(itemId: 'a-1', text: 'keep'),
            toolCallJson(itemId: 'tool-1', name: 'Bash'),
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'item.removed',
        <String, dynamic>{'turn_id': 't-1', 'item_id': 'tool-1'},
      );
      expect(state.turns.single.items.map((i) => i.itemId), <String>['a-1']);
    });
  });

  group('turns.removed / turns.failed / 其它', () {
    test('turns.removed 删除指定轮次并清掉无运行轮时的 retryInfo', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
          ],
        ),
        turnJson(
          turnId: 't-2',
          ordinal: 1,
          items: <Map<String, dynamic>>[
            assistantMessageJson(itemId: 'a-2', status: 'ended', text: 'bye'),
          ],
        ),
      ]);
      state = state.copyWith(
        retryInfo: const RetryInfo(attempt: 1, maxAttempts: 3),
      );
      final next = ConversationReducer.applyUpstreamFrame(
        state,
        'turns.removed',
        <String, dynamic>{
          'turn_ids': <String>['t-2'],
        },
      );
      expect(next.turns.map((t) => t.turnId), <String>['t-1']);
      expect(next.retryInfo, isNull);
      final keys = projectTimeline(next).map((e) => e.key).toList();
      expect(keys, <String>['user:u-1']);
    });

    test('turns.failed 记录错误，后续 turns 页帧清除', () {
      var state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'turns.failed',
        <String, dynamic>{'code': 50001, 'msg': 'conversation unreadable'},
      );
      expect(state.historyError, 'conversation unreadable');
      expect(state.historyErrorCode, 50001);

      state = ConversationReducer.applyUpstreamFrame(
        state,
        'turns',
        <String, dynamic>{
          'turns': <Map<String, dynamic>>[turnJson(turnId: 't-1', ordinal: 0)],
          'has_more': false,
        },
      );
      expect(state.historyError, isNull);
      expect(state.historyErrorCode, isNull);
      expect(state.turns.length, 1);
    });

    test('model_context.snapshot 缓存快照，未知帧类型忽略', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'model_context.snapshot',
        <String, dynamic>{
          'system_prompt': 'you are kimi',
          'tools': <Map<String, dynamic>>[
            <String, dynamic>{'name': 'Bash', 'description': 'run'},
          ],
        },
      );
      expect(state.modelContextSnapshot?['system_prompt'], 'you are kimi');

      final ignored = ConversationReducer.applyUpstreamFrame(
        state,
        'unknown_future_frame',
        <String, dynamic>{'type': 'unknown_future_frame'},
      );
      expect(identical(ignored, state), isTrue);
    });

    test('agentId 过滤其他 agent 的帧', () {
      final state = ConversationReducer.applyUpstreamFrame(
        const ConversationState(),
        'context',
        <String, dynamic>{
          'agent_id': 'main',
          'context_tokens': 1000,
          'max_context_tokens': 200000,
        },
        agentId: 'main',
      );
      expect(state.contextTokens, 1000);

      final ignored = ConversationReducer.applyUpstreamFrame(
        state,
        'context',
        <String, dynamic>{
          'agent_id': 'child-agent',
          'context_tokens': 999,
          'max_context_tokens': 200000,
        },
        agentId: 'main',
      );
      expect(identical(ignored, state), isTrue);
    });
  });

  group('prependOlderPage 分页', () {
    test('重叠 3 条时按 turn_id 去重且 ordinal 有序', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-10', ordinal: 10),
        turnJson(turnId: 't-11', ordinal: 11),
        turnJson(turnId: 't-12', ordinal: 12),
      ]);
      state = ConversationReducer.setLoadingOlder(state, true);
      expect(state.isLoadingOlder, isTrue);

      final next = ConversationReducer.prependOlderPage(state, <ChatTurn>[
        ChatTurn.fromJson(turnJson(turnId: 't-7', ordinal: 7)),
        ChatTurn.fromJson(turnJson(turnId: 't-8', ordinal: 8)),
        ChatTurn.fromJson(turnJson(turnId: 't-9', ordinal: 9)),
        ChatTurn.fromJson(turnJson(turnId: 't-10', ordinal: 10)),
        ChatTurn.fromJson(turnJson(turnId: 't-11', ordinal: 11)),
        ChatTurn.fromJson(turnJson(turnId: 't-12', ordinal: 12)),
      ], false);
      expect(next.turns.length, 6);
      expect(next.turns.map((t) => t.turnId), <String>[
        't-7',
        't-8',
        't-9',
        't-10',
        't-11',
        't-12',
      ]);
      expect(next.hasMoreHistory, isFalse);
      expect(next.isLoadingOlder, isFalse);
      // 旧 state 不受影响
      expect(state.turns.length, 3);
    });

    test('旧页乱序到达时仍按 ordinal 稳定排序并保留 hasMore', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(turnId: 't-5', ordinal: 5),
      ]);
      final next = ConversationReducer.prependOlderPage(state, <ChatTurn>[
        ChatTurn.fromJson(turnJson(turnId: 't-3', ordinal: 3)),
        ChatTurn.fromJson(turnJson(turnId: 't-4', ordinal: 4)),
        ChatTurn.fromJson(turnJson(turnId: 't-4', ordinal: 4)),
      ], true);
      expect(next.turns.map((t) => t.turnId), <String>['t-3', 't-4', 't-5']);
      expect(next.hasMoreHistory, isTrue);
    });
  });
}
