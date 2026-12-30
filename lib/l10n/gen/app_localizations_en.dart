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
  String get chatContextBreakdown => 'Context breakdown';

  @override
  String get chatContextCompactAction => 'Compact context';

  @override
  String get chatContextCompacting => 'Compacting context';

  @override
  String get chatContextCompactingShort => 'Compacting…';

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
  String get chatContextUsageTitle => 'Context';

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
  String chatHistoryLoadFailed(String error) {
    return 'Failed to load history: $error';
  }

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
  String get chatOffline => 'You\'re offline. Check your connection.';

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
  String get projBackToStart => 'Back to starting folder';

  @override
  String get projChooseDefaultDir => 'Select a default folder';

  @override
  String get projChooseFolder => 'Choose folder';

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
  String get projGo => 'Go';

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
  String projRefreshFailed(String error) {
    return 'Refresh failed: $error';
  }

  @override
  String get projReject => 'Reject';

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
      'No sessions yet. Tap the button at the bottom right to start a new one';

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
