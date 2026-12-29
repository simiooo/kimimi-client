import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/queue_model.dart';
import 'package:kimi_client/features/queue/queue_feature.dart';

void main() {
  group('computeReorderedIds', () {
    test('classic onReorder semantics adjusts downward newIndex by 1', () {
      expect(computeReorderedIds(<String>['a', 'b', 'c', 'd'], 0, 3), <String>[
        'b',
        'c',
        'a',
        'd',
      ]);
    });

    test('new onReorderItem semantics uses final destination index', () {
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c', 'd'],
          0,
          2,
          newIndexIsFinal: true,
        ),
        <String>['b', 'c', 'a', 'd'],
      );
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c', 'd'],
          3,
          0,
          newIndexIsFinal: true,
        ),
        <String>['d', 'a', 'b', 'c'],
      );
    });

    test('first to last and last to first', () {
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c'],
          0,
          2,
          newIndexIsFinal: true,
        ),
        <String>['b', 'c', 'a'],
      );
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c'],
          2,
          0,
          newIndexIsFinal: true,
        ),
        <String>['c', 'a', 'b'],
      );
    });

    test('same position and invalid old index are no-ops', () {
      final source = <String>['a', 'b', 'c'];
      expect(computeReorderedIds(source, 1, 1, newIndexIsFinal: true), <String>[
        'a',
        'b',
        'c',
      ]);
      expect(computeReorderedIds(source, -1, 0), <String>['a', 'b', 'c']);
      expect(computeReorderedIds(source, 9, 0), <String>['a', 'b', 'c']);
      expect(computeReorderedIds(const <String>[], 0, 0), isEmpty);
    });

    test('out of range new index is clamped safely', () {
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c'],
          0,
          99,
          newIndexIsFinal: true,
        ),
        <String>['b', 'c', 'a'],
      );
      expect(
        computeReorderedIds(
          <String>['a', 'b', 'c'],
          2,
          -5,
          newIndexIsFinal: true,
        ),
        <String>['c', 'a', 'b'],
      );
    });

    test('does not mutate input list', () {
      final source = <String>['a', 'b', 'c'];
      computeReorderedIds(source, 0, 1, newIndexIsFinal: true);
      expect(source, <String>['a', 'b', 'c']);
    });
  });

  group('queue display helpers', () {
    test('formatQueueWait', () {
      expect(formatQueueWait(const Duration(seconds: 30)), '不到 1 分钟');
      expect(formatQueueWait(const Duration(minutes: 5)), '5 分钟');
      expect(formatQueueWait(const Duration(minutes: 61)), '1 小时 1 分钟');
      expect(formatQueueWait(const Duration(minutes: 120)), '2 小时');
    });

    test('queueSkillLabel and queueWaitDuration', () {
      expect(queueSkillLabel(<String, dynamic>{'name': 'coder'}), 'coder');
      expect(queueSkillLabel(<String, dynamic>{'id': 's1'}), 's1');
      expect(queueSkillLabel(<String, dynamic>{}), '');
      const item = QueuedPromptItem(promptId: 'p1', createdAtMs: 1000);
      final now = DateTime.fromMillisecondsSinceEpoch(61000);
      expect(queueWaitDuration(item, now), const Duration(seconds: 60));
      expect(
        queueWaitDuration(const QueuedPromptItem(promptId: 'p2'), now),
        isNull,
      );
    });
  });
}
