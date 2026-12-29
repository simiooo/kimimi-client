/// 子 agent 输出预览与耗时格式化纯函数。
library;

/// 取输出文本最后一非空行并截断到 [maxChars]（卡片摘要行使用）。
String latestOutputPreview(String output, {int maxChars = 80}) {
  if (output.trim().isEmpty) return '';
  final lines = output.split(RegExp(r'\r?\n'));
  for (var i = lines.length - 1; i >= 0; i--) {
    final line = lines[i].trim();
    if (line.isEmpty) continue;
    if (line.length <= maxChars) return line;
    return '${line.substring(0, maxChars)}…';
  }
  return '';
}

/// 格式化子任务耗时（`started_at` → `ended_at` 或当前时间）。
String formatSwarmDuration(int? startedAtMs, int? endedAtMs, DateTime now) {
  if (startedAtMs == null) return '';
  final endMs = endedAtMs ?? now.millisecondsSinceEpoch;
  final duration = Duration(milliseconds: endMs - startedAtMs);
  if (duration.isNegative) return '0s';
  if (duration.inSeconds < 60) return '${duration.inSeconds}s';
  if (duration.inMinutes < 60) {
    final seconds = duration.inSeconds % 60;
    return seconds == 0
        ? '${duration.inMinutes}m'
        : '${duration.inMinutes}m${seconds}s';
  }
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return minutes == 0 ? '${hours}h' : '${hours}h${minutes}m';
}

/// 格式化时间点为 `HH:mm:ss`（本地时区，任务信息/详情头部展示）。
String formatSwarmClock(int? timestampMs) {
  if (timestampMs == null) return '--';
  final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
}
