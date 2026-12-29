import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

Widget _wrap(Widget child) =>
    MaterialApp(theme: KimiTheme.light(), home: child);

Future<void> _pumpSteps(WidgetTester tester, {int steps = 15}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

class _Harness {
  _Harness({
    List<Map<String, dynamic>> Function(String childAgentId)? turnsLoader,
    Future<bool> Function(String sessionId, String childAgentId)?
    cancelChildAgent,
    Duration stopGracePeriod = const Duration(seconds: 3),
  }) : stream = StreamController<Map<String, dynamic>>.broadcast(sync: true),
       sender = FakeTaskSender() {
    controller = SwarmController(
      sessionId: 's1',
      agentId: 'main',
      upstreamEvents: stream.stream,
      taskCommand: sender.call,
      childTurnsLoader: turnsLoader == null
          ? null
          : (childId) async => turnsLoader(childId),
      cancelChildAgent: cancelChildAgent,
      stopGracePeriod: stopGracePeriod,
    );
  }

  final StreamController<Map<String, dynamic>> stream;
  final FakeTaskSender sender;
  late final SwarmController controller;

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await _pumpSteps(tester, steps: 1);
    controller.dispose();
    await stream.close();
  }
}

void main() {
  group('SwarmCard', () {
    testWidgets('running card shows stop button, model, output preview and '
        'opens detail', (tester) async {
      var taps = 0;
      var stops = 0;
      final task = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't1',
        'kind': 'subagent',
        'status': 'running',
        'phase': 'working',
        'description': 'Explore codebase',
        'swarm_index': 1,
        'model': 'k2',
        'thinking': 'high',
        'started_at': '2026-12-29T10:00:00.000Z',
      });
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: SwarmCard(
                task: task,
                outputPreview: 'latest output line',
                now: DateTime.utc(2026, 12, 29, 10, 0, 45),
                onTap: () => taps += 1,
                onStop: () => stops += 1,
              ),
            ),
          ),
        ),
      );
      await _pumpSteps(tester);

      expect(find.text('Explore codebase'), findsOneWidget);
      expect(find.byKey(const Key('swarm-model-t1')), findsOneWidget);
      expect(find.text('k2 · high'), findsOneWidget);
      expect(find.text('45s'), findsOneWidget);
      expect(find.text('latest output line'), findsOneWidget);
      expect(find.byKey(const Key('swarm-stop-t1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('swarm-card-tap-t1')));
      await _pumpSteps(tester);
      expect(taps, 1);

      await tester.tap(find.byKey(const Key('swarm-stop-t1')));
      await _pumpSteps(tester);
      expect(
        find.byKey(const Key('swarm-stop-confirm-message')),
        findsOneWidget,
      );
      expect(
        find.text('确认停止该子 agent？将尝试优雅停止，若 3 秒内未响应将取消该子 agent 的后续任务。'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('swarm-stop-cancel-button')));
      await _pumpSteps(tester);
      expect(stops, 0);

      await tester.tap(find.byKey(const Key('swarm-stop-t1')));
      await _pumpSteps(tester);
      await tester.tap(find.byKey(const Key('swarm-stop-confirm-button')));
      await _pumpSteps(tester);
      expect(stops, 1);
    });

    testWidgets('ended card never renders stop button and shows summary', (
      tester,
    ) async {
      final task = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't2',
        'kind': 'subagent',
        'status': 'ended',
        'outcome': 'completed',
        'description': 'Finished task',
        'result_summary': 'All tests green',
      });
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SwarmCard(task: task, onStop: () {}),
          ),
        ),
      );
      await _pumpSteps(tester);

      expect(find.byKey(const Key('swarm-stop-t2')), findsNothing);
      expect(find.text('已完成'), findsOneWidget);
      expect(find.text('All tests green'), findsOneWidget);
    });

    testWidgets('stopping card shows disabled 正在停止… label', (tester) async {
      final task = SwarmTaskItem.fromJson(<String, dynamic>{
        'task_id': 't3',
        'status': 'running',
        'description': 'Running task',
      });
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SwarmCard(task: task, isStopping: true, onStop: () {}),
          ),
        ),
      );
      await _pumpSteps(tester);

      expect(find.text('正在停止…'), findsOneWidget);
      expect(find.byKey(const Key('swarm-stopping-t3')), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.byKey(const Key('swarm-stop-t3')),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('SwarmListView / SwarmPanel', () {
    testWidgets('empty state copy', (tester) async {
      await tester.pumpWidget(
        _wrap(const Scaffold(body: SwarmListView(tasks: <SwarmTaskItem>[]))),
      );
      await _pumpSteps(tester);
      expect(find.text('当前暂无子 agent 任务'), findsOneWidget);
      expect(find.text('开启 Swarm 模式后，子任务将在这里显示'), findsOneWidget);
      expect(find.text('共 0 个子 agent · 运行中 0'), findsOneWidget);
    });

    testWidgets('mobile single column and tablet two column grids overflow '
        'free', (tester) async {
      final tasks = <SwarmTaskItem>[
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't1',
          'status': 'running',
          'description': 'First subagent with a reasonably long description',
          'model': 'k2',
          'swarm_index': 0,
          'child_agent_id': 'a1',
        }),
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't2',
          'status': 'running',
          'phase': 'suspended',
          'description': 'Second subagent',
          'swarm_index': 1,
        }),
        SwarmTaskItem.fromJson(<String, dynamic>{
          'task_id': 't3',
          'status': 'ended',
          'outcome': 'failed',
          'description': 'Third subagent',
          'result_summary': 'failed because of timeout',
        }),
      ];

      await _setSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SwarmListView(
              tasks: tasks,
              outputs: const <String, String>{'t1': 'line one\ncurrent line'},
            ),
          ),
        ),
      );
      await _pumpSteps(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('swarm-list-single')), findsOneWidget);
      expect(find.byKey(const Key('swarm-list-grid')), findsNothing);
      expect(find.text('共 3 个子 agent · 运行中 2'), findsOneWidget);
      expect(find.text('current line'), findsOneWidget);

      await _setSurface(tester, const Size(1400, 1000));
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SwarmListView(
              tasks: tasks,
              outputs: const <String, String>{'t1': 'line one\ncurrent line'},
            ),
          ),
        ),
      );
      await _pumpSteps(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('swarm-list-grid')), findsOneWidget);
      expect(find.byKey(const Key('swarm-list-single')), findsNothing);
    });

    testWidgets('SwarmPanel reacts to controller events and stops tasks', (
      tester,
    ) async {
      final harness = _Harness();
      harness.stream.add(<String, dynamic>{
        'type': 'task.list',
        'tasks': <Map<String, dynamic>>[
          taskFrame('t1', description: 'Worker one', childAgentId: 'a1'),
        ],
      });
      await tester.pumpWidget(
        _wrap(Scaffold(body: SwarmPanel(controller: harness.controller))),
      );
      await _pumpSteps(tester);
      expect(find.text('Worker one'), findsOneWidget);
      expect(find.byKey(const Key('swarm-stop-t1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('swarm-stop-t1')));
      await _pumpSteps(tester);
      await tester.tap(find.byKey(const Key('swarm-stop-confirm-button')));
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.stop'), 1);
      expect(find.text('正在停止…'), findsOneWidget);

      harness.stream.add(taskFrame('t1', status: 'ended', outcome: 'killed'));
      await _pumpSteps(tester);
      expect(find.byKey(const Key('swarm-stop-t1')), findsNothing);
      expect(find.text('已终止'), findsOneWidget);

      await harness.dispose(tester);
    });
  });

  group('SubAgentDetailPage', () {
    testWidgets('watches task on open, streams output and unwatches on close', (
      tester,
    ) async {
      final harness = _Harness();
      harness.stream.add(
        taskFrame('t1', description: 'Detail task', childAgentId: 'a1'),
      );
      await tester.pumpWidget(
        _wrap(SubAgentDetailPage(controller: harness.controller, taskId: 't1')),
      );
      await _pumpSteps(tester);

      expect(harness.sender.countOf('task.watch'), 1);
      expect(harness.sender.payloadsOf('task.watch').single, <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'task_id': 't1',
        'tail_bytes': 32768,
      });

      harness.stream.add(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 0,
        'text': 'hello log',
      });
      await _pumpSteps(tester);
      final outputText = tester.widget<SelectableText>(
        find.byKey(const Key('swarm-output-text')),
      );
      expect(outputText.data, 'hello log');
      expect(find.text('已读偏移 9 字节'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.unwatch'), 1);
      expect(
        harness.sender.payloadsOf('task.unwatch').single,
        <String, dynamic>{
          'session_id': 's1',
          'agent_id': 'main',
          'task_id': 't1',
        },
      );

      await harness.dispose(tester);
    });

    testWidgets('turns tab lazily loads child turns exactly once across tab '
        'switches', (tester) async {
      var turnLoads = 0;
      final harness = _Harness(
        turnsLoader: (childId) {
          turnLoads += 1;
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'turn_id': 'turn-1',
              'ordinal': 0,
              'status': 'ended',
              'items': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'user_message', 'text': 'user asks'},
                <String, dynamic>{
                  'type': 'assistant_message',
                  'text': 'assistant answers',
                },
              ],
            },
          ];
        },
      );
      harness.stream.add(
        taskFrame(
          't1',
          status: 'ended',
          outcome: 'completed',
          childAgentId: 'a1',
        ),
      );
      await tester.pumpWidget(
        _wrap(SubAgentDetailPage(controller: harness.controller, taskId: 't1')),
      );
      await _pumpSteps(tester);
      expect(turnLoads, 0);

      await tester.tap(find.text('对话轮次'));
      await _pumpSteps(tester);
      expect(turnLoads, 1);
      expect(find.text('user asks'), findsOneWidget);
      expect(find.text('assistant answers'), findsOneWidget);

      await tester.tap(find.text('输出日志'));
      await _pumpSteps(tester);
      await tester.tap(find.text('对话轮次'));
      await _pumpSteps(tester);
      expect(turnLoads, 1);

      await harness.dispose(tester);
    });

    testWidgets('turns failure shows empty state and retry reloads', (
      tester,
    ) async {
      var attempts = 0;
      final harness = _Harness(
        turnsLoader: (childId) {
          attempts += 1;
          if (attempts == 1) throw Exception('network');
          return <Map<String, dynamic>>[
            <String, dynamic>{'turn_id': 'turn-1', 'title': 'recovered'},
          ];
        },
      );
      harness.stream.add(
        taskFrame(
          't1',
          status: 'ended',
          outcome: 'completed',
          childAgentId: 'a1',
        ),
      );
      await tester.pumpWidget(
        _wrap(SubAgentDetailPage(controller: harness.controller, taskId: 't1')),
      );
      await _pumpSteps(tester);

      await tester.tap(find.text('对话轮次'));
      await _pumpSteps(tester);
      expect(attempts, 1);
      expect(find.byKey(const Key('swarm-turns-empty')), findsOneWidget);
      expect(find.byKey(const Key('swarm-turns-retry')), findsOneWidget);

      await tester.tap(find.text('输出日志'));
      await _pumpSteps(tester);
      await tester.tap(find.text('对话轮次'));
      await _pumpSteps(tester);
      expect(attempts, 1);

      await tester.tap(find.byKey(const Key('swarm-turns-retry')));
      await _pumpSteps(tester);
      expect(attempts, 2);
      expect(find.text('recovered'), findsOneWidget);

      await harness.dispose(tester);
    });

    testWidgets('detail stop button confirms, disables while stopping and '
        'disappears on ended frame', (tester) async {
      final harness = _Harness();
      harness.stream.add(
        taskFrame('t1', description: 'Long worker', childAgentId: 'a1'),
      );
      await tester.pumpWidget(
        _wrap(SubAgentDetailPage(controller: harness.controller, taskId: 't1')),
      );
      await _pumpSteps(tester);

      expect(find.byKey(const Key('swarm-detail-stop-button')), findsOneWidget);
      expect(find.byKey(const Key('swarm-background-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('swarm-detail-stop-button')));
      await _pumpSteps(tester);
      await tester.tap(find.byKey(const Key('swarm-stop-cancel-button')));
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.stop'), 0);

      await tester.tap(find.byKey(const Key('swarm-detail-stop-button')));
      await _pumpSteps(tester);
      await tester.tap(find.byKey(const Key('swarm-stop-confirm-button')));
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.stop'), 1);
      expect(find.text('正在停止…'), findsOneWidget);
      final stopButton = tester.widget<FilledButton>(
        find.byKey(const Key('swarm-detail-stop-button')),
      );
      expect(stopButton.onPressed, isNull);

      harness.stream.add(taskFrame('t1', status: 'ended', outcome: 'killed'));
      await _pumpSteps(tester);
      expect(find.byKey(const Key('swarm-detail-stop-button')), findsNothing);
      expect(find.byKey(const Key('swarm-background-button')), findsNothing);
      expect(find.text('已终止'), findsOneWidget);

      await harness.dispose(tester);
    });

    testWidgets('ended detail shows result summary and task info tab fields', (
      tester,
    ) async {
      final harness = _Harness();
      harness.stream.add(<String, dynamic>{
        'type': 'task',
        'task_id': 't1',
        'kind': 'subagent',
        'status': 'ended',
        'outcome': 'completed',
        'description': 'Finished worker',
        'child_agent_id': 'a1',
        'parent_tool_call_id': 'call-1',
        'swarm_index': 2,
        'detached': true,
        'result_summary': 'finished work',
        'state_reason': 'done',
        'started_at': '2026-12-29T10:00:00.000Z',
      });
      await tester.pumpWidget(
        _wrap(SubAgentDetailPage(controller: harness.controller, taskId: 't1')),
      );
      await _pumpSteps(tester);

      expect(find.byKey(const Key('swarm-detail-stop-button')), findsNothing);
      expect(
        find.byKey(const Key('swarm-detail-result-summary')),
        findsOneWidget,
      );
      expect(find.text('finished work'), findsOneWidget);

      await tester.tap(find.text('任务信息'));
      await _pumpSteps(tester);
      expect(find.text('task_id'), findsOneWidget);
      expect(find.text('t1'), findsOneWidget);
      expect(find.text('child_agent_id'), findsOneWidget);
      expect(find.text('a1'), findsOneWidget);
      expect(find.text('parent_tool_call_id'), findsOneWidget);
      expect(find.text('call-1'), findsOneWidget);
      await tester.drag(
        find.byKey(const Key('swarm-info-list')),
        const Offset(0, -300),
      );
      await _pumpSteps(tester);
      expect(find.text('state_reason'), findsOneWidget);

      await harness.dispose(tester);
    });

    testWidgets('two detail pages share watch refcount and only unwatch when '
        'last closes', (tester) async {
      final harness = _Harness();
      harness.stream.add(
        taskFrame('t1', description: 'Shared worker', childAgentId: 'a1'),
      );
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          navigatorKey: navKey,
          home: SubAgentDetailPage(
            controller: harness.controller,
            taskId: 't1',
          ),
        ),
      );
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.watch'), 1);
      expect(harness.controller.watchRefCountOf('t1'), 1);

      navKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SubAgentDetailPage(controller: harness.controller, taskId: 't1'),
        ),
      );
      await _pumpSteps(tester);
      expect(harness.sender.countOf('task.watch'), 1);
      expect(harness.controller.watchRefCountOf('t1'), 2);

      navKey.currentState!.pop();
      await _pumpSteps(tester, steps: 30);
      expect(harness.sender.countOf('task.unwatch'), 0);
      expect(harness.controller.watchRefCountOf('t1'), 1);

      navKey.currentState!.pop();
      await _pumpSteps(tester, steps: 30);
      expect(harness.sender.countOf('task.unwatch'), 1);
      expect(harness.controller.watchRefCountOf('t1'), 0);

      await harness.dispose(tester);
    });

    testWidgets('detail sheet opens via helper and unwatches on close', (
      tester,
    ) async {
      final harness = _Harness();
      harness.stream.add(
        taskFrame('t1', description: 'Sheet worker', childAgentId: 'a1'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const Key('open-detail-sheet'),
                  onPressed: () => showSubAgentDetailSheet(
                    context,
                    controller: harness.controller,
                    taskId: 't1',
                  ),
                  child: const Text('open detail'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-detail-sheet')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Sheet worker'), findsOneWidget);
      expect(harness.sender.countOf('task.watch'), 1);

      await tester.tap(find.byKey(const Key('sub-agent-detail-sheet-close')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Sheet worker'), findsNothing);
      expect(harness.sender.countOf('task.unwatch'), 1);

      await harness.dispose(tester);
    });

    for (final size in const <Size>[Size(390, 844), Size(1400, 1000)]) {
      testWidgets(
        'detail page tabs overflow free at ${size.width}x${size.height}',
        (tester) async {
          await _setSurface(tester, size);
          final harness = _Harness(
            turnsLoader: (childId) => <Map<String, dynamic>>[
              <String, dynamic>{
                'turn_id': 'turn-1',
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'type': 'user_message',
                    'text': 'A very long user prompt ' * 3,
                  },
                  <String, dynamic>{
                    'type': 'assistant_message',
                    'text': 'A very long assistant answer ' * 3,
                  },
                ],
              },
            ],
          );
          harness.stream.add(<String, dynamic>{
            'type': 'task',
            'task_id': 't1',
            'kind': 'subagent',
            'status': 'running',
            'phase': 'suspended',
            'description':
                'A long running subagent description for layout checks',
            'child_agent_id': 'agent-1234567890',
            'swarm_index': 1,
            'model': 'kimi-k2-thinking',
            'thinking': 'high',
            'started_at': '2026-12-29T10:00:00.000Z',
          });
          await tester.pumpWidget(
            _wrap(
              SubAgentDetailPage(controller: harness.controller, taskId: 't1'),
            ),
          );
          await _pumpSteps(tester);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('任务信息'));
          await _pumpSteps(tester);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('对话轮次'));
          await _pumpSteps(tester);
          expect(tester.takeException(), isNull);

          await harness.dispose(tester);
        },
      );
    }

    testWidgets('missing task shows placeholder without crashing', (
      tester,
    ) async {
      final harness = _Harness();
      await tester.pumpWidget(
        _wrap(
          SubAgentDetailPage(controller: harness.controller, taskId: 'missing'),
        ),
      );
      await _pumpSteps(tester);
      expect(find.byKey(const Key('swarm-detail-missing')), findsOneWidget);
      expect(harness.sender.countOf('task.watch'), 1);
      await harness.dispose(tester);
    });
  });
}
