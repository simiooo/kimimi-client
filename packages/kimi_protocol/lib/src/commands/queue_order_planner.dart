/// 单次上游 `queue/{prompt_id}:move` 调用计划。
class QueueMovePlan {
  const QueueMovePlan({required this.promptId, this.beforePromptId});

  final String promptId;

  /// 锚点 prompt id；null 表示移动到队尾（上游 body 传 `{}`，绝不传空字符串）。
  final String? beforePromptId;

  @override
  bool operator ==(Object other) {
    return other is QueueMovePlan &&
        other.promptId == promptId &&
        other.beforePromptId == beforePromptId;
  }

  @override
  int get hashCode => Object.hash(promptId, beforePromptId);

  @override
  String toString() =>
      'QueueMovePlan(promptId: $promptId, beforePromptId: $beforePromptId)';
}

/// 计算把 [current] 变为 [target] 的最少单条移动序列（§21.1 / §22.17(K)）。
///
/// [current] 与 [target] 必须由相同的唯一 id 构成（均为排列）。算法：
/// 1. 求两者的一个 LCS `keep`（`keep` 内元素相对顺序已正确，一个都不动）；
/// 2. 维护模拟数组 `sim = current` 与锚点 `anchor`（初始 null 表示队尾），从
///    `target` 末尾向开头遍历：`x` 不在 `keep` 时生成一次
///    [QueueMovePlan]（`x` 移到 `anchor` 前，`anchor == null` 即队尾），并在
///    `sim` 中把 `x` 挪到 `anchor` 前；每轮结束 `anchor = x`。
///
/// 返回的移动数恒等于 `current.length - lcsLength(current, target)`，按生成顺序
/// 依次应用到 `current` 后结果严格等于 [target]。
List<QueueMovePlan> planQueueMoves(List<String> current, List<String> target) {
  if (current.length != target.length) {
    throw ArgumentError(
      'current and target must have the same length '
      '(${current.length} != ${target.length})',
    );
  }
  if (current.isEmpty) return const <QueueMovePlan>[];

  final currentSet = current.toSet();
  if (currentSet.length != current.length) {
    throw ArgumentError('current must not contain duplicate ids');
  }
  final targetSet = target.toSet();
  if (targetSet.length != target.length ||
      targetSet.length != currentSet.length) {
    throw ArgumentError('target must be a permutation of current ids');
  }
  for (final id in target) {
    if (!currentSet.contains(id)) {
      throw ArgumentError('target contains id "$id" that is not in current');
    }
  }

  final keep = _lcsKeepSet(current, target);
  if (keep.length == current.length) return const <QueueMovePlan>[];

  final sim = List<String>.from(current);
  final moves = <QueueMovePlan>[];
  String? anchor;
  for (var j = target.length - 1; j >= 0; j--) {
    final x = target[j];
    if (!keep.contains(x)) {
      moves.add(QueueMovePlan(promptId: x, beforePromptId: anchor));
      final from = sim.indexOf(x);
      if (from < 0) {
        throw StateError('simulation invariant broken: "$x" missing');
      }
      sim.removeAt(from);
      if (anchor == null) {
        sim.add(x);
      } else {
        final to = sim.indexOf(anchor);
        if (to < 0) {
          throw StateError(
              'simulation invariant broken: anchor "$anchor" missing');
        }
        sim.insert(to, x);
      }
    }
    anchor = x;
  }

  assert(_listEquals(sim, target), 'planQueueMoves simulation mismatch');
  return moves;
}

Set<String> _lcsKeepSet(List<String> current, List<String> target) {
  final n = current.length;
  final m = target.length;
  final dp = List<List<int>>.generate(
    n + 1,
    (_) => List<int>.filled(m + 1, 0),
  );
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      if (current[i - 1] == target[j - 1]) {
        dp[i][j] = dp[i - 1][j - 1] + 1;
      } else {
        dp[i][j] = dp[i - 1][j] >= dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1];
      }
    }
  }
  final keep = <String>{};
  var i = n;
  var j = m;
  while (i > 0 && j > 0) {
    if (current[i - 1] == target[j - 1]) {
      keep.add(current[i - 1]);
      i--;
      j--;
    } else if (dp[i - 1][j] >= dp[i][j - 1]) {
      i--;
    } else {
      j--;
    }
  }
  return keep;
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
