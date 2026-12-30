import '../../../core/connection/connection_state.dart';
import '../../../l10n/l10n.dart';

String connectionPhaseLabel(
  ConnectionPhase phase, {
  int attempt = 0,
  AppLocalizations? l10n,
}) {
  l10n ??= L10n.current;
  switch (phase) {
    case ConnectionPhase.online:
      return l10n.settingsPhaseOnline;
    case ConnectionPhase.connecting:
      return l10n.settingsPhaseConnecting;
    case ConnectionPhase.reconnecting:
      return attempt > 0
          ? l10n.settingsPhaseReconnectingAttempt(attempt)
          : l10n.settingsPhaseReconnecting;
    case ConnectionPhase.offline:
      return l10n.settingsPhaseOffline;
    case ConnectionPhase.disconnected:
      return l10n.settingsPhaseDisconnected;
  }
}

String processStateLabel(String? state, {AppLocalizations? l10n}) {
  l10n ??= L10n.current;
  switch (state) {
    case 'active':
      return l10n.settingsProcessStateRunning;
    case 'starting':
      return l10n.settingsProcessStateStarting;
    case 'stopping':
      return l10n.settingsProcessStateStopping;
    case 'inactive':
    case 'stopped':
      return l10n.settingsProcessStateStopped;
    case 'restarting':
      return l10n.settingsProcessStateRestarting;
    case 'backoff':
      return l10n.settingsProcessStateBackoff;
    case 'failed':
      return l10n.settingsProcessStateFailed;
    default:
      return l10n.settingsUnknown;
  }
}

String processModeLabel(String? mode, {AppLocalizations? l10n}) {
  l10n ??= L10n.current;
  switch (mode) {
    case 'managed':
      return l10n.settingsProcessModeManaged;
    case 'external':
      return l10n.settingsProcessModeExternal;
    default:
      return (mode == null || mode.isEmpty) ? '--' : l10n.settingsUnknown;
  }
}

String probeStateLabel(String? state, {AppLocalizations? l10n}) {
  l10n ??= L10n.current;
  switch (state) {
    case 'passing':
      return l10n.settingsProbePassing;
    case 'failing':
      return l10n.settingsProbeFailing;
    default:
      return l10n.settingsUnknown;
  }
}

String jobStateLabel(String? state, {AppLocalizations? l10n}) {
  l10n ??= L10n.current;
  switch (state) {
    case 'available':
      return l10n.settingsJobStateAvailable;
    case 'running':
      return l10n.settingsProcessStateRunning;
    case 'retryable':
      return l10n.settingsJobStateRetryable;
    case 'scheduled':
      return l10n.settingsJobStateScheduled;
    case 'failed':
      return l10n.settingsJobStateFailed;
    case 'discarded':
      return l10n.settingsJobStateDiscarded;
    case 'completed':
      return l10n.settingsJobStateCompleted;
    default:
      return (state == null || state.isEmpty) ? '--' : l10n.settingsUnknown;
  }
}

String formatDurationSec(num? raw, {AppLocalizations? l10n}) {
  if (raw == null || !raw.isFinite || raw < 0) return '--';
  l10n ??= L10n.current;
  var total = raw.round();
  final days = total ~/ 86400;
  total %= 86400;
  final hours = total ~/ 3600;
  total %= 3600;
  final minutes = total ~/ 60;
  final seconds = total % 60;
  final parts = <String>[];
  if (days > 0) parts.add(l10n.settingsDurationDays(days));
  if (hours > 0) parts.add(l10n.settingsDurationHours(hours));
  if (minutes > 0) parts.add(l10n.settingsDurationMinutes(minutes));
  if (parts.isEmpty || seconds > 0) {
    parts.add(l10n.settingsDurationSeconds(seconds));
  }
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
