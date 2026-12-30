import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/queue_model.dart';
import 'package:kimi_client/features/queue/queue_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(body: child),
  );
}

Future<void> _pumpSteps(WidgetTester tester, {int steps = 4}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

QueuedPromptItem _item(
  String id, {
  String? steer,
  int? createdAtMs,
  List<Map<String, dynamic>> skills = const <Map<String, dynamic>>[],
}) {
  return QueuedPromptItem(
    promptId: id,
    textPreview: '消息内容 $id',
    steer: steer,
    createdAtMs: createdAtMs ?? 1000,
    skills: skills,
  );
}

QueueSnapshot _snap(List<QueuedPromptItem> items) =>
    QueueSnapshot(queued: items);

Future<void> _teardown(
  WidgetTester tester,
  QueuePanelController controller,
) async {
  await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  controller.dispose();
}

void main() {
  testWidgets(
    'renders item metadata, steer tags, stale badge and locked drag',
    (tester) async {
      final now = DateTime.fromMillisecondsSinceEpoch(
        DateTime(2026, 1, 1, 12).millisecondsSinceEpoch,
      );
      final staleMs = now
          .subtract(const Duration(minutes: 61))
          .millisecondsSinceEpoch;
      final freshMs = now
          .subtract(const Duration(minutes: 2))
          .millisecondsSinceEpoch;
      final port = FakeSessionCommandPort();
      final controller = QueuePanelController(
        initialSnapshot: _snap(<QueuedPromptItem>[
          _item(
            'p1',
            createdAtMs: staleMs,
            skills: <Map<String, dynamic>>[
              <String, dynamic>{'name': 'coder'},
            ],
          ),
          _item('p2', steer: 'checking', createdAtMs: freshMs),
          _item('p3', steer: 'refused', createdAtMs: freshMs),
          _item('p4', createdAtMs: freshMs),
        ]),
        commandPort: port,
        clock: () => now,
      );

      await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
      await _pumpSteps(tester);

      expect(find.text('消息队列（4）'), findsOneWidget);
      expect(find.text('消息内容 p1'), findsOneWidget);
      expect(find.byKey(const Key('queue-skill-p1-coder')), findsOneWidget);
      expect(find.byKey(const Key('queue-stale-p1')), findsOneWidget);
      expect(find.byKey(const Key('queue-stale-p4')), findsNothing);
      expect(find.byTooltip('已排队超过 60 分钟'), findsOneWidget);
      expect(find.text('插队评估中…'), findsOneWidget);
      expect(find.byKey(const Key('queue-steer-checking-p2')), findsOneWidget);
      expect(find.text('插队未通过 · 已回退排队'), findsOneWidget);
      expect(find.byKey(const Key('queue-steer-refused-p3')), findsOneWidget);

      final checkingDrag = tester.widget<ReorderableDragStartListener>(
        find.ancestor(
          of: find.byKey(const Key('queue-drag-p2')),
          matching: find.byType(ReorderableDragStartListener),
        ),
      );
      expect(checkingDrag.enabled, isFalse);
      final normalDrag = tester.widget<ReorderableDragStartListener>(
        find.ancestor(
          of: find.byKey(const Key('queue-drag-p1')),
          matching: find.byType(ReorderableDragStartListener),
        ),
      );
      expect(normalDrag.enabled, isTrue);

      expect(find.byKey(const Key('queue-to-front-p2')), findsNothing);
      expect(find.byKey(const Key('queue-move-up-p2')), findsNothing);
      expect(find.byKey(const Key('queue-move-down-p2')), findsNothing);
      expect(find.byKey(const Key('queue-to-back-p2')), findsNothing);
      final checkingSteer = tester.widget<IconButton>(
        find.byKey(const Key('queue-steer-p2')),
      );
      expect(checkingSteer.onPressed, isNull);
      final abortIcon = tester.widget<IconButton>(
        find.byKey(const Key('queue-abort-p1')),
      );
      expect(abortIcon.color, KimiTokens.light().danger);

      await _teardown(tester, controller);
    },
  );

  testWidgets('drag reorder callback submits exactly one orderQueue', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[
        _item('p1'),
        _item('p2'),
        _item('p3'),
        _item('p4'),
      ]),
      commandPort: port,
      sessionId: 's1',
      baseQueueRevProvider: () => 3,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    final list = tester.widget<ReorderableListView>(
      find.byKey(const Key('queue-reorder-list')),
    );
    expect(list.onReorderItem, isNotNull);
    // 第 1 条拖到第 3 条位置：onReorderItem 已是最终落点下标（0 -> 2）。
    list.onReorderItem!(0, 2);
    await _pumpSteps(tester);

    expect(port.orderQueueCalls, hasLength(1));
    expect(port.orderQueueCalls.single.orderedPromptIds, <String>[
      'p2',
      'p3',
      'p1',
      'p4',
    ]);
    expect(port.orderQueueCalls.single.baseQueueRev, 3);

    // 无变化的落点不再提交。
    list.onReorderItem!(0, 0);
    await _pumpSteps(tester);
    expect(port.orderQueueCalls, hasLength(1));

    final p2Y = tester
        .getTopLeft(find.byKey(const ValueKey('queue-item-p2')))
        .dy;
    final p1Y = tester
        .getTopLeft(find.byKey(const ValueKey('queue-item-p1')))
        .dy;
    expect(p2Y, lessThan(p1Y));

    await _teardown(tester, controller);
  });

  testWidgets('卡片操作区只保留插队与撤销图标，proxyDecorator 使用超椭圆阴影而非方框', (tester) async {
    final port = FakeSessionCommandPort();
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[
        _item('p1'),
        _item('p2'),
        _item('p3'),
      ]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    final row = find.byKey(const ValueKey('queue-item-p1'));
    for (final key in [
      'queue-to-front-p1',
      'queue-move-up-p1',
      'queue-move-down-p1',
      'queue-to-back-p1',
    ]) {
      expect(find.byKey(Key(key)), findsNothing);
    }
    final steerBtn = tester.widget<IconButton>(
      find.byKey(const Key('queue-steer-p1')),
    );
    final abortBtn = tester.widget<IconButton>(
      find.byKey(const Key('queue-abort-p1')),
    );
    expect(steerBtn.onPressed, isNotNull);
    expect(abortBtn.onPressed, isNotNull);
    expect(
      find.descendant(of: row, matching: find.byType(TextButton)),
      findsNothing,
    );
    expect(find.byKey(const Key('queue-drag-p1')), findsOneWidget);

    final list = tester.widget<ReorderableListView>(
      find.byKey(const Key('queue-reorder-list')),
    );
    expect(list.proxyDecorator, isNotNull);
    list.onReorderItem!(0, 1);
    await _pumpSteps(tester);
    expect(port.orderQueueCalls, hasLength(1));
    expect(port.orderQueueCalls.single.orderedPromptIds, <String>[
      'p2',
      'p1',
      'p3',
    ]);

    await _teardown(tester, controller);
  });

  testWidgets('applied false prompt_started_or_gone shows notice and refresh', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    port.onOrderQueue = (_) async => QueueOrderResult(
      applied: false,
      reason: 'prompt_started_or_gone',
      queue: <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'p2', 'text_preview': '消息内容 p2'},
        <String, dynamic>{'prompt_id': 'p3', 'text_preview': '消息内容 p3'},
      ],
    );
    var reloads = 0;
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[
        _item('p1'),
        _item('p2'),
        _item('p3'),
      ]),
      commandPort: port,
      onReloadQueue: () async {
        reloads += 1;
        return _snap(<QueuedPromptItem>[_item('p2'), _item('p3')]);
      },
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    tester
        .widget<ReorderableListView>(
          find.byKey(const Key('queue-reorder-list')),
        )
        .onReorderItem!(2, 1);
    await _pumpSteps(tester);

    expect(find.text('部分消息已开始执行或已不在队列中，已为你刷新顺序'), findsOneWidget);
    expect(find.byKey(const ValueKey('queue-item-p1')), findsNothing);
    expect(find.byKey(const ValueKey('queue-item-p2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('queue-refresh-notice-button')));
    await _pumpSteps(tester);
    expect(reloads, 1);

    await _teardown(tester, controller);
  });

  testWidgets('network error shows banner with retry that resends intent', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    var attempts = 0;
    port.onOrderQueue = (input) async {
      attempts += 1;
      if (attempts == 1) throw Exception('network down');
      return const QueueOrderResult(applied: true);
    };
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[
        _item('p1'),
        _item('p2'),
        _item('p3'),
      ]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    tester
        .widget<ReorderableListView>(
          find.byKey(const Key('queue-reorder-list')),
        )
        .onReorderItem!(2, 1);
    await _pumpSteps(tester);

    expect(find.byKey(const Key('queue-error-banner')), findsOneWidget);
    expect(find.text('队列排序失败，请检查网络后重试'), findsOneWidget);

    await tester.tap(find.byKey(const Key('queue-retry-reorder-button')));
    await _pumpSteps(tester);

    expect(attempts, 2);
    expect(port.orderQueueCalls.last.orderedPromptIds, <String>[
      'p1',
      'p3',
      'p2',
    ]);
    expect(find.byKey(const Key('queue-error-banner')), findsNothing);

    await _teardown(tester, controller);
  });

  testWidgets('steer button shows progress and cooldown blocks repeats', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    final completer = Completer<bool>();
    port.onSteer = (_) => completer.future;
    var now = DateTime.fromMillisecondsSinceEpoch(1000000);
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1')]),
      commandPort: port,
      clock: () => now,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-steer-p1')));
    await tester.pump();
    expect(port.steerCalls, hasLength(1));
    final steeringButton = tester.widget<IconButton>(
      find.byKey(const Key('queue-steer-p1')),
    );
    expect(steeringButton.onPressed, isNull);
    expect(steeringButton.tooltip, '插队中…');

    completer.complete(true);
    await _pumpSteps(tester);
    expect(find.text('插队'), findsNothing);
    // Still within 3s cooldown: tapping does nothing.
    await tester.tap(find.byKey(const Key('queue-steer-p1')));
    await tester.pump();
    expect(port.steerCalls, hasLength(1));

    now = now.add(const Duration(seconds: 4));
    controller.applySnapshot(controller.authoritativeSnapshot);
    await tester.pump();
    final cooled = tester.widget<IconButton>(
      find.byKey(const Key('queue-steer-p1')),
    );
    expect(cooled.onPressed, isNotNull);

    await _teardown(tester, controller);
  });

  testWidgets('steer refusal shows inline error', (tester) async {
    final port = FakeSessionCommandPort();
    port.onSteer = (_) async => false;
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1')]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-steer-p1')));
    await _pumpSteps(tester);
    expect(find.text('当前无法插队'), findsOneWidget);

    await _teardown(tester, controller);
  });

  testWidgets('abort success removes row with notice', (tester) async {
    final port = FakeSessionCommandPort();
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1'), _item('p2')]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-abort-p1')));
    await _pumpSteps(tester);
    expect(find.text('撤回这条排队消息？'), findsOneWidget);
    expect(port.abortedIds, isEmpty);
    await tester.tap(find.byKey(const Key('queue-abort-one-cancel')));
    await _pumpSteps(tester);
    expect(port.abortedIds, isEmpty);
    expect(find.byKey(const ValueKey('queue-item-p1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('queue-abort-p1')));
    await _pumpSteps(tester);
    await tester.tap(find.byKey(const Key('queue-abort-one-confirm')));
    await _pumpSteps(tester, steps: 20);

    expect(find.byKey(const ValueKey('queue-item-p1')), findsNothing);
    expect(find.text('已撤回该排队消息'), findsOneWidget);

    await _teardown(tester, controller);
  });

  testWidgets('abort 40402 false removes row quietly with started notice', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    port.onAbort = (_) async => false;
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1'), _item('p2')]),
      commandPort: port,
      onReloadQueue: () async => _snap(<QueuedPromptItem>[_item('p2')]),
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-abort-p1')));
    await _pumpSteps(tester);
    await tester.tap(find.byKey(const Key('queue-abort-one-confirm')));
    await _pumpSteps(tester, steps: 20);

    expect(find.byKey(const ValueKey('queue-item-p1')), findsNothing);
    expect(find.text('该消息已开始或已结束'), findsOneWidget);
    expect(find.byKey(const Key('queue-error-banner')), findsNothing);

    await _teardown(tester, controller);
  });

  testWidgets('abort network failure keeps row and retry works', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    var attempts = 0;
    port.onAbort = (_) async {
      attempts += 1;
      if (attempts == 1) throw Exception('timeout');
      return true;
    };
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1'), _item('p2')]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-abort-p1')));
    await _pumpSteps(tester);
    await tester.tap(find.byKey(const Key('queue-abort-one-confirm')));
    await _pumpSteps(tester, steps: 20);
    expect(find.byKey(const ValueKey('queue-item-p1')), findsOneWidget);
    expect(find.text('撤回失败，请重试'), findsOneWidget);

    await tester.tap(find.byKey(const Key('queue-abort-p1')));
    await _pumpSteps(tester);
    await tester.tap(find.byKey(const Key('queue-abort-one-confirm')));
    await _pumpSteps(tester, steps: 20);
    expect(find.byKey(const ValueKey('queue-item-p1')), findsNothing);
    expect(find.text('已撤回该排队消息'), findsOneWidget);

    await _teardown(tester, controller);
  });

  testWidgets('abort all requires confirmation before aborting', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1'), _item('p2')]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('queue-abort-all-button')));
    await _pumpSteps(tester);
    expect(find.text('撤回全部排队消息？'), findsOneWidget);
    expect(port.abortedIds, isEmpty);

    await tester.tap(find.byKey(const Key('queue-abort-all-confirm')));
    await _pumpSteps(tester);
    expect(port.abortedIds, <String>['p1', 'p2']);
    expect(find.byKey(const ValueKey('queue-item-p1')), findsNothing);

    await _teardown(tester, controller);
  });

  testWidgets('showQueueSheet displays panel and closes', (tester) async {
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1')]),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const Key('open-queue-sheet'),
                onPressed: () =>
                    showQueueSheet(context, controller: controller),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-queue-sheet')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('消息队列（1）'), findsOneWidget);
    expect(find.byKey(const Key('queue-close-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('queue-close-button')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('消息队列（1）'), findsNothing);

    await _teardown(tester, controller);
  });

  for (final size in const <Size>[Size(390, 844), Size(1400, 1000)]) {
    testWidgets('queue rows have no overflow at ${size.width}x${size.height}', (
      tester,
    ) async {
      await _setSurface(tester, size);
      final controller = QueuePanelController(
        initialSnapshot: _snap(<QueuedPromptItem>[
          _item(
            'p1',
            steer: 'checking',
            skills: <Map<String, dynamic>>[
              <String, dynamic>{'name': 'coder'},
              <String, dynamic>{'name': 'planner'},
            ],
          ),
          _item(
            'p2',
            steer: 'refused',
            skills: <Map<String, dynamic>>[
              <String, dynamic>{'name': 'reviewer'},
            ],
          ),
          _item('p3'),
        ]),
        commandPort: FakeSessionCommandPort(),
      );
      await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
      await _pumpSteps(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('queue-reorder-list')), findsOneWidget);
      await _teardown(tester, controller);
    });
  }

  testWidgets('command exception on orderQueue shows error with retry', (
    tester,
  ) async {
    final port = FakeSessionCommandPort();
    port.onOrderQueue = (_) async =>
        throw const CommandException(code: 40402, message: 'prompt gone');
    final controller = QueuePanelController(
      initialSnapshot: _snap(<QueuedPromptItem>[_item('p1'), _item('p2')]),
      commandPort: port,
    );
    await tester.pumpWidget(_wrap(QueuePanel(controller: controller)));
    await _pumpSteps(tester);
    tester
        .widget<ReorderableListView>(
          find.byKey(const Key('queue-reorder-list')),
        )
        .onReorderItem!(0, 1);
    await _pumpSteps(tester);
    expect(find.byKey(const Key('queue-error-banner')), findsOneWidget);
    expect(find.byKey(const Key('queue-refresh-error-button')), findsOneWidget);
    await _teardown(tester, controller);
  });
}
