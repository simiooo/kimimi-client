// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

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
}
