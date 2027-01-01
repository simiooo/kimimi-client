import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'fixtures.dart';

Map<String, dynamic> completedTool({
  required String itemId,
  required String name,
  Object? input,
  Map<String, dynamic>? fields,
  Object? display,
  String output = '',
  int durationMs = 1000,
  String? error,
}) {
  final started = DateTime.parse(kIso);
  final ended = started.add(Duration(milliseconds: durationMs));
  return toolCallJson(
    itemId: itemId,
    status: 'ended',
    name: name,
    stage: 'executing',
    input: input,
    display: display,
    output: output,
    fields: fields,
    error: error,
    startedAt: started.toIso8601String(),
    endedAt: ended.toIso8601String(),
  );
}

Map<String, dynamic> turnWithItems(
  List<Map<String, dynamic>> items, {
  String turnId = 't-1',
  int ordinal = 0,
}) {
  return turnJson(turnId: turnId, ordinal: ordinal, items: items);
}

void main() {
  group('基础气泡与折叠块', () {
    test('用户/助手 TurnMessageEntry 使用稳定 key 与 streaming 标记', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          userMessageJson(itemId: 'u-1', text: 'hi'),
          assistantMessageJson(itemId: 'a-1', status: 'running', text: 'Hel'),
        ]),
      ]);
      final entries = projectTimeline(state);
      expect(entries.map((e) => e.key), <String>['user:u-1', 'assistant:a-1']);
      final user = entries[0] as TurnMessageEntry;
      final assistant = entries[1] as TurnMessageEntry;
      expect(user.role, 'user');
      expect(user.text, 'hi');
      expect(user.isSteer, isFalse);
      expect(assistant.role, 'assistant');
      expect(assistant.text, 'Hel');
      expect(assistant.isStreaming, isTrue);
    });

    test('steer placement 消息带 isSteer 标记', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          userMessageJson(itemId: 'u-s', placement: 'steer', text: 'steer me'),
        ]),
      ]);
      final entry = projectTimeline(state).single as TurnMessageEntry;
      expect(entry.placement, 'steer');
      expect(entry.isSteer, isTrue);
    });

    test('recovery_feedback 渲染为默认折叠的 SystemNoticeEntry 而非用户气泡', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          userMessageJson(
            itemId: 'u-rec',
            promptIds: const <String>['rec-1'],
            text:
                'Runtime feedback from the remote session relay\nDetails here',
            metadata: const <String, dynamic>{
              'gateway_event': 'recovery_feedback',
              'recovery_id': 'r1',
            },
          ),
        ]),
      ]);
      final entries = projectTimeline(state);
      expect(entries.length, 1);
      expect(entries.single, isA<SystemNoticeEntry>());
      expect(entries.single, isNot(isA<TurnMessageEntry>()));
      final notice = entries.single as SystemNoticeEntry;
      expect(notice.key, 'recovery:u-rec');
      expect(notice.kind, 'recovery_feedback');
      expect(notice.title, '运行时自愈反馈 · 第 1 次');
      expect(notice.expanded, isFalse);
      expect(notice.recoveryAttempt, 1);
      expect(notice.body, contains('Runtime feedback'));

      final expanded = ConversationReducer.toggleExpanded(state, notice.key);
      final after = projectTimeline(expanded).single as SystemNoticeEntry;
      expect(after.expanded, isTrue);
    });

    test('多条 recovery_feedback 序号递增并尊重 metadata.recovery_attempt', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          userMessageJson(
            itemId: 'u-r1',
            promptIds: const <String>['rec-1'],
            text: 'first',
            metadata: const <String, dynamic>{
              'gateway_event': 'recovery_feedback',
            },
          ),
          userMessageJson(
            itemId: 'u-r2',
            promptIds: const <String>['rec-2'],
            text: 'second',
            metadata: const <String, dynamic>{
              'gateway_event': 'recovery_feedback',
              'recovery_attempt': 4,
            },
          ),
        ]),
      ]);
      final notices = projectTimeline(state)
          .whereType<SystemNoticeEntry>()
          .toList();
      expect(notices.length, 2);
      expect(notices[0].title, '运行时自愈反馈 · 第 1 次');
      expect(notices[1].title, '运行时自愈反馈 · 第 4 次');
      expect(notices[1].recoveryAttempt, 4);
    });

    test('ThinkingFoldEntry 默认不展开并按流式/完成切换摘要', () {
      final streaming = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          reasoningJson(itemId: 'r-1', status: 'running', text: 'thinking...'),
        ]),
      ]);
      final streamingEntry =
          projectTimeline(streaming).single as ThinkingFoldEntry;
      expect(streamingEntry.key, 'thinking:r-1');
      expect(streamingEntry.expanded, isFalse);
      expect(streamingEntry.isStreaming, isTrue);
      expect(streamingEntry.summaryLine, 'Thinking…');
      expect(streamingEntry.text, 'thinking...');

      final done = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          reasoningJson(
            itemId: 'r-2',
            status: 'ended',
            text: 'full reasoning',
            durationMs: 3200,
          ),
        ]),
      ]);
      final doneEntry = projectTimeline(done).single as ThinkingFoldEntry;
      expect(doneEntry.isStreaming, isFalse);
      expect(doneEntry.summaryLine, 'Thought · 3s');
      expect(doneEntry.expanded, isFalse);

      final expanded = ConversationReducer.toggleExpanded(done, 'thinking:r-2');
      expect(
        (projectTimeline(expanded).single as ThinkingFoldEntry).expanded,
        isTrue,
      );
      expect(
        (projectTimeline(done).single as ThinkingFoldEntry).expanded,
        isFalse,
      );
    });
  });

  group('ToolFoldEntry 摘要映射', () {
    test('activityRunFolding=false 时逐个输出 ToolFoldEntry，默认折叠', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 'tool-1',
            name: 'Bash',
            input: const <String, dynamic>{
              'command': 'flutter test\n--coverage',
            },
          ),
        ]),
      ]);
      final entry =
          projectTimeline(state, activityRunFolding: false).single
              as ToolFoldEntry;
      expect(entry.key, 'tool:tool-1');
      expect(entry.toolName, 'Bash');
      expect(entry.normalizedToolName, 'bash');
      expect(entry.summary, '\$ flutter test');
      expect(entry.expanded, isFalse);
      expect(entry.isRunning, isFalse);
      expect(entry.callId, 'tool-1');

      final expanded = ConversationReducer.toggleExpanded(state, entry.key);
      expect(
        (projectTimeline(expanded, activityRunFolding: false).single
                as ToolFoldEntry)
            .expanded,
        isTrue,
      );
      expect(
        (projectTimeline(state, activityRunFolding: false).single
                as ToolFoldEntry)
            .expanded,
        isFalse,
      );
    });

    test('各工具折叠行摘要按 §7.2 映射', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 'read-1',
            name: 'Read',
            input: const <String, dynamic>{
              'file_path': 'lib/main.dart',
              'offset': 10,
              'limit': 20,
            },
          ),
          assistantMessageJson(itemId: 'sep', status: 'ended', text: 'sep'),
          completedTool(
            itemId: 'edit-1',
            name: 'Edit',
            input: const <String, dynamic>{'file_path': 'lib/app.dart'},
            fields: const <String, dynamic>{
              'lines_added': 3,
              'lines_removed': 1,
            },
          ),
          assistantMessageJson(itemId: 'sep2', status: 'ended', text: 'sep'),
          completedTool(
            itemId: 'grep-1',
            name: 'Grep',
            input: const <String, dynamic>{'pattern': 'TODO'},
            fields: const <String, dynamic>{
              'matches': <Map<String, dynamic>>[
                <String, dynamic>{'file': 'a.dart'},
                <String, dynamic>{'file': 'b.dart'},
              ],
            },
          ),
          assistantMessageJson(itemId: 'sep3', status: 'ended', text: 'sep'),
          completedTool(itemId: 'mcp-1', name: 'mcp__fs__read_file'),
          assistantMessageJson(itemId: 'sep4', status: 'ended', text: 'sep'),
          completedTool(
            itemId: 'generic-1',
            name: 'CustomTool',
            input: const <String, dynamic>{'target': 'something'},
          ),
          assistantMessageJson(itemId: 'sep5', status: 'ended', text: 'sep'),
          completedTool(
            itemId: 'plan-1',
            name: 'ExitPlanMode',
            display: const <String, dynamic>{
              'kind': 'plan_review',
              'review': <String, dynamic>{'state': 'pending'},
            },
          ),
        ]),
      ]);
      final tools = projectTimeline(state)
          .whereType<ActivityRunGroupEntry>()
          .map((group) => group.tools.single)
          .toList();
      expect(tools[0].summary, 'lib/main.dart:10-29');
      expect(tools[1].summary, 'lib/app.dart +3 -1');
      expect(tools[2].summary, 'TODO · 2 matches');
      expect(tools[3].summary, 'fs · read_file');
      expect(tools[4].summary, 'CustomTool · something');
      expect(tools[5].summary, 'Plan review · pending');
    });

    test('流式 input_text 局部 JSON 容错解析即时刷新摘要', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          toolCallJson(
            itemId: 'tool-stream',
            name: 'Bash',
            stage: 'input',
            inputText: '{"command":"echo hi',
          ),
        ]),
      ]);
      final group = projectTimeline(state).single as ActivityRunGroupEntry;
      expect(group.tools.single.summary, '\$ echo hi');
      expect(group.isRunning, isTrue);
    });

    test('参数尚未拼出时显示 preparing parameters 摘要', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          toolCallJson(
            itemId: 'tool-prep',
            name: 'Bash',
            stage: 'input',
            inputText: '',
          ),
        ]),
      ]);
      final group = projectTimeline(state).single as ActivityRunGroupEntry;
      expect(group.tools.single.summary, 'Bash · preparing parameters…');
    });

    test('str_replace 工具按 edit 分支输出路径与增删统计', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 'str-1',
            name: 'Str_Replace',
            input: const <String, dynamic>{'file_path': 'lib/x.dart'},
            fields: const <String, dynamic>{
              'lines_added': 2,
              'lines_removed': 1,
            },
          ),
        ]),
      ]);
      final group = projectTimeline(state).single as ActivityRunGroupEntry;
      final tool = group.tools.single;
      expect(tool.normalizedToolName, 'strreplace');
      expect(tool.summary, 'lib/x.dart +2 -1');
    });
  });

  group('ActivityRunGroupEntry 聚合', () {
    test('连续 3 个已完成工具聚合为 1 组且显示 Ran 3 commands', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 'tool-1',
            name: 'Bash',
            input: const <String, dynamic>{'command': 'ls'},
            durationMs: 1000,
          ),
          completedTool(
            itemId: 'tool-2',
            name: 'Read',
            input: const <String, dynamic>{'file_path': 'a.dart'},
            durationMs: 4000,
          ),
          completedTool(
            itemId: 'tool-3',
            name: 'Bash',
            input: const <String, dynamic>{'command': 'pwd'},
            durationMs: 120000,
          ),
        ]),
      ]);
      final entries = projectTimeline(state);
      expect(entries.length, 1);
      final group = entries.single as ActivityRunGroupEntry;
      expect(group.key, 'activity:tool-1');
      expect(group.title, 'Ran 3 commands');
      expect(group.durationLabel, '2m 5s');
      expect(group.durationMs, 125000);
      expect(group.toolCount, 3);
      expect(group.isRunning, isFalse);
      expect(group.expanded, isFalse);
      expect(group.tools.length, 3);
      expect(group.tools.every((tool) => tool.expanded), isFalse);
    });

    test('单个工具组标题为 Ran 1 command 且带耗时 14s', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 'tool-1',
            name: 'Bash',
            input: const <String, dynamic>{'command': 'flutter test'},
            durationMs: 14000,
          ),
        ]),
      ]);
      final group = projectTimeline(state).single as ActivityRunGroupEntry;
      expect(group.title, 'Ran 1 command');
      expect(group.durationLabel, '14s');
    });

    test('中间插入助手文本气泡后拆成两个聚合组', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 't1',
            name: 'Bash',
            input: const {'command': 'a'},
          ),
          completedTool(
            itemId: 't2',
            name: 'Read',
            input: const {'file_path': 'b'},
          ),
          completedTool(
            itemId: 't3',
            name: 'Bash',
            input: const {'command': 'c'},
          ),
          assistantMessageJson(
            itemId: 'a-mid',
            status: 'ended',
            text: 'middle',
          ),
          completedTool(
            itemId: 't4',
            name: 'Bash',
            input: const {'command': 'd'},
          ),
          completedTool(
            itemId: 't5',
            name: 'Bash',
            input: const {'command': 'e'},
          ),
        ]),
      ]);
      final entries = projectTimeline(state);
      expect(entries.length, 3);
      expect((entries[0] as ActivityRunGroupEntry).title, 'Ran 3 commands');
      expect(entries[1], isA<TurnMessageEntry>());
      expect((entries[2] as ActivityRunGroupEntry).title, 'Ran 2 commands');
    });

    test('运行中工具组标题显示当前活动摘要与 running 标识', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 't1',
            name: 'Bash',
            input: const {'command': 'ls'},
          ),
          toolCallJson(
            itemId: 't2',
            status: 'running',
            name: 'Bash',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'echo running'},
          ),
        ]),
      ]);
      final group = projectTimeline(state).single as ActivityRunGroupEntry;
      expect(group.isRunning, isTrue);
      expect(group.activeSummary, '\$ echo running');
      expect(group.title, 'Running \$ echo running');
    });

    test('toggleExpanded(groupKey) 只展开目标组，不影响组内工具与其他组', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 't1',
            name: 'Bash',
            input: const {'command': 'a'},
          ),
          completedTool(
            itemId: 't2',
            name: 'Bash',
            input: const {'command': 'b'},
          ),
          assistantMessageJson(itemId: 'a-mid', status: 'ended', text: 'mid'),
          completedTool(
            itemId: 't3',
            name: 'Bash',
            input: const {'command': 'c'},
          ),
        ]),
      ]);
      final before = projectTimeline(state);
      final group1Key = (before[0] as ActivityRunGroupEntry).key;
      final group2Key = (before[2] as ActivityRunGroupEntry).key;

      state = ConversationReducer.toggleExpanded(state, group1Key);
      final after = projectTimeline(state);
      final g1 = after[0] as ActivityRunGroupEntry;
      final g2 = after[2] as ActivityRunGroupEntry;
      expect(g1.expanded, isTrue);
      expect(g2.expanded, isFalse);
      expect(g1.tools.every((tool) => tool.expanded), isFalse);

      final toolExpanded = ConversationReducer.toggleExpanded(state, 'tool:t1');
      final g1b = projectTimeline(toolExpanded)[0] as ActivityRunGroupEntry;
      expect(g1b.expanded, isTrue);
      expect(g1b.tools[0].expanded, isTrue);
      expect(g1b.tools[1].expanded, isFalse);

      final collapsed = ConversationReducer.collapseAll(toolExpanded);
      expect(collapsed.ui.expandedIds, isEmpty);
      final afterCollapse = projectTimeline(collapsed);
      expect((afterCollapse[0] as ActivityRunGroupEntry).expanded, isFalse);
      expect(
        (afterCollapse[0] as ActivityRunGroupEntry).tools.every(
          (tool) => tool.expanded,
        ),
        isFalse,
      );
      expect((afterCollapse[2] as ActivityRunGroupEntry).key, group2Key);
    });

    test('locale=zh 输出中文聚合标题', () {
      final completedState = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          completedTool(
            itemId: 't1',
            name: 'Bash',
            input: const {'command': 'a'},
          ),
          completedTool(
            itemId: 't2',
            name: 'Bash',
            input: const {'command': 'b'},
          ),
          completedTool(
            itemId: 't3',
            name: 'Bash',
            input: const {'command': 'c'},
          ),
        ]),
      ]);
      final group =
          projectTimeline(completedState, locale: 'zh').single
              as ActivityRunGroupEntry;
      expect(group.title, '执行了 3 条命令');

      final runningState = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          toolCallJson(
            itemId: 't1',
            status: 'running',
            name: 'Bash',
            stage: 'executing',
            input: const <String, dynamic>{'command': 'sleep 1'},
          ),
        ]),
      ]);
      final runningGroup =
          projectTimeline(runningState, locale: 'zh').single
              as ActivityRunGroupEntry;
      expect(runningGroup.title, '正在执行 \$ sleep 1');
    });

    test('formatDurationLabel 规则：<1s / 14s / 2m 5s / 2h', () {
      expect(formatDurationLabel(null), isNull);
      expect(formatDurationLabel(0), '<1s');
      expect(formatDurationLabel(999), '<1s');
      expect(formatDurationLabel(1000), '1s');
      expect(formatDurationLabel(14500), '14s');
      expect(formatDurationLabel(120000), '2m');
      expect(formatDurationLabel(125000), '2m 5s');
      expect(formatDurationLabel(3660000), '1h 1m');
    });
  });

  group('CompactionDividerEntry 与 showModelContextOnly', () {
    ConversationState twoTurnStateWithCompaction() {
      return stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(
              itemId: 'u-1',
              promptIds: const <String>['p1'],
              text: 'old q',
            ),
            assistantMessageJson(itemId: 'a-1', status: 'ended', text: 'old a'),
          ],
        ),
        turnJson(
          turnId: 't-2',
          ordinal: 1,
          items: <Map<String, dynamic>>[
            compactionSystemJson(
              itemId: 'cmp-1',
              trigger: 'manual',
              instruction: 'keep plan',
              tokensBefore: 180000,
              tokensAfter: 32000,
              compactedCount: 12,
              summary: 'Earlier summary',
            ),
            userMessageJson(
              itemId: 'u-2',
              promptIds: const <String>['p2'],
              text: 'new q',
            ),
            assistantMessageJson(itemId: 'a-2', status: 'ended', text: 'new a'),
          ],
        ),
      ]);
    }

    test('CompactionDividerEntry 解析字段且默认折叠', () {
      final state = twoTurnStateWithCompaction();
      final entry = projectTimeline(state)
          .whereType<CompactionDividerEntry>()
          .single;
      expect(entry.key, 'compaction:cmp-1');
      expect(entry.summary, 'Earlier summary');
      expect(entry.tokensBefore, 180000);
      expect(entry.tokensAfter, 32000);
      expect(entry.trigger, 'manual');
      expect(entry.compactedCount, 12);
      expect(entry.instruction, 'keep plan');
      expect(entry.expanded, isFalse);

      final expanded = ConversationReducer.toggleExpanded(state, entry.key);
      expect(
        projectTimeline(expanded)
            .whereType<CompactionDividerEntry>()
            .single
            .expanded,
        isTrue,
      );
    });

    test('showModelContextOnly 隐藏压缩前历史且不动 state.turns，关闭后恢复', () {
      final state = twoTurnStateWithCompaction();
      final fullKeys = projectTimeline(state).map((e) => e.key).toList();
      expect(fullKeys, <String>[
        'user:u-1',
        'assistant:a-1',
        'compaction:cmp-1',
        'user:u-2',
        'assistant:a-2',
      ]);

      final filteredState = ConversationReducer.toggleModelContextOnly(state);
      expect(filteredState.ui.showModelContextOnly, isTrue);
      expect(filteredState.turns.length, state.turns.length);
      final filteredKeys = projectTimeline(filteredState)
          .map((e) => e.key)
          .toList();
      expect(filteredKeys, <String>[
        'compaction:cmp-1',
        'user:u-2',
        'assistant:a-2',
      ]);

      final restored = ConversationReducer.toggleModelContextOnly(
        filteredState,
      );
      expect(restored.ui.showModelContextOnly, isFalse);
      expect(restored.turns.length, 2);
      expect(projectTimeline(restored).map((e) => e.key).toList(), fullKeys);
    });

    test('压缩 item 位于旧轮末尾时仅隐藏其之前条目', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
            assistantMessageJson(itemId: 'a-1', status: 'ended', text: 'a'),
            compactionSystemJson(itemId: 'cmp-1', summary: 's'),
          ],
        ),
        turnJson(
          turnId: 't-2',
          ordinal: 1,
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-2', promptIds: const <String>['p2']),
          ],
        ),
      ]);
      final filtered = ConversationReducer.toggleModelContextOnly(state);
      expect(projectTimeline(filtered).map((e) => e.key), <String>[
        'compaction:cmp-1',
        'user:u-2',
      ]);
    });
  });

  group('notice / 队列去重 / 其它 item', () {
    test('Gateway notice 追加为默认折叠的 SystemNoticeEntry', () {
      final state = ConversationReducer.applyUpstreamFrame(
        stateWithTurns(<Map<String, dynamic>>[
          turnWithItems(<Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
          ]),
        ]),
        'notice',
        <String, dynamic>{
          'level': 'warning',
          'title': '模型未配置',
          'detail': '请先选择模型',
          'code': 'model.not_configured',
        },
      );
      final entries = projectTimeline(state);
      expect(entries.last, isA<SystemNoticeEntry>());
      final notice = entries.last as SystemNoticeEntry;
      expect(notice.key, 'notice:model.not_configured');
      expect(notice.kind, 'gateway_notice');
      expect(notice.title, '模型未配置');
      expect(notice.body, '请先选择模型');
      expect(notice.severity, 'warning');
      expect(notice.expanded, isFalse);

      final expanded = ConversationReducer.toggleExpanded(state, notice.key);
      expect(
        (projectTimeline(expanded).last as SystemNoticeEntry).expanded,
        isTrue,
      );
    });

    test('队列项仅在无乐观气泡/正式 turn 时渲染 QueueInlineEntry 且不重复', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(
              itemId: 'u-formal',
              promptIds: const <String>['q-formal'],
            ),
          ],
        ),
      ]);
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(
          promptId: 'q-opt',
          text: 'optimistic queued',
          createdAtMs: 1000,
          deliveryState: OptimisticDeliveryState.submitted,
          acceptedAs: 'queue',
          queuePosition: 1,
        ),
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{
              'prompt_id': 'q-opt',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'optimistic queued'},
              ],
              'created_at': kIso,
            },
            <String, dynamic>{
              'prompt_id': 'q-formal',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'already formal'},
              ],
              'created_at': kIso,
            },
            <String, dynamic>{
              'prompt_id': 'q-inline',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': 'inline queued'},
              ],
              'created_at': kIso,
              'steer': 'checking',
            },
          ],
        },
      );
      final entries = projectTimeline(state);
      final optimistic = entries.whereType<OptimisticBubbleEntry>().toList();
      expect(optimistic.map((e) => e.promptId), <String>['q-opt']);
      final inline = entries.whereType<QueueInlineEntry>().toList();
      expect(inline.map((e) => e.promptId), <String>['q-inline']);
      expect(inline.single.key, 'queue:q-inline');
      // q-formal 已在正式 turn 中，不再计入排队队列，真实队位为 2。
      expect(inline.single.queuePosition, 2);
      expect(inline.single.steer, 'checking');
      expect(inline.single.canSteer, isFalse);
      expect(entries.whereType<TurnMessageEntry>().length, 1);
    });

    test('settled prompt id 不会在队列条目中重复出现', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(
              itemId: 'u-1',
              promptIds: const <String>['p-settled'],
            ),
          ],
        ),
      ]);
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'p-settled', 'created_at': kIso},
          ],
        },
      );
      expect(projectTimeline(state).whereType<QueueInlineEntry>(), isEmpty);
    });

    test('notification/fork_boundary 映射为系统提示，model_context 与未知项跳过', () {
      final state = stateWithTurns(<Map<String, dynamic>>[
        turnWithItems(<Map<String, dynamic>>[
          <String, dynamic>{
            'type': 'notification',
            'item_id': 'n-1',
            'status': 'ended',
            'notification_id': 'notif-1',
            'title': 'Task done',
            'body': 'output ready',
            'severity': 'warning',
            'notification_type': 'task',
            'source': <String, dynamic>{'kind': 'task', 'id': 'tk'},
          },
          <String, dynamic>{
            'type': 'system',
            'kind': 'fork_boundary',
            'item_id': 'sys-1',
            'status': 'ended',
            'source': 'fork',
            'forked_from': <String, dynamic>{'agent_id': 'main'},
          },
          <String, dynamic>{
            'type': 'model_context',
            'item_id': 'mc-1',
            'status': 'ended',
            'source': 'reminder',
            'text': 'hidden from timeline',
          },
          <String, dynamic>{
            'type': 'future_unknown',
            'item_id': 'unk-1',
            'status': 'ended',
          },
        ]),
      ]);
      final entries = projectTimeline(state);
      expect(entries.length, 2);
      expect(entries.every((e) => e is SystemNoticeEntry), isTrue);
      final notification = entries[0] as SystemNoticeEntry;
      expect(notification.key, 'notification:n-1');
      expect(notification.kind, 'notification');
      expect(notification.title, 'Task done');
      expect(notification.severity, 'warning');
      final fork = entries[1] as SystemNoticeEntry;
      expect(fork.key, 'system:sys-1');
      expect(fork.title, 'Forked conversation · fork');
    });

    test('组合场景下所有时间线条目 key 唯一且稳定', () {
      var state = stateWithTurns(<Map<String, dynamic>>[
        turnJson(
          turnId: 't-1',
          ordinal: 0,
          items: <Map<String, dynamic>>[
            userMessageJson(itemId: 'u-1', promptIds: const <String>['p1']),
            reasoningJson(
              itemId: 'r-1',
              status: 'ended',
              text: 't',
              durationMs: 1000,
            ),
            completedTool(
              itemId: 'tool-1',
              name: 'Bash',
              input: const {'command': 'a'},
            ),
            completedTool(
              itemId: 'tool-2',
              name: 'Read',
              input: const {'file_path': 'b'},
            ),
            assistantMessageJson(
              itemId: 'a-1',
              status: 'ended',
              text: 'answer',
            ),
            compactionSystemJson(itemId: 'cmp-1', summary: 'sum'),
          ],
        ),
      ]);
      state = ConversationReducer.addOptimistic(
        state,
        const OptimisticMessage(promptId: 'p-opt', text: 'opt', createdAtMs: 1),
      );
      state = ConversationReducer.applyUpstreamFrame(
        state,
        'queue',
        <String, dynamic>{
          'inputs': <Map<String, dynamic>>[
            <String, dynamic>{'prompt_id': 'p-queue', 'created_at': kIso},
          ],
        },
      );
      final entries = projectTimeline(state);
      final keys = entries.map((e) => e.key).toList();
      expect(keys.toSet().length, keys.length);
      expect(
        keys,
        containsAll(<String>[
          'user:u-1',
          'thinking:r-1',
          'activity:tool-1',
          'assistant:a-1',
          'compaction:cmp-1',
          'optimistic:p-opt',
          'queue:p-queue',
        ]),
      );
      expect(projectTimeline(state).map((e) => e.key).toList(), keys);
    });
  });
}
