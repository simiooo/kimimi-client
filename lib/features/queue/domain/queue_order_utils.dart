/// 队列面板纯函数辅助：重排下标、等待时长与技能名提取。
library;

import '../../../l10n/l10n.dart';
import '../../chat/domain/queue_model.dart';

/// 按 Flutter `ReorderableListView` 回调语义计算重排后的完整 ID 顺序。
///
/// 默认采用经典 `ReorderCallback`（`onReorder`）语义：向下拖动时 SDK 传入的
/// `newIndex` 是“移除前”的插入位置，需要在 `newIndex > oldIndex` 时减 1。
/// 新版 SDK 的 `onReorderItem` 回调已经完成该调整，调用方需传
/// `newIndexIsFinal: true`（此时 `newIndex` 即最终落点下标）。
///
/// 越界下标会被安全钳制；非法旧下标或最终位置未变化时返回原列表副本。
List<String> computeReorderedIds(
  List<String> current,
  int oldIndex,
  int newIndex, {
  bool newIndexIsFinal = false,
}) {
  final result = List<String>.of(current);
  if (current.isEmpty) return result;
  if (oldIndex < 0 || oldIndex >= current.length) return result;

  var target = newIndex;
  if (!newIndexIsFinal && target > oldIndex) {
    target -= 1;
  }
  if (target < 0) target = 0;
  if (target >= current.length) target = current.length - 1;
  if (target == oldIndex) return result;

  final moved = result.removeAt(oldIndex);
  result.insert(target, moved);
  return result;
}

/// 把等待时长格式化为紧凑中文文案（`<1 分钟` / `N 分钟` / `H 小时 M 分钟`）。
String formatQueueWait(Duration wait, {AppLocalizations? l10n}) {
  final l10nResolved = l10n ?? L10n.current;
  if (wait.isNegative || wait.inMinutes < 1) {
    return l10nResolved.queueWaitUnderMinute;
  }
  if (wait.inMinutes < 60) return l10nResolved.queueWaitMinutes(wait.inMinutes);
  final hours = wait.inHours;
  final minutes = wait.inMinutes % 60;
  if (minutes == 0) return l10nResolved.queueWaitHours(hours);
  return l10nResolved.queueWaitHoursMinutes(hours, minutes);
}

/// 从队列项 `skills` 的单项 map 提取展示名（`name` / `id` / `skill` 兜底）。
String queueSkillLabel(Map<String, dynamic> skill) {
  for (final key in const <String>['name', 'id', 'skill', 'label']) {
    final value = skill[key];
    if (value is String && value.isNotEmpty) return value;
  }
  return '';
}

/// 队列等待时长的毫秒差值；缺省 `created_at_ms` 时返回 null。
Duration? queueWaitDuration(QueuedPromptItem item, DateTime now) {
  final createdAtMs = item.createdAtMs;
  if (createdAtMs == null) return null;
  return Duration(milliseconds: now.millisecondsSinceEpoch - createdAtMs);
}
