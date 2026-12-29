import '../../../core/connection/connection_state.dart';

String connectionPhaseLabel(ConnectionPhase phase, {int attempt = 0}) {
  switch (phase) {
    case ConnectionPhase.online:
      return '已连接';
    case ConnectionPhase.connecting:
      return '连接中';
    case ConnectionPhase.reconnecting:
      return attempt > 0 ? '重连中（第 $attempt 次）' : '重连中';
    case ConnectionPhase.offline:
      return '离线';
    case ConnectionPhase.disconnected:
      return '未连接';
  }
}

String processStateLabel(String? state) {
  switch (state) {
    case 'active':
      return '运行中';
    case 'starting':
      return '启动中';
    case 'stopping':
      return '停止中';
    case 'inactive':
    case 'stopped':
      return '未运行';
    case 'restarting':
      return '重启中';
    case 'backoff':
      return '退避中';
    case 'failed':
      return '已熔断';
    default:
      return '未知';
  }
}

String processModeLabel(String? mode) {
  switch (mode) {
    case 'managed':
      return '托管模式';
    case 'external':
      return '外部托管';
    default:
      return (mode == null || mode.isEmpty) ? '--' : '未知';
  }
}

String probeStateLabel(String? state) {
  switch (state) {
    case 'passing':
      return '通过';
    case 'failing':
      return '异常';
    default:
      return '未知';
  }
}

String jobStateLabel(String? state) {
  switch (state) {
    case 'available':
      return '可执行';
    case 'running':
      return '运行中';
    case 'retryable':
      return '可重试';
    case 'scheduled':
      return '已安排';
    case 'failed':
      return '失败';
    case 'discarded':
      return '已丢弃';
    case 'completed':
      return '已完成';
    default:
      return (state == null || state.isEmpty) ? '--' : '未知';
  }
}

String formatDurationSec(num? raw) {
  if (raw == null || !raw.isFinite || raw < 0) return '--';
  var total = raw.round();
  final days = total ~/ 86400;
  total %= 86400;
  final hours = total ~/ 3600;
  total %= 3600;
  final minutes = total ~/ 60;
  final seconds = total % 60;
  final parts = <String>[];
  if (days > 0) parts.add('$days天');
  if (hours > 0) parts.add('$hours时');
  if (minutes > 0) parts.add('$minutes分');
  if (parts.isEmpty || seconds > 0) parts.add('$seconds秒');
  return parts.join(' ');
}

String _two(int value) => value.toString().padLeft(2, '0');

String formatClockMs(int? ms, {bool includeSeconds = true}) {
  if (ms == null || ms <= 0) return '--';
  final date = DateTime.fromMillisecondsSinceEpoch(ms);
  final hm = '${_two(date.hour)}:${_two(date.minute)}';
  return includeSeconds ? '$hm:${_two(date.second)}' : hm;
}

String formatDateTimeMs(int? ms) {
  if (ms == null || ms <= 0) return '--';
  final date = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${date.year}-${_two(date.month)}-${_two(date.day)} '
      '${_two(date.hour)}:${_two(date.minute)}';
}

String formatRtt(int? rttMs) {
  if (rttMs == null) return '--';
  return '$rttMs ms';
}

String formatMb(num? raw) {
  if (raw == null || !raw.isFinite) return '--';
  final value = raw.toDouble();
  if (value == value.roundToDouble()) return '${value.toInt()} MB';
  return '${value.toStringAsFixed(1)} MB';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) {
    return kb >= 10 ? '${kb.round()} KB' : '${kb.toStringAsFixed(1)} KB';
  }
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}
