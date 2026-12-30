import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/ui/status_breath_dot.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/chat/ui/chat_work_activity.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

SwarmTaskItem _task({
  required String id,
  String kind = 'shell',
  String status = 'running',
  String? outcome,
  String? command,
  String? description,
  int? startedAtMs,
  String? childAgentId,
}) {
  return SwarmTaskItem(
    taskId: id,
    kind: kind,
    status: status,
    outcome: outcome,
    command: command,
    description: description,
    startedAtMs: startedAtMs,
    childAgentId: childAgentId,
  );
}

ConversationState _timelineState(List<ChatItem> items) {
  return ConversationState(
    turns: <ChatTurn>[makeTurn(turnId: 'turn-1', items: items)],
  );
}

void main() {
  group('后台 Bash 任务派生纯函数', () {
    test('task 状态派生：仅 running shell，过滤 ended 与 subagent', () {
      final tasks = <SwarmTaskItem>[
        _task(
          id: 'bash-2',
          command: 'tail -f app.log\nsecond line',
          description: 'Tailing logs',
          startedAtMs: 2000,
        ),
        _task(
          id: 'bash-ended',
          status: 'ended',
          outcome: 'completed',
          command: 'echo done',
          startedAtMs: 100,
        ),
        _task(
          id: 'sub-1',
          kind: 'subagent',
          description: 'Research',
          childAgentId: 'child-1',
          startedAtMs: 50,
        ),
        _task(
          id: 'bash-1',
          command: 'npm run dev',
          description: 'Dev server',
          startedAtMs: 1000,
        ),
        _task(
          id: 'bash-desc-only',
          description: 'Log watcher',
          startedAtMs: 3000,
        ),
      ];

      final derived = backgroundBashTasksFromTaskStates(tasks);

      expect(derived.map((task) => task.id), <String>[
        'bash-1',
        'bash-2',
        'bash-desc-only',
      ]);
      expect(derived.first.summary, 'npm run dev');
      expect(derived.first.description, 'Dev server');
      expect(derived[1].summary, 'tail -f app.log');
      expect(derived[1].description, 'Tailing logs');
      expect(derived[2].summary, 'Log watcher');
      expect(derived.every((task) => task.isRunning), isTrue);
    });

    test('时间线派生：识别运行中后台 bash，排除前台/失败/已通知完成', () {
      final state = _timelineState(<ChatItem>[
        ToolCallItem(
          itemId: 't-bg-running',
          status: 'ended',
          outcome: 'completed',
          name: 'Bash',
          stage: '',
          input: const <String, dynamic>{
            'command': 'npm run dev',
            'run_in_background': true,
            'description': 'Dev server',
          },
          output: 'task_id: bg-1\nkind: bash\nstatus: starting',
          startedAt: '2026-12-30T10:00:00.000Z',
        ),
        ToolCallItem(
          itemId: 't-bg-completed',
          status: 'ended',
          outcome: 'completed',
          name: 'Bash',
          input: const <String, dynamic>{
            'command': 'echo quick',
            'run_in_background': true,
          },
          output: 'task_id: bg-2\nkind: bash',
        ),
        NotificationItem(
          itemId: 'n-bg-2',
          status: 'ended',
          notificationId: 'notice-bg-2',
          title: 'Background task completed',
          notificationType: 'task.completed',
          taskId: 'bg-2',
        ),
        ToolCallItem(
          itemId: 't-bg-failed',
          status: 'ended',
          outcome: 'failed',
          name: 'Bash',
          error: 'rejected',
          input: const <String, dynamic>{
            'command': 'rm -rf /tmp/x',
            'run_in_background': true,
          },
        ),
        ToolCallItem(
          itemId: 't-fg',
          status: 'ended',
          outcome: 'completed',
          name: 'Bash',
          input: const <String, dynamic>{'command': 'flutter test'},
          output: 'All tests passed',
        ),
        ToolCallItem(
          itemId: 't-awaiting',
          status: 'running',
          name: 'Bash',
          stage: 'awaiting_approval',
          input: const <String, dynamic>{
            'command': 'sleep 100',
            'run_in_background': true,
          },
        ),
        ToolCallItem(
          itemId: 't-shell-json',
          status: 'ended',
          outcome: 'completed',
          name: 'Shell',
          inputText: '{"command":"sleep 30","run_in_background":true}',
          output: 'task_id: bg-3\nkind: shell',
        ),
      ]);

      final derived = backgroundBashTasksFromTimeline(state);

      expect(derived.map((task) => task.id), <String>['bg-1', 'bg-3']);
      expect(derived.first.summary, 'npm run dev');
      expect(derived.first.description, 'Dev server');
      expect(derived[1].summary, 'sleep 30');
      expect(
        derived.first.startedAtMs,
        DateTime.parse('2026-12-30T10:00:00.000Z').millisecondsSinceEpoch,
      );
    });

    test('组合派生：task 事件源非空时以任务状态为准，否则回退时间线', () {
      final state = _timelineState(<ChatItem>[
        ToolCallItem(
          itemId: 't-bg',
          status: 'ended',
          outcome: 'completed',
          name: 'Bash',
          input: const <String, dynamic>{
            'command': 'npm run dev',
            'run_in_background': true,
          },
          output: 'task_id: bg-1',
        ),
      ]);

      final fromTimeline = deriveBackgroundBashTasks(state: state);
      expect(fromTimeline.map((task) => task.id), <String>['bg-1']);

      final authoritativeEmpty = deriveBackgroundBashTasks(
        state: state,
        taskStates: <SwarmTaskItem>[
          _task(
            id: 'bash-1',
            status: 'ended',
            outcome: 'killed',
            command: 'npm run dev',
          ),
        ],
      );
      expect(authoritativeEmpty, isEmpty);

      final fromStates = deriveBackgroundBashTasks(
        state: state,
        taskStates: <SwarmTaskItem>[
          _task(id: 'bash-live', command: 'sleep 60', startedAtMs: 5),
        ],
      );
      expect(fromStates.map((task) => task.id), <String>['bash-live']);
    });
  });

  group('ChatDetailPage 后台任务与子代理呼吸灯胶囊', () {
    testWidgets('无后台任务且无活跃子代理时完全不显示胶囊', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      expect(find.byKey(const ValueKey('chat-bg-tasks-pill')), findsNothing);
      expect(find.byKey(const ValueKey('chat-swarm-pill')), findsNothing);
      expect(find.byType(StatusBreathDot), findsNothing);
    });

    testWidgets('后台任务胶囊显示呼吸灯与计数，点击弹出任务列表并可停止单任务', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final stopped = <String>[];
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
            clock: () => DateTime.fromMillisecondsSinceEpoch(100000),
            backgroundBashTasks: const <BackgroundBashTaskInfo>[
              BackgroundBashTaskInfo(
                id: 'bg-1',
                summary: 'npm run dev',
                description: 'Dev server',
                startedAtMs: 35000,
              ),
              BackgroundBashTaskInfo(
                id: 'bg-2',
                summary: 'tail -f app.log',
                startedAtMs: 90000,
              ),
            ],
            onStopBackgroundTask: (taskId) async {
              stopped.add(taskId);
            },
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      final pillFinder = find.byKey(const ValueKey('chat-bg-tasks-pill'));
      expect(pillFinder, findsOneWidget);
      expect(find.text('后台任务 2'), findsOneWidget);
      expect(
        find.descendant(of: pillFinder, matching: find.byType(StatusBreathDot)),
        findsOneWidget,
      );

      await tester.tap(pillFinder);
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const ValueKey('chat-bg-tasks-sheet')), findsOneWidget);
      expect(find.text('后台任务'), findsWidgets);
      expect(find.text('npm run dev'), findsOneWidget);
      expect(find.text('Dev server'), findsOneWidget);
      expect(find.text('tail -f app.log'), findsOneWidget);
      expect(find.textContaining('已运行 1m 5s'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('chat-bg-task-stop-bg-1')));
      await pumpFrames(tester, frames: 5);
      expect(stopped, <String>['bg-1']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('子代理胶囊点击触发 onOpenSwarm 回调且 390 宽无溢出', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var opened = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
            swarmActiveCount: 1,
            backgroundBashTasks: const <BackgroundBashTaskInfo>[
              BackgroundBashTaskInfo(id: 'bg-1', summary: 'npm run dev'),
            ],
            onOpenSwarm: () => opened++,
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      expect(tester.takeException(), isNull);
      final swarmPill = find.byKey(const ValueKey('chat-swarm-pill'));
      expect(swarmPill, findsOneWidget);
      expect(find.text('子代理 1'), findsOneWidget);
      expect(
        find.descendant(of: swarmPill, matching: find.byType(StatusBreathDot)),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('chat-bg-tasks-pill')), findsOneWidget);

      await tester.tap(swarmPill);
      await pumpFrames(tester, frames: 5);
      expect(opened, 1);
    });

    testWidgets('未传 onOpenSwarm 时点击子代理胶囊直接嵌入 SwarmPanel 弹层', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final swarm = SwarmController(
        sessionId: 's1',
        upstreamEvents: const Stream<Map<String, dynamic>>.empty(),
        taskCommand: (type, payload) async => const <String, dynamic>{},
      );
      addTearDown(swarm.dispose);
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
            swarmActiveCount: 1,
            swarmController: swarm,
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      await tester.tap(find.byKey(const ValueKey('chat-swarm-pill')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byType(SwarmPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
