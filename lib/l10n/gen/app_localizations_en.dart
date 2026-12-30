// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get adminAllowInterruptLabel =>
      'Allow interrupting running sessions on restart';

  @override
  String get adminAutoScrollLogs => 'Auto-scroll to bottom';

  @override
  String adminBacklogFrames(String lag) {
    return 'Backlog $lag';
  }

  @override
  String adminBusyRestartBodyCount(int count) {
    return '$count sessions are currently running:';
  }

  @override
  String get adminBusyRestartBodyEmpty => 'A session is currently running.';

  @override
  String get adminBusyRestartConfirm =>
      'Forcing a restart will interrupt these turns. Continue with the restart?';

  @override
  String get adminBusyRestartTitle => 'Sessions are still running';

  @override
  String adminConnectedDuration(String duration) {
    return 'Connected $duration';
  }

  @override
  String adminConnectionsTitle(int count) {
    return 'Online connections ($count)';
  }

  @override
  String adminDiagnosticsSaved(String fileName, String size) {
    return 'Diagnostics bundle ready ($size): $fileName';
  }

  @override
  String get adminDisconnectAction => 'Disconnect';

  @override
  String adminDisconnectBody(String device) {
    return 'This will disconnect \"$device\".';
  }

  @override
  String get adminDisconnectDone => 'Disconnected';

  @override
  String get adminDisconnectDoneRevoked =>
      'Disconnected and signed the user out everywhere';

  @override
  String adminDisconnectFailed(String error) {
    return 'Disconnect failed: $error';
  }

  @override
  String get adminDisconnectLocalTitle => 'Disconnect this device?';

  @override
  String get adminDisconnectLocalWarning =>
      'This is the current device\'s connection. Disconnecting will take it offline immediately.';

  @override
  String get adminDisconnectRevokeLabel => 'Also sign this user out everywhere';

  @override
  String get adminDisconnectRevokeSubtitle =>
      'The user will need to sign in again';

  @override
  String get adminDisconnectTitle => 'Disconnect?';

  @override
  String get adminDownloadAndShare => 'Download & save/share';

  @override
  String adminDownloadFailed(String error) {
    return 'Failed to download diagnostics bundle: $error';
  }

  @override
  String get adminDownloading => 'Downloading…';

  @override
  String get adminEnterSessionId => 'Enter a session ID';

  @override
  String get adminErrorSeparator => '; ';

  @override
  String get adminEventsTitle => 'Governance events';

  @override
  String get adminExportCardBody =>
      'Generates a redacted diagnostics bundle (summary, config, runtime state, metrics, connection records, events and log excerpts). Valid for 10 minutes; at most 2 exports per 5 minutes.';

  @override
  String get adminExportCardTitle => 'Export diagnostics ZIP';

  @override
  String adminExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String adminExportId(String id) {
    return 'Bundle ID: $id';
  }

  @override
  String get adminExportRateLimited =>
      'Diagnostics exports are too frequent. Please try again in 5 minutes.';

  @override
  String get adminExportReady => 'Diagnostics bundle ready';

  @override
  String adminExportReadyUntil(String time) {
    return 'Diagnostics bundle ready, valid until $time';
  }

  @override
  String get adminExporting => 'Generating diagnostics bundle…';

  @override
  String get adminExternalModeHint =>
      'The service is managed externally, so it cannot be started or stopped here. Restart it via systemd / Docker.';

  @override
  String adminFailedJobsTitle(int count) {
    return 'Failed jobs ($count)';
  }

  @override
  String get adminForbiddenDescription =>
      'This account is not an administrator and cannot view admin data.';

  @override
  String get adminForbiddenTitle => 'Administrator access required (403)';

  @override
  String get adminForceRestart => 'Force restart';

  @override
  String get adminForceResubscribe => 'Force resubscribe';

  @override
  String get adminHideArgs => 'Hide args';

  @override
  String adminInfoPair(String label, String value) {
    return '$label: $value';
  }

  @override
  String adminJobErrors(String errors) {
    return 'Error: $errors';
  }

  @override
  String adminJobMeta(
    String attempt,
    String jobId,
    String maxAttempts,
    String queue,
    String state,
  ) {
    return 'Job #$jobId · Queue $queue · $state · Attempt $attempt/$maxAttempts';
  }

  @override
  String get adminJobRetrySubmitted => 'Job retry submitted';

  @override
  String get adminLabelHostConnection => 'Device connection';

  @override
  String get adminLabelHostVersion => 'Device version';

  @override
  String get adminLabelMode => 'Mode';

  @override
  String get adminLabelRestartTotal => 'Restarts';

  @override
  String get adminLabelStatus => 'Status';

  @override
  String get adminLabelUptime => 'Uptime';

  @override
  String adminLatencyValue(String rtt) {
    return 'Latency $rtt';
  }

  @override
  String get adminLiveDiagOff =>
      'Receives live metrics only on this page and stops when you leave';

  @override
  String get adminLiveDiagOn =>
      'Live diagnostics on (continuously reporting runtime metrics)';

  @override
  String get adminLiveDiagTitle => 'On-demand live diagnostics stream';

  @override
  String get adminLoadEarlier => 'Load earlier';

  @override
  String get adminLoadFailed => 'Failed to load';

  @override
  String adminLoadMoreEventsFailed(String error) {
    return 'Failed to load earlier events: $error';
  }

  @override
  String adminLogsLoadFailed(String error) {
    return 'Failed to load logs: $error';
  }

  @override
  String get adminLogsTailLabel => 'Line count';

  @override
  String adminMoreSessions(int count) {
    return '…and $count more sessions';
  }

  @override
  String get adminNoConnections => 'No online connections';

  @override
  String get adminNoEvents => 'No governance events';

  @override
  String get adminNoFailedJobs => 'No failed jobs';

  @override
  String get adminNoLogs => 'No logs yet';

  @override
  String get adminNoQueues => 'No queue data';

  @override
  String get adminNoSubscriptions => 'No subscribed sessions';

  @override
  String get adminOverviewCacheSize => 'Cache size';

  @override
  String get adminOverviewDbSize => 'Database size';

  @override
  String get adminOverviewDiskAvailable => 'Disk available';

  @override
  String get adminOverviewHealthTitle => 'Process health';

  @override
  String get adminOverviewMetricsTitle => 'Runtime metrics';

  @override
  String get adminOverviewOnlineClients => 'Online connections';

  @override
  String get adminOverviewOutboxBacklog => 'Undelivered backlog';

  @override
  String get adminOverviewOutboxFailed => 'Failed deliveries';

  @override
  String get adminOverviewUptime => 'Uptime';

  @override
  String get adminOverviewVersion => 'Service version';

  @override
  String get adminProbeLiveness => 'Liveness check';

  @override
  String get adminProbeReadiness => 'Readiness check';

  @override
  String get adminProbeStartup => 'Startup check';

  @override
  String get adminProcessCardTitle => 'Process status';

  @override
  String get adminProcessLogsTitle => 'Process logs';

  @override
  String get adminProcessRestartAccepted => 'Process restart accepted';

  @override
  String get adminProcessRestartButton => 'Restart';

  @override
  String adminProcessRestartFailed(String error) {
    return 'Restart failed: $error';
  }

  @override
  String get adminProcessRestarted => 'Process restarted';

  @override
  String get adminProcessRestartingAction => 'Restarting process…';

  @override
  String get adminProcessStartAccepted => 'Process start accepted';

  @override
  String get adminProcessStartButton => 'Start';

  @override
  String adminProcessStartFailed(String error) {
    return 'Start failed: $error';
  }

  @override
  String get adminProcessStarted => 'Process started';

  @override
  String get adminProcessStartingAction => 'Starting process…';

  @override
  String get adminProcessStopAccepted => 'Process stop accepted';

  @override
  String get adminProcessStopButton => 'Stop';

  @override
  String adminProcessStopFailed(String error) {
    return 'Stop failed: $error';
  }

  @override
  String get adminProcessStopped => 'Process stopped';

  @override
  String get adminProcessStoppingAction => 'Stopping process…';

  @override
  String get adminQueueAvailable => 'Available';

  @override
  String get adminQueuesTitle => 'Queues & failed jobs';

  @override
  String get adminRefresh => 'Refresh';

  @override
  String get adminRefreshEvents => 'Refresh events';

  @override
  String get adminRefreshLogs => 'Refresh logs';

  @override
  String get adminRefreshQueues => 'Refresh queues';

  @override
  String adminRemoteAddrLabel(String addr) {
    return 'Remote $addr';
  }

  @override
  String adminRequestFailedWithCode(int code) {
    return 'Request failed (code $code)';
  }

  @override
  String get adminResubscribeCardBody =>
      'Forces the session to resubscribe and resend its snapshot, recovering a single stuck session in place.';

  @override
  String get adminResubscribeCardTitle => 'Force resubscribe session';

  @override
  String adminResubscribeDone(String id) {
    return 'Forced resubscribe triggered for session $id';
  }

  @override
  String adminResubscribeError(String error) {
    return 'Resubscribe failed: $error';
  }

  @override
  String adminResubscribeFailed(String id) {
    return 'Session $id could not be resubscribed';
  }

  @override
  String get adminResubscribing => 'Resubscribing…';

  @override
  String adminRetryFailed(String error) {
    return 'Retry failed: $error';
  }

  @override
  String get adminSessionCandidates => 'Candidate sessions';

  @override
  String get adminSessionIdHint => 'Enter the session ID to recover';

  @override
  String get adminSessionIdLabel => 'Session ID';

  @override
  String adminSessionLabel(String id) {
    return 'Session $id';
  }

  @override
  String adminSessionTitleWithId(String id, String title) {
    return '$id ($title)';
  }

  @override
  String get adminShowArgs => 'View args';

  @override
  String get adminStopConfirm => 'Stop now';

  @override
  String get adminStopDialogBody =>
      'A graceful stop signal is sent first; the process group is then terminated forcibly after the timeout.';

  @override
  String get adminStopDialogTitle => 'Stop service process';

  @override
  String get adminStopGraceError => 'Enter a valid number of seconds';

  @override
  String get adminStopGraceLabel => 'Graceful stop wait (seconds)';

  @override
  String adminSubscriptionsTitle(int count) {
    return 'Subscriptions ($count)';
  }

  @override
  String get adminTabConnections => 'Connections';

  @override
  String get adminTabDiagnostics => 'Diagnostics';

  @override
  String get adminTabEvents => 'Events & Queues';

  @override
  String get adminTabOverview => 'Overview';

  @override
  String get adminTabProcess => 'Process';

  @override
  String get adminTagCurrentUser => 'Current user';

  @override
  String get adminTagLocalConnection => 'This device';

  @override
  String get adminTagSlowClient => 'Slow client';

  @override
  String get adminUnknownDevice => 'Unknown device';

  @override
  String get adminUnnamedSession => 'Untitled session';

  @override
  String adminUserLabel(String id) {
    return 'User $id';
  }

  @override
  String get appTitle => 'Kimi';

  @override
  String get commonBack => 'Back';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonDone => 'Done';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonNext => 'Next';

  @override
  String get commonOk => 'OK';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonSave => 'Save';

  @override
  String get languageChinese => 'Simplified Chinese';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageTitle => 'Language';

  @override
  String get navDrafts => 'Drafts';

  @override
  String get navHosts => 'Devices';

  @override
  String get navInbox => 'Inbox';

  @override
  String get navProjects => 'Projects';

  @override
  String get navSettings => 'Settings';

  @override
  String get sessionOptionsArchive => 'Archive';

  @override
  String get sessionOptionsDelete => 'Delete';

  @override
  String get sessionOptionsFork => 'Fork session';

  @override
  String get sessionOptionsPin => 'Pin';

  @override
  String get sessionOptionsRename => 'Rename';

  @override
  String get sessionOptionsRestore => 'Unarchive';

  @override
  String get sessionOptionsSideChat => 'Side Chat';

  @override
  String get sessionOptionsTitle => 'Options';

  @override
  String get settingsAccountSection => 'Account & Security';

  @override
  String get settingsAdminNotConfigured =>
      'Admin page has no data source configured yet';

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get settingsAuthRequired => 'Sign-in required';

  @override
  String get settingsAuthStatus => 'Sign-in status';

  @override
  String get settingsCacheClearFailed =>
      'Failed to clear cache. Please try again later.';

  @override
  String get settingsCacheCleared =>
      'Cache cleared. Drafts and pending messages were kept intact.';

  @override
  String settingsCacheSummary(String projects, String sessions, String turns) {
    return 'Cached projects $projects · Cached sessions $sessions · Cached turns $turns';
  }

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String get settingsChangePasswordOnLogin =>
      'Please change your password on the sign-in page';

  @override
  String get settingsClearCache => 'Clear cache';

  @override
  String get settingsClearing => 'Clearing…';

  @override
  String get settingsConnectedAt => 'Connected at';

  @override
  String get settingsConnectionDetails => 'Connection details';

  @override
  String get settingsConnectionSection => 'Connection & Devices';

  @override
  String get settingsConnectionStatusSubtitle =>
      'Check latency and network stability';

  @override
  String get settingsConnectionStatusTitle => 'Connection status';

  @override
  String settingsDeviceIdLabel(String id) {
    return 'Device ID $id';
  }

  @override
  String settingsDurationDays(int value) {
    return '${value}d';
  }

  @override
  String settingsDurationHours(int value) {
    return '${value}h';
  }

  @override
  String settingsDurationMinutes(int value) {
    return '${value}m';
  }

  @override
  String settingsDurationSeconds(int value) {
    return '${value}s';
  }

  @override
  String get settingsGuestUser => 'Not signed in';

  @override
  String get settingsHostResponse => 'Device response';

  @override
  String get settingsJobStateAvailable => 'Available';

  @override
  String get settingsJobStateCompleted => 'Completed';

  @override
  String get settingsJobStateDiscarded => 'Discarded';

  @override
  String get settingsJobStateFailed => 'Failed';

  @override
  String get settingsJobStateRetryable => 'Retryable';

  @override
  String get settingsJobStateScheduled => 'Scheduled';

  @override
  String get settingsLastDataReceived => 'Last data received';

  @override
  String get settingsLastIssue => 'Last issue';

  @override
  String get settingsLatency => 'Latency';

  @override
  String get settingsLatencyHigh => 'High latency';

  @override
  String get settingsLocalAttachments => 'Local attachments';

  @override
  String get settingsLogoutAction => 'Sign out';

  @override
  String get settingsLogoutConfirmBody =>
      'Signing out will not delete drafts or unsent messages saved on this device. They will be restored automatically when you sign back in with the same account.';

  @override
  String settingsLogoutCurrentAccount(String name) {
    return 'Current account: $name';
  }

  @override
  String get settingsLogoutSubtitle => 'Keeps drafts and unsent messages';

  @override
  String get settingsLogoutTitle => 'Sign out of this account';

  @override
  String get settingsMaintenanceSubtitle =>
      'Runtime status, connection records and diagnostics';

  @override
  String get settingsMaintenanceTitle => 'Connection & Device Maintenance';

  @override
  String get settingsNextRetry => 'Next retry';

  @override
  String get settingsNoHost => 'No devices added';

  @override
  String get settingsNoRttHistory => 'No latency history yet';

  @override
  String get settingsPendingMessages => 'Pending messages';

  @override
  String get settingsPhaseConnecting => 'Connecting';

  @override
  String get settingsPhaseDisconnected => 'Disconnected';

  @override
  String get settingsPhaseOffline => 'Offline';

  @override
  String get settingsPhaseOnline => 'Connected';

  @override
  String get settingsPhaseReconnecting => 'Reconnecting';

  @override
  String settingsPhaseReconnectingAttempt(int attempt) {
    return 'Reconnecting (attempt $attempt)';
  }

  @override
  String get settingsProbeFailing => 'Failing';

  @override
  String get settingsProbePassing => 'Passing';

  @override
  String get settingsProcessModeExternal => 'External';

  @override
  String get settingsProcessModeManaged => 'Managed';

  @override
  String get settingsProcessStateBackoff => 'Backing off';

  @override
  String get settingsProcessStateFailed => 'Failed';

  @override
  String get settingsProcessStateRestarting => 'Restarting';

  @override
  String get settingsProcessStateRunning => 'Running';

  @override
  String get settingsProcessStateStarting => 'Starting';

  @override
  String get settingsProcessStateStopped => 'Stopped';

  @override
  String get settingsProcessStateStopping => 'Stopping';

  @override
  String get settingsProtectedSubtitle =>
      'Clearing cache will not affect these';

  @override
  String get settingsProtectedTitle => 'Your drafts and unsent content';

  @override
  String get settingsReading => 'Reading…';

  @override
  String get settingsReadingData => 'Reading data…';

  @override
  String get settingsReauthButton => 'Session expired · Sign in again';

  @override
  String get settingsReconnectAttempts => 'Reconnect attempts';

  @override
  String get settingsReconnectNow => 'Reconnect now';

  @override
  String get settingsReconnectingNow => 'Reconnecting…';

  @override
  String get settingsRefreshDone => 'Refresh complete';

  @override
  String get settingsRefreshFailed => 'Refresh failed. Please try again later.';

  @override
  String get settingsRefreshStatus => 'Refresh status';

  @override
  String get settingsRefreshUnavailable => 'Refresh is unavailable right now';

  @override
  String get settingsRefreshing => 'Refreshing…';

  @override
  String get settingsResetAllData => 'Reset all data on this device';

  @override
  String get settingsResetConfirmDelete => 'Delete permanently';

  @override
  String get settingsResetConfirmPhrase => 'RESET';

  @override
  String get settingsResetCountFailed =>
      'Failed to read unsent content. Please try again later.';

  @override
  String get settingsResetDangerBody =>
      'Permanently deletes all drafts, attachments, pending messages, cache and added devices on this device. This cannot be undone.';

  @override
  String get settingsResetDialogFootnote =>
      'Resetting will remove all drafts, attachments, pending messages and added devices on this device.';

  @override
  String get settingsResetDialogTitle => 'Reset all data on this device?';

  @override
  String get settingsResetDone => 'Device data has been reset';

  @override
  String get settingsResetFailed => 'Reset failed. Please try again later.';

  @override
  String settingsResetPrompt(String phrase) {
    return 'This action cannot be undone. Type \"$phrase\" to continue:';
  }

  @override
  String get settingsResetWarningNoUnsynced =>
      'There are no unsent drafts or messages right now, but resetting will still permanently wipe all drafts, attachments, added devices and local data on this device. This cannot be undone!';

  @override
  String settingsResetWarningWithUnsynced(int drafts, int pending) {
    return 'This device still has $drafts unsent drafts and $pending pending messages. Resetting will permanently delete them and cannot be undone!';
  }

  @override
  String get settingsResetting => 'Resetting…';

  @override
  String get settingsResponseSlow => 'Slow';

  @override
  String get settingsRetryNow => 'Retry now';

  @override
  String get settingsRoleAdmin => 'Admin';

  @override
  String get settingsRoleGuest => 'Guest';

  @override
  String get settingsRoleMember => 'Member';

  @override
  String get settingsRoleOwner => 'Owner';

  @override
  String get settingsRttHistoryTitle => 'Recent latency (last 20)';

  @override
  String get settingsScopeAllHosts => 'Scope: all devices';

  @override
  String get settingsScopeCurrentHost => 'Scope: this device';

  @override
  String settingsSecondsLater(int seconds) {
    return 'in ${seconds}s';
  }

  @override
  String get settingsStatsLoadFailed =>
      'Failed to load statistics. Please try again later.';

  @override
  String get settingsStatusNormal => 'Normal';

  @override
  String get settingsStorageNotConfigured =>
      'Storage page is not configured yet';

  @override
  String get settingsStorageSection => 'Storage & Cache';

  @override
  String get settingsStorageSubtitle =>
      'Clear temporary cache without affecting drafts or unsent messages';

  @override
  String get settingsTempCacheSubtitle =>
      'Cleared data reloads automatically next time; drafts and pending messages are unaffected.';

  @override
  String get settingsTempCacheTitle => 'Temporary cache';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeModeTitle => 'Theme mode';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsUnknown => 'Unknown';

  @override
  String get settingsUnsentDrafts => 'Unsent drafts';

  @override
  String settingsVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get settingsWeakNetworkBanner =>
      'Network is weak or the device is responding slowly. Switched to a lighter sync mode automatically.';
}
