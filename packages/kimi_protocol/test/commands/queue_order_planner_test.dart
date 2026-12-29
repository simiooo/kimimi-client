import 'dart:math';

import 'package:kimi_protocol/commands.dart';
import 'package:test/test.dart';

List<String> _simulate(List<String> current, List<QueueMovePlan> moves) {
  final sim = List<String>.from(current);
  for (final move in moves) {
    final from = sim.indexOf(move.promptId);
    if (from < 0) {
      throw StateError('move references missing prompt ${move.promptId}');
    }
    sim.removeAt(from);
    if (move.beforePromptId == null) {
      sim.add(move.promptId);
    } else {
      final to = sim.indexOf(move.beforePromptId!);
      if (to < 0) {
        throw StateError(
            'move references missing anchor ${move.beforePromptId}');
      }
      sim.insert(to, move.promptId);
    }
  }
  return sim;
}

int _lcsLength(List<String> a, List<String> b) {
  final dp = List<List<int>>.generate(
    a.length + 1,
    (_) => List<int>.filled(b.length + 1, 0),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      if (a[i - 1] == b[j - 1]) {
        dp[i][j] = dp[i - 1][j - 1] + 1;
      } else {
        dp[i][j] = dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1];
      }
    }
  }
  return dp[a.length][b.length];
}

void main() {
  group('planQueueMoves fixed cases', () {
    test('empty and single-item queues produce no moves', () {
      expect(planQueueMoves(const <String>[], const <String>[]), isEmpty);
      expect(planQueueMoves(const <String>['a'], const <String>['a']), isEmpty);
    });

    test('already ordered target produces no moves', () {
      expect(
        planQueueMoves(
          const <String>['a', 'b', 'c'],
          const <String>['a', 'b', 'c'],
        ),
        isEmpty,
      );
    });

    test('rotation [1,2,3,4] -> [2,3,4,1] produces exactly one tail move', () {
      final moves = planQueueMoves(
        const <String>['1', '2', '3', '4'],
        const <String>['2', '3', '4', '1'],
      );
      expect(moves, hasLength(1));
      expect(moves.single.promptId, '1');
      expect(moves.single.beforePromptId, isNull);
      expect(
        _simulate(const <String>['1', '2', '3', '4'], moves),
        const <String>['2', '3', '4', '1'],
      );
    });

    test('reversed list produces n - 1 moves and reaches target', () {
      final current = const <String>['a', 'b', 'c', 'd', 'e'];
      final target = const <String>['e', 'd', 'c', 'b', 'a'];
      final moves = planQueueMoves(current, target);
      expect(moves, hasLength(5 - _lcsLength(current, target)));
      expect(moves, hasLength(4));
      expect(_simulate(current, moves), target);
      for (final move in moves) {
        expect(move.beforePromptId, isNot(''));
      }
    });

    test('swap of adjacent elements uses one move with anchor', () {
      final moves = planQueueMoves(
        const <String>['a', 'b', 'c'],
        const <String>['b', 'a', 'c'],
      );
      expect(moves, hasLength(1));
      expect(_simulate(const <String>['a', 'b', 'c'], moves),
          const <String>['b', 'a', 'c']);
      expect(moves.single.beforePromptId, isNotNull);
      expect(moves.single.beforePromptId, isNotEmpty);
    });

    test('rejects non-permutation inputs', () {
      expect(
        () => planQueueMoves(const <String>['a'], const <String>['a', 'b']),
        throwsArgumentError,
      );
      expect(
        () =>
            planQueueMoves(const <String>['a', 'a'], const <String>['a', 'a']),
        throwsArgumentError,
      );
      expect(
        () =>
            planQueueMoves(const <String>['a', 'b'], const <String>['a', 'c']),
        throwsArgumentError,
      );
    });
  });

  group('planQueueMoves property tests', () {
    test('3000 random permutations satisfy optimality and simulation', () {
      final random = Random(123);
      for (var iteration = 0; iteration < 3000; iteration++) {
        final n = 2 + random.nextInt(59); // 2..60 inclusive
        final current = <String>[
          for (var i = 0; i < n; i++) 'p$i-${iteration.toString()}',
        ];
        final target = List<String>.from(current)
          ..shuffle(Random(random.nextInt(1 << 32)));
        final moves = planQueueMoves(current, target);
        final expectedMoveCount = n - _lcsLength(current, target);
        if (moves.length != expectedMoveCount) {
          fail(
            'iteration $iteration: moves=${moves.length}, '
            'expected=$expectedMoveCount, n=$n',
          );
        }
        final simulated = _simulate(current, moves);
        if (!_listEquals(simulated, target)) {
          fail(
            'iteration $iteration: simulation mismatch\n'
            'current=$current\ntarget=$target\nsimulated=$simulated',
          );
        }
        for (final move in moves) {
          if (move.beforePromptId == '') {
            fail('iteration $iteration: empty-string anchor emitted');
          }
        }
      }
    });

    test('3000 random partial reorders after tail-append construction', () {
      final random = Random(321);
      for (var iteration = 0; iteration < 3000; iteration++) {
        final n = 2 + random.nextInt(39);
        final current = <String>[for (var i = 0; i < n; i++) 'q$i'];
        final orderedCount = 1 + random.nextInt(n);
        final ordered = List<String>.from(current)..shuffle(random);
        final subset = ordered.take(orderedCount).toList();
        final listed = <String>{};
        final target = <String>[];
        for (final id in subset) {
          if (listed.add(id)) target.add(id);
        }
        for (final id in current) {
          if (listed.add(id)) target.add(id);
        }
        final moves = planQueueMoves(current, target);
        if (moves.length != n - _lcsLength(current, target)) {
          fail('iteration $iteration: non-optimal move count');
        }
        final simulated = _simulate(current, moves);
        if (!_listEquals(simulated, target)) {
          fail(
            'iteration $iteration: simulation mismatch\n'
            'current=$current\ntarget=$target\nsim=$simulated',
          );
        }
        for (final move in moves) {
          if (move.beforePromptId == '') {
            fail('iteration $iteration: empty-string anchor emitted');
          }
        }
      }
    });
  });
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
