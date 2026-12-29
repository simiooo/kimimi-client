import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/queue_model.dart';
import 'package:kimi_client/features/queue/queue_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'fakes.dart';

QueuedPromptItem qItem(
  String id, {
  String? steer,
  int? createdAtMs,
  List<Map<String, dynamic>> skills = const <Map<String, dynamic>>[],
}) {
  return QueuedPromptItem(
    promptId: id,
    textPreview: 'preview-$id',
    steer: steer,
    createdAtMs: createdAtMs ?? 1000,
    skills: skills,
  );
}

QueueSnapshot qSnap(List<QueuedPromptItem> items) =>
    QueueSnapshot(queued: items);

Future<void> flushMicrotasks() async {
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('reorder', () {
    test('submits one orderQueue with complete ordered ids and rev', () async {
      final port = FakeSessionCommandPort();
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2'),
          qItem('p3'),
          qItem('p4'),
        ]),
        commandPort: port,
        sessionId: 'sess-1',
        agentId: 'main',
        baseQueueRevProvider: () => 7,
      );
      addTearDown(controller.dispose);

      controller.reorder(0, 2, alreadyAdjusted: true);
      await flushMicrotasks();

      expect(port.orderQueueCalls, hasLength(1));
      final input = port.orderQueueCalls.single;
      expect(input.mode, 'reorder');
      expect(input.orderedPromptIds, <String>['p2', 'p3', 'p1', 'p4']);
      expect(input.baseQueueRev, 7);
      expect(input.sessionId, 'sess-1');
      expect(input.agentId, 'main');
      expect(controller.currentIds, <String>['p2', 'p3', 'p1', 'p4']);
      expect(controller.isReordering, isFalse);
    });

    test('classic old/new reorder callback adjustment works end to end', () {
      expect(
        computeReorderedIds(<String>['p1', 'p2', 'p3', 'p4'], 0, 3),
        <String>['p2', 'p3', 'p1', 'p4'],
      );
    });

    test('coalesces concurrent reorder requests serially', () async {
      final port = FakeSessionCommandPort();
      final first = Completer<QueueOrderResult>();
      final second = Completer<QueueOrderResult>();
      var call = 0;
      port.onOrderQueue = (input) {
        call += 1;
        return call == 1 ? first.future : second.future;
      };
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2'),
          qItem('p3'),
          qItem('p4'),
        ]),
        commandPort: port,
      );
      addTearDown(controller.dispose);

      controller.submitReorder(<String>['p2', 'p1', 'p3', 'p4']);
      await flushMicrotasks();
      controller.submitReorder(<String>['p3', 'p1', 'p2', 'p4']);
      await flushMicrotasks();
      expect(port.orderQueueCalls, hasLength(1));
      expect(controller.isReordering, isTrue);

      first.complete(const QueueOrderResult(applied: true));
      await flushMicrotasks();
      expect(port.orderQueueCalls, hasLength(2));
      expect(port.orderQueueCalls[1].orderedPromptIds, <String>[
        'p3',
        'p1',
        'p2',
        'p4',
      ]);

      second.complete(const QueueOrderResult(applied: true));
      await flushMicrotasks();
      expect(controller.isReordering, isFalse);
      expect(controller.currentIds, <String>['p3', 'p1', 'p2', 'p4']);
    });

    test('applied false prompt_started_or_gone shows notice and restores '
        'authoritative snapshot from response', () async {
      final port = FakeSessionCommandPort();
      port.onOrderQueue = (input) async => QueueOrderResult(
        applied: false,
        reason: 'prompt_started_or_gone',
        queue: <Map<String, dynamic>>[
          <String, dynamic>{'prompt_id': 'p2', 'text_preview': 'two'},
          <String, dynamic>{'prompt_id': 'p3', 'text_preview': 'three'},
        ],
      );
      var reloadCount = 0;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2'),
          qItem('p3'),
        ]),
        commandPort: port,
        onReloadQueue: () async {
          reloadCount += 1;
          return QueueSnapshot.empty;
        },
      );
      addTearDown(controller.dispose);

      controller.moveUp('p3');
      await flushMicrotasks();

      expect(controller.noticeMessage, contains('部分消息已开始执行或已不在队列中'));
      expect(controller.errorMessage, isNull);
      expect(controller.currentIds, <String>['p2', 'p3']);
      expect(reloadCount, 0);
    });

    test('applied false with empty queue calls onReloadQueue', () async {
      final port = FakeSessionCommandPort();
      port.onOrderQueue = (input) async => const QueueOrderResult(
        applied: false,
        reason: 'prompt_started_or_gone',
      );
      var reloadCount = 0;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2'),
          qItem('p3'),
        ]),
        commandPort: port,
        onReloadQueue: () async {
          reloadCount += 1;
          return qSnap(<QueuedPromptItem>[qItem('p2')]);
        },
      );
      addTearDown(controller.dispose);

      controller.moveUp('p3');
      await flushMicrotasks();

      expect(reloadCount, 1);
      expect(controller.currentIds, <String>['p2']);
      expect(controller.noticeMessage, isNotNull);
    });

    test('network error rolls back and keeps retry intent', () async {
      final port = FakeSessionCommandPort();
      var attempts = 0;
      port.onOrderQueue = (input) async {
        attempts += 1;
        if (attempts == 1) throw Exception('timeout');
        return const QueueOrderResult(applied: true);
      };
      final snapshot = qSnap(<QueuedPromptItem>[
        qItem('p1'),
        qItem('p2'),
        qItem('p3'),
      ]);
      final controller = QueuePanelController(
        initialSnapshot: snapshot,
        commandPort: port,
      );
      addTearDown(controller.dispose);

      controller.moveUp('p3');
      await flushMicrotasks();

      expect(controller.errorMessage, isNotNull);
      expect(controller.hasRetryableReorder, isTrue);
      expect(controller.currentIds, <String>['p1', 'p2', 'p3']);

      await controller.retryLastReorder();
      await flushMicrotasks();

      expect(attempts, 2);
      expect(port.orderQueueCalls.last.orderedPromptIds, <String>[
        'p1',
        'p3',
        'p2',
      ]);
      expect(controller.errorMessage, isNull);
      expect(controller.hasRetryableReorder, isFalse);
      expect(controller.currentIds, <String>['p1', 'p3', 'p2']);
    });

    test('quick move helpers and boundary disabled states', () async {
      final port = FakeSessionCommandPort();
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2'),
          qItem('p3'),
        ]),
        commandPort: port,
      );
      addTearDown(controller.dispose);

      expect(controller.canMoveUp('p1'), isFalse);
      expect(controller.canMoveDown('p3'), isFalse);
      expect(controller.canMoveToFront('p1'), isFalse);
      expect(controller.canMoveToBack('p3'), isFalse);

      controller.moveUp('p1');
      controller.moveDown('p3');
      controller.moveToFront('p1');
      controller.moveToBack('p3');
      await flushMicrotasks();
      expect(port.orderQueueCalls, isEmpty);

      controller.moveDown('p1');
      await flushMicrotasks();
      expect(controller.currentIds, <String>['p2', 'p1', 'p3']);

      controller.moveToFront('p3');
      await flushMicrotasks();
      expect(controller.currentIds, <String>['p3', 'p2', 'p1']);

      controller.moveToBack('p3');
      await flushMicrotasks();
      expect(controller.currentIds, <String>['p2', 'p1', 'p3']);
      expect(port.orderQueueCalls, hasLength(3));
      expect(port.orderQueueCalls.every((c) => c.mode == 'reorder'), isTrue);
    });

    test('steer checking item cannot be moved or dragged', () async {
      final port = FakeSessionCommandPort();
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1', steer: 'checking'),
          qItem('p2'),
        ]),
        commandPort: port,
      );
      addTearDown(controller.dispose);

      expect(controller.canMoveDown('p1'), isFalse);
      expect(controller.canMoveToBack('p1'), isFalse);
      controller.moveToBack('p1');
      controller.reorder(0, 1, alreadyAdjusted: true);
      await flushMicrotasks();
      expect(port.orderQueueCalls, isEmpty);
    });
  });

  group('steer cooldown', () {
    test('3 second cooldown blocks repeated clicks per prompt', () async {
      final port = FakeSessionCommandPort();
      var now = DateTime.fromMillisecondsSinceEpoch(1000000);
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
        clock: () => now,
      );

      await controller.steer('p1');
      await controller.steer('p1');
      await controller.steer('p1');
      expect(port.steerCalls, hasLength(1));
      expect(port.steerCalls.single, <String>['p1']);
      expect(controller.isSteerCoolingDown('p1'), isTrue);
      expect(controller.canSteer('p1'), isFalse);

      now = now.add(const Duration(seconds: 2));
      await controller.steer('p1');
      expect(port.steerCalls, hasLength(1));

      now = now.add(const Duration(seconds: 2));
      expect(controller.canSteer('p1'), isTrue);
      await controller.steer('p1');
      expect(port.steerCalls, hasLength(2));
      controller.dispose();
    });

    test('steer refusal shows error and checking item is skipped', () async {
      final port = FakeSessionCommandPort();
      port.onSteer = (_) async => false;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          qItem('p1'),
          qItem('p2', steer: 'checking'),
        ]),
        commandPort: port,
      );

      await controller.steer('p2');
      expect(port.steerCalls, isEmpty);

      await controller.steer('p1');
      expect(port.steerCalls, hasLength(1));
      expect(controller.errorMessage, '当前无法插队');
      controller.dispose();
    });
  });

  group('abort', () {
    test('success removes row and shows notice', () async {
      final port = FakeSessionCommandPort();
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
        sessionId: 's1',
      );
      addTearDown(controller.dispose);

      await controller.abortPrompt('p1');
      expect(port.abortedIds, <String>['p1']);
      expect(controller.currentIds, <String>['p2']);
      expect(controller.noticeMessage, '已撤回该排队消息');
      expect(controller.errorMessage, isNull);
    });

    test('40402 false removes row silently with started notice', () async {
      final port = FakeSessionCommandPort();
      port.onAbort = (_) async => false;
      var reloaded = 0;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
        onReloadQueue: () async {
          reloaded += 1;
          return qSnap(<QueuedPromptItem>[qItem('p2')]);
        },
      );
      addTearDown(controller.dispose);

      await controller.abortPrompt('p1');
      await flushMicrotasks();

      expect(controller.currentIds, <String>['p2']);
      expect(controller.errorMessage, isNull);
      expect(controller.noticeMessage, '该消息已开始或已结束');
      expect(reloaded, 1);
    });

    test('network error keeps row and exposes error for retry', () async {
      final port = FakeSessionCommandPort();
      var attempts = 0;
      port.onAbort = (_) async {
        attempts += 1;
        if (attempts == 1) throw Exception('network');
        return true;
      };
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
      );
      addTearDown(controller.dispose);

      await controller.abortPrompt('p1');
      expect(controller.currentIds, <String>['p1', 'p2']);
      expect(controller.errorMessage, isNotNull);

      await controller.abortPrompt('p1');
      expect(controller.currentIds, <String>['p2']);
      expect(controller.errorMessage, isNull);
    });

    test('abortAll batches with at most 6 concurrent requests', () async {
      final port = FakeSessionCommandPort();
      final pending = <Completer<bool>>[];
      var active = 0;
      var maxActive = 0;
      port.onAbort = (_) {
        active += 1;
        if (active > maxActive) maxActive = active;
        final completer = Completer<bool>();
        pending.add(completer);
        return completer.future.whenComplete(() => active -= 1);
      };
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[
          for (var i = 0; i < 8; i++) qItem('p$i'),
        ]),
        commandPort: port,
      );
      addTearDown(controller.dispose);

      final future = controller.abortAll();
      await flushMicrotasks();
      expect(port.abortedIds, hasLength(6));
      expect(maxActive, 6);
      for (var i = 0; i < 6; i++) {
        pending[i].complete(true);
      }
      await flushMicrotasks();
      expect(port.abortedIds, hasLength(8));
      expect(maxActive, 6);
      for (var i = 6; i < 8; i++) {
        pending[i].complete(true);
      }
      await future;
      await flushMicrotasks();
      expect(controller.currentIds, isEmpty);
      expect(controller.noticeMessage, '已撤回全部排队消息');
    });
  });

  group('stream and lifecycle', () {
    test(
      'queueStream updates snapshot and dispose cancels subscription',
      () async {
        final stream = StreamController<QueueSnapshot>();
        final controller = QueuePanelController(
          initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1')]),
          queueStream: stream.stream,
        );
        stream.add(qSnap(<QueuedPromptItem>[qItem('p2'), qItem('p3')]));
        await flushMicrotasks();
        expect(controller.currentIds, <String>['p2', 'p3']);
        controller.dispose();
        expect(stream.hasListener, isFalse);
        stream.add(qSnap(<QueuedPromptItem>[qItem('p1')]));
        await flushMicrotasks();
        expect(controller.currentIds, <String>['p2', 'p3']);
        await stream.close();
      },
    );

    test('applySnapshot keeps optimistic order while reordering', () async {
      final port = FakeSessionCommandPort();
      final completer = Completer<QueueOrderResult>();
      port.onOrderQueue = (_) => completer.future;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
      );
      controller.submitReorder(<String>['p2', 'p1']);
      await flushMicrotasks();
      controller.applySnapshot(
        qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
      );
      expect(controller.currentIds, <String>['p2', 'p1']);
      completer.complete(const QueueOrderResult(applied: true));
      await flushMicrotasks();
      controller.dispose();
    });

    test('CommandException 42004 triggers reload notice', () async {
      final port = FakeSessionCommandPort();
      port.onOrderQueue = (_) async => throw const CommandException(
        code: 42004,
        message: 'queue version conflict',
      );
      var reloads = 0;
      final controller = QueuePanelController(
        initialSnapshot: qSnap(<QueuedPromptItem>[qItem('p1'), qItem('p2')]),
        commandPort: port,
        onReloadQueue: () async {
          reloads += 1;
          return qSnap(<QueuedPromptItem>[qItem('p2'), qItem('p1')]);
        },
      );
      controller.moveUp('p2');
      await flushMicrotasks();
      expect(reloads, 1);
      expect(controller.noticeMessage, contains('其他成员'));
      expect(controller.currentIds, <String>['p2', 'p1']);
      controller.dispose();
    });
  });
}
