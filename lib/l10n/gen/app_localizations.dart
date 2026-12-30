import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Kimi'**
  String get appTitle;

  /// No description provided for @chatActivityRanCommand.
  ///
  /// In en, this message translates to:
  /// **'Ran {count} command'**
  String chatActivityRanCommand(int count);

  /// No description provided for @chatActivityRanCommands.
  ///
  /// In en, this message translates to:
  /// **'Ran {count} commands'**
  String chatActivityRanCommands(int count);

  /// No description provided for @chatActivityRunning.
  ///
  /// In en, this message translates to:
  /// **'Running {summary}'**
  String chatActivityRunning(String summary);

  /// No description provided for @chatApprovalAllowOnce.
  ///
  /// In en, this message translates to:
  /// **'Allow once'**
  String get chatApprovalAllowOnce;

  /// No description provided for @chatApprovalAllowSession.
  ///
  /// In en, this message translates to:
  /// **'Allow for session'**
  String get chatApprovalAllowSession;

  /// No description provided for @chatApprovalExpandParams.
  ///
  /// In en, this message translates to:
  /// **'Show parameters'**
  String get chatApprovalExpandParams;

  /// No description provided for @chatApprovalExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get chatApprovalExpired;

  /// No description provided for @chatApprovalNeedsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Needs your approval'**
  String get chatApprovalNeedsConfirm;

  /// No description provided for @chatApprovalReject.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get chatApprovalReject;

  /// No description provided for @chatApprovalRemaining.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String chatApprovalRemaining(String time);

  /// No description provided for @chatApprovalRisk.
  ///
  /// In en, this message translates to:
  /// **'Risk: {risk}'**
  String chatApprovalRisk(String risk);

  /// No description provided for @chatApprovalToolFallback.
  ///
  /// In en, this message translates to:
  /// **'Tool'**
  String get chatApprovalToolFallback;

  /// No description provided for @chatAssistantReplying.
  ///
  /// In en, this message translates to:
  /// **'Replying…'**
  String get chatAssistantReplying;

  /// No description provided for @chatAttachmentFallback.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get chatAttachmentFallback;

  /// No description provided for @chatBackToBottom.
  ///
  /// In en, this message translates to:
  /// **'Back to bottom'**
  String get chatBackToBottom;

  /// No description provided for @chatCodeExpandLines.
  ///
  /// In en, this message translates to:
  /// **'Show all ({count} lines)'**
  String chatCodeExpandLines(int count);

  /// No description provided for @chatCompactConfirm.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get chatCompactConfirm;

  /// No description provided for @chatCompactDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Chat history is kept; only the model context is shortened'**
  String get chatCompactDialogBody;

  /// No description provided for @chatCompactDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Compact context'**
  String get chatCompactDialogTitle;

  /// No description provided for @chatCompactFailed.
  ///
  /// In en, this message translates to:
  /// **'Compaction failed: {error}'**
  String chatCompactFailed(String error);

  /// No description provided for @chatCompactInstructionHint.
  ///
  /// In en, this message translates to:
  /// **'Optional: compaction instructions (e.g. keep unfinished steps)'**
  String get chatCompactInstructionHint;

  /// No description provided for @chatCompactQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued for compaction'**
  String get chatCompactQueued;

  /// No description provided for @chatCompactStarted.
  ///
  /// In en, this message translates to:
  /// **'Compaction started'**
  String get chatCompactStarted;

  /// No description provided for @chatCompactionAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto compaction'**
  String get chatCompactionAuto;

  /// No description provided for @chatCompactionCount.
  ///
  /// In en, this message translates to:
  /// **'Compacted {count} items'**
  String chatCompactionCount(int count);

  /// No description provided for @chatCompactionFailed.
  ///
  /// In en, this message translates to:
  /// **'Compaction failed: {error}'**
  String chatCompactionFailed(String error);

  /// No description provided for @chatCompactionInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instructions: {instruction}'**
  String chatCompactionInstruction(String instruction);

  /// No description provided for @chatCompactionLabel.
  ///
  /// In en, this message translates to:
  /// **'Context compacted'**
  String get chatCompactionLabel;

  /// No description provided for @chatCompactionManual.
  ///
  /// In en, this message translates to:
  /// **'Manual compaction'**
  String get chatCompactionManual;

  /// No description provided for @chatConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get chatConfirm;

  /// No description provided for @chatContextBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Context breakdown'**
  String get chatContextBreakdown;

  /// No description provided for @chatContextCompactAction.
  ///
  /// In en, this message translates to:
  /// **'Compact context'**
  String get chatContextCompactAction;

  /// No description provided for @chatContextCompacting.
  ///
  /// In en, this message translates to:
  /// **'Compacting context'**
  String get chatContextCompacting;

  /// No description provided for @chatContextCompactingShort.
  ///
  /// In en, this message translates to:
  /// **'Compacting…'**
  String get chatContextCompactingShort;

  /// No description provided for @chatContextItemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No context items'**
  String get chatContextItemsEmpty;

  /// No description provided for @chatContextItemsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load items: {error}'**
  String chatContextItemsLoadFailed(String error);

  /// No description provided for @chatContextItemsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading context items…'**
  String get chatContextItemsLoading;

  /// No description provided for @chatContextItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Context items'**
  String get chatContextItemsTitle;

  /// No description provided for @chatContextItemsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Context details unavailable'**
  String get chatContextItemsUnavailable;

  /// No description provided for @chatContextMaxUnknown.
  ///
  /// In en, this message translates to:
  /// **'Context limit unknown; showing used tokens only'**
  String get chatContextMaxUnknown;

  /// No description provided for @chatContextModelOnly.
  ///
  /// In en, this message translates to:
  /// **'Only model-visible context'**
  String get chatContextModelOnly;

  /// No description provided for @chatContextModelOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Hide history before the last compaction (view filter only)'**
  String get chatContextModelOnlyHint;

  /// No description provided for @chatContextNoPreview.
  ///
  /// In en, this message translates to:
  /// **'(No preview)'**
  String get chatContextNoPreview;

  /// No description provided for @chatContextRefreshUsage.
  ///
  /// In en, this message translates to:
  /// **'Refresh usage'**
  String get chatContextRefreshUsage;

  /// No description provided for @chatContextRemainingTokens.
  ///
  /// In en, this message translates to:
  /// **'{tokens} tokens available'**
  String chatContextRemainingTokens(int tokens);

  /// No description provided for @chatContextRoleAssistant.
  ///
  /// In en, this message translates to:
  /// **'Model replies'**
  String get chatContextRoleAssistant;

  /// No description provided for @chatContextRoleCompaction.
  ///
  /// In en, this message translates to:
  /// **'Compaction summary'**
  String get chatContextRoleCompaction;

  /// No description provided for @chatContextRoleDefinition.
  ///
  /// In en, this message translates to:
  /// **'Tool definitions'**
  String get chatContextRoleDefinition;

  /// No description provided for @chatContextRoleOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get chatContextRoleOther;

  /// No description provided for @chatContextRoleReminder.
  ///
  /// In en, this message translates to:
  /// **'System reminders'**
  String get chatContextRoleReminder;

  /// No description provided for @chatContextRoleSkill.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get chatContextRoleSkill;

  /// No description provided for @chatContextRoleSystem.
  ///
  /// In en, this message translates to:
  /// **'System prompt'**
  String get chatContextRoleSystem;

  /// No description provided for @chatContextRoleTool.
  ///
  /// In en, this message translates to:
  /// **'Tool results'**
  String get chatContextRoleTool;

  /// No description provided for @chatContextRoleUser.
  ///
  /// In en, this message translates to:
  /// **'User messages'**
  String get chatContextRoleUser;

  /// No description provided for @chatContextSegmentCount.
  ///
  /// In en, this message translates to:
  /// **'{label} · {count} items'**
  String chatContextSegmentCount(int count, String label);

  /// No description provided for @chatContextSubmittingCompact.
  ///
  /// In en, this message translates to:
  /// **'Requesting compaction…'**
  String get chatContextSubmittingCompact;

  /// No description provided for @chatContextUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get chatContextUsageTitle;

  /// No description provided for @chatCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get chatCopied;

  /// No description provided for @chatCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get chatCopy;

  /// No description provided for @chatDraftHint.
  ///
  /// In en, this message translates to:
  /// **'Describe what you want to get done…'**
  String get chatDraftHint;

  /// No description provided for @chatErrorInParens.
  ///
  /// In en, this message translates to:
  /// **'({message})'**
  String chatErrorInParens(String message);

  /// No description provided for @chatFirstMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Your conversation will be saved here after the first message'**
  String get chatFirstMessageHint;

  /// No description provided for @chatForkFromHere.
  ///
  /// In en, this message translates to:
  /// **'Fork from here'**
  String get chatForkFromHere;

  /// No description provided for @chatGoalPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get chatGoalPause;

  /// No description provided for @chatGoalResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get chatGoalResume;

  /// No description provided for @chatGoalStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get chatGoalStatusActive;

  /// No description provided for @chatGoalStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get chatGoalStatusCancelled;

  /// No description provided for @chatGoalStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get chatGoalStatusCompleted;

  /// No description provided for @chatGoalStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get chatGoalStatusPaused;

  /// No description provided for @chatGoalTime.
  ///
  /// In en, this message translates to:
  /// **'Took {duration}'**
  String chatGoalTime(String duration);

  /// No description provided for @chatGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get chatGoalTitle;

  /// No description provided for @chatGoalTokens.
  ///
  /// In en, this message translates to:
  /// **'{count} tokens'**
  String chatGoalTokens(String count);

  /// No description provided for @chatGoalTurns.
  ///
  /// In en, this message translates to:
  /// **'{count} turns'**
  String chatGoalTurns(int count);

  /// No description provided for @chatGoalUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled goal'**
  String get chatGoalUntitled;

  /// No description provided for @chatHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load history: {error}'**
  String chatHistoryLoadFailed(String error);

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatInputHint;

  /// No description provided for @chatInteractionApprovalEnded.
  ///
  /// In en, this message translates to:
  /// **'This approval has ended'**
  String get chatInteractionApprovalEnded;

  /// No description provided for @chatInteractionDecidedBy.
  ///
  /// In en, this message translates to:
  /// **'Handled by {by} as {label}'**
  String chatInteractionDecidedBy(String by, String label);

  /// No description provided for @chatInteractionExpiredApproval.
  ///
  /// In en, this message translates to:
  /// **'This approval has expired'**
  String get chatInteractionExpiredApproval;

  /// No description provided for @chatInteractionExpiredQuestion.
  ///
  /// In en, this message translates to:
  /// **'This question has expired'**
  String get chatInteractionExpiredQuestion;

  /// No description provided for @chatInteractionOtherMember.
  ///
  /// In en, this message translates to:
  /// **'Another member'**
  String get chatInteractionOtherMember;

  /// No description provided for @chatInteractionQuestionEnded.
  ///
  /// In en, this message translates to:
  /// **'This Q&A has ended'**
  String get chatInteractionQuestionEnded;

  /// No description provided for @chatInteractionRefreshHint.
  ///
  /// In en, this message translates to:
  /// **'It won\'t be resent automatically. Refresh to confirm the latest status.'**
  String get chatInteractionRefreshHint;

  /// No description provided for @chatInteractionRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get chatInteractionRefreshStatus;

  /// No description provided for @chatInteractionSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get chatInteractionSubmitted;

  /// No description provided for @chatInteractionSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting…'**
  String get chatInteractionSubmitting;

  /// No description provided for @chatInteractionUnknownWarning.
  ///
  /// In en, this message translates to:
  /// **'Submission result unknown. Refresh to check.'**
  String get chatInteractionUnknownWarning;

  /// No description provided for @chatLoadingOlderHistory.
  ///
  /// In en, this message translates to:
  /// **'Loading earlier history…'**
  String get chatLoadingOlderHistory;

  /// No description provided for @chatMemberCursor.
  ///
  /// In en, this message translates to:
  /// **'Cursor: {cursor}'**
  String chatMemberCursor(String cursor);

  /// No description provided for @chatMemberTyping.
  ///
  /// In en, this message translates to:
  /// **'{name} is typing…'**
  String chatMemberTyping(String name);

  /// No description provided for @chatModelPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Model & thinking'**
  String get chatModelPickerTitle;

  /// No description provided for @chatModelUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update model: {error}'**
  String chatModelUpdateFailed(String error);

  /// No description provided for @chatNewSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get chatNewSessionTitle;

  /// No description provided for @chatNoMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get chatNoMessages;

  /// No description provided for @chatNoModels.
  ///
  /// In en, this message translates to:
  /// **'No models available'**
  String get chatNoModels;

  /// No description provided for @chatNoticeFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get chatNoticeFallbackTitle;

  /// No description provided for @chatOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Check your connection.'**
  String get chatOffline;

  /// No description provided for @chatOfflineQueued.
  ///
  /// In en, this message translates to:
  /// **'Offline — messages are saved on this device and sent when back online'**
  String get chatOfflineQueued;

  /// No description provided for @chatOnlineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} online'**
  String chatOnlineCount(int count);

  /// No description provided for @chatOptimisticDispatching.
  ///
  /// In en, this message translates to:
  /// **'Delivering…'**
  String get chatOptimisticDispatching;

  /// No description provided for @chatOptimisticExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired, returned to draft'**
  String get chatOptimisticExpired;

  /// No description provided for @chatOptimisticFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send · Tap to retry'**
  String get chatOptimisticFailed;

  /// No description provided for @chatOptimisticLateDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered (late)'**
  String get chatOptimisticLateDelivered;

  /// No description provided for @chatOptimisticQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get chatOptimisticQueued;

  /// No description provided for @chatOptimisticQueuedAt.
  ///
  /// In en, this message translates to:
  /// **'Queued (#{position})'**
  String chatOptimisticQueuedAt(int position);

  /// No description provided for @chatOptimisticSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatOptimisticSending;

  /// No description provided for @chatOptimisticSteer.
  ///
  /// In en, this message translates to:
  /// **'Steered'**
  String get chatOptimisticSteer;

  /// No description provided for @chatOptimisticStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get chatOptimisticStopped;

  /// No description provided for @chatOptimisticSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get chatOptimisticSubmitted;

  /// No description provided for @chatOptimisticWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get chatOptimisticWithdrawn;

  /// No description provided for @chatOutboxPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'{count} unsent messages remain in the send queue'**
  String chatOutboxPendingNotice(int count);

  /// No description provided for @chatOutcomeAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get chatOutcomeAnswered;

  /// No description provided for @chatOutcomeApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get chatOutcomeApproved;

  /// No description provided for @chatOutcomeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get chatOutcomeCancelled;

  /// No description provided for @chatOutcomeDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed'**
  String get chatOutcomeDismissed;

  /// No description provided for @chatOutcomeHandled.
  ///
  /// In en, this message translates to:
  /// **'Handled'**
  String get chatOutcomeHandled;

  /// No description provided for @chatOutcomeRejected.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get chatOutcomeRejected;

  /// No description provided for @chatPermissionAutoDesc.
  ///
  /// In en, this message translates to:
  /// **'Everything runs automatically; only plans in plan mode wait for your review'**
  String get chatPermissionAutoDesc;

  /// No description provided for @chatPermissionAutoTitle.
  ///
  /// In en, this message translates to:
  /// **'Fully automatic'**
  String get chatPermissionAutoTitle;

  /// No description provided for @chatPermissionChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to change permission mode: {error}'**
  String chatPermissionChangeFailed(String error);

  /// No description provided for @chatPermissionManualDesc.
  ///
  /// In en, this message translates to:
  /// **'Auto-reads only; asks before everything else'**
  String get chatPermissionManualDesc;

  /// No description provided for @chatPermissionManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get chatPermissionManualTitle;

  /// No description provided for @chatPermissionSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get chatPermissionSheetTitle;

  /// No description provided for @chatPermissionTooltip.
  ///
  /// In en, this message translates to:
  /// **'Permission mode'**
  String get chatPermissionTooltip;

  /// No description provided for @chatPermissionYoloDesc.
  ///
  /// In en, this message translates to:
  /// **'Handles routine edits and commands; still asks for risky actions, questions, and plans'**
  String get chatPermissionYoloDesc;

  /// No description provided for @chatPermissionYoloTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask when needed'**
  String get chatPermissionYoloTitle;

  /// No description provided for @chatPhaseAwaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your approval'**
  String get chatPhaseAwaitingApproval;

  /// No description provided for @chatPhaseAwaitingQuestion.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your answer'**
  String get chatPhaseAwaitingQuestion;

  /// No description provided for @chatPhaseBackgroundRunning.
  ///
  /// In en, this message translates to:
  /// **'Background tasks running'**
  String get chatPhaseBackgroundRunning;

  /// No description provided for @chatPhaseBackgroundRunningCount.
  ///
  /// In en, this message translates to:
  /// **'Background tasks running · {count}'**
  String chatPhaseBackgroundRunningCount(int count);

  /// No description provided for @chatPhaseCompacting.
  ///
  /// In en, this message translates to:
  /// **'Compacting context'**
  String get chatPhaseCompacting;

  /// No description provided for @chatPhaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Reply failed'**
  String get chatPhaseFailed;

  /// No description provided for @chatPhaseFailedRecoverable.
  ///
  /// In en, this message translates to:
  /// **'Reply failed — you can retry'**
  String get chatPhaseFailedRecoverable;

  /// No description provided for @chatPhaseGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating reply'**
  String get chatPhaseGenerating;

  /// No description provided for @chatPhaseInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get chatPhaseInterrupted;

  /// No description provided for @chatPhaseRetrying.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, retry {attempt}…'**
  String chatPhaseRetrying(int attempt);

  /// No description provided for @chatPhaseScheduledCompaction.
  ///
  /// In en, this message translates to:
  /// **'Compaction scheduled after this turn'**
  String get chatPhaseScheduledCompaction;

  /// No description provided for @chatPhaseStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get chatPhaseStopping;

  /// No description provided for @chatPhaseThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get chatPhaseThinking;

  /// No description provided for @chatPhaseToolRunning.
  ///
  /// In en, this message translates to:
  /// **'Running tool'**
  String get chatPhaseToolRunning;

  /// No description provided for @chatPhaseToolRunningWithName.
  ///
  /// In en, this message translates to:
  /// **'Running tool · {tool}'**
  String chatPhaseToolRunningWithName(String tool);

  /// No description provided for @chatPresenceSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Online members and editing'**
  String get chatPresenceSheetTitle;

  /// No description provided for @chatQuestionAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your answer'**
  String get chatQuestionAwaiting;

  /// No description provided for @chatQuestionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} questions'**
  String chatQuestionCount(int count);

  /// No description provided for @chatQuestionFallback.
  ///
  /// In en, this message translates to:
  /// **'Question {number}'**
  String chatQuestionFallback(int number);

  /// No description provided for @chatQuestionMultiSelect.
  ///
  /// In en, this message translates to:
  /// **'Multi-select'**
  String get chatQuestionMultiSelect;

  /// No description provided for @chatQuestionOtherHint.
  ///
  /// In en, this message translates to:
  /// **'Other (custom answer)'**
  String get chatQuestionOtherHint;

  /// No description provided for @chatQuestionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get chatQuestionSkip;

  /// No description provided for @chatQuestionSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get chatQuestionSubmit;

  /// No description provided for @chatQueueAhead.
  ///
  /// In en, this message translates to:
  /// **'{count} queued ahead · View queue'**
  String chatQueueAhead(int count);

  /// No description provided for @chatQueueWaitingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String chatQueueWaitingCount(int count);

  /// No description provided for @chatReconnectNow.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get chatReconnectNow;

  /// No description provided for @chatReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, reconnecting…'**
  String get chatReconnecting;

  /// No description provided for @chatRecoveryFeedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Runtime recovery · Attempt {attempt}'**
  String chatRecoveryFeedbackTitle(int attempt);

  /// No description provided for @chatRecoveryRecord.
  ///
  /// In en, this message translates to:
  /// **'Auto-recovery · {summary}'**
  String chatRecoveryRecord(String summary);

  /// No description provided for @chatRetryCountdown.
  ///
  /// In en, this message translates to:
  /// **'Retrying in {seconds}s'**
  String chatRetryCountdown(int seconds);

  /// No description provided for @chatRetryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get chatRetryNow;

  /// No description provided for @chatSendTooltip.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSendTooltip;

  /// No description provided for @chatShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get chatShowAll;

  /// No description provided for @chatShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get chatShowLess;

  /// No description provided for @chatSkillFallback.
  ///
  /// In en, this message translates to:
  /// **'Skill'**
  String get chatSkillFallback;

  /// No description provided for @chatStartNewChat.
  ///
  /// In en, this message translates to:
  /// **'Start a new conversation'**
  String get chatStartNewChat;

  /// No description provided for @chatSteerAction.
  ///
  /// In en, this message translates to:
  /// **'Steer'**
  String get chatSteerAction;

  /// No description provided for @chatSteerBadge.
  ///
  /// In en, this message translates to:
  /// **'Steer'**
  String get chatSteerBadge;

  /// No description provided for @chatStopActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stop only the reply being generated; queued messages keep running'**
  String get chatStopActiveSubtitle;

  /// No description provided for @chatStopActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop current reply'**
  String get chatStopActiveTitle;

  /// No description provided for @chatStopAllPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Also withdraw all queued messages'**
  String get chatStopAllPendingSubtitle;

  /// No description provided for @chatStopAllPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop and withdraw all queued'**
  String get chatStopAllPendingTitle;

  /// No description provided for @chatStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to stop: {error}'**
  String chatStopFailed(String error);

  /// No description provided for @chatStopSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get chatStopSheetTitle;

  /// No description provided for @chatStopTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get chatStopTooltip;

  /// No description provided for @chatSyncing.
  ///
  /// In en, this message translates to:
  /// **'Connection unstable, syncing…'**
  String get chatSyncing;

  /// No description provided for @chatThinkingDone.
  ///
  /// In en, this message translates to:
  /// **'Thought'**
  String get chatThinkingDone;

  /// No description provided for @chatThinkingDuration.
  ///
  /// In en, this message translates to:
  /// **'Thought · {duration}'**
  String chatThinkingDuration(String duration);

  /// No description provided for @chatThinkingEmpty.
  ///
  /// In en, this message translates to:
  /// **'(No thinking content)'**
  String get chatThinkingEmpty;

  /// No description provided for @chatThinkingLevel.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get chatThinkingLevel;

  /// No description provided for @chatThinkingStreaming.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get chatThinkingStreaming;

  /// No description provided for @chatTimelineForkedConversation.
  ///
  /// In en, this message translates to:
  /// **'Forked conversation'**
  String get chatTimelineForkedConversation;

  /// No description provided for @chatTimelineNotice.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get chatTimelineNotice;

  /// No description provided for @chatTimelineNotification.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get chatTimelineNotification;

  /// No description provided for @chatTimelineRuntimeFeedback.
  ///
  /// In en, this message translates to:
  /// **'Runtime feedback'**
  String get chatTimelineRuntimeFeedback;

  /// No description provided for @chatTimelineSystemEvent.
  ///
  /// In en, this message translates to:
  /// **'System event'**
  String get chatTimelineSystemEvent;

  /// No description provided for @chatTodoShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String chatTodoShowAll(int count);

  /// No description provided for @chatTodoTitle.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get chatTodoTitle;

  /// No description provided for @chatTodoUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled task'**
  String get chatTodoUntitled;

  /// No description provided for @chatToolAskQuestion.
  ///
  /// In en, this message translates to:
  /// **'Ask question'**
  String get chatToolAskQuestion;

  /// No description provided for @chatToolAwaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval'**
  String get chatToolAwaitingApproval;

  /// No description provided for @chatToolDispatchMany.
  ///
  /// In en, this message translates to:
  /// **'Dispatch {count} sub-agents'**
  String chatToolDispatchMany(int count);

  /// No description provided for @chatToolDispatchOne.
  ///
  /// In en, this message translates to:
  /// **'Dispatch 1 sub-agent'**
  String get chatToolDispatchOne;

  /// No description provided for @chatToolError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get chatToolError;

  /// No description provided for @chatToolGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get chatToolGoal;

  /// No description provided for @chatToolMatches.
  ///
  /// In en, this message translates to:
  /// **'{target} · {count} matches'**
  String chatToolMatches(int count, String target);

  /// No description provided for @chatToolMediaCount.
  ///
  /// In en, this message translates to:
  /// **'{count} media items'**
  String chatToolMediaCount(int count);

  /// No description provided for @chatToolNoDetails.
  ///
  /// In en, this message translates to:
  /// **'No more details'**
  String get chatToolNoDetails;

  /// No description provided for @chatToolOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get chatToolOutput;

  /// No description provided for @chatToolParams.
  ///
  /// In en, this message translates to:
  /// **'Parameters'**
  String get chatToolParams;

  /// No description provided for @chatToolPlanReview.
  ///
  /// In en, this message translates to:
  /// **'Plan review'**
  String get chatToolPlanReview;

  /// No description provided for @chatToolPlanReviewWithState.
  ///
  /// In en, this message translates to:
  /// **'Plan review · {state}'**
  String chatToolPlanReviewWithState(String state);

  /// No description provided for @chatToolPreparing.
  ///
  /// In en, this message translates to:
  /// **'{tool} · preparing parameters…'**
  String chatToolPreparing(String tool);

  /// No description provided for @chatToolSkill.
  ///
  /// In en, this message translates to:
  /// **'Skill'**
  String get chatToolSkill;

  /// No description provided for @chatToolTaskId.
  ///
  /// In en, this message translates to:
  /// **'Task {id}'**
  String chatToolTaskId(String id);

  /// No description provided for @chatToolTodoProgress.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} done'**
  String chatToolTodoProgress(int done, int total);

  /// No description provided for @chatToolUpdateTodos.
  ///
  /// In en, this message translates to:
  /// **'Update todos'**
  String get chatToolUpdateTodos;

  /// No description provided for @chatUntitledSession.
  ///
  /// In en, this message translates to:
  /// **'Untitled session'**
  String get chatUntitledSession;

  /// No description provided for @chatWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get chatWithdraw;

  /// No description provided for @chatWithdrawAll.
  ///
  /// In en, this message translates to:
  /// **'Withdraw all'**
  String get chatWithdrawAll;

  /// No description provided for @chatWithdrawFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to withdraw unsent messages: {error}'**
  String chatWithdrawFailed(String error);

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get languageChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @navDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get navDrafts;

  /// No description provided for @navHosts.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get navHosts;

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get navInbox;

  /// No description provided for @navProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @sessionOptionsArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get sessionOptionsArchive;

  /// No description provided for @sessionOptionsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get sessionOptionsDelete;

  /// No description provided for @sessionOptionsFork.
  ///
  /// In en, this message translates to:
  /// **'Fork session'**
  String get sessionOptionsFork;

  /// No description provided for @sessionOptionsPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get sessionOptionsPin;

  /// No description provided for @sessionOptionsRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get sessionOptionsRename;

  /// No description provided for @sessionOptionsRestore.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get sessionOptionsRestore;

  /// No description provided for @sessionOptionsSideChat.
  ///
  /// In en, this message translates to:
  /// **'Side Chat'**
  String get sessionOptionsSideChat;

  /// No description provided for @sessionOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get sessionOptionsTitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
