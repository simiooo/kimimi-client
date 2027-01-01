// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get accountActionDemote => 'Make member';

  @override
  String get accountActionDisable => 'Disable account';

  @override
  String get accountActionEnable => 'Enable account';

  @override
  String get accountActionPromote => 'Make admin';

  @override
  String get accountActionResetPassword => 'Reset password';

  @override
  String get accountCopiedSnack => 'Copied';

  @override
  String get accountCreateSubmit => 'Create';

  @override
  String get accountCreateTitle => 'New account';

  @override
  String get accountCreateTooltip => 'Create account';

  @override
  String get accountCreatedSnack => 'Account created';

  @override
  String get accountCreating => 'Creating…';

  @override
  String get accountDemotedSnack => 'Now a member';

  @override
  String get accountDisableConfirmAction => 'Disable';

  @override
  String get accountDisableConfirmBody =>
      'The member won\'t be able to sign in until you enable the account again.';

  @override
  String get accountDisableConfirmTitle => 'Disable this account?';

  @override
  String get accountDisabledSnack => 'Account disabled';

  @override
  String get accountDisabledTag => ' · Disabled';

  @override
  String get accountEnabledSnack => 'Account enabled';

  @override
  String get accountErrorCannotDisableSelf =>
      'You can\'t disable your own account';

  @override
  String get accountErrorInvalidInput => 'Please check what you entered';

  @override
  String get accountErrorLastAdmin => 'At least one admin must remain';

  @override
  String get accountErrorNetwork =>
      'Network connection failed. Please try again.';

  @override
  String get accountErrorOldPasswordMismatch => 'Current password is incorrect';

  @override
  String get accountErrorUnauthorized =>
      'Your session has expired. Please sign in again.';

  @override
  String get accountErrorUnknown => 'Something went wrong. Please try again.';

  @override
  String get accountErrorUserNotFound => 'That member no longer exists';

  @override
  String get accountErrorUsernameTaken => 'That username is already taken';

  @override
  String get accountErrorWeakPassword =>
      'That password is too weak. Use at least 8 characters.';

  @override
  String get accountInviteCopyCode => 'Copy invite code';

  @override
  String get accountInviteCopyLink => 'Copy invite link';

  @override
  String get accountInviteCreateOpen => 'New invite';

  @override
  String get accountInviteCreateSubmit => 'Create invite code';

  @override
  String get accountInviteCreateTitle => 'New invite';

  @override
  String get accountInviteCreatedHint =>
      'This code is shown only once. Copy it now.';

  @override
  String get accountInviteCreatedTitle => 'Invite code created';

  @override
  String get accountInviteCreating => 'Creating…';

  @override
  String get accountInviteEmpty => 'No invite codes yet';

  @override
  String get accountInviteExpired => 'Expired';

  @override
  String accountInviteExpiresAt(int day, int month) {
    return 'Expires $month/$day';
  }

  @override
  String get accountInviteExpiry24h => '24 hours';

  @override
  String get accountInviteExpiry72h => '72 hours';

  @override
  String get accountInviteExpiry7d => '7 days';

  @override
  String get accountInviteExpiryLabel => 'Valid for';

  @override
  String get accountInviteMaxUsesHint => 'Default is 1';

  @override
  String get accountInviteMaxUsesInvalid => 'Enter a number from 1 to 999';

  @override
  String get accountInviteMaxUsesLabel => 'Number of uses';

  @override
  String get accountInviteRevokeAction => 'Revoke';

  @override
  String get accountInviteRevoked => 'Revoked';

  @override
  String get accountInviteRevokedSnack => 'Invite revoked';

  @override
  String get accountInviteRoleAdmin => 'Admin invite';

  @override
  String get accountInviteRoleMember => 'Member invite';

  @override
  String get accountInviteSectionTitle => 'Invite codes';

  @override
  String accountInviteUsage(int max, int used) {
    return '$used of $max used';
  }

  @override
  String get accountListEmpty => 'No members yet';

  @override
  String get accountListForbidden => 'Only admins can manage members';

  @override
  String get accountListLoadFailed => 'Failed to load · Tap to retry';

  @override
  String get accountManagementTitle => 'Account management';

  @override
  String get accountMeSuffix => ' (you)';

  @override
  String accountMemberCount(int count) {
    return '$count members';
  }

  @override
  String get accountNewPasswordLabel => 'New password';

  @override
  String get accountPasswordHint => 'At least 8 characters';

  @override
  String get accountPasswordLabel => 'Initial password';

  @override
  String get accountPasswordTooShort =>
      'Password must be at least 8 characters';

  @override
  String get accountPromotedSnack => 'Now an admin';

  @override
  String get accountResetPasswordDone =>
      'Password reset. The member needs to sign in again.';

  @override
  String get accountResetPasswordSubmit => 'Reset';

  @override
  String get accountResetPasswordTitle => 'Reset password';

  @override
  String get accountRoleAdmin => 'Admin';

  @override
  String get accountRoleLabel => 'Role';

  @override
  String get accountRoleMember => 'Member';

  @override
  String get accountSectionTitle => 'Members';

  @override
  String get accountUserMenuTooltip => 'Manage member';

  @override
  String get accountUsernameHint => 'Enter a username';

  @override
  String get accountUsernameLabel => 'Username';

  @override
  String get accountUsernameRequired => 'Enter a username';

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
  String get adminSegConnections => 'Clients';

  @override
  String get adminSegDiagnostics => 'Tools';

  @override
  String get adminSegEvents => 'Queues';

  @override
  String get adminSegOverview => 'Overview';

  @override
  String get adminSegProcess => 'Process';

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
  String get adminUpdateApplyButton => 'Update now';

  @override
  String get adminUpdateApplying =>
      'Updating and restarting connection service…';

  @override
  String adminUpdateAvailable(String version) {
    return 'Version $version available';
  }

  @override
  String get adminUpdateCheckButton => 'Check for updates';

  @override
  String get adminUpdateChecking => 'Checking for updates…';

  @override
  String get adminUpdateConfirmAction => 'Update';

  @override
  String adminUpdateConfirmBody(String version) {
    return 'Updates to $version. Only the connection service on your computer restarts briefly (about 5–15 seconds). Running Kimi CLI tasks are not interrupted or restarted, and a failed start rolls back automatically.';
  }

  @override
  String get adminUpdateConfirmTitle => 'Update background service';

  @override
  String adminUpdateCurrentVersion(String version) {
    return 'Current $version';
  }

  @override
  String adminUpdateDetailLabel(String detail) {
    return 'Detail: $detail';
  }

  @override
  String get adminUpdateFailed =>
      'Update didn\'t complete; current version is still running';

  @override
  String get adminUpdateLoadFailed => 'Could not load update status';

  @override
  String get adminUpdatePlatformUnsupported =>
      'Automatic update package is unavailable for this platform';

  @override
  String get adminUpdatePollingReconnectHint =>
      'Brief disconnection during restart is normal; reconnecting…';

  @override
  String adminUpdateRolledBack(String version) {
    return 'New version failed to start; restored $version';
  }

  @override
  String adminUpdateSucceeded(String version) {
    return 'Updated to $version';
  }

  @override
  String get adminUpdateSupervisedRequiredBody =>
      'Change serve to supervise in the startup command on your computer and restart the service to enable one-tap updates here (works on Windows, macOS, and Linux).';

  @override
  String get adminUpdateSupervisedRequiredTitle =>
      'Managed update mode not enabled';

  @override
  String get adminUpdateTimedOut =>
      'Timed out confirming update status; refresh later to check';

  @override
  String get adminUpdateTitle => 'Version update';

  @override
  String get adminUpdateUpToDate => 'You\'re up to date';

  @override
  String adminUserLabel(String id) {
    return 'User $id';
  }

  @override
  String get appTitle => 'Kimi';

  @override
  String get appUpdateAvailableTitle => 'New version available';

  @override
  String get appUpdateCancelAction => 'Cancel download';

  @override
  String get appUpdateCheckAction => 'Check for updates';

  @override
  String get appUpdateChecking => 'Checking…';

  @override
  String appUpdateCurrentVersionLine(String version) {
    return 'Current version $version';
  }

  @override
  String get appUpdateDownloadAction => 'Download & install';

  @override
  String get appUpdateDownloadDoneHint =>
      'Package verified and ready. Tap Install now.';

  @override
  String appUpdateDownloadingFooter(int percent) {
    return 'Updating $percent%';
  }

  @override
  String appUpdateDownloadingProgress(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get appUpdateErrorChecksum =>
      'Package verification failed. Please download again.';

  @override
  String get appUpdateErrorDownload =>
      'Download failed. Check your connection and try again.';

  @override
  String get appUpdateErrorInstall =>
      'Could not start installer. Open the download page in a browser.';

  @override
  String get appUpdateErrorNetwork =>
      'Check failed. Check your connection and try again.';

  @override
  String get appUpdateErrorNoApk => 'No matching package for this device';

  @override
  String get appUpdateInstallPermissionHint =>
      'Allow this app to install apps in system settings, then return to continue.';

  @override
  String appUpdateNewVersionBadge(String version) {
    return 'v$version available';
  }

  @override
  String get appUpdateNotesLabel => 'Release notes';

  @override
  String get appUpdateOpenReleasePage => 'Open in browser';

  @override
  String get appUpdateReadyAction => 'Install now';

  @override
  String get appUpdateRedownloadAction => 'Download again';

  @override
  String appUpdateSizeLabel(String size) {
    return 'Package size ~$size';
  }

  @override
  String get appUpdateTitle => 'App update';

  @override
  String get appUpdateUpToDate => 'You\'re up to date';

  @override
  String get archivedProjectsEmpty => 'No archived projects';

  @override
  String get attAlignOffsetFailed =>
      'Could not align upload offset with server. Please try again later';

  @override
  String attBusinessError(int code) {
    return 'Request failed ($code)';
  }

  @override
  String get attCanceledByUser => 'Canceled by user';

  @override
  String get attChecksumMismatch => 'Checksum mismatch';

  @override
  String attDirectNetworkFailed(String message) {
    return 'Network unstable, direct upload failed: $message';
  }

  @override
  String attDirectUploadException(String error) {
    return 'Direct upload error: $error';
  }

  @override
  String get attExpiredReupload => 'Attachment expired. Please upload again';

  @override
  String get attFileTooLarge => 'File exceeds the size limit';

  @override
  String get attForbidden => 'Permission denied';

  @override
  String get attInvalidRequest => 'Invalid request';

  @override
  String get attLocalLengthMismatch =>
      'Local attachment size does not match expected length';

  @override
  String get attMissingFileId => 'Direct upload response is missing a file id';

  @override
  String attNetworkConnectionError(String error) {
    return 'Network connection error: $error';
  }

  @override
  String attNetworkError(String message) {
    return 'Network error: $message';
  }

  @override
  String attNetworkRequestFailed(String error) {
    return 'Network request failed: $error';
  }

  @override
  String attNetworkTimeout(String message) {
    return 'Network timeout: $message';
  }

  @override
  String attNetworkUnstableUploadFailed(String message) {
    return 'Network unstable, upload failed: $message';
  }

  @override
  String get attNotFound => 'Attachment not found';

  @override
  String get attOffsetMismatch => 'Upload offset mismatch';

  @override
  String get attOffsetMismatchAborted =>
      'Repeated upload offset mismatches; upload aborted (please retry)';

  @override
  String attOffsetNotAdvanced(int offset) {
    return 'Upload offset did not advance (current $offset)';
  }

  @override
  String attReadLocalFileChunkFailed(String error) {
    return 'Failed to read local attachment: $error';
  }

  @override
  String attReadLocalFileFailed(String error) {
    return 'Cannot read local attachment file: $error';
  }

  @override
  String attServiceUnavailable(int status) {
    return 'Service unavailable (HTTP $status)';
  }

  @override
  String get attStatusResponseInvalid => 'Invalid attachment status response';

  @override
  String get attTransferFailed => 'Attachment transfer failed';

  @override
  String get attTransferTimeout =>
      'Timed out waiting for attachment transfer. Please try again later';

  @override
  String get attUnauthorized => 'Not authorized';

  @override
  String get attUploadCancelled => 'Upload canceled';

  @override
  String attUploadException(String error) {
    return 'Upload error: $error';
  }

  @override
  String get attUploadResponseInvalid => 'Invalid upload response';

  @override
  String attUploadSchedulingFailed(String error) {
    return 'Upload scheduling error: $error';
  }

  @override
  String get authAddressLabel => 'Address';

  @override
  String get authAdminUsernameHint => 'e.g. admin';

  @override
  String get authAdminUsernameLabel => 'Admin username';

  @override
  String get authAdminUsernameRequired => 'Enter an admin username';

  @override
  String get authApiLoginFormatError => 'Unexpected sign-in response';

  @override
  String get authApiLoginMissingFields =>
      'Sign-in response is missing required fields';

  @override
  String get authApiMeFormatError =>
      'Unexpected response when loading user info';

  @override
  String get authApiRequestFailed => 'Request failed';

  @override
  String get authApiUserMissingFields => 'User info is missing required fields';

  @override
  String get authBootstrapCodeHelp =>
      'You can also scan or paste it; case doesn\'t matter';

  @override
  String get authBootstrapCodeHint =>
      '8-character code on your computer screen, e.g. K7M9-2Q4X';

  @override
  String get authBootstrapCodeInvalid => 'Setup code is wrong or expired';

  @override
  String get authBootstrapCodeLabel => 'Setup code';

  @override
  String get authBootstrapCodeRequired => 'Enter the setup code';

  @override
  String get authBootstrapCodeTooShort =>
      'Setup code must be at least 6 characters';

  @override
  String get authBootstrapHideCode => 'Hide setup code';

  @override
  String get authBootstrapLinkInvalidFormat => 'Invalid setup link';

  @override
  String get authBootstrapLinkMissingCode =>
      'Setup link is missing the setup code';

  @override
  String get authBootstrapLinkUnsupported =>
      'Unsupported link. Use a kimiapp://bootstrap link.';

  @override
  String get authBootstrapLinkUnsupportedScheme =>
      'Only kimiapp://bootstrap links are supported';

  @override
  String get authBootstrapPasteTooltip => 'Paste from clipboard';

  @override
  String get authBootstrapScanTooltip => 'Scan to fill the setup code';

  @override
  String get authBootstrapShowCode => 'Show setup code';

  @override
  String get authBootstrapSubmit => 'Finish setup';

  @override
  String get authBootstrapSubmitting => 'Setting up…';

  @override
  String get authClipboardEmpty => 'Nothing to paste from the clipboard';

  @override
  String get authConfirmPasswordHint => 'Re-enter password';

  @override
  String get authConfirmPasswordLabel => 'Confirm password';

  @override
  String get authConfirmPasswordRequired => 'Re-enter your password';

  @override
  String get authErrorCancelled => 'Request cancelled';

  @override
  String get authErrorFallback =>
      'Something went wrong. Please try again later.';

  @override
  String get authErrorForbidden => 'You don\'t have permission to do this';

  @override
  String get authErrorInvalidCredentials => 'Wrong username or password';

  @override
  String get authErrorNetwork =>
      'Can\'t reach the server. Check the address and network.';

  @override
  String get authErrorNotFound =>
      'Server endpoint not found. Check that the address is correct.';

  @override
  String authErrorRateLimited(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s.';
  }

  @override
  String get authErrorValidation =>
      'Some details are incorrect. Check and try again.';

  @override
  String get authFlowProbing => 'Checking this computer…';

  @override
  String get authFlowSubtitleBootstrap =>
      'Create an admin account for first-time use.';

  @override
  String get authFlowSubtitleInvite =>
      'Join with an invite code and set up your account.';

  @override
  String get authFlowSubtitleLogin => 'Sign in to continue where you left off.';

  @override
  String get authFlowTabBootstrap => 'Set up';

  @override
  String get authFlowTabInvite => 'Invite';

  @override
  String get authFlowTabLogin => 'Sign in';

  @override
  String get authFlowTitleBootstrap => 'Set up this computer';

  @override
  String get authFlowTitleInvite => 'Register with an invite code';

  @override
  String get authFlowTitleLogin => 'Kimi Remote';

  @override
  String get authHidePassword => 'Hide password';

  @override
  String get authInviteCodeEmpty => 'Invite code can\'t be empty';

  @override
  String get authInviteCodeHint => 'Invite code or paste an invite link';

  @override
  String get authInviteCodeLabel => 'Invite code';

  @override
  String get authInviteCodeOrLinkInvalid =>
      'Enter a valid invite code or invite link';

  @override
  String get authInviteCodeRequired => 'Enter the invite code';

  @override
  String get authInviteInvalid => 'Invite code is invalid or expired';

  @override
  String get authInviteLinkEmptyInput =>
      'Enter an invite code or paste an invite link';

  @override
  String get authInviteLinkInvalidFormat => 'Invalid invite link';

  @override
  String get authInviteLinkMissingCode =>
      'Invite link is missing the invite code';

  @override
  String authInviteLinkParseFailed(String message) {
    return 'Couldn\'t read the invite link: $message';
  }

  @override
  String get authInviteLinkQrMissingCode =>
      'The QR code is missing an invite code';

  @override
  String get authInviteLinkUnsupported =>
      'Unsupported invite link. Use a kimiapp://invite link.';

  @override
  String get authInviteLinkUnsupportedScheme =>
      'Only kimiapp://invite links are supported';

  @override
  String get authInvitePrefillCode => 'Filled in the invite code';

  @override
  String get authInvitePrefillLink =>
      'Filled in the address and invite code from the link';

  @override
  String get authInviteRegisterFailed =>
      'Registration failed. Check that the invite code is valid.';

  @override
  String get authInviteSubmit => 'Register and sign in';

  @override
  String get authInviteSubmitting => 'Registering…';

  @override
  String get authInviteSubtitle =>
      'Ask an admin for an invite code, or paste an invite link to fill in the address and code.';

  @override
  String get authInviteUsernameHint => 'Choose your username';

  @override
  String get authLoginOpenBootstrap => 'Set up admin account';

  @override
  String get authLoginOpenInvite => 'Register with invite code';

  @override
  String get authLoginSubmit => 'Sign in';

  @override
  String get authLoginSubmitting => 'Signing in…';

  @override
  String get authPasswordAtLeast8Hint => 'At least 8 characters';

  @override
  String get authPasswordAtLeast8Label => 'Password (8+ characters)';

  @override
  String get authPasswordHint => 'Enter password';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordMismatch => 'Passwords don\'t match';

  @override
  String get authPasswordRequired => 'Enter your password';

  @override
  String get authPasswordTooShort => 'Password must be at least 8 characters';

  @override
  String authRetryCountdown(int seconds) {
    return 'Try again in ${seconds}s';
  }

  @override
  String get authShowPassword => 'Show password';

  @override
  String get authUsernameHint => 'Enter username';

  @override
  String get authUsernameLabel => 'Username';

  @override
  String get authUsernameRequired => 'Enter your username';

  @override
  String get bubbleAttCacheCleared => 'Local preview cache cleared';

  @override
  String get bubbleAttClearCache => 'Clear local preview cache';

  @override
  String get changePasswordConfirmLabel => 'Confirm new password';

  @override
  String get changePasswordMismatch => 'The new passwords don\'t match';

  @override
  String get changePasswordNewHint => 'At least 8 characters';

  @override
  String get changePasswordNewLabel => 'New password';

  @override
  String get changePasswordOldLabel => 'Current password';

  @override
  String get changePasswordOldRequired => 'Enter your current password';

  @override
  String get changePasswordSubmit => 'Change password';

  @override
  String get changePasswordSubmitting => 'Saving…';

  @override
  String get changePasswordSuccessSnack => 'Password changed';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String chatActivityRanCommand(int count) {
    return 'Ran $count command';
  }

  @override
  String chatActivityRanCommands(int count) {
    return 'Ran $count commands';
  }

  @override
  String chatActivityRunning(String summary) {
    return 'Running $summary';
  }

  @override
  String get chatApprovalAllowOnce => 'Allow once';

  @override
  String get chatApprovalAllowSession => 'Allow for session';

  @override
  String get chatApprovalExpandParams => 'Show parameters';

  @override
  String get chatApprovalExpired => 'Expired';

  @override
  String get chatApprovalNeedsConfirm => 'Needs your approval';

  @override
  String get chatApprovalReject => 'Deny';

  @override
  String chatApprovalRemaining(String time) {
    return '$time left';
  }

  @override
  String chatApprovalRisk(String risk) {
    return 'Risk: $risk';
  }

  @override
  String get chatApprovalToolFallback => 'Tool';

  @override
  String get chatAssistantReplying => 'Replying…';

  @override
  String get chatAttachmentFallback => 'Attachment';

  @override
  String get chatBackToBottom => 'Back to bottom';

  @override
  String chatBgTaskCountOnly(int count) {
    return '$count more background tasks are running';
  }

  @override
  String chatBgTaskDuration(String duration) {
    return 'Running for $duration';
  }

  @override
  String get chatBgTaskRunning => 'Running';

  @override
  String get chatBgTaskStop => 'Stop';

  @override
  String get chatBgTaskStopping => 'Stopping…';

  @override
  String get chatBgTasksEmpty => 'No background tasks are running';

  @override
  String chatBgTasksPill(int count) {
    return 'Tasks $count';
  }

  @override
  String get chatBgTasksSheetTitle => 'Background tasks';

  @override
  String chatCodeExpandLines(int count) {
    return 'Show all ($count lines)';
  }

  @override
  String get chatCompactConfirm => 'Compact';

  @override
  String get chatCompactDialogBody =>
      'Chat history is kept; only the model context is shortened';

  @override
  String get chatCompactDialogTitle => 'Compact context';

  @override
  String chatCompactFailed(String error) {
    return 'Compaction failed: $error';
  }

  @override
  String get chatCompactInstructionHint =>
      'Optional: compaction instructions (e.g. keep unfinished steps)';

  @override
  String get chatCompactQueued => 'Queued for compaction';

  @override
  String get chatCompactStarted => 'Compaction started';

  @override
  String get chatCompactionAuto => 'Auto compaction';

  @override
  String chatCompactionCount(int count) {
    return 'Compacted $count items';
  }

  @override
  String chatCompactionFailed(String error) {
    return 'Compaction failed: $error';
  }

  @override
  String chatCompactionInstruction(String instruction) {
    return 'Instructions: $instruction';
  }

  @override
  String get chatCompactionLabel => 'Context compacted';

  @override
  String get chatCompactionManual => 'Manual compaction';

  @override
  String get chatConfirm => 'Confirm';

  @override
  String get chatContextAutoCompactBuffer => 'Auto-compact buffer';

  @override
  String get chatContextAutoCompactBufferHint =>
      'Context compaction triggers automatically in this buffer zone';

  @override
  String get chatContextBreakdown => 'Context breakdown';

  @override
  String get chatContextCompactAction => 'Compact context';

  @override
  String get chatContextCompacting => 'Compacting context';

  @override
  String get chatContextCompactingShort => 'Compacting…';

  @override
  String get chatContextEmpty => 'No context content yet';

  @override
  String get chatContextFreeSpace => 'Free space';

  @override
  String get chatContextFreeSpaceHint =>
      'Space available before auto-compaction triggers';

  @override
  String get chatContextItemsEmpty => 'No context items';

  @override
  String chatContextItemsLoadFailed(String error) {
    return 'Failed to load items: $error';
  }

  @override
  String get chatContextItemsLoading => 'Loading context items…';

  @override
  String get chatContextItemsTitle => 'Context items';

  @override
  String get chatContextItemsUnavailable => 'Context details unavailable';

  @override
  String get chatContextMaxUnknown =>
      'Context limit unknown; showing used tokens only';

  @override
  String get chatContextModelOnly => 'Only model-visible context';

  @override
  String get chatContextModelOnlyHint =>
      'Hide history before the last compaction (view filter only)';

  @override
  String get chatContextNoPreview => '(No preview)';

  @override
  String get chatContextRefreshUsage => 'Refresh usage';

  @override
  String chatContextRemainingTokens(int tokens) {
    return '$tokens tokens available';
  }

  @override
  String get chatContextRoleAssistant => 'Model replies';

  @override
  String get chatContextRoleCompaction => 'Compaction summary';

  @override
  String get chatContextRoleDefinition => 'Tool definitions';

  @override
  String get chatContextRoleOther => 'Other';

  @override
  String get chatContextRoleReminder => 'System reminders';

  @override
  String get chatContextRoleSkill => 'Skills';

  @override
  String get chatContextRoleSystem => 'System prompt';

  @override
  String get chatContextRoleTool => 'Tool results';

  @override
  String get chatContextRoleUser => 'User messages';

  @override
  String chatContextSegmentCount(int count, String label) {
    return '$label · $count items';
  }

  @override
  String get chatContextSubmittingCompact => 'Requesting compaction…';

  @override
  String chatContextTotalAmount(String amount) {
    return ' · $amount total';
  }

  @override
  String get chatContextUsageTitle => 'Context';

  @override
  String chatContextUsedShare(String share) {
    return 'Used $share';
  }

  @override
  String get chatCopied => 'Copied';

  @override
  String get chatCopy => 'Copy';

  @override
  String get chatDraftHint => 'Describe what you want to get done…';

  @override
  String chatErrorInParens(String message) {
    return '($message)';
  }

  @override
  String get chatFirstMessageHint =>
      'Your conversation will be saved here after the first message';

  @override
  String get chatForkFromHere => 'Fork from here';

  @override
  String get chatGoalPause => 'Pause';

  @override
  String get chatGoalResume => 'Resume';

  @override
  String get chatGoalStatusActive => 'Active';

  @override
  String get chatGoalStatusCancelled => 'Cancelled';

  @override
  String get chatGoalStatusCompleted => 'Completed';

  @override
  String get chatGoalStatusPaused => 'Paused';

  @override
  String chatGoalTime(String duration) {
    return 'Took $duration';
  }

  @override
  String get chatGoalTitle => 'Goal';

  @override
  String chatGoalTokens(String count) {
    return '$count tokens';
  }

  @override
  String chatGoalTurns(int count) {
    return '$count turns';
  }

  @override
  String get chatGoalUntitled => 'Untitled goal';

  @override
  String get chatHeaderThinkingShort => 'Thinking';

  @override
  String chatHistoryLoadFailed(String error) {
    return 'Failed to load history: $error';
  }

  @override
  String get chatImageOriginal => 'Original';

  @override
  String get chatImageOutOfScope => 'Image isn\'t in an accessible folder';

  @override
  String get chatImageUnavailable => 'Image unavailable';

  @override
  String get chatImageViewOriginal => 'View original';

  @override
  String get chatInputHint => 'Message';

  @override
  String get chatInteractionApprovalEnded => 'This approval has ended';

  @override
  String chatInteractionDecidedBy(String by, String label) {
    return 'Handled by $by as $label';
  }

  @override
  String get chatInteractionExpiredApproval => 'This approval has expired';

  @override
  String get chatInteractionExpiredQuestion => 'This question has expired';

  @override
  String get chatInteractionOtherMember => 'Another member';

  @override
  String get chatInteractionQuestionEnded => 'This Q&A has ended';

  @override
  String get chatInteractionRefreshHint =>
      'It won\'t be resent automatically. Refresh to confirm the latest status.';

  @override
  String get chatInteractionRefreshStatus => 'Refresh status';

  @override
  String get chatInteractionSubmitted => 'Submitted';

  @override
  String get chatInteractionSubmitting => 'Submitting…';

  @override
  String get chatInteractionUnknownWarning =>
      'Submission result unknown. Refresh to check.';

  @override
  String get chatLinkCannotLocateFile =>
      'Can\'t tell which project this file belongs to yet';

  @override
  String get chatLinkFolderPreviewUnsupported =>
      'Folder preview isn\'t supported yet';

  @override
  String get chatLinkOpenFailed => 'Couldn\'t open this link right now';

  @override
  String get chatLinkPreviewFailed => 'Couldn\'t open the preview right now';

  @override
  String get chatLinkSkillHint => 'Use skills through the / command';

  @override
  String get chatLinkUnsupported => 'This link type isn\'t supported yet';

  @override
  String get chatLoadEarlierHistory => 'Load earlier messages';

  @override
  String get chatLoadOlderFailedReason =>
      'Network connection failed. Please try again shortly.';

  @override
  String get chatLoadingOlderHistory => 'Loading earlier history…';

  @override
  String chatMemberCursor(String cursor) {
    return 'Cursor: $cursor';
  }

  @override
  String chatMemberTyping(String name) {
    return '$name is typing…';
  }

  @override
  String get chatModelPickerTitle => 'Model & thinking';

  @override
  String chatModelUpdateFailed(String error) {
    return 'Failed to update model: $error';
  }

  @override
  String get chatNewSessionTitle => 'New chat';

  @override
  String get chatNoMessages => 'No messages yet';

  @override
  String get chatNoModels => 'No models available';

  @override
  String get chatNoticeFallbackTitle => 'Notice';

  @override
  String get chatOffline => 'Realtime connection lost. Tap to reconnect.';

  @override
  String get chatOfflineQueued =>
      'Offline — messages are saved on this device and sent when back online';

  @override
  String chatOnlineCount(int count) {
    return '$count online';
  }

  @override
  String get chatOptimisticDispatching => 'Delivering…';

  @override
  String get chatOptimisticExpired => 'Expired, returned to draft';

  @override
  String get chatOptimisticFailed => 'Failed to send · Tap to retry';

  @override
  String get chatOptimisticLateDelivered => 'Delivered (late)';

  @override
  String get chatOptimisticQueued => 'Queued';

  @override
  String chatOptimisticQueuedAt(int position) {
    return 'Queued (#$position)';
  }

  @override
  String get chatOptimisticSending => 'Sending…';

  @override
  String get chatOptimisticSteer => 'Steered';

  @override
  String get chatOptimisticStopped => 'Stopped';

  @override
  String get chatOptimisticSubmitted => 'Delivered';

  @override
  String get chatOptimisticWithdrawn => 'Withdrawn';

  @override
  String chatOutboxPendingNotice(int count) {
    return '$count unsent messages remain in the send queue';
  }

  @override
  String get chatOutcomeAnswered => 'Answered';

  @override
  String get chatOutcomeApproved => 'Approved';

  @override
  String get chatOutcomeCancelled => 'Cancelled';

  @override
  String get chatOutcomeDismissed => 'Dismissed';

  @override
  String get chatOutcomeHandled => 'Handled';

  @override
  String get chatOutcomeRejected => 'Denied';

  @override
  String get chatPermissionAutoDesc =>
      'Everything runs automatically; only plans in plan mode wait for your review';

  @override
  String get chatPermissionAutoTitle => 'Fully automatic';

  @override
  String chatPermissionChangeFailed(String error) {
    return 'Failed to change permission mode: $error';
  }

  @override
  String get chatPermissionManualDesc =>
      'Auto-reads only; asks before everything else';

  @override
  String get chatPermissionManualTitle => 'Ask every time';

  @override
  String get chatPermissionSheetTitle => 'Permissions';

  @override
  String get chatPermissionTooltip => 'Permission mode';

  @override
  String get chatPermissionYoloDesc =>
      'Handles routine edits and commands; still asks for risky actions, questions, and plans';

  @override
  String get chatPermissionYoloTitle => 'Ask when needed';

  @override
  String get chatPhaseAwaitingApproval => 'Waiting for your approval';

  @override
  String get chatPhaseAwaitingQuestion => 'Waiting for your answer';

  @override
  String get chatPhaseBackgroundRunning => 'Background tasks running';

  @override
  String chatPhaseBackgroundRunningCount(int count) {
    return 'Background tasks running · $count';
  }

  @override
  String get chatPhaseCompacting => 'Compacting context';

  @override
  String get chatPhaseFailed => 'Reply failed';

  @override
  String get chatPhaseFailedRecoverable => 'Reply failed — you can retry';

  @override
  String get chatPhaseGenerating => 'Generating reply';

  @override
  String get chatPhaseInterrupted => 'Stopped';

  @override
  String chatPhaseRetrying(int attempt) {
    return 'Connection lost, retry $attempt…';
  }

  @override
  String get chatPhaseScheduledCompaction =>
      'Compaction scheduled after this turn';

  @override
  String get chatPhaseStopping => 'Stopping…';

  @override
  String get chatPhaseThinking => 'Thinking…';

  @override
  String get chatPhaseToolRunning => 'Running tool';

  @override
  String chatPhaseToolRunningWithName(String tool) {
    return 'Running tool · $tool';
  }

  @override
  String get chatPlanFloatingLabel => 'Plan mode';

  @override
  String get chatPresenceSheetTitle => 'Online members and editing';

  @override
  String get chatQuestionAwaiting => 'Waiting for your answer';

  @override
  String chatQuestionCount(int count) {
    return '$count questions';
  }

  @override
  String chatQuestionFallback(int number) {
    return 'Question $number';
  }

  @override
  String get chatQuestionMultiSelect => 'Multi-select';

  @override
  String get chatQuestionOtherHint => 'Other (custom answer)';

  @override
  String get chatQuestionSkip => 'Skip';

  @override
  String get chatQuestionSubmit => 'Submit';

  @override
  String chatQueueAhead(int count) {
    return '$count queued ahead · View queue';
  }

  @override
  String chatQueueFloatingLabel(int count) {
    return '$count queued';
  }

  @override
  String chatQueueWaitingCount(int count) {
    return '$count queued';
  }

  @override
  String get chatReconnectNow => 'Reconnect';

  @override
  String get chatReconnecting => 'Connection lost, reconnecting…';

  @override
  String chatRecoveryFeedbackTitle(int attempt) {
    return 'Runtime recovery · Attempt $attempt';
  }

  @override
  String chatRecoveryRecord(String summary) {
    return 'Auto-recovery · $summary';
  }

  @override
  String chatRetryCountdown(int seconds) {
    return 'Retrying in ${seconds}s';
  }

  @override
  String get chatRetryNow => 'Retry now';

  @override
  String get chatSendTooltip => 'Send';

  @override
  String get chatShowAll => 'Show all';

  @override
  String get chatShowLess => 'Show less';

  @override
  String get chatSkillFallback => 'Skill';

  @override
  String get chatStartNewChat => 'Start a new conversation';

  @override
  String get chatSteerAction => 'Steer';

  @override
  String get chatSteerBadge => 'Steer';

  @override
  String get chatStopActiveSubtitle =>
      'Stop only the reply being generated; queued messages keep running';

  @override
  String get chatStopActiveTitle => 'Stop current reply';

  @override
  String get chatStopAllPendingSubtitle => 'Also withdraw all queued messages';

  @override
  String get chatStopAllPendingTitle => 'Stop and withdraw all queued';

  @override
  String chatStopFailed(String error) {
    return 'Failed to stop: $error';
  }

  @override
  String get chatStopSheetTitle => 'Stop';

  @override
  String get chatStopTooltip => 'Stop';

  @override
  String chatSwarmPill(int count) {
    return 'Subagents $count';
  }

  @override
  String get chatSyncing => 'Connection unstable, syncing…';

  @override
  String get chatThinkingDone => 'Thought';

  @override
  String chatThinkingDuration(String duration) {
    return 'Thought · $duration';
  }

  @override
  String get chatThinkingEmpty => '(No thinking content)';

  @override
  String get chatThinkingLevel => 'Thinking';

  @override
  String get chatThinkingStreaming => 'Thinking…';

  @override
  String get chatTimelineForkedConversation => 'Forked conversation';

  @override
  String get chatTimelineNotice => 'Notice';

  @override
  String get chatTimelineNotification => 'Notification';

  @override
  String get chatTimelineRuntimeFeedback => 'Runtime feedback';

  @override
  String get chatTimelineSystemEvent => 'System event';

  @override
  String chatTodoShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get chatTodoTitle => 'Tasks';

  @override
  String get chatTodoUntitled => 'Untitled task';

  @override
  String get chatToolAskQuestion => 'Ask question';

  @override
  String get chatToolAwaitingApproval => 'Awaiting approval';

  @override
  String chatToolDispatchMany(int count) {
    return 'Dispatch $count sub-agents';
  }

  @override
  String get chatToolDispatchOne => 'Dispatch 1 sub-agent';

  @override
  String get chatToolError => 'Error';

  @override
  String get chatToolGoal => 'Goal';

  @override
  String chatToolMatches(int count, String target) {
    return '$target · $count matches';
  }

  @override
  String chatToolMediaCount(int count) {
    return '$count media items';
  }

  @override
  String get chatToolNoDetails => 'No more details';

  @override
  String get chatToolOutput => 'Output';

  @override
  String get chatToolParams => 'Parameters';

  @override
  String get chatToolPlanReview => 'Plan review';

  @override
  String chatToolPlanReviewWithState(String state) {
    return 'Plan review · $state';
  }

  @override
  String chatToolPreparing(String tool) {
    return '$tool · preparing parameters…';
  }

  @override
  String get chatToolSkill => 'Skill';

  @override
  String chatToolTaskId(String id) {
    return 'Task $id';
  }

  @override
  String chatToolTodoProgress(int done, int total) {
    return '$done/$total done';
  }

  @override
  String get chatToolUpdateTodos => 'Update todos';

  @override
  String get chatUntitledSession => 'Untitled session';

  @override
  String get chatWithdraw => 'Withdraw';

  @override
  String get chatWithdrawAll => 'Withdraw all';

  @override
  String chatWithdrawFailed(String error) {
    return 'Failed to withdraw unsent messages: $error';
  }

  @override
  String collabOnlineCount(int count) {
    return '$count online';
  }

  @override
  String get collabSyncError => 'Sync error';

  @override
  String get collabSyncIdle => 'Not connected';

  @override
  String get collabSyncOffline => 'Offline';

  @override
  String get collabSyncReadOnly => 'View only';

  @override
  String get collabSyncSynced => 'Synced';

  @override
  String get collabSyncSyncing => 'Syncing…';

  @override
  String collabTypingSummary(String names) {
    return '$names typing…';
  }

  @override
  String get commonAddDeviceFirst => 'Add a computer first';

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
  String compAddAttachmentFailed(String error) {
    return 'Failed to add attachment: $error';
  }

  @override
  String get compAddAttachmentTooltip => 'Add attachment';

  @override
  String get compAttDeleteAttachment => 'Delete attachment';

  @override
  String get compAttDeleteBody =>
      'Only removes it from this draft. Your original file on your computer is not deleted.';

  @override
  String get compAttDeleteTitle => 'Delete this attachment?';

  @override
  String get compAttDetailTitle => 'Attachment details';

  @override
  String get compAttKindArchive => 'Archive';

  @override
  String get compAttKindDocument => 'Document';

  @override
  String get compAttKindFile => 'File';

  @override
  String get compAttKindImage => 'Image';

  @override
  String get compAttKindVideo => 'Video';

  @override
  String get compAttMetaDimensions => 'Dimensions';

  @override
  String get compAttMetaSize => 'Size';

  @override
  String get compAttMetaStatus => 'Status';

  @override
  String get compAttMetaType => 'Type';

  @override
  String get compAttStatusFailed => 'Upload failed';

  @override
  String get compAttStatusLocal => 'Pending upload';

  @override
  String get compAttStatusMissing => 'Local file cleaned';

  @override
  String get compAttStatusReady => 'Ready';

  @override
  String get compAttStatusUploading => 'Uploading';

  @override
  String get compAttachCamera => 'Camera';

  @override
  String compAttachEmpty(String name) {
    return '$name is empty or unreadable and was not added';
  }

  @override
  String get compAttachFile => 'File';

  @override
  String get compAttachGallery => 'Photo library';

  @override
  String compAttachLimitImages(int max) {
    return 'You can pick up to $max images at a time. Extra images were not added';
  }

  @override
  String compAttachLimitTotal(int max) {
    return 'You can add up to $max attachments at a time. Extra items were not added';
  }

  @override
  String compAttachTooLarge(String limit, String name) {
    return '$name exceeds the $limit size limit and was not added';
  }

  @override
  String compAttachTooLargeMany(int count, String limit) {
    return '$count files exceed the $limit size limit and were not added';
  }

  @override
  String compAttachUnreadable(int count) {
    return '$count files couldn\'t be read and were skipped';
  }

  @override
  String get compAttachmentPendingHint => 'Uploading attachments, please wait';

  @override
  String get compBuiltinCommandsTitle => 'Built-in commands';

  @override
  String get compCmdCompactArgHint => 'Optional compaction instructions';

  @override
  String get compCmdCompactDesc => 'Compact the current session context';

  @override
  String get compCmdCompactTitle => 'Compact context';

  @override
  String get compCmdForkDesc => 'Fork the current session';

  @override
  String get compCmdForkTitle => 'Fork session';

  @override
  String get compCmdGoalArgHint => 'Goal description';

  @override
  String get compCmdGoalDesc => 'Set the session goal';

  @override
  String get compCmdGoalTitle => 'Set goal';

  @override
  String get compCmdPlanDesc => 'Toggle Plan mode';

  @override
  String get compCmdPlanTitle => 'Plan mode';

  @override
  String get compCmdReloadDesc => 'Reload the session';

  @override
  String get compCmdReloadTitle => 'Reload';

  @override
  String get compCmdSwarmDesc => 'Toggle Swarm mode';

  @override
  String get compCmdSwarmTitle => 'Swarm mode';

  @override
  String get compCmdUndoDesc => 'Undo the last turn';

  @override
  String get compCmdUndoTitle => 'Undo turn';

  @override
  String compCommandMutexBuiltin(String name) {
    return '\"$name\" conflicts with the active command. Remove it first';
  }

  @override
  String get compCommandMutexBuiltinWhenSkills =>
      'Remove selected skills before adding a built-in command';

  @override
  String get compCommandMutexSkillWhenBuiltin =>
      'Remove the active command before adding a skill';

  @override
  String get compCommandMutexTag => 'Conflict';

  @override
  String compCommandRemoveSkill(String name) {
    return 'Remove skill $name';
  }

  @override
  String get compCommandSearchHint => 'Type a command or search skills';

  @override
  String compCommandSkillAlreadyAdded(String name) {
    return '\"$name\" is already added';
  }

  @override
  String get compCommandTooltip => 'Commands';

  @override
  String get compConfirm => 'Confirm';

  @override
  String get compDraftAutosaved => 'Draft saved automatically';

  @override
  String get compEditImage => 'Edit image';

  @override
  String get compEditingStatus => 'Editing…';

  @override
  String get compGoalAlreadyActive =>
      'A goal is already active. Manage it from the goal card';

  @override
  String get compGoalPlaceholder => 'What should the agent achieve?';

  @override
  String get compIdleStatus => 'Idle';

  @override
  String compImageEditFailed(String error) {
    return 'Image edit failed: $error';
  }

  @override
  String get compInputHint => 'Type a message…';

  @override
  String get compLocalFileCleaned => 'Local file cleaned up';

  @override
  String compLocalFileCleanedWithName(String name) {
    return 'Local file cleaned up: $name';
  }

  @override
  String get compMentionEmpty => 'No matches';

  @override
  String compMentionSearchFailed(String error) {
    return 'Search failed: $error';
  }

  @override
  String get compMentionSearchHint =>
      'Search files, folders, skills or sessions';

  @override
  String get compMentionTabFile => 'Files';

  @override
  String get compMentionTabFolder => 'Folders';

  @override
  String get compMentionTabSession => 'Sessions';

  @override
  String get compMentionTooltip => 'Mention';

  @override
  String get compMissingBuiltinHandler => 'Built-in command handler is missing';

  @override
  String get compModelThinkingTitle => 'Model & thinking level';

  @override
  String get compNoSkills => 'No skills yet';

  @override
  String get compOnlineSheetEmpty => 'No one online';

  @override
  String compOnlineSheetTitle(int count) {
    return 'Online now ($count)';
  }

  @override
  String compOnlineSummaryMany(int count, String names) {
    return '$names and $count people online';
  }

  @override
  String compOnlineSummarySimple(String names) {
    return '$names online';
  }

  @override
  String get compPlanAlreadyActive => 'Plan mode is already on';

  @override
  String get compPlanPlaceholder => 'What should the agent plan for?';

  @override
  String get compRestoreOriginalImage => 'Restore original';

  @override
  String get compRetryUpload => 'Retry';

  @override
  String get compSaveDraftAndClose => 'Save draft & close';

  @override
  String get compSelectModel => 'Select model';

  @override
  String get compSendFailedRetry => 'Failed to send. Please try again';

  @override
  String get compSendModeQueueShort => 'Queue';

  @override
  String get compSendModeQueueSubtitle =>
      'Add to the end of the queue while the session is running';

  @override
  String get compSendModeQueueTitle => 'Queue send';

  @override
  String get compSendModeSteerShort => 'Steer';

  @override
  String get compSendModeSteerSubtitle =>
      'Insert guidance after the current tool batch';

  @override
  String get compSendModeSteerTitle => 'Steer now';

  @override
  String get compSendQueueTooltip => 'Queue send';

  @override
  String get compSendSteerTooltip => 'Send with steer';

  @override
  String get compSendTooltip => 'Send';

  @override
  String get compSkillsTitle => 'Skills';

  @override
  String get compStopTooltip => 'Stop';

  @override
  String get compThinkingLevelTitle => 'Thinking level';

  @override
  String get compTyping => 'Typing…';

  @override
  String get compUploadFailed => 'Upload failed';

  @override
  String get compWorkModeDismiss => 'Exit mode';

  @override
  String get compWorkModeGoalLabel => 'Goal';

  @override
  String get compWorkModePlanLabel => 'Plan';

  @override
  String get draftCloudUnavailable =>
      'Cloud draft summaries are unavailable. Showing local drafts';

  @override
  String get draftDeleteBody => 'This cannot be undone. Delete this draft?';

  @override
  String get draftDeleteCloudOnlyBody =>
      'This draft only exists in the cloud summary; removing it locally does not affect content synced on other devices.';

  @override
  String get draftDeleteFailed => 'Failed to delete draft';

  @override
  String draftDeleteFailedWith(String error) {
    return 'Failed to delete draft: $error';
  }

  @override
  String get draftDeleteSharedBody =>
      'Removes the draft record from this device only and does not affect collaborators. This cannot be undone.';

  @override
  String get draftDeleteTitle => 'Delete draft?';

  @override
  String get draftDeleteTooltip => 'Delete draft';

  @override
  String get draftEmptySubtitle =>
      'Unsent text, images, and commands are saved here automatically';

  @override
  String get draftEmptyTitle => 'No drafts yet';

  @override
  String get draftEmptyWithAttachments =>
      '(Empty draft · has attachments or commands)';

  @override
  String get draftLoadError => 'Failed to load drafts';

  @override
  String get draftLoadFailed => 'Failed to read local drafts';

  @override
  String draftLoadFailedWith(String error) {
    return 'Failed to read local drafts: $error';
  }

  @override
  String get draftNewDraft => 'Start a new draft';

  @override
  String get draftRefresh => 'Refresh';

  @override
  String get draftRemoveLocalOnly => 'Remove from this device';

  @override
  String get draftRemoveSharedTitle => 'Remove shared draft?';

  @override
  String get draftRemoveSharedTooltip =>
      'Remove the draft record from this device only; collaborators are unaffected';

  @override
  String get draftShowBoundRecords => 'Show bound records';

  @override
  String get draftTagBound => 'Bound';

  @override
  String get draftTagCloud => 'Cloud';

  @override
  String get draftTagShared => 'Shared';

  @override
  String get draftTagSideChat => 'Side Chat';

  @override
  String get draftTagUnsent => 'Unsent';

  @override
  String draftTimeToday(String time) {
    return 'Today $time';
  }

  @override
  String draftTimeYesterday(String time) {
    return 'Yesterday $time';
  }

  @override
  String draftTitleFallback(String id) {
    return 'Draft · $id';
  }

  @override
  String draftTitleNewSession(String id) {
    return 'New session draft · $id';
  }

  @override
  String get draftTitleNewSessionPlain => 'New session draft';

  @override
  String draftTitleSession(String id) {
    return 'Session draft · $id';
  }

  @override
  String get gatewayMembersRowTitle => 'Gateway members & invites';

  @override
  String hostAccountCardSubtitle(String host) {
    return 'Applies only to \"$host\"';
  }

  @override
  String get hostAccountCardTitle => 'Gateway account';

  @override
  String get hostAccountDisconnectedHint =>
      'Can\'t reach this computer right now. Make sure it\'s on and the network is available.';

  @override
  String get hostAccountLoggedInFallback => 'Signed in on this computer';

  @override
  String get hostAccountLoginButton => 'Sign in to Gateway';

  @override
  String get hostAccountLogoutDone => 'Signed out of Gateway';

  @override
  String get hostAccountLogoutThisComputer => 'Sign out of Gateway';

  @override
  String get hostAccountRecheckButton => 'Check connection again';

  @override
  String get hostAccountReconnectButton => 'Reconnect';

  @override
  String get hostAccountSignInHint =>
      'Sign in to Gateway to use projects and collaboration on this computer';

  @override
  String get hostAddComputer => 'Add computer';

  @override
  String get hostAddressHint => 'e.g. 192.168.1.8:18800';

  @override
  String get hostAddressIncompleteIp =>
      'Incomplete IP address (use 4 numbers like 192.168.1.20)';

  @override
  String get hostAddressInvalidFormat =>
      'Invalid address format. Check and try again.';

  @override
  String get hostAddressKindLan => ' · Local network';

  @override
  String get hostAddressKindPublic => ' · Internet';

  @override
  String get hostAddressLabel => 'Address';

  @override
  String get hostAddressMissingHost => 'Address is missing a host name or IP';

  @override
  String get hostAddressNotSet => 'No address set';

  @override
  String hostAddressPreview(String address) {
    return 'Will connect to $address';
  }

  @override
  String get hostAddressProbeFailRetry =>
      'Can\'t connect now. Tap the icon to retry.';

  @override
  String get hostAddressProbeOk => 'Connected';

  @override
  String get hostAllAddressesUnreachable => 'No address is reachable';

  @override
  String get hostCameraUnavailable =>
      'Can\'t open the camera. Use \"Paste import\" or enter details manually.';

  @override
  String get hostCheckConnection => 'Test';

  @override
  String get hostChecking => 'Checking…';

  @override
  String get hostClipboardNoImport => 'Nothing to import from the clipboard';

  @override
  String get hostConnect => 'Connect';

  @override
  String get hostConnected => 'Connected';

  @override
  String get hostConnectionKeyLabel => 'Connection key (optional)';

  @override
  String get hostConnectionModeLabel => 'Connection type';

  @override
  String get hostDeleteComputer => 'Delete computer';

  @override
  String get hostDeleteDialogBody =>
      'Unsent drafts on this device are kept by default. You can add this computer again anytime.';

  @override
  String hostDeleteDialogTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get hostDeletePurgeDrafts =>
      'Also delete local drafts for this computer';

  @override
  String get hostDeleteWithDrafts => 'Delete computer and drafts';

  @override
  String get hostDeletedKeptDrafts =>
      'Deleted the computer. Local drafts were kept.';

  @override
  String get hostDeletedWithDrafts => 'Deleted the computer and local drafts';

  @override
  String get hostDetailActionUnavailable =>
      'This action isn\'t available right now. Try again later.';

  @override
  String get hostDetailNotFound => 'This computer is no longer available';

  @override
  String get hostDetailSetActive => 'Use this computer';

  @override
  String get hostDetailSetActiveDone => 'Switched to this computer';

  @override
  String hostDeviceId(String id) {
    return 'Device ID $id';
  }

  @override
  String get hostDualAddressMismatch =>
      'Both addresses point to different server instances and can\'t be two routes for the same computer';

  @override
  String hostDuplicateAlreadyAdded(String name) {
    return 'This computer is already in your list ($name)';
  }

  @override
  String get hostEditComputer => 'Edit computer';

  @override
  String get hostEmptyTitle => 'No computers yet';

  @override
  String get hostErrorAddressUnreachable =>
      'Address can\'t be reached. Check that it\'s correct.';

  @override
  String get hostErrorCannotConnect =>
      'Can\'t connect to this computer. Check the address and network.';

  @override
  String get hostErrorDifferentDevices =>
      'These addresses belong to different computers and can\'t be saved as one device';

  @override
  String get hostErrorFallback =>
      'Check the address and network, then try again';

  @override
  String get hostErrorForbidden => 'The computer refused this connection';

  @override
  String get hostErrorInvalidKey =>
      'Incorrect connection key. Check and try again.';

  @override
  String get hostErrorMissingAddress => 'Enter an address';

  @override
  String get hostErrorMissingKey => 'Enter the connection key';

  @override
  String get hostErrorTimeout =>
      'Connection timed out. Check the address or network.';

  @override
  String get hostHideKey => 'Hide key';

  @override
  String get hostImportEmpty =>
      'Paste a computer address, invite link or pairing text';

  @override
  String get hostImportEmptyInput => 'Paste the connection text first';

  @override
  String get hostImportFilled => 'Connection details filled in';

  @override
  String get hostImportHint => 'Paste a link or pairing text';

  @override
  String hostImportInviteCode(String code) {
    return 'Invite link detected (code: $code)';
  }

  @override
  String get hostImportInviteLinkLabel => 'Invite link';

  @override
  String get hostImportInviteMissingCode =>
      'Invite link is missing the invite code';

  @override
  String get hostImportInviteRedirect =>
      'Invite link detected. Opening invite sign-up…';

  @override
  String get hostImportInviteUnsupported =>
      'Unsupported invite link. Use a kimiapp://invite link.';

  @override
  String get hostImportQrInvalidJson =>
      'Couldn\'t read the QR code. Check the content format.';

  @override
  String get hostImportQrMissingUrl => 'QR code is missing the address field';

  @override
  String get hostImportQrNotObject => 'QR code content must be a JSON object';

  @override
  String get hostImportSchemeRequired =>
      'Address must start with http:// or https://';

  @override
  String get hostImportServerAddressRequired => 'Enter the server address';

  @override
  String get hostImportUnrecognized =>
      'Couldn\'t recognize this content. Check the link format.';

  @override
  String get hostImportUnsupportedScheme =>
      'Only http:// or https:// addresses are supported';

  @override
  String get hostImportUnsupportedSchemeOrInvite =>
      'Only http:// or https:// addresses or invite links are supported';

  @override
  String get hostKeyHint => 'Paste or enter the connection key';

  @override
  String get hostKeySavedHint => 'Key saved. Leave blank to keep it.';

  @override
  String get hostKeyStorageHint =>
      'The connection key is only stored in the system\'s secure storage.';

  @override
  String get hostListLoadFailed =>
      'Couldn\'t load the device list. Try again later.';

  @override
  String get hostLoadFailed => 'Couldn\'t load device info. Try again later.';

  @override
  String hostLogoutConfirmAccount(String account) {
    return 'Current account: $account';
  }

  @override
  String get hostLogoutConfirmAction => 'Sign out';

  @override
  String get hostLogoutConfirmBody =>
      'Signs out only this Gateway session. Other devices and local drafts stay as they are.';

  @override
  String get hostLogoutConfirmNoAccount => 'Current account';

  @override
  String hostLogoutConfirmTitle(String host) {
    return 'Sign out of Gateway on \"$host\"?';
  }

  @override
  String get hostModeDirectHint => 'Quick single-device link';

  @override
  String get hostModeDirectLabel => 'Direct';

  @override
  String get hostModeGatewayHint => 'Multi-user / Remote';

  @override
  String get hostModeGatewayLabel => 'Shared';

  @override
  String get hostMoreOptions => 'More options';

  @override
  String get hostMyComputers => 'My computers';

  @override
  String get hostNameHint => 'e.g. My computer';

  @override
  String get hostNameLabel => 'Device name (optional)';

  @override
  String get hostNetworkLanShort => 'Local network';

  @override
  String get hostNetworkOffline => 'Offline';

  @override
  String get hostNetworkPublicShort => 'Internet';

  @override
  String get hostOffline => 'Offline';

  @override
  String get hostOtherAddressHint => 'e.g. home.example.com';

  @override
  String get hostOtherAddressLabel => 'Other network address (optional)';

  @override
  String get hostParseAction => 'Parse';

  @override
  String get hostProbeCancelled => 'Cancelled';

  @override
  String get hostProbeFailed => 'Connection failed';

  @override
  String get hostProbeFailedFallback =>
      'Can\'t connect. Check the address and network.';

  @override
  String get hostProbeFailedState =>
      'Check failed. Check the network and address.';

  @override
  String get hostProbeForbidden => 'Server denied access (403)';

  @override
  String get hostProbeNotFound =>
      'This address isn\'t a valid Kimi service (404)';

  @override
  String hostProbeOkLatency(int latency) {
    return 'Connected · $latency ms latency';
  }

  @override
  String hostProbeTimeout(String detail) {
    return 'Connection timed out ($detail)';
  }

  @override
  String get hostProbeUnauthorized =>
      'Authentication failed (401). Check the connection key.';

  @override
  String hostProbeUnavailable(String status) {
    return 'Server temporarily unavailable ($status)';
  }

  @override
  String get hostProbeUnreachable =>
      'Can\'t reach this address. Check the network and address.';

  @override
  String get hostQrHint =>
      'Point at the pairing or invite QR code on your computer screen';

  @override
  String get hostQrManualButton => 'Paste or enter manually';

  @override
  String get hostQrPermissionDenied =>
      'No camera permission. Use \"Paste link import\" or enter the address manually.';

  @override
  String get hostQrStartFailed =>
      'Can\'t start the camera. Use \"Paste link import\" or enter the address manually.';

  @override
  String get hostQrTitle => 'Scan to add a computer';

  @override
  String get hostQrUnsupported =>
      'This device has no camera. Enter details manually instead.';

  @override
  String get hostQuickPasteImport => 'Paste import';

  @override
  String get hostQuickScan => 'Scan';

  @override
  String get hostQuickTextImport => 'Text import';

  @override
  String get hostRefreshTooltip => 'Refresh device status';

  @override
  String get hostSaveFailed =>
      'Save failed. Check the address and network and try again.';

  @override
  String get hostSaving => 'Saving…';

  @override
  String get hostScanCancelledManual =>
      'Couldn\'t scan. Switched to manual input.';

  @override
  String get hostServiceCannotConnect => 'Can\'t connect to the server';

  @override
  String get hostServiceNoAddress =>
      'Please fill in at least one server address';

  @override
  String get hostServiceNoAddressConfigured => 'No server address configured';

  @override
  String get hostServiceNoAddressFirst =>
      'Please fill in at least one server address first';

  @override
  String hostServiceTestOk(int latency) {
    return 'Connected · $latency ms latency';
  }

  @override
  String get hostServiceUnnamed => 'Unnamed computer';

  @override
  String get hostShowKey => 'Show key';

  @override
  String get hostStatusConnectedAuthenticated => 'Connected · Signed in';

  @override
  String get hostStatusConnectedUnauthenticated => 'Connected · Not signed in';

  @override
  String get hostStatusDisconnected => 'Disconnected';

  @override
  String get hostTagActive => 'Active';

  @override
  String get hostTestConnectionFailed =>
      'Connection check failed. Check the network and address.';

  @override
  String get hostViewExistingComputer => 'View existing computer';

  @override
  String get kimiAccountLoggedOutSub =>
      'Sign in to use Kimi subscription models with synced quota';

  @override
  String get kimiAccountLoggedOutTitle => 'Kimi account not signed in';

  @override
  String get kimiAccountLoginAction => 'Sign in to Kimi';

  @override
  String get kimiAccountLogoutAction => 'Sign out';

  @override
  String get kimiAccountLogoutConfirmBody =>
      'Signing out disconnects Kimi subscription models on this computer for all sessions.';

  @override
  String get kimiAccountLogoutConfirmTitle => 'Sign out of Kimi account?';

  @override
  String get kimiAccountLogoutDone => 'Signed out of Kimi account';

  @override
  String get kimiAccountPageTitle => 'Kimi account';

  @override
  String get kimiAccountRegionCn => 'Mainland China';

  @override
  String get kimiAccountRegionGlobal => 'Global';

  @override
  String get kimiAccountRegionLabel => 'Region';

  @override
  String get kimiAccountSectionEntry => 'Account & plan';

  @override
  String get kimiAccountStatusChecking => 'Checking…';

  @override
  String get kimiAccountStatusLoggedIn => 'Signed in';

  @override
  String get kimiBoosterBalance => 'Balance';

  @override
  String get kimiBoosterMonthlyLimit => 'Monthly cap';

  @override
  String get kimiBoosterMonthlyUsed => 'Used this month';

  @override
  String get kimiBoosterTitle => 'Extra usage';

  @override
  String get kimiBoosterUnlimited => 'Unlimited';

  @override
  String get kimiOauthCancelAction => 'Cancel sign-in';

  @override
  String get kimiOauthCancelOtherConfirm => 'Cancel in-progress sign-in?';

  @override
  String get kimiOauthCancelled => 'Sign-in cancelled';

  @override
  String get kimiOauthContinueFlow => 'Continue';

  @override
  String get kimiOauthCopied => 'Code copied';

  @override
  String get kimiOauthCopyCode => 'Copy';

  @override
  String get kimiOauthDenied => 'Authorization denied';

  @override
  String get kimiOauthExpired => 'Code expired';

  @override
  String kimiOauthExpiresIn(String time) {
    return 'Expires in $time';
  }

  @override
  String get kimiOauthLoginSuccess => 'Signed in to Kimi account';

  @override
  String get kimiOauthOpenBrowser => 'Open browser to authorize';

  @override
  String get kimiOauthRestartAction => 'Start again';

  @override
  String get kimiOauthSharedInProgress => 'Another admin started a sign-in';

  @override
  String get kimiOauthStepHint => 'Authorize in a browser on any device';

  @override
  String get kimiOauthTitle => 'Sign in to Kimi account';

  @override
  String get kimiOauthUserCodeLabel => 'Code';

  @override
  String get kimiOauthWaiting => 'Waiting for authorization…';

  @override
  String get kimiPlanEmpty => 'No usage data';

  @override
  String get kimiPlanFreeHint => 'Upgrade to unlock Kimi models';

  @override
  String get kimiPlanFreeTitle => 'Free plan';

  @override
  String kimiPlanHourLimit(int n) {
    return '$n-hour limit';
  }

  @override
  String get kimiPlanMonthlyLimit => 'Monthly limit';

  @override
  String get kimiPlanResetDone => 'Reset';

  @override
  String kimiPlanResetsIn(String duration) {
    return 'Resets in $duration';
  }

  @override
  String get kimiPlanUsageTitle => 'Plan usage';

  @override
  String kimiPlanUsedPct(int pct) {
    return '$pct% used';
  }

  @override
  String get kimiPlanWeekLimit => 'Weekly limit';

  @override
  String kimiResetCardAvailableCount(int count) {
    return '$count available';
  }

  @override
  String kimiResetCardConfirmTitle(String name) {
    return 'Use $name';
  }

  @override
  String get kimiResetCardEmptyAvailable => 'No reset cards available';

  @override
  String get kimiResetCardEmptyHistory =>
      'No used or expired cards in the last 90 days';

  @override
  String kimiResetCardExpireAt(String time) {
    return 'Expires $time';
  }

  @override
  String kimiResetCardExpiredAt(String time) {
    return 'Expired $time';
  }

  @override
  String get kimiResetCardGotIt => 'Got it';

  @override
  String get kimiResetCardHistory => 'History';

  @override
  String get kimiResetCardHistoryFooter => 'Showing the last 90 days only';

  @override
  String get kimiResetCardHistoryTitle => 'Reset card history';

  @override
  String get kimiResetCardNoQuotaUsed =>
      'No quota has been used, no need to reset';

  @override
  String kimiResetCardRuleMonthly(String pct) {
    return 'Restores $pct of your monthly plan quota, up to full';
  }

  @override
  String get kimiResetCardRuleMonthlyFallback =>
      'Restores the card\'s share of monthly plan quota, up to full';

  @override
  String get kimiResetCardRuleSchedule =>
      'Original reset schedules stay unchanged';

  @override
  String get kimiResetCardRuleWindows =>
      'Resets Code 5-hour usage and weekly usage on legacy plans';

  @override
  String get kimiResetCardStatusExpired => 'Expired';

  @override
  String get kimiResetCardStatusUsed => 'Used';

  @override
  String get kimiResetCardTitle => 'Quota reset card';

  @override
  String get kimiResetCardToastFailed => 'Reset failed, please try again later';

  @override
  String get kimiResetCardToastRefreshed =>
      'Quota had already recovered; card not used';

  @override
  String get kimiResetCardToastSuccess => 'Quota reset successfully';

  @override
  String get kimiResetCardUse => 'Use';

  @override
  String kimiResetCardUsedAt(String time) {
    return 'Used $time';
  }

  @override
  String get kimiWorkspaceLabel => 'Workspace';

  @override
  String kimiWorkspaceSwitchFailed(String msg) {
    return 'Could not switch workspace: $msg';
  }

  @override
  String get languageChinese => 'Simplified Chinese';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageTitle => 'Language';

  @override
  String get modeStatusOn => 'On';

  @override
  String get modeTurnOff => 'Turn off mode';

  @override
  String get modelAllModels => 'All models';

  @override
  String get modelProviderAll => 'All';

  @override
  String get modelProviderDefault => 'Default';

  @override
  String get modelProviderRow => 'Provider';

  @override
  String get modelRecentlyUsed => 'Recently used';

  @override
  String get modelSearchHint => 'Search models';

  @override
  String get modelSwitchTitle => 'Switch model';

  @override
  String get modelThinkingRow => 'Thinking';

  @override
  String get museProjectsSessionsLoadFailed => 'Couldn\'t load sessions';

  @override
  String museTimeDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String museTimeHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String get museTimeJustNow => 'Just now';

  @override
  String museTimeMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String museTimeMonthDay(int day, int month) {
    return '$month/$day';
  }

  @override
  String get museTimeYesterday => 'Yesterday';

  @override
  String get navDrafts => 'Drafts';

  @override
  String get navHosts => 'Devices';

  @override
  String get navNotifications => 'Notifications';

  @override
  String get navProjects => 'Projects';

  @override
  String get navSettings => 'Settings';

  @override
  String get notifCompletedBody => 'This reply is finished';

  @override
  String get notifEmptyBody =>
      'Things that need your attention will show up here';

  @override
  String get notifEmptyTitle => 'All quiet for now';

  @override
  String get notifLiveApprovalBody => 'A permission request is waiting for you';

  @override
  String get notifLiveBgDoneBody =>
      'Background task finished, tap to see the result';

  @override
  String get notifLiveChannelName => 'Session alerts';

  @override
  String get notifLiveErrorBody =>
      'The task stopped with an error, tap to see what happened';

  @override
  String get notifLiveInterruptedBody =>
      'The run was interrupted, tap to view details';

  @override
  String get notifLiveQuestionBody => 'A question is waiting for your reply';

  @override
  String get notifLiveTurnDoneBody =>
      'This round is complete, tap to see the reply';

  @override
  String get notifLoadFailed => 'Couldn\'t load notifications';

  @override
  String get notifMarkAllRead => 'Mark all as read';

  @override
  String get notifPendingApprovalBody =>
      'An action is waiting for your confirmation';

  @override
  String get notifPendingQuestionBody => 'A question is waiting for your reply';

  @override
  String get notifRunningBody =>
      'Working on it, will let you know when it\'s done';

  @override
  String get notifSwipeDismissLabel => 'Dismiss';

  @override
  String get onbAcceptInvite => 'Accept invite';

  @override
  String get onbAddressHint => 'Computer address, e.g. 192.168.1.8:18800';

  @override
  String get onbBootPrefillHint =>
      'Setup code recognized. Enter account and password to sign in.';

  @override
  String get onbConnect => 'Connect';

  @override
  String get onbConnectFailed =>
      'Can\'t connect right now. Check your network and try again.';

  @override
  String get onbConnectTitle => 'Connect to your computer';

  @override
  String get onbConnecting => 'Connecting…';

  @override
  String get onbDefaultComputerName => 'My computer';

  @override
  String get onbDirectKeyHint => 'Access key';

  @override
  String get onbInvitePrefillHint =>
      'Invite code recognized. Set account and password to join.';

  @override
  String get onbInviteReceived => 'You\'ve got an invite';

  @override
  String get onbKeyHint => 'Connection key (optional)';

  @override
  String get onbLoginConnectSubmit => 'Log in and connect';

  @override
  String get onbMethodHintManual =>
      'Enter an address; the rest fills in automatically';

  @override
  String get onbMethodHintPaste => 'Copy the link and tap to paste';

  @override
  String get onbMethodHintScan =>
      'Point at the QR code on your computer screen';

  @override
  String get onbMethodManualSubtitle => 'Enter an address to autocomplete';

  @override
  String get onbMethodManualTitle => 'Enter manually';

  @override
  String get onbMethodPasteSubtitle => 'Paste an invite or connection link';

  @override
  String get onbMethodPasteTitle => 'Paste link';

  @override
  String get onbMethodScanSubtitle => 'Scan the QR code on your computer';

  @override
  String get onbMethodScanTitle => 'Scan QR code';

  @override
  String get onbMethodsTitle => 'How do you want to connect?';

  @override
  String get onbMoreLabel => 'More';

  @override
  String get onbMoreTooltip => 'More options';

  @override
  String get onbNicknameHint => 'Nickname (optional)';

  @override
  String get onbPasteBoxLabel => 'Paste a link or invite code';

  @override
  String get onbPasteInviteTooltip => 'Paste invite link';

  @override
  String get onbPreviewBadge => 'Preview';

  @override
  String get onbPreviewChecking => 'Checking…';

  @override
  String get onbPreviewOffline => 'Unreachable';

  @override
  String get onbPreviewUnverified => 'Not checked';

  @override
  String get onbScanButton => 'Scan';

  @override
  String get onbSegmentPaste => 'Paste invite';

  @override
  String get onbSegmentScan => 'Scan';

  @override
  String get onbSkip => 'Skip';

  @override
  String get onbStart => 'Start';

  @override
  String get onbSubtitle => 'Connect to your computer anytime';

  @override
  String get onbTitle => 'Ideas, continued';

  @override
  String get onbUnrecognizedInput => 'Couldn\'t recognize this input';

  @override
  String get permAccessDenied => 'Blocked';

  @override
  String get permAccessDeniedSub =>
      'Cannot use projects or sessions on this computer';

  @override
  String get permAccessInherit => 'Follow defaults & project rules';

  @override
  String get permAccessReadOnly => 'Read-only on this computer';

  @override
  String get permAccessReadOnlySub =>
      'Can view only, even with project edit rights';

  @override
  String get permChooseRole => 'Choose permission role';

  @override
  String get permCollapseProjects => 'Hide project access';

  @override
  String permConclusionLine(String outcome, String source) {
    return 'You now: $outcome · $source';
  }

  @override
  String get permConclusionUnknown =>
      'Your role info is incomplete; the rules are below';

  @override
  String get permExpandProjects => 'Project access';

  @override
  String get permFollowInstanceDefault => 'Follow computer default';

  @override
  String get permGroupClearRole => 'None';

  @override
  String get permGroupCreate => 'New group';

  @override
  String permGroupDeleteConfirm(String name) {
    return 'Delete \"$name\"? All of its project grants will also be removed.';
  }

  @override
  String get permGroupDescLabel => 'Note (optional)';

  @override
  String get permGroupDuplicate => 'Group name already exists';

  @override
  String get permGroupEditTitle => 'Edit group';

  @override
  String get permGroupManageMembers => 'Members';

  @override
  String permGroupMembersLabel(int count) {
    return '$count members';
  }

  @override
  String get permGroupMergeNote =>
      'Highest of personal and group role applies; groups grant read or write only';

  @override
  String get permGroupNameLabel => 'Group name';

  @override
  String get permGroupNotFound => 'This group has already been deleted';

  @override
  String get permGroupProjectGrants => 'Project access';

  @override
  String get permGroupUserInvalid =>
      'Some selected users no longer exist; nothing saved';

  @override
  String get permGroupsEmpty => 'No groups yet. Create one above.';

  @override
  String get permInstancePolicyLabel => 'Default member access';

  @override
  String get permInstancePolicySub =>
      'Applies to projects without member settings';

  @override
  String get permLastAdminBlocked => 'Cannot demote or disable the last admin';

  @override
  String get permLastOwnerBlocked => 'At least one project owner must remain';

  @override
  String get permLoadFailed => 'Could not load permissions';

  @override
  String permMemberCountUnit(int count) {
    return '$count project grants';
  }

  @override
  String get permOutcomeAdminFull => 'Full access as admin';

  @override
  String get permOutcomeManageOnly => 'Can manage access, cannot post';

  @override
  String get permOutcomeNoAccess => 'No access';

  @override
  String get permOutcomeReadOnly => 'Read only';

  @override
  String get permOutcomeReadWrite => 'Read and write';

  @override
  String get permOverviewCurrentAdmin => 'Current: Admin';

  @override
  String get permOverviewCurrentMember => 'Current: Member';

  @override
  String get permOverviewInstanceDesc =>
      'Admins have full access to every project, session and member. Regular members follow the project and session rules below.';

  @override
  String get permOverviewInstanceTitle => 'Instance (computer)';

  @override
  String permOverviewProjectCurrent(String role) {
    return 'Current: $role';
  }

  @override
  String get permOverviewProjectDesc =>
      'Viewers can only read; editors can read and write; owners can manage members and the permission list. If you have not joined a project you usually cannot access it until invited or claimed by an admin (admins can open it by default).';

  @override
  String get permOverviewProjectTitle => 'Project permissions';

  @override
  String get permOverviewRoleEditor => 'Editor';

  @override
  String get permOverviewRoleNone => 'Not joined';

  @override
  String get permOverviewRoleOwner => 'Owner';

  @override
  String get permOverviewRoleViewer => 'Viewer';

  @override
  String get permOverviewSessionDesc =>
      'Inherits project permissions by default. When set to selected members, the session list takes priority: anyone not on the list cannot read or write session content, and the project owner keeps management access only.';

  @override
  String permOverviewSessionInList(String role) {
    return 'My role: $role';
  }

  @override
  String get permOverviewSessionInherited => 'Current: inherits project';

  @override
  String get permOverviewSessionMembers => 'Current: selected members';

  @override
  String get permOverviewSessionNotInList => 'Not on the list';

  @override
  String get permOverviewSessionTitle => 'Session permissions';

  @override
  String get permPolicyAdminOnly => 'Admins only';

  @override
  String get permPolicyAdminOnlySub => 'Members cannot access by default';

  @override
  String get permPolicyOpen => 'Members read & write';

  @override
  String get permPolicyOpenSub =>
      'Members can read & write (no member management)';

  @override
  String get permPolicyViewer => 'Members read-only';

  @override
  String get permPolicyViewerSub => 'Members can view by default';

  @override
  String get permProjectRoleEditor => 'Editor';

  @override
  String get permProjectRoleNone => 'Not a member';

  @override
  String get permProjectRoleOwner => 'Owner';

  @override
  String get permProjectRoleViewer => 'Viewer';

  @override
  String get permProjectRolesLabel => 'Project roles';

  @override
  String get permRemoveRole => 'Remove personal role';

  @override
  String get permRoleAdmin => 'Admin';

  @override
  String get permRoleMember => 'Member';

  @override
  String get permSaveChanges => 'Save changes';

  @override
  String get permSavedToast => 'Permission rules saved and effective now';

  @override
  String get permSheetTitle => 'Permission rules';

  @override
  String get permSourceInstanceAdmin => 'From instance admin';

  @override
  String get permSourceNotJoined => 'Not joined to project';

  @override
  String get permSourceProjectRole => 'From project role';

  @override
  String get permSourceSessionMembers => 'From session member list';

  @override
  String get permSourceSessionRestricted => 'Restricted by session member list';

  @override
  String get permStatusTagBlocked => 'Blocked';

  @override
  String get permStatusTagCustomDefault => 'Custom default';

  @override
  String get permStatusTagReadOnly => 'Read-only';

  @override
  String get permSystemRoleAdminNote => 'Admins always have full access';

  @override
  String get permSystemRoleLabel => 'System role';

  @override
  String get permTabDefault => 'Default rule';

  @override
  String get permTabGroups => 'Groups';

  @override
  String get permTabMembers => 'Members';

  @override
  String get permUserAccessLabel => 'Personal access rule';

  @override
  String get permUserDefaultLabel => 'Personal default access';

  @override
  String get permissionManageTitle => 'Permissions';

  @override
  String get permissionRulesTitle => 'Permission rules';

  @override
  String get pickerErrorHint => 'Try again, or enter the folder path manually';

  @override
  String get prevCloseTab => 'Close tab';

  @override
  String get prevCollapseLine => 'Collapse line';

  @override
  String get prevConversionConverting => 'Converting preview…';

  @override
  String prevConversionEngine(String engine) {
    return 'Conversion engine: $engine';
  }

  @override
  String get prevConversionFailed => 'Document conversion failed';

  @override
  String get prevConversionQueued => 'Queued, preparing conversion…';

  @override
  String get prevCopiedAll => 'Copied all content';

  @override
  String get prevCopy => 'Copy';

  @override
  String get prevDataImageNotLoaded =>
      'Inline data image not loaded automatically';

  @override
  String prevDocumentLink(String url) {
    return 'Link in document: $url';
  }

  @override
  String get prevDownload => 'Download';

  @override
  String get prevDownloadOriginal => 'Download original';

  @override
  String prevDownloaded(String size) {
    return 'Downloaded $size';
  }

  @override
  String get prevDownloading => 'Downloading…';

  @override
  String get prevEmptyFile => 'Empty file (0 B)';

  @override
  String get prevErrorCrossOrigin =>
      'Preview resource is not from the connected device; blocked';

  @override
  String get prevErrorForbidden =>
      'You don\'t have permission to preview this file or its path isn\'t allowed';

  @override
  String get prevErrorImageUnsupported =>
      'This image can\'t be previewed online yet';

  @override
  String prevErrorInvalidBaseUrl(String url) {
    return 'Invalid preview service address: $url';
  }

  @override
  String get prevErrorInvalidManifestFormat =>
      'Invalid preview manifest response format';

  @override
  String prevErrorLoadFailedCode(String code) {
    return 'Couldn\'t load preview ($code)';
  }

  @override
  String prevErrorLoadFileFailed(String status) {
    return 'Couldn\'t load file ($status)';
  }

  @override
  String prevErrorLoadFileHttp(String status) {
    return 'Couldn\'t load file (HTTP $status)';
  }

  @override
  String get prevErrorLoadPreview => 'Couldn\'t load preview. Try again.';

  @override
  String get prevErrorMaxSize => 'Reached the maximum preview size (20 MB)';

  @override
  String get prevErrorMissingImage =>
      'Preview manifest didn\'t provide an image resource';

  @override
  String get prevErrorMissingText =>
      'Preview manifest is missing the text resource';

  @override
  String get prevErrorNetwork =>
      'Network connection failed. Check your connection and try again.';

  @override
  String get prevErrorNetworkRequestFailed => 'Network request failed';

  @override
  String get prevErrorNoDownloadResource =>
      'This file has no download available';

  @override
  String prevErrorNonHttpResource(String url) {
    return 'Refused to load non-http(s) preview resource: $url';
  }

  @override
  String get prevErrorNotFound => 'The file doesn\'t exist or has been moved';

  @override
  String get prevErrorNothingToDownload => 'Nothing to download right now';

  @override
  String prevErrorParseResourceUrl(String url) {
    return 'Couldn\'t parse preview resource address: $url';
  }

  @override
  String get prevErrorRangeInvalid => 'Invalid file range requested';

  @override
  String get prevErrorResourceUrlEmpty => 'Preview resource address is empty';

  @override
  String get prevErrorTicketExpired =>
      'Preview link expired or is invalid. Try again.';

  @override
  String get prevErrorTicketInvalid => 'Preview ticket is expired or invalid';

  @override
  String get prevErrorUnsafeUrl => 'Unsafe preview resource address blocked';

  @override
  String get prevExpandLine => 'Expand line';

  @override
  String prevExternalImageNotLoaded(String url) {
    return 'External image not loaded automatically: $url';
  }

  @override
  String get prevFilePreview => 'File preview';

  @override
  String prevFileTooLargeLoaded(String size) {
    return 'File too large — loaded $size';
  }

  @override
  String prevFileTooLargeTruncated(String size) {
    return 'File too large — showing the first $size (truncated)';
  }

  @override
  String get prevHighlightOff => 'Highlight off';

  @override
  String get prevHighlightOn => 'Highlight on';

  @override
  String get prevIgnoredUnsafeLink => 'Ignored unsafe link';

  @override
  String get prevImageDecodeFailed => 'Couldn\'t decode image data';

  @override
  String get prevImageLoadFailed => 'Couldn\'t load image';

  @override
  String get prevJump => 'Go';

  @override
  String get prevLineNumberHint => 'Line';

  @override
  String get prevLoadMore => 'Load more';

  @override
  String prevLoadMoreError(String error) {
    return 'Couldn\'t load the rest: $error';
  }

  @override
  String prevLoadedOfTotal(String loaded, String total) {
    return 'Loaded $loaded / $total';
  }

  @override
  String prevLoadedSize(String size) {
    return 'Loaded $size';
  }

  @override
  String get prevLoadingImage => 'Loading image…';

  @override
  String get prevLoadingMarkdown => 'Loading Markdown…';

  @override
  String get prevLoadingPreview => 'Loading preview…';

  @override
  String get prevLoadingSource => 'Loading source…';

  @override
  String get prevLongLineExpanded => 'Long line expanded';

  @override
  String get prevLongLineExpandedTruncated =>
      'Long line expanded (first 50000 chars only)';

  @override
  String get prevLongLineTruncated =>
      'Line is too long, truncated — tap to expand';

  @override
  String get prevModeRendered => 'Rendered';

  @override
  String get prevModeSource => 'Source';

  @override
  String get prevNextImage => 'Next';

  @override
  String get prevNoDownloadable => 'Nothing available to download';

  @override
  String get prevNoFileOpen => 'No file open';

  @override
  String get prevOpenInBrowser => 'Open in browser';

  @override
  String get prevOpenInOtherApp => 'Open in another app';

  @override
  String prevOpenLinkExternally(String url) {
    return 'Opening link externally: $url';
  }

  @override
  String prevPluginMissing(String renderer) {
    return 'Preview plugin not installed ($renderer)';
  }

  @override
  String get prevPreviousImage => 'Previous';

  @override
  String get prevReadyInOtherApp => 'Ready to open in another app';

  @override
  String get prevRefresh => 'Refresh';

  @override
  String get prevRefreshStatus => 'Refresh status';

  @override
  String prevRelativeImageFailed(String path) {
    return 'Couldn\'t load relative image: $path';
  }

  @override
  String get prevUnsupportedOnline =>
      'This file type can\'t be previewed online yet';

  @override
  String get prevUntitledFile => 'Untitled file';

  @override
  String get prevWrapOff => 'Wrap off';

  @override
  String get prevWrapOn => 'Wrap on';

  @override
  String get projAdd => 'Add';

  @override
  String get projAddFolder => 'Add folder';

  @override
  String get projAddMember => 'Add member';

  @override
  String get projAddMemberUserIdRequired => 'Enter a user ID or username';

  @override
  String projAdditionalFolders(int count) {
    return '+$count folders';
  }

  @override
  String get projApprove => 'Approve';

  @override
  String get projArchived => 'Archived';

  @override
  String get projAuthRequiredBody =>
      'Your sign-in expired or you\'re not signed in. Sign in to view projects.';

  @override
  String get projAuthRequiredTitle => 'Sign in to this computer first';

  @override
  String get projBackToStart => 'Back to starting folder';

  @override
  String get projChooseDefaultDir => 'Select a default folder';

  @override
  String get projChooseFolder => 'Choose folder';

  @override
  String get projComposeHostPickerTitle => 'Choose computer';

  @override
  String projCreateFolderFailed(String error) {
    return 'Failed to create folder: $error';
  }

  @override
  String get projDefaultDirNotice =>
      'Changing the default folder only affects new sessions; existing sessions keep their working directory';

  @override
  String get projDefaultDirectory => 'Default directory';

  @override
  String get projDefaultFolder => 'Default folder';

  @override
  String get projDirAlreadyAdded => 'This folder is already in the list';

  @override
  String get projDiscardChanges => 'Discard changes';

  @override
  String get projEditProject => 'Edit project';

  @override
  String get projEmpty => 'No projects yet';

  @override
  String get projErrorDuplicateDir => 'Duplicate directory';

  @override
  String get projErrorLastOwner => 'At least one project owner is required';

  @override
  String get projErrorPathForbidden => 'Directory is outside the allowed range';

  @override
  String projErrorRequestFailed(int code) {
    return 'Request failed ($code)';
  }

  @override
  String get projFolderEmpty => 'This folder is empty';

  @override
  String get projFolderForbidden =>
      'This folder is outside the accessible range';

  @override
  String get projFolderNameDots => 'Folder name cannot contain ..';

  @override
  String get projFolderNameEmpty => 'Folder name cannot be empty';

  @override
  String get projFolderNameHint => 'Folder name';

  @override
  String get projFolderNameInvalid => 'Invalid folder name';

  @override
  String get projFolderNameSlash => 'Folder name cannot contain / or \\';

  @override
  String get projFolderNotFound => 'Folder not found';

  @override
  String get projForbiddenMessage =>
      'This account doesn\'t have permission to view projects. Ask the computer\'s admin to invite you.';

  @override
  String get projGo => 'Go';

  @override
  String get projGoLogin => 'Sign in';

  @override
  String get projGroupForbidden => 'No access';

  @override
  String get projGroupLoadFailed => 'Couldn\'t load';

  @override
  String get projGroupNeedsLogin => 'Sign-in required';

  @override
  String get projHasDraft => 'Project has drafts';

  @override
  String get projHideArchived => 'Hide archived';

  @override
  String get projInvalidBrowseResponse => 'Invalid directory browse response';

  @override
  String get projInvalidCreateResponse => 'Invalid create project response';

  @override
  String get projInvalidHomeResponse => 'Invalid home directory response';

  @override
  String get projInvalidJoinRequestResponse => 'Invalid join request response';

  @override
  String get projInvalidPrimaryDirResponse =>
      'Invalid set primary directory response';

  @override
  String get projInvalidUpdateResponse => 'Invalid update project response';

  @override
  String get projJoinRequestsNoPermission =>
      'Only project owners can view join requests';

  @override
  String get projKeepEditing => 'Keep editing';

  @override
  String get projLoadFailedRetry => 'Load failed · Tap to retry';

  @override
  String projLoadFailedRetryDetail(String error) {
    return 'Load failed · Tap to retry ($error)';
  }

  @override
  String get projLoadFolderFailed => 'Failed to load folders';

  @override
  String get projManualPath => 'Enter path manually';

  @override
  String get projManualPathHint => 'Enter full path';

  @override
  String get projMemberAdded => 'Member added';

  @override
  String get projMembersSaved => 'Changes saved';

  @override
  String get projMembersTitle => 'Members';

  @override
  String get projMenuClaim => 'Claim project';

  @override
  String get projMenuEdit => 'Edit';

  @override
  String get projMenuJoinRequests => 'Join requests';

  @override
  String get projMenuMembers => 'Members';

  @override
  String get projMenuRequestJoin => 'Request to join';

  @override
  String get projMenuRestore => 'Restore';

  @override
  String get projMenuTooltip => 'Project menu';

  @override
  String get projMenuViewMembers => 'View members';

  @override
  String get projMenuViewSessions => 'All sessions';

  @override
  String get projNameHint => 'Leave blank to use the folder name';

  @override
  String get projNameLabel => 'Project name (optional)';

  @override
  String get projNewFolder => 'New folder';

  @override
  String get projNewProject => 'New project';

  @override
  String get projNoFolderSelected => 'No folder selected';

  @override
  String get projNoFolders => 'No folders';

  @override
  String get projNoJoinRequests => 'No pending join requests';

  @override
  String get projNoMatch => 'No matching projects';

  @override
  String get projNoMembers => 'No project members yet';

  @override
  String get projNoOtherFolders => 'No other folders';

  @override
  String projOtherFolders(int count) {
    return 'Other folders ($count)';
  }

  @override
  String projPendingRemove(String name) {
    return 'Pending removal: $name';
  }

  @override
  String get projProcessing => 'Processing…';

  @override
  String projProjectMembersTitle(String name) {
    return '$name · Members';
  }

  @override
  String get projRecheck => 'Check again';

  @override
  String projRefreshFailed(String error) {
    return 'Refresh failed: $error';
  }

  @override
  String get projReject => 'Reject';

  @override
  String get projReload => 'Reload';

  @override
  String get projRemoveFolder => 'Remove folder';

  @override
  String get projRemoveMember => 'Remove member';

  @override
  String get projRequestApproved => 'Join request approved';

  @override
  String get projRequestRejected => 'Join request rejected';

  @override
  String get projRoleAdmin => 'Admin';

  @override
  String get projRoleEditor => 'Editor';

  @override
  String get projRoleLabel => 'Role';

  @override
  String get projRoleMember => 'Member';

  @override
  String get projRoleNone => 'Not joined';

  @override
  String get projRoleOwner => 'Owner';

  @override
  String get projRoleViewer => 'Viewer';

  @override
  String projSaveChanges(int count) {
    return 'Save $count changes';
  }

  @override
  String get projSearchHint => 'Search project names or folders';

  @override
  String get projSelectCurrentFolder => 'Select this folder';

  @override
  String projSessionCount(int count) {
    return '$count sessions';
  }

  @override
  String get projSetDefault => 'Make default';

  @override
  String projSnackArchiveFailed(String error) {
    return 'Archive failed: $error';
  }

  @override
  String get projSnackArchived => 'Project archived';

  @override
  String projSnackClaimFailed(String error) {
    return 'Claim failed: $error';
  }

  @override
  String get projSnackClaimed => 'Project claimed';

  @override
  String projSnackJoinFailed(String error) {
    return 'Request failed: $error';
  }

  @override
  String get projSnackJoinRequested => 'Join request submitted';

  @override
  String projSnackRestoreFailed(String error) {
    return 'Restore failed: $error';
  }

  @override
  String get projSnackRestored => 'Project restored';

  @override
  String get projUndo => 'Undo';

  @override
  String get projUnsavedBody =>
      'Your member changes will be lost if you leave.';

  @override
  String get projUnsavedTitle => 'Unsaved changes';

  @override
  String get projUntitled => 'Untitled project';

  @override
  String get projUserIdLabel => 'User ID / Username';

  @override
  String get providerAddAction => 'Add provider';

  @override
  String get providerAddModel => 'Add model';

  @override
  String get providerAddTitle => 'Add provider';

  @override
  String get providerAddedToast => 'Added';

  @override
  String get providerAdminLockTag => 'Admin only';

  @override
  String get providerAdminOnlyHint =>
      'Only the Gateway admin of this computer can manage this';

  @override
  String get providerAdvancedTitle => 'Model settings';

  @override
  String get providerApiKeySetPlaceholder => 'Set — enter to replace';

  @override
  String get providerBreadcrumbParent => 'Model providers';

  @override
  String get providerBuiltinTag => 'Built-in';

  @override
  String get providerCapDynamicTools => 'Dynamic tool loading';

  @override
  String get providerCapImageIn => 'Image input';

  @override
  String get providerCapVideoIn => 'Video input';

  @override
  String get providerCapabilitiesLabel => 'Capabilities';

  @override
  String get providerCatalogApplyConfirm =>
      'Replace current model list with catalog models?';

  @override
  String get providerCatalogCardTitle => 'Quick fill from models.dev';

  @override
  String get providerCatalogEmpty => 'No matching providers';

  @override
  String get providerCatalogLoadError =>
      'Failed to load catalog. Check network and retry';

  @override
  String get providerCatalogNeedsUrlTag => 'Base URL needed';

  @override
  String get providerCatalogRejectedTag => 'Unsupported';

  @override
  String get providerCatalogSearchHint => 'Search providers or models';

  @override
  String get providerCatalogSheetTitle => 'Pick provider from models.dev';

  @override
  String get providerColContext => 'Context';

  @override
  String get providerColDisplayName => 'Display name';

  @override
  String get providerColModelId => 'Model ID';

  @override
  String get providerCustomGroup => 'Custom providers';

  @override
  String get providerDefaultModelLabel => 'Default model';

  @override
  String get providerDeleteAction => 'Delete provider';

  @override
  String get providerDeleteConfirmAction => 'Delete';

  @override
  String providerDeleteConfirmBody(int count) {
    return 'This removes the provider and its $count model entries.';
  }

  @override
  String providerDeleteConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get providerDeleteDefaultWarning =>
      'The global default model belongs to this provider. Pick a new default model afterwards.';

  @override
  String get providerEditTitle => 'Edit provider';

  @override
  String get providerEffortAdd => 'Add thinking level';

  @override
  String get providerEffortsLabel => 'Thinking levels';

  @override
  String get providerEmptyCustom => 'No custom providers';

  @override
  String get providerEmptyCustomHint =>
      'Add a provider or import from models.dev';

  @override
  String get providerErrorAlreadyExists =>
      'Provider with this ID already exists';

  @override
  String get providerErrorApiKeyRequired => 'API Key is required';

  @override
  String get providerErrorAuthRequired =>
      'Sign in to the Gateway account on this computer first';

  @override
  String get providerErrorBaseUrlInvalid =>
      'Base URL is invalid or contains an env placeholder';

  @override
  String get providerErrorBaseUrlRequired => 'Base URL is required';

  @override
  String get providerErrorCatalogUnavailable =>
      'models.dev catalog is temporarily unavailable';

  @override
  String get providerErrorConflictBody =>
      'This provider was updated by another admin while you were editing. Reload latest values or overwrite with your current form.';

  @override
  String get providerErrorConflictOverwrite => 'Overwrite anyway';

  @override
  String get providerErrorConflictReload => 'Reload latest';

  @override
  String get providerErrorConflictTitle => 'Changed by another admin';

  @override
  String get providerErrorContextInvalid =>
      'Context size must be a positive integer';

  @override
  String get providerErrorContextRequired => 'Context size is required';

  @override
  String providerErrorGeneric(String msg) {
    return 'Operation failed: $msg';
  }

  @override
  String get providerErrorIdDuplicate =>
      'This ID already exists. Choose another';

  @override
  String get providerErrorIdInvalid =>
      'ID must start with a letter or digit and only use letters, digits, \"-\", \"_\" or spaces';

  @override
  String get providerErrorIdRequired => 'ID is required';

  @override
  String get providerErrorManagedOauth =>
      'Kimi subscription is OAuth-managed; sign in or out instead';

  @override
  String get providerErrorMaxOutputInvalid =>
      'Max output must be a positive integer or empty';

  @override
  String providerErrorModelDuplicate(String model) {
    return 'Duplicate model $model';
  }

  @override
  String get providerErrorModelRequired => 'Model ID is required';

  @override
  String get providerErrorNameRequired => 'Name is required';

  @override
  String get providerErrorNetwork => 'Network unstable. Please try again later';

  @override
  String get providerErrorNotFound =>
      'Provider does not exist or was removed by another admin';

  @override
  String get providerFetchModels => 'Fetch models';

  @override
  String get providerFetchModelsAuth =>
      'Authentication failed. Check the API key';

  @override
  String providerFetchModelsDone(int count) {
    return 'Updated model list ($count added)';
  }

  @override
  String get providerFetchModelsEmpty => 'Endpoint returned no models';

  @override
  String providerFetchModelsHttp(int status) {
    return 'Request failed (HTTP $status)';
  }

  @override
  String get providerFetchModelsNetwork =>
      'Request failed. Check network and Base URL';

  @override
  String get providerFetchModelsNoNew => 'All remote models already added';

  @override
  String get providerFetchModelsNotFound =>
      'Models endpoint not found. Check Base URL';

  @override
  String get providerFetchModelsParse => 'Unrecognized response format';

  @override
  String get providerFetchModelsRequest => 'Could not fetch model list';

  @override
  String get providerFetchModelsTimeout => 'Request timed out. Try again later';

  @override
  String get providerFetchModelsTooLarge => 'Model list response is too large';

  @override
  String get providerFetchModelsUnsupported =>
      'Fetching model list is not supported for Vertex AI';

  @override
  String get providerFieldIdLabel => 'ID';

  @override
  String get providerFieldName => 'Name';

  @override
  String get providerFieldSource => 'Source';

  @override
  String get providerFieldType => 'API protocol';

  @override
  String get providerGlobalDefaultModelLabel => 'Global default model';

  @override
  String get providerGoGatewayLogin => 'Sign in to a Gateway admin account';

  @override
  String get providerImportRegistryTitle => 'Import from api.json';

  @override
  String get providerKeyNotSet => 'Key not set';

  @override
  String get providerKimiSubscriptionName => 'Kimi subscription';

  @override
  String get providerLoginToSeeModels => 'Sign in to view models';

  @override
  String get providerManagedReadonly =>
      'Built-in provider; settings are read-only';

  @override
  String get providerMaxOutputLabel => 'Max output tokens';

  @override
  String providerModelCount(int count) {
    return '$count models';
  }

  @override
  String get providerModelNameHint => 'Optional';

  @override
  String get providerModelsLabel => 'Models';

  @override
  String get providerOauthTag => 'OAuth';

  @override
  String get providerRefreshModelsDone => 'Models refreshed';

  @override
  String providerRefreshModelsFailed(String msg) {
    return 'Failed to refresh models: $msg';
  }

  @override
  String get providerRegistryApiKeyLabel => 'Access key (optional)';

  @override
  String get providerRegistryImportAction => 'Import';

  @override
  String providerRegistryImportedToast(int count) {
    return 'Imported $count providers';
  }

  @override
  String providerRegistryReadonlyHint(String host) {
    return 'Managed by registry $host; read-only';
  }

  @override
  String get providerRegistryUrlLabel => 'api.json URL';

  @override
  String get providerRemoteUpdatedNotice =>
      'Another admin updated this configuration. Latest values are shown.';

  @override
  String get providerRemoveModel => 'Remove model';

  @override
  String get providerSaveAction => 'Save';

  @override
  String providerSavedDefaultPartialError(String msg) {
    return 'Provider saved, but setting default model failed: $msg';
  }

  @override
  String get providerSavedToast => 'Saved';

  @override
  String get providerSourceCatalog => 'From models.dev';

  @override
  String get providerSourceManual => 'Manual';

  @override
  String get providerSourceOtherGroup => 'Other';

  @override
  String get providerSourcePresetGroup => 'Presets';

  @override
  String get providerSourceRegistry => 'api.json source';

  @override
  String get providerStatusConnected => 'Connected';

  @override
  String get providerStatusError => 'Error';

  @override
  String get providerStatusUnconfigured => 'Not configured';

  @override
  String get providersManageEntry => 'Model providers';

  @override
  String get providersOverviewTitle => 'Model providers';

  @override
  String get queueDismissTooltip => 'Dismiss';

  @override
  String get queueEmptySubtitle => 'No messages are queued';

  @override
  String get queueEmptyText => '(No text content)';

  @override
  String get queueEmptyTitle => 'Queue is empty';

  @override
  String get queueErrorNoCommandPort =>
      'Queue controls aren\'t configured, so the order can\'t change';

  @override
  String get queueErrorReloadFailed =>
      'Couldn\'t refresh the queue. Try again later.';

  @override
  String get queueErrorReorderFailed =>
      'Couldn\'t reorder queue. Check your connection and try again.';

  @override
  String queueErrorReorderFailedWithReason(String message) {
    return 'Couldn\'t reorder queue: $message';
  }

  @override
  String get queueErrorReorderNotApplied =>
      'Queue order change didn\'t take effect';

  @override
  String queueErrorReorderNotAppliedWithReason(String reason) {
    return 'Queue order change didn\'t take effect ($reason)';
  }

  @override
  String get queueErrorSteerFailed => 'Couldn\'t steer. Try again later.';

  @override
  String get queueErrorSteerUnavailable => 'Can\'t steer right now';

  @override
  String get queueErrorWithdrawFailed => 'Couldn\'t withdraw. Try again.';

  @override
  String queueErrorWithdrawSomeFailed(int count) {
    return '$count messages couldn\'t be withdrawn. Try again.';
  }

  @override
  String queueErrorWithdrawSomeFailedOne(int count) {
    return '$count message couldn\'t be withdrawn. Try again.';
  }

  @override
  String get queueMoveDown => 'Move down';

  @override
  String get queueMoveToBottom => 'Move to bottom';

  @override
  String get queueMoveToTop => 'Move to top';

  @override
  String get queueMoveUp => 'Move up';

  @override
  String get queueNoticeAlreadyStartedOrEnded =>
      'That message already started or ended';

  @override
  String get queueNoticeReorderMerged =>
      'Merged new messages and updated the order';

  @override
  String get queueNoticeReorderPromptGone =>
      'Some messages started or left the queue; order refreshed';

  @override
  String get queueNoticeReorderStaleRev =>
      'Someone else updated the queue; latest order loaded';

  @override
  String get queueNoticeWithdrawn => 'Queued message withdrawn';

  @override
  String get queueNoticeWithdrawnAll => 'All queued messages withdrawn';

  @override
  String get queueRefresh => 'Refresh queue';

  @override
  String queueStaleTooltip(int minutes) {
    return 'Queued for over $minutes min';
  }

  @override
  String get queueSteer => 'Steer';

  @override
  String get queueSteerChecking => 'Checking steer…';

  @override
  String get queueSteerRefused => 'Steer declined · Back in queue';

  @override
  String get queueSteering => 'Steering…';

  @override
  String queueTitle(int count) {
    return 'Message queue ($count)';
  }

  @override
  String queueWaitHours(int hours) {
    return '$hours h';
  }

  @override
  String queueWaitHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String queueWaitMinutes(int count) {
    return '$count min';
  }

  @override
  String get queueWaitUnderMinute => 'under 1 min';

  @override
  String queueWaiting(String duration) {
    return 'Waiting $duration';
  }

  @override
  String get queueWithdraw => 'Withdraw';

  @override
  String get queueWithdrawAll => 'Withdraw all';

  @override
  String queueWithdrawAllBody(int count) {
    return 'This withdraws all $count queued messages one by one. The running turn won\'t stop.';
  }

  @override
  String get queueWithdrawAllConfirm => 'Withdraw all';

  @override
  String get queueWithdrawAllTitle => 'Withdraw all queued messages?';

  @override
  String get queueWithdrawBody =>
      'It won\'t be executed. You can edit and send it again.';

  @override
  String get queueWithdrawTitle => 'Withdraw this queued message?';

  @override
  String routeActionFailed(String error) {
    return 'Action failed: $error';
  }

  @override
  String get routeAddHostFirst => 'Add a device first';

  @override
  String get routeCreateSideChatFailed =>
      'Failed to start a side chat. Please try again later';

  @override
  String routeCreateSideChatFailedWithError(String error) {
    return 'Failed to start a side chat: $error';
  }

  @override
  String get routeDefaultHostName => 'My computer';

  @override
  String routeDeleteFailed(String error) {
    return 'Delete failed: $error';
  }

  @override
  String get routeDeleteSessionBody => 'This can\'t be undone.';

  @override
  String get routeDeleteSessionTitle => 'Delete session?';

  @override
  String routeForkFailed(String error) {
    return 'Fork failed: $error';
  }

  @override
  String get routeForkStarted => 'Fork started. Check the new session shortly';

  @override
  String get routeForkSubmitted => 'Fork submitted';

  @override
  String routeGoalActionFailed(String error) {
    return 'Failed to update goal: $error';
  }

  @override
  String get routeGoalEmpty => 'Describe the goal first';

  @override
  String get routeHostNoAddress => 'This device has no connection address yet';

  @override
  String get routeInvalidLink => 'This link is invalid or damaged';

  @override
  String get routeLoadFailedRetry => 'Failed to load. Please try again later';

  @override
  String get routeLocalAdminTitle => 'Local admin';

  @override
  String get routeMainConversationTitle => 'Chat';

  @override
  String get routeMissingDraftId => 'Missing draft ID, cannot create session';

  @override
  String get routeMissingDraftInfo =>
      'Draft info is missing. Go back and try again';

  @override
  String get routeNetworkUnstable =>
      'Network is unstable. Please try again later';

  @override
  String get routeNewSessionTitle => 'New session';

  @override
  String get routeNothingToUndo => 'Nothing to undo';

  @override
  String get routeOpenPreview => 'Open preview';

  @override
  String get routePageClosed => 'Page is closed';

  @override
  String routePermissionModeFailed(String error) {
    return 'Failed to change permission mode: $error';
  }

  @override
  String get routePinned => 'Pinned';

  @override
  String get routePreviewPathHint => 'Enter a file path, e.g. src/main.dart';

  @override
  String routeRenameFailed(String error) {
    return 'Rename failed: $error';
  }

  @override
  String get routeRenameSessionTitle => 'Rename session';

  @override
  String get routeRenamed => 'Renamed';

  @override
  String get routeRequestFailed => 'Request failed';

  @override
  String get routeRequestFailedRetry =>
      'Request failed. Please try again later';

  @override
  String routeRequestFailedWithCode(int code) {
    return 'Request failed ($code)';
  }

  @override
  String get routeSelfName => 'Me';

  @override
  String get routeSendFirstBeforeCreate =>
      'Send a message first to create a session';

  @override
  String get routeSendFirstMessage =>
      'Send your first message to create a session';

  @override
  String get routeSessionArchived => 'Session archived';

  @override
  String get routeSessionDeleted => 'Session deleted';

  @override
  String get routeSessionNameHint => 'Session name';

  @override
  String get routeSessionRestored => 'Session restored';

  @override
  String get routeSessionTitle => 'Session';

  @override
  String routeSideChatTitle(int count) {
    return 'Side chat $count';
  }

  @override
  String get routeToolMembers => 'Members';

  @override
  String get routeToolPreview => 'Preview file';

  @override
  String get routeToolQueue => 'Message queue';

  @override
  String get routeToolSubtasks => 'Subtasks';

  @override
  String routeUndoFailed(String error) {
    return 'Undo failed: $error';
  }

  @override
  String get routeUnknownHostLink =>
      'This link points to a device that hasn\'t been added yet';

  @override
  String get routeUnpinned => 'Unpinned';

  @override
  String get routeUnsupportedCommand => 'Command not supported yet';

  @override
  String routeUpdateModelFailed(String error) {
    return 'Failed to update model: $error';
  }

  @override
  String get scopeDefaultValue => 'Using default settings';

  @override
  String get scopeFollowParent => 'Follow parent';

  @override
  String get scopeHasCustom => 'Customized at this level';

  @override
  String scopeInheritedFrom(String source) {
    return 'Inherited from: $source';
  }

  @override
  String get scopeLabelGlobal => 'Global';

  @override
  String get scopeLabelHost => 'Computer';

  @override
  String get scopeLabelProject => 'Project';

  @override
  String get scopeLabelSession => 'Chat';

  @override
  String get sessAclAdd => 'Add';

  @override
  String get sessAclAddMember => 'Add member';

  @override
  String get sessAclCannotAddMember => 'Cannot add this member';

  @override
  String get sessAclDirty => 'Unsaved changes';

  @override
  String get sessAclDiscard => 'Discard changes';

  @override
  String get sessAclErrorTitle => 'Couldn\'t load permission settings';

  @override
  String get sessAclInheritedHint =>
      'Currently following project permissions; members are determined by the project';

  @override
  String get sessAclInheritedSubtitle =>
      'Inherit members and roles from the project';

  @override
  String get sessAclInheritedTitle => 'Follow project permissions';

  @override
  String get sessAclInvalidResponse => 'Invalid session permissions response';

  @override
  String get sessAclLoadForbidden =>
      'You don\'t have permission to view session permissions (requires session owner or project owner)';

  @override
  String get sessAclLoadingHint => 'Loading session permissions…';

  @override
  String get sessAclLocked =>
      'Session permissions are currently locked by another operation. Try again later';

  @override
  String sessAclLockedBy(String holder) {
    return 'Session permissions are currently locked by $holder. Try again later';
  }

  @override
  String get sessAclMemberExists => 'This member is already in the list';

  @override
  String get sessAclMembersEmpty =>
      'No specific members yet. Only added members and admins can access this session';

  @override
  String get sessAclMembersHeading => 'Session members';

  @override
  String get sessAclMembersSubtitle =>
      'Only added members and admins can access this session';

  @override
  String get sessAclMembersTitle => 'Specific members';

  @override
  String get sessAclOwner => 'Session owner';

  @override
  String get sessAclReadOnlyHint =>
      'Only the session owner or project admin can change session permissions';

  @override
  String get sessAclRemoveMember => 'Remove member';

  @override
  String sessAclRequestFailed(int code) {
    return 'Request failed ($code)';
  }

  @override
  String get sessAclRequestFailedPlain => 'Request failed';

  @override
  String get sessAclRoleEditor => 'Editor (can send messages)';

  @override
  String get sessAclRoleEditorShort => 'Editor';

  @override
  String get sessAclRoleViewer => 'Viewer (read-only)';

  @override
  String get sessAclRoleViewerShort => 'Viewer';

  @override
  String get sessAclSave => 'Save permissions';

  @override
  String get sessAclSaveForbidden =>
      'You don\'t have permission to change session permissions (requires session owner or project owner)';

  @override
  String get sessAclSaved => 'Permissions saved';

  @override
  String get sessAclSaving => 'Saving...';

  @override
  String get sessAclSearchHint => 'Search usernames or enter a user ID';

  @override
  String get sessAclSearching => 'Searching…';

  @override
  String get sessAclStalePayload =>
      'The request content has changed. Please save again';

  @override
  String get sessAclTitle => 'Session permissions';

  @override
  String get sessAclUserIdHint => 'Enter a user ID';

  @override
  String get sessAclUserIdRequired => 'Enter a user ID';

  @override
  String get sessAclVisibilityTitle => 'Access';

  @override
  String sessArchiveFailed(String error) {
    return 'Archive failed: $error';
  }

  @override
  String get sessArchived => 'Archived';

  @override
  String get sessCloseSearch => 'Close search';

  @override
  String sessDeleteFailed(String error) {
    return 'Delete failed: $error';
  }

  @override
  String sessDeleteMessage(String title) {
    return 'This removes the session record (files on disk are not deleted automatically). Delete session $title?';
  }

  @override
  String get sessDeleteTitle => 'Delete session?';

  @override
  String get sessDeleted => 'Session deleted';

  @override
  String get sessEmpty =>
      'No sessions yet. Tap + at the top right to start a new one';

  @override
  String sessErrorRequestFailed(int code) {
    return 'Request failed ($code)';
  }

  @override
  String get sessFilterAll => 'All';

  @override
  String get sessFilterDraft => 'Draft';

  @override
  String get sessFilterRunning => 'Running';

  @override
  String get sessForkAfterSubtitle =>
      'Keep the complete history through the selected turn (including its reply), with an empty input box.';

  @override
  String get sessForkAfterTitle =>
      'Keep up to this turn (then continue elsewhere)';

  @override
  String get sessForkCloneOnlyHint =>
      'From here you can only clone the session. To fork by turn, choose a specific turn inside the session.';

  @override
  String get sessForkCloneSubtitle =>
      'Copy the current progress in full; in-progress steps are marked stopped and will not re-run.';

  @override
  String get sessForkCloneTitle => 'Clone current progress as a new session';

  @override
  String get sessForkConfirm => 'Fork';

  @override
  String get sessForkEditSubtitle =>
      'Remove the old Q&A for that turn and put the original question back in the new session\'s input box for editing.';

  @override
  String get sessForkEditTitle =>
      'Edit this question and ask again (Recommended)';

  @override
  String sessForkFailed(String error) {
    return 'Fork failed: $error';
  }

  @override
  String get sessForkNeedTurn =>
      'Select a specific turn in the session to fork';

  @override
  String get sessForkTitleField => 'New session title (optional)';

  @override
  String get sessLoadFailedRetry => 'Load failed · Tap to retry';

  @override
  String get sessLoadMore => 'Load more';

  @override
  String get sessNewSession => 'New session';

  @override
  String get sessNoMatch => 'No matching sessions';

  @override
  String get sessOptionsUnpin => 'Unpin';

  @override
  String get sessPageTitle => 'Sessions';

  @override
  String sessPinFailed(String error) {
    return 'Failed to pin: $error';
  }

  @override
  String sessRefreshFailed(String error) {
    return 'Refresh failed: $error';
  }

  @override
  String sessRenameFailed(String error) {
    return 'Rename failed: $error';
  }

  @override
  String get sessRenameHint => 'Enter session title';

  @override
  String sessRestoreFailed(String error) {
    return 'Restore failed: $error';
  }

  @override
  String get sessRestored => 'Restored';

  @override
  String get sessRowDraftPrefix => '[Draft]';

  @override
  String get sessRowOptionsTooltip => 'Options';

  @override
  String get sessRowOtherMember => 'Another member';

  @override
  String get sessRowRestore => 'Restore';

  @override
  String sessRowTypingDrafting(String name) {
    return '$name is drafting…';
  }

  @override
  String get sessSearchHint => 'Search session titles or drafts';

  @override
  String get sessSearchSessions => 'Search sessions';

  @override
  String get sessSideChatTag => 'Side Chat';

  @override
  String get sessUndo => 'Undo';

  @override
  String get sessUntitledSession => 'Untitled session';

  @override
  String get sessionChangesBinary => 'Binary';

  @override
  String get sessionChangesCollapse => 'Collapse';

  @override
  String sessionChangesExpandAll(int count) {
    return 'Show all $count';
  }

  @override
  String sessionChangesFileCount(int count) {
    return '$count files';
  }

  @override
  String get sessionChangesNoContent => 'No file content for this stage';

  @override
  String get sessionChangesOversize => 'Too large';

  @override
  String get sessionChangesStatusAdded => 'Added';

  @override
  String get sessionChangesStatusDeleted => 'Deleted';

  @override
  String get sessionChangesStatusModified => 'Modified';

  @override
  String get sessionChangesTitle => 'File changes';

  @override
  String get sessionConfigConflictNotice =>
      'This setting is being changed by another member. Please try again shortly';

  @override
  String get sessionConfigMergedNotice =>
      'Another member just changed this setting; your latest choice was applied';

  @override
  String get sessionDiffAfter => 'After';

  @override
  String get sessionDiffBefore => 'Before';

  @override
  String get sessionDiffBinaryNotice =>
      'Text diff is not available for binary files';

  @override
  String get sessionDiffLoadFailed => 'Couldn\'t load version content';

  @override
  String get sessionDiffLoading => 'Loading versions…';

  @override
  String get sessionDiffOversizeNotice =>
      'File is too large to show a text diff';

  @override
  String get sessionDiffTitle => 'Changes';

  @override
  String sessionDiffTruncated(int count) {
    return '… Content is long; showing the first $count diff lines';
  }

  @override
  String get sessionDiffViewCurrent => 'View current file';

  @override
  String get sessionLoadAuthExpired =>
      'Your sign-in has expired. Sign in again to view this conversation.';

  @override
  String get sessionLoadLoginAction => 'Sign in';

  @override
  String get sessionLoadTimeout =>
      'Loading this conversation timed out. Check your connection and try again.';

  @override
  String get sessionLockBannerNoHolder =>
      'In use by another client · sending is paused';

  @override
  String sessionLockBannerWithHolder(String holder) {
    return 'In use by $holder · view only';
  }

  @override
  String get sessionLockHolderOther => 'Another client';

  @override
  String get sessionLockHolderTerminal => 'Computer terminal';

  @override
  String get sessionLockSendBlocked =>
      'This session is in use by another client. Take over first, then try again.';

  @override
  String get sessionLockStrongerBody =>
      'Taking over will interrupt what the other client is doing. Choose how to proceed.';

  @override
  String get sessionLockStrongerDismiss => 'Not now';

  @override
  String get sessionLockStrongerTitle => 'The other client is still active';

  @override
  String get sessionLockTakenOver => 'Session taken over';

  @override
  String get sessionLockTakeoverAction => 'Take over';

  @override
  String get sessionLockTakeoverCancelMode =>
      'Cancel their current action and take over';

  @override
  String get sessionLockTakeoverDeclined =>
      'The other client hasn\'t yielded yet. Choose another way to take over.';

  @override
  String get sessionLockTakeoverFailed =>
      'Couldn\'t take over. Try again later.';

  @override
  String get sessionLockTakeoverKillBackgroundMode =>
      'Stop background tasks and take over';

  @override
  String get sessionLockTakeoverTimeout =>
      'Timed out waiting for the other client. Try again later.';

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
  String get settingsClearConfirmAction => 'Clear';

  @override
  String get settingsClearConfirmBody =>
      'Temporary cache reloads automatically next time. Drafts and unsent messages are unaffected.';

  @override
  String get settingsClearConfirmTitle => 'Clear temporary cache?';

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
  String get settingsManageThisComputer => 'Manage computer';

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
  String get settingsReconnectFailed =>
      'Reconnect failed. Please try again later.';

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

  @override
  String get shellDetailEmpty => 'Select a conversation on the left';

  @override
  String get shellLoggedOutDraftsKept => 'Signed out. Local drafts are kept';

  @override
  String get shellProjectsAddHost => 'Add device';

  @override
  String get shellProjectsCollabHint =>
      'Team projects are available in collab mode';

  @override
  String get shellProjectsNoHost => 'Add a device under Devices first';

  @override
  String get shellProjectsSwitch => 'Switch';

  @override
  String get swarmCloseSideChatBody =>
      'Closing the side chat ends that session (history stays in the session log)';

  @override
  String get swarmCloseSideChatTitle => 'Close side chat?';

  @override
  String get swarmDetailTitle => 'Subagent details';

  @override
  String get swarmDetails => 'Details';

  @override
  String swarmDurationChip(String duration) {
    return 'Duration $duration';
  }

  @override
  String get swarmEmptySubtitle =>
      'Subtasks will show up here once Swarm mode is on';

  @override
  String get swarmEmptyTitle => 'No subagent tasks yet';

  @override
  String swarmEndedChip(String time) {
    return 'Ended $time';
  }

  @override
  String swarmErrorBackgroundCode(int code) {
    return 'Couldn\'t move to background (code $code)';
  }

  @override
  String get swarmErrorBackgroundFailed =>
      'Couldn\'t move to background. Try again later.';

  @override
  String swarmErrorBackgroundMessage(String message) {
    return 'Couldn\'t move to background: $message';
  }

  @override
  String get swarmErrorStopFailed =>
      'Couldn\'t stop the subagent. Try again later.';

  @override
  String get swarmKindSubagent => 'Subagent';

  @override
  String get swarmMainChat => 'Main chat';

  @override
  String get swarmModeLabel => 'Swarm mode';

  @override
  String get swarmNoOutput => 'No output yet';

  @override
  String get swarmNoticeStopFailedFallback =>
      'Stop request failed; trying to cancel directly…';

  @override
  String get swarmNoticeStopUnconfirmed =>
      'Stop not confirmed; trying to cancel directly…';

  @override
  String get swarmOutcomeCompleted => 'Completed';

  @override
  String get swarmOutcomeEnded => 'Ended';

  @override
  String get swarmOutcomeFailed => 'Failed';

  @override
  String get swarmOutcomeKilled => 'Terminated';

  @override
  String get swarmOutcomeLost => 'Lost';

  @override
  String get swarmOutcomeTimedOut => 'Timed out';

  @override
  String swarmPhaseChip(String phase) {
    return 'Phase: $phase';
  }

  @override
  String get swarmPhaseSuspended => 'Suspended';

  @override
  String get swarmPhaseWorking => 'Working';

  @override
  String swarmReadOffset(int offset) {
    return 'Read offset: $offset bytes';
  }

  @override
  String swarmResultSummaryTitle(String outcome) {
    return 'Result summary ($outcome)';
  }

  @override
  String get swarmRoleAssistant => 'Assistant';

  @override
  String get swarmRoleUser => 'User';

  @override
  String get swarmRunInBackground => 'Run in background';

  @override
  String get swarmSideChat => 'Side chat';

  @override
  String swarmStartedChip(String time) {
    return 'Started $time';
  }

  @override
  String get swarmStatusRunning => 'Running';

  @override
  String get swarmStatusSuspended => 'Suspended';

  @override
  String get swarmStop => 'Stop';

  @override
  String get swarmStopDialogBody =>
      'Stop this subagent? We\'ll try a graceful stop, and cancel its remaining tasks if it doesn\'t respond within 3 seconds.';

  @override
  String get swarmStopDialogConfirm => 'Confirm stop';

  @override
  String get swarmStopDialogTitle => 'Stop subagent?';

  @override
  String swarmStopDialogTitleWithName(String title) {
    return 'Stop subagent \"$title\"?';
  }

  @override
  String get swarmStopSubagent => 'Stop subagent';

  @override
  String get swarmStopping => 'Stopping…';

  @override
  String get swarmStoppingShort => 'Stopping…';

  @override
  String swarmSubagentIdChip(String id) {
    return 'Subagent $id';
  }

  @override
  String swarmSummary(int running, int total) {
    return 'Subagents: $total · Running: $running';
  }

  @override
  String get swarmTabInfo => 'Task info';

  @override
  String get swarmTabOutput => 'Output log';

  @override
  String get swarmTabTurns => 'Turns';

  @override
  String get swarmTaskMissing => 'Task not found or not loaded yet';

  @override
  String get swarmTurnEmpty => '(Empty turn)';

  @override
  String swarmTurnHeader(String status, int turn) {
    return 'Turn $turn$status';
  }

  @override
  String get swarmTurnsEmpty => 'No conversation yet';

  @override
  String get swarmTurnsLoading => 'Loading conversation…';

  @override
  String get swarmWatchFailed => 'Couldn\'t subscribe to task output';

  @override
  String get swarmWatchTaskMissing => 'Task not found or already ended';

  @override
  String get todoAllDoneCompact => 'All tasks completed';

  @override
  String get todoStatusActive => 'In progress';

  @override
  String get todoStatusDone => 'Done';

  @override
  String get todoStatusPending => 'Pending';

  @override
  String get towerModeLabel => 'Tower mode';

  @override
  String get workspaceAttachmentsAction => 'Photos & files';

  @override
  String get workspaceCommandAction => 'Quick commands';

  @override
  String get workspaceMembersAcl => 'Members & permissions';

  @override
  String get workspaceMentionAction => 'Mention a file';

  @override
  String get workspaceSideChatAction => 'New side chat';
}
