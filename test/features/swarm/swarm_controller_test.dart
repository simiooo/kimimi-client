import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'fakes.dart';

void main() {
  group('task events', () {
    test('task.list updates tasks, filtering and sorting', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );
      addTearDown(() async {
        controller.dispose();
        await stream.close();
      });

      stream.add(<String, dynamic>{
        'type': 'task.list',
        'session_id': 's1',
        'agent_id': 'main',
        'tasks': <Map<String, dynamic>>[
          taskFrame(
            't-ended',
            status: 'ended',
            outcome: 'completed',
            swarmIndex: 0,
            resultSummary: 'done',
          ),
          taskFrame('t-run-1', swarmIndex: 1, childAgentId: 'a1'),
          taskFrame('t-run-0', swarmIndex: 0, childAgentId: 'a0'),
          taskFrame('t-shell', kind: 'shell', command: 'ls'),
        ],
      });
      await Future<void>.delayed(Duration.zero);

      expect(controller.allTasks, hasLength(4));
      final swarm = controller.swarmTasks;
      expect(swarm.map((e) => e.taskId).toList(), <String>[
        't-run-0',
        't-run-1',
        't-ended',
      ]);
      expect(controller.activeSwarmCount, 2);
      expect(controller.taskOf('t-shell')!.kind, 'shell');
    });

    test('showAllKinds includes shell tasks', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
        showAllKinds: true,
      );
      addTearDown(() async {
        controller.dispose();
        await stream.close();
      });
      controller.handleEvent(<String, dynamic>{
        'type': 'task.list',
        'tasks': <Map<String, dynamic>>[
          taskFrame('t-shell', kind: 'shell', command: 'ls'),
        ],
      });
      expect(controller.swarmTasks.map((e) => e.taskId), <String>['t-shell']);
    });

    test('task incremental update merges and preserves existing fields', () {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );
      addTearDown(() {
        controller.dispose();
        stream.close();
      });

      controller.handleEvent(
        taskFrame(
          't1',
          description: 'Analyze codebase',
          childAgentId: 'a1',
          swarmIndex: 1,
          model: 'k2',
          phase: 'working',
        ),
      );
      expect(controller.taskOf('t1')!.description, 'Analyze codebase');

      // 增量帧只带 status/outcome，不冲掉既有 description/model/child_agent_id。
      controller.handleEvent(<String, dynamic>{
        'type': 'task',
        'session_id': 's1',
        'agent_id': 'main',
        'task_id': 't1',
        'status': 'ended',
        'outcome': 'completed',
        'result_summary': 'finished',
      });
      final updated = controller.taskOf('t1')!;
      expect(updated.status, 'ended');
      expect(updated.outcome, 'completed');
      expect(updated.resultSummary, 'finished');
      expect(updated.description, 'Analyze codebase');
      expect(updated.model, 'k2');
      expect(updated.childAgentId, 'a1');
      expect(updated.swarmIndex, 1);
      expect(updated.isEnded, isTrue);
    });

    test('task.output appends with overlap dedupe, gap and utf8 offsets', () {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );
      addTearDown(() {
        controller.dispose();
        stream.close();
      });

      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 0,
        'text': 'hello ',
      });
      expect(controller.outputOf('t1'), 'hello ');
      expect(controller.outputOffsetOf('t1'), 6);

      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 6,
        'text': 'world',
      });
      expect(controller.outputOf('t1'), 'hello world');
      expect(controller.outputOffsetOf('t1'), 11);

      // 完全重复的旧片段忽略。
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 3,
        'text': 'lo world',
      });
      expect(controller.outputOf('t1'), 'hello world');
      expect(controller.outputOffsetOf('t1'), 11);

      // 部分重叠仅追加后缀。
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 6,
        'text': 'world!!!',
      });
      expect(controller.outputOf('t1'), 'hello world!!!');
      expect(controller.outputOffsetOf('t1'), 14);

      // 有空隙时直接追加，不卡死。
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 20,
        'text': 'gap',
      });
      expect(controller.outputOf('t1'), 'hello world!!!gap');
      expect(controller.outputOffsetOf('t1'), 23);

      // UTF-8 多字节偏移重叠：'你好' 为 6 字节。
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't2',
        'offset': 0,
        'text': '你好',
      });
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't2',
        'offset': 3,
        'text': '好世界',
      });
      expect(controller.outputOf('t2'), '你好世界');
      expect(controller.outputOffsetOf('t2'), 12);
    });

    test('output buffer is capped to maxOutputChars keeping tail', () {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
        maxOutputChars: 10,
      );
      addTearDown(() {
        controller.dispose();
        stream.close();
      });
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 0,
        'text': '0123456789abcdefghij0123456789',
      });
      expect(controller.outputOf('t1').length, 10);
      expect(controller.outputOf('t1'), '0123456789');
    });

    test('task.list keeps existing output buffer', () {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );
      addTearDown(() {
        controller.dispose();
        stream.close();
      });
      controller.handleEvent(<String, dynamic>{
        'type': 'task.output',
        'task_id': 't1',
        'offset': 0,
        'text': 'streamed log',
      });
      controller.handleEvent(<String, dynamic>{
        'type': 'task.list',
        'tasks': <Map<String, dynamic>>[taskFrame('t1', description: 'd')],
      });
      expect(controller.outputOf('t1'), 'streamed log');
      expect(controller.taskOf('t1')!.description, 'd');
    });

    test('initialLoader loads fallback tasks once', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      var loads = 0;
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
        initialLoader: () async {
          loads += 1;
          return <SwarmTaskItem>[
            const SwarmTaskItem(
              taskId: 'loaded-1',
              description: 'loaded task',
              status: 'running',
            ),
          ];
        },
      );
      await Future<void>.delayed(Duration.zero);
      expect(loads, 1);
      expect(controller.taskOf('loaded-1')!.description, 'loaded task');
      controller.dispose();
      await stream.close();
    });
  });

  group('stop orchestration', () {
    test('scenario A: ended task frame cancels grace fallback', () {
      fakeAsync((async) {
        final stream = StreamController<Map<String, dynamic>>.broadcast(
          sync: true,
        );
        final sender = FakeTaskSender();
        var cancelCalls = 0;
        final controller = SwarmController(
          sessionId: 's1',
          upstreamEvents: stream.stream,
          taskCommand: sender.call,
          cancelChildAgent: (sessionId, childAgentId) async {
            cancelCalls += 1;
            return true;
          },
        );
        controller.handleEvent(
          taskFrame('t1', childAgentId: 'a1', phase: 'working'),
        );

        controller.stopTask('t1');
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 1);
        expect(sender.payloadsOf('task.stop').single, <String, dynamic>{
          'session_id': 's1',
          'agent_id': 'main',
          'task_id': 't1',
        });
        expect(controller.isStopping('t1'), isTrue);

        async.elapse(const Duration(milliseconds: 100));
        controller.handleEvent(
          taskFrame('t1', status: 'ended', outcome: 'killed'),
        );
        expect(controller.isStopping('t1'), isFalse);
        expect(controller.taskOf('t1')!.isEnded, isTrue);

        async.elapse(const Duration(seconds: 4));
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 1);
        expect(cancelCalls, 0);
        expect(controller.errorMessage, isNull);
        controller.dispose();
        stream.close();
      });
    });

    test('scenario B: grace timeout triggers exactly one fallback cancel '
        'and converges quietly on cancelled false', () {
      fakeAsync((async) {
        final stream = StreamController<Map<String, dynamic>>.broadcast(
          sync: true,
        );
        final sender = FakeTaskSender();
        final cancelCalls = <String>[];
        final controller = SwarmController(
          sessionId: 's1',
          upstreamEvents: stream.stream,
          taskCommand: sender.call,
          stopGracePeriod: const Duration(milliseconds: 60),
          cancelChildAgent: (sessionId, childAgentId) async {
            cancelCalls.add('$sessionId:$childAgentId');
            return false;
          },
        );
        controller.handleEvent(
          taskFrame('t1', childAgentId: 'a1', phase: 'working'),
        );
        controller.stopTask('t1');
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 1);

        async.elapse(const Duration(milliseconds: 59));
        async.flushMicrotasks();
        expect(cancelCalls, isEmpty);

        async.elapse(const Duration(milliseconds: 2));
        async.flushMicrotasks();
        expect(cancelCalls, <String>['s1:a1']);
        expect(cancelCalls, hasLength(1));
        expect(controller.errorMessage, isNull);
        expect(controller.isStopping('t1'), isFalse);
        expect(controller.taskOf('t1')!.isEnded, isTrue);

        // 再多等一段时间也不会重复兜底。
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(cancelCalls, hasLength(1));
        controller.dispose();
        stream.close();
      });
    });

    for (final code in const <int>[40904, 40406]) {
      test('fallback cancel throwing $code converges without error', () {
        fakeAsync((async) {
          final stream = StreamController<Map<String, dynamic>>.broadcast(
            sync: true,
          );
          final sender = FakeTaskSender();
          var cancelCalls = 0;
          final controller = SwarmController(
            sessionId: 's1',
            upstreamEvents: stream.stream,
            taskCommand: sender.call,
            stopGracePeriod: const Duration(milliseconds: 60),
            cancelChildAgent: (sessionId, childAgentId) async {
              cancelCalls += 1;
              throw CommandException(code: code, message: 'converged');
            },
          );
          controller.handleEvent(taskFrame('t1', childAgentId: 'a1'));
          controller.stopTask('t1');
          async.flushMicrotasks();
          async.elapse(const Duration(milliseconds: 70));
          async.flushMicrotasks();
          expect(cancelCalls, 1);
          expect(controller.errorMessage, isNull);
          expect(controller.isStopping('t1'), isFalse);
          expect(controller.taskOf('t1')!.isEnded, isTrue);
          controller.dispose();
          stream.close();
        });
      });
    }

    for (final code in const <int>[40904, 40406]) {
      test(
        'task.stop throwing $code converges immediately and cancels timer',
        () {
          fakeAsync((async) {
            final stream = StreamController<Map<String, dynamic>>.broadcast(
              sync: true,
            );
            final sender = FakeTaskSender();
            sender.handler = (type, payload) async {
              if (type == 'task.stop') {
                throw CommandException(code: code, message: 'already done');
              }
              return <String, dynamic>{};
            };
            var cancelCalls = 0;
            final controller = SwarmController(
              sessionId: 's1',
              upstreamEvents: stream.stream,
              taskCommand: sender.call,
              cancelChildAgent: (sessionId, childAgentId) async {
                cancelCalls += 1;
                return true;
              },
              stopGracePeriod: const Duration(milliseconds: 60),
            );
            controller.handleEvent(taskFrame('t1', childAgentId: 'a1'));
            controller.stopTask('t1');
            async.flushMicrotasks();
            expect(controller.errorMessage, isNull);
            expect(controller.isStopping('t1'), isFalse);
            expect(controller.taskOf('t1')!.isEnded, isTrue);
            async.elapse(const Duration(seconds: 2));
            async.flushMicrotasks();
            expect(cancelCalls, 0);
            controller.dispose();
            stream.close();
          });
        },
      );
    }

    test('without cancel callback, grace fallback resends task.stop once', () {
      fakeAsync((async) {
        final stream = StreamController<Map<String, dynamic>>.broadcast(
          sync: true,
        );
        final sender = FakeTaskSender();
        final controller = SwarmController(
          sessionId: 's1',
          upstreamEvents: stream.stream,
          taskCommand: sender.call,
          stopGracePeriod: const Duration(milliseconds: 60),
        );
        controller.handleEvent(taskFrame('t1', status: 'running'));
        controller.stopTask('t1');
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 1);
        async.elapse(const Duration(milliseconds: 70));
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 2);
        expect(controller.isStopping('t1'), isFalse);
        controller.dispose();
        stream.close();
      });
    });

    test('stopTask ignores ended or unknown tasks and duplicate calls', () {
      fakeAsync((async) {
        final stream = StreamController<Map<String, dynamic>>.broadcast(
          sync: true,
        );
        final sender = FakeTaskSender();
        final controller = SwarmController(
          sessionId: 's1',
          upstreamEvents: stream.stream,
          taskCommand: sender.call,
          stopGracePeriod: const Duration(milliseconds: 60),
        );
        controller.stopTask('missing');
        controller.handleEvent(taskFrame('t-done', status: 'ended'));
        controller.stopTask('t-done');
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 0);

        controller.handleEvent(taskFrame('t1', childAgentId: 'a1'));
        controller.stopTask('t1');
        controller.stopTask('t1');
        async.flushMicrotasks();
        expect(sender.countOf('task.stop'), 1);
        controller.dispose();
        stream.close();
      });
    });
  });

  group('watch / background / dispose', () {
    test('watchTask reference counting emits watch and unwatch once', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );

      expect(await controller.watchTask('t1'), isTrue);
      expect(await controller.watchTask('t1'), isTrue);
      expect(sender.countOf('task.watch'), 1);
      expect(sender.payloadsOf('task.watch').single, <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'task_id': 't1',
        'tail_bytes': 32768,
      });
      expect(controller.watchRefCountOf('t1'), 2);

      await controller.unwatchTask('t1');
      expect(sender.countOf('task.unwatch'), 0);
      expect(controller.watchRefCountOf('t1'), 1);

      await controller.unwatchTask('t1');
      expect(sender.countOf('task.unwatch'), 1);
      expect(sender.payloadsOf('task.unwatch').single, <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'task_id': 't1',
      });
      expect(controller.watchRefCountOf('t1'), 0);

      controller.dispose();
      await stream.close();
    });

    test('watchTask failure is swallowed and sets watchError', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      sender.handler = (type, payload) async {
        if (type == 'task.watch') {
          throw const CommandException(code: 40406, message: 'task not found');
        }
        return <String, dynamic>{};
      };
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );

      expect(await controller.watchTask('missing'), isFalse);
      expect(controller.watchError, '任务不存在或已结束');
      await controller.unwatchTask('missing');
      expect(sender.countOf('task.unwatch'), 1);

      controller.dispose();
      await stream.close();
    });

    test('backgroundTask sends task.background and merges state', () async {
      final stream = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      final sender = FakeTaskSender();
      final controller = SwarmController(
        sessionId: 's1',
        upstreamEvents: stream.stream,
        taskCommand: sender.call,
      );
      controller.handleEvent(taskFrame('t1', status: 'running'));
      sender.handler = (type, payload) async => <String, dynamic>{
        'task_id': 't1',
        'status': 'running',
        'detached': true,
      };
      final ok = await controller.backgroundTask('t1');
      expect(ok, isTrue);
      expect(sender.countOf('task.background'), 1);
      expect(sender.payloadsOf('task.background').single['task_id'], 't1');
      expect(controller.taskOf('t1')!.detached, isTrue);
      controller.dispose();
      await stream.close();
    });

    test(
      'dispose cancels timers, unsubscribes and unwatches watched tasks',
      () {
        fakeAsync((async) {
          final stream = StreamController<Map<String, dynamic>>.broadcast(
            sync: true,
          );
          final sender = FakeTaskSender();
          var cancelCalls = 0;
          final controller = SwarmController(
            sessionId: 's1',
            upstreamEvents: stream.stream,
            taskCommand: sender.call,
            stopGracePeriod: const Duration(milliseconds: 60),
            cancelChildAgent: (sessionId, childAgentId) async {
              cancelCalls += 1;
              return true;
            },
          );
          controller.handleEvent(taskFrame('t1', childAgentId: 'a1'));
          controller.watchTask('t1');
          async.flushMicrotasks();
          expect(sender.countOf('task.watch'), 1);

          controller.stopTask('t1');
          async.flushMicrotasks();
          expect(sender.countOf('task.stop'), 1);

          controller.dispose();
          async.flushMicrotasks();
          expect(sender.countOf('task.unwatch'), 1);
          expect(controller.isDisposed, isTrue);
          expect(controller.taskOf('t1'), isNull);

          // dispose 后时间推进不再触发兜底，后续事件不再更新状态且不抛错。
          async.elapse(const Duration(seconds: 4));
          async.flushMicrotasks();
          expect(cancelCalls, 0);
          controller.handleEvent(taskFrame('t2', description: 'late'));
          expect(controller.taskOf('t2'), isNull);
          expect(controller.swarmTasks, isEmpty);
          stream.close();
        });
      },
    );
  });
}
