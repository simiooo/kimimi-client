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

  /// No description provided for @attAlignOffsetFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not align upload offset with server. Please try again later'**
  String get attAlignOffsetFailed;

  /// No description provided for @attBusinessError.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String attBusinessError(int code);

  /// No description provided for @attCanceledByUser.
  ///
  /// In en, this message translates to:
  /// **'Canceled by user'**
  String get attCanceledByUser;

  /// No description provided for @attChecksumMismatch.
  ///
  /// In en, this message translates to:
  /// **'Checksum mismatch'**
  String get attChecksumMismatch;

  /// No description provided for @attDirectNetworkFailed.
  ///
  /// In en, this message translates to:
  /// **'Network unstable, direct upload failed: {message}'**
  String attDirectNetworkFailed(String message);

  /// No description provided for @attDirectUploadException.
  ///
  /// In en, this message translates to:
  /// **'Direct upload error: {error}'**
  String attDirectUploadException(String error);

  /// No description provided for @attExpiredReupload.
  ///
  /// In en, this message translates to:
  /// **'Attachment expired. Please upload again'**
  String get attExpiredReupload;

  /// No description provided for @attFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File exceeds the size limit'**
  String get attFileTooLarge;

  /// No description provided for @attForbidden.
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get attForbidden;

  /// No description provided for @attInvalidRequest.
  ///
  /// In en, this message translates to:
  /// **'Invalid request'**
  String get attInvalidRequest;

  /// No description provided for @attLocalLengthMismatch.
  ///
  /// In en, this message translates to:
  /// **'Local attachment size does not match expected length'**
  String get attLocalLengthMismatch;

  /// No description provided for @attMissingFileId.
  ///
  /// In en, this message translates to:
  /// **'Direct upload response is missing a file id'**
  String get attMissingFileId;

  /// No description provided for @attNetworkConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Network connection error: {error}'**
  String attNetworkConnectionError(String error);

  /// No description provided for @attNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Network error: {message}'**
  String attNetworkError(String message);

  /// No description provided for @attNetworkRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Network request failed: {error}'**
  String attNetworkRequestFailed(String error);

  /// No description provided for @attNetworkTimeout.
  ///
  /// In en, this message translates to:
  /// **'Network timeout: {message}'**
  String attNetworkTimeout(String message);

  /// No description provided for @attNetworkUnstableUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Network unstable, upload failed: {message}'**
  String attNetworkUnstableUploadFailed(String message);

  /// No description provided for @attNotFound.
  ///
  /// In en, this message translates to:
  /// **'Attachment not found'**
  String get attNotFound;

  /// No description provided for @attOffsetMismatch.
  ///
  /// In en, this message translates to:
  /// **'Upload offset mismatch'**
  String get attOffsetMismatch;

  /// No description provided for @attOffsetMismatchAborted.
  ///
  /// In en, this message translates to:
  /// **'Repeated upload offset mismatches; upload aborted (please retry)'**
  String get attOffsetMismatchAborted;

  /// No description provided for @attOffsetNotAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Upload offset did not advance (current {offset})'**
  String attOffsetNotAdvanced(int offset);

  /// No description provided for @attReadLocalFileChunkFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to read local attachment: {error}'**
  String attReadLocalFileChunkFailed(String error);

  /// No description provided for @attReadLocalFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Cannot read local attachment file: {error}'**
  String attReadLocalFileFailed(String error);

  /// No description provided for @attServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Service unavailable (HTTP {status})'**
  String attServiceUnavailable(int status);

  /// No description provided for @attStatusResponseInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid attachment status response'**
  String get attStatusResponseInvalid;

  /// No description provided for @attTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'Attachment transfer failed'**
  String get attTransferFailed;

  /// No description provided for @attTransferTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out waiting for attachment transfer. Please try again later'**
  String get attTransferTimeout;

  /// No description provided for @attUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Not authorized'**
  String get attUnauthorized;

  /// No description provided for @attUploadCancelled.
  ///
  /// In en, this message translates to:
  /// **'Upload canceled'**
  String get attUploadCancelled;

  /// No description provided for @attUploadException.
  ///
  /// In en, this message translates to:
  /// **'Upload error: {error}'**
  String attUploadException(String error);

  /// No description provided for @attUploadResponseInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid upload response'**
  String get attUploadResponseInvalid;

  /// No description provided for @attUploadSchedulingFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload scheduling error: {error}'**
  String attUploadSchedulingFailed(String error);

  /// No description provided for @collabOnlineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} online'**
  String collabOnlineCount(int count);

  /// No description provided for @collabSyncError.
  ///
  /// In en, this message translates to:
  /// **'Sync error'**
  String get collabSyncError;

  /// No description provided for @collabSyncIdle.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get collabSyncIdle;

  /// No description provided for @collabSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get collabSyncOffline;

  /// No description provided for @collabSyncReadOnly.
  ///
  /// In en, this message translates to:
  /// **'View only'**
  String get collabSyncReadOnly;

  /// No description provided for @collabSyncSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get collabSyncSynced;

  /// No description provided for @collabSyncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get collabSyncSyncing;

  /// No description provided for @collabTypingSummary.
  ///
  /// In en, this message translates to:
  /// **'{names} typing…'**
  String collabTypingSummary(String names);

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

  /// No description provided for @compAddAttachmentFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add attachment: {error}'**
  String compAddAttachmentFailed(String error);

  /// No description provided for @compAddAttachmentTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add attachment'**
  String get compAddAttachmentTooltip;

  /// No description provided for @compAttachCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get compAttachCamera;

  /// No description provided for @compAttachFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get compAttachFile;

  /// No description provided for @compAttachGallery.
  ///
  /// In en, this message translates to:
  /// **'Photo library'**
  String get compAttachGallery;

  /// No description provided for @compAttachmentPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Uploading attachments, please wait'**
  String get compAttachmentPendingHint;

  /// No description provided for @compBuiltinCommandsTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in commands'**
  String get compBuiltinCommandsTitle;

  /// No description provided for @compCmdCompactArgHint.
  ///
  /// In en, this message translates to:
  /// **'Optional compaction instructions'**
  String get compCmdCompactArgHint;

  /// No description provided for @compCmdCompactDesc.
  ///
  /// In en, this message translates to:
  /// **'Compact the current session context'**
  String get compCmdCompactDesc;

  /// No description provided for @compCmdForkDesc.
  ///
  /// In en, this message translates to:
  /// **'Fork the current session'**
  String get compCmdForkDesc;

  /// No description provided for @compCmdGoalArgHint.
  ///
  /// In en, this message translates to:
  /// **'Goal description'**
  String get compCmdGoalArgHint;

  /// No description provided for @compCmdGoalDesc.
  ///
  /// In en, this message translates to:
  /// **'Set the session goal'**
  String get compCmdGoalDesc;

  /// No description provided for @compCmdPlanDesc.
  ///
  /// In en, this message translates to:
  /// **'Toggle Plan mode'**
  String get compCmdPlanDesc;

  /// No description provided for @compCmdReloadDesc.
  ///
  /// In en, this message translates to:
  /// **'Reload the session'**
  String get compCmdReloadDesc;

  /// No description provided for @compCmdSwarmDesc.
  ///
  /// In en, this message translates to:
  /// **'Toggle Swarm mode'**
  String get compCmdSwarmDesc;

  /// No description provided for @compCmdUndoDesc.
  ///
  /// In en, this message translates to:
  /// **'Undo the last turn'**
  String get compCmdUndoDesc;

  /// No description provided for @compCommandSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a command or search skills'**
  String get compCommandSearchHint;

  /// No description provided for @compCommandTooltip.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get compCommandTooltip;

  /// No description provided for @compConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get compConfirm;

  /// No description provided for @compDraftAutosaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved automatically'**
  String get compDraftAutosaved;

  /// No description provided for @compEditingStatus.
  ///
  /// In en, this message translates to:
  /// **'Editing…'**
  String get compEditingStatus;

  /// No description provided for @compIdleStatus.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get compIdleStatus;

  /// No description provided for @compImageEditFailed.
  ///
  /// In en, this message translates to:
  /// **'Image edit failed: {error}'**
  String compImageEditFailed(String error);

  /// No description provided for @compInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message…'**
  String get compInputHint;

  /// No description provided for @compLocalFileCleaned.
  ///
  /// In en, this message translates to:
  /// **'Local file cleaned up'**
  String get compLocalFileCleaned;

  /// No description provided for @compLocalFileCleanedWithName.
  ///
  /// In en, this message translates to:
  /// **'Local file cleaned up: {name}'**
  String compLocalFileCleanedWithName(String name);

  /// No description provided for @compMentionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get compMentionEmpty;

  /// No description provided for @compMentionSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String compMentionSearchFailed(String error);

  /// No description provided for @compMentionSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search files, folders, skills or sessions'**
  String get compMentionSearchHint;

  /// No description provided for @compMentionTabFile.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get compMentionTabFile;

  /// No description provided for @compMentionTabFolder.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get compMentionTabFolder;

  /// No description provided for @compMentionTabSession.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get compMentionTabSession;

  /// No description provided for @compMentionTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mention'**
  String get compMentionTooltip;

  /// No description provided for @compMissingBuiltinHandler.
  ///
  /// In en, this message translates to:
  /// **'Built-in command handler is missing'**
  String get compMissingBuiltinHandler;

  /// No description provided for @compModelThinkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Model & thinking level'**
  String get compModelThinkingTitle;

  /// No description provided for @compNoSkills.
  ///
  /// In en, this message translates to:
  /// **'No skills yet'**
  String get compNoSkills;

  /// No description provided for @compOnlineSheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'No one online'**
  String get compOnlineSheetEmpty;

  /// No description provided for @compOnlineSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Online now ({count})'**
  String compOnlineSheetTitle(int count);

  /// No description provided for @compOnlineSummaryMany.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count} people online'**
  String compOnlineSummaryMany(int count, String names);

  /// No description provided for @compOnlineSummarySimple.
  ///
  /// In en, this message translates to:
  /// **'{names} online'**
  String compOnlineSummarySimple(String names);

  /// No description provided for @compRetryUpload.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get compRetryUpload;

  /// No description provided for @compSaveDraftAndClose.
  ///
  /// In en, this message translates to:
  /// **'Save draft & close'**
  String get compSaveDraftAndClose;

  /// No description provided for @compSelectModel.
  ///
  /// In en, this message translates to:
  /// **'Select model'**
  String get compSelectModel;

  /// No description provided for @compSendFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Failed to send. Please try again'**
  String get compSendFailedRetry;

  /// No description provided for @compSendModeQueueShort.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get compSendModeQueueShort;

  /// No description provided for @compSendModeQueueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add to the end of the queue while the session is running'**
  String get compSendModeQueueSubtitle;

  /// No description provided for @compSendModeQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Queue send'**
  String get compSendModeQueueTitle;

  /// No description provided for @compSendModeSteerShort.
  ///
  /// In en, this message translates to:
  /// **'Steer'**
  String get compSendModeSteerShort;

  /// No description provided for @compSendModeSteerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Insert guidance after the current tool batch'**
  String get compSendModeSteerSubtitle;

  /// No description provided for @compSendModeSteerTitle.
  ///
  /// In en, this message translates to:
  /// **'Steer now'**
  String get compSendModeSteerTitle;

  /// No description provided for @compSendQueueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Queue send'**
  String get compSendQueueTooltip;

  /// No description provided for @compSendSteerTooltip.
  ///
  /// In en, this message translates to:
  /// **'Send with steer'**
  String get compSendSteerTooltip;

  /// No description provided for @compSendTooltip.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get compSendTooltip;

  /// No description provided for @compSkillsTitle.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get compSkillsTitle;

  /// No description provided for @compStopTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get compStopTooltip;

  /// No description provided for @compThinkingLevelTitle.
  ///
  /// In en, this message translates to:
  /// **'Thinking level'**
  String get compThinkingLevelTitle;

  /// No description provided for @compTyping.
  ///
  /// In en, this message translates to:
  /// **'Typing…'**
  String get compTyping;

  /// No description provided for @compUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get compUploadFailed;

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

  /// No description provided for @routeActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Action failed: {error}'**
  String routeActionFailed(String error);

  /// No description provided for @routeAddHostFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a device first'**
  String get routeAddHostFirst;

  /// No description provided for @routeCreateSideChatFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to start a side chat. Please try again later'**
  String get routeCreateSideChatFailed;

  /// No description provided for @routeCreateSideChatFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'Failed to start a side chat: {error}'**
  String routeCreateSideChatFailedWithError(String error);

  /// No description provided for @routeDefaultHostName.
  ///
  /// In en, this message translates to:
  /// **'My computer'**
  String get routeDefaultHostName;

  /// No description provided for @routeDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String routeDeleteFailed(String error);

  /// No description provided for @routeDeleteSessionBody.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone.'**
  String get routeDeleteSessionBody;

  /// No description provided for @routeDeleteSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete session?'**
  String get routeDeleteSessionTitle;

  /// No description provided for @routeForkFailed.
  ///
  /// In en, this message translates to:
  /// **'Fork failed: {error}'**
  String routeForkFailed(String error);

  /// No description provided for @routeForkStarted.
  ///
  /// In en, this message translates to:
  /// **'Fork started. Check the new session shortly'**
  String get routeForkStarted;

  /// No description provided for @routeForkSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Fork submitted'**
  String get routeForkSubmitted;

  /// No description provided for @routeGoalActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update goal: {error}'**
  String routeGoalActionFailed(String error);

  /// No description provided for @routeGoalEmpty.
  ///
  /// In en, this message translates to:
  /// **'Describe the goal first'**
  String get routeGoalEmpty;

  /// No description provided for @routeHostNoAddress.
  ///
  /// In en, this message translates to:
  /// **'This device has no connection address yet'**
  String get routeHostNoAddress;

  /// No description provided for @routeInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'This link is invalid or damaged'**
  String get routeInvalidLink;

  /// No description provided for @routeLoadFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Failed to load. Please try again later'**
  String get routeLoadFailedRetry;

  /// No description provided for @routeLocalAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Local admin'**
  String get routeLocalAdminTitle;

  /// No description provided for @routeMainConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get routeMainConversationTitle;

  /// No description provided for @routeMissingDraftId.
  ///
  /// In en, this message translates to:
  /// **'Missing draft ID, cannot create session'**
  String get routeMissingDraftId;

  /// No description provided for @routeMissingDraftInfo.
  ///
  /// In en, this message translates to:
  /// **'Draft info is missing. Go back and try again'**
  String get routeMissingDraftInfo;

  /// No description provided for @routeNetworkUnstable.
  ///
  /// In en, this message translates to:
  /// **'Network is unstable. Please try again later'**
  String get routeNetworkUnstable;

  /// No description provided for @routeNewSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'New session'**
  String get routeNewSessionTitle;

  /// No description provided for @routeNothingToUndo.
  ///
  /// In en, this message translates to:
  /// **'Nothing to undo'**
  String get routeNothingToUndo;

  /// No description provided for @routeOpenPreview.
  ///
  /// In en, this message translates to:
  /// **'Open preview'**
  String get routeOpenPreview;

  /// No description provided for @routePageClosed.
  ///
  /// In en, this message translates to:
  /// **'Page is closed'**
  String get routePageClosed;

  /// No description provided for @routePermissionModeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to change permission mode: {error}'**
  String routePermissionModeFailed(String error);

  /// No description provided for @routePinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get routePinned;

  /// No description provided for @routePreviewPathHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a file path, e.g. src/main.dart'**
  String get routePreviewPathHint;

  /// No description provided for @routeRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Rename failed: {error}'**
  String routeRenameFailed(String error);

  /// No description provided for @routeRenameSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename session'**
  String get routeRenameSessionTitle;

  /// No description provided for @routeRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get routeRenamed;

  /// No description provided for @routeRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed'**
  String get routeRequestFailed;

  /// No description provided for @routeRequestFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Request failed. Please try again later'**
  String get routeRequestFailedRetry;

  /// No description provided for @routeRequestFailedWithCode.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String routeRequestFailedWithCode(int code);

  /// No description provided for @routeSelfName.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get routeSelfName;

  /// No description provided for @routeSendFirstBeforeCreate.
  ///
  /// In en, this message translates to:
  /// **'Send a message first to create a session'**
  String get routeSendFirstBeforeCreate;

  /// No description provided for @routeSendFirstMessage.
  ///
  /// In en, this message translates to:
  /// **'Send your first message to create a session'**
  String get routeSendFirstMessage;

  /// No description provided for @routeSessionArchived.
  ///
  /// In en, this message translates to:
  /// **'Session archived'**
  String get routeSessionArchived;

  /// No description provided for @routeSessionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Session deleted'**
  String get routeSessionDeleted;

  /// No description provided for @routeSessionNameHint.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get routeSessionNameHint;

  /// No description provided for @routeSessionRestored.
  ///
  /// In en, this message translates to:
  /// **'Session restored'**
  String get routeSessionRestored;

  /// No description provided for @routeSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get routeSessionTitle;

  /// No description provided for @routeSideChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Side chat {count}'**
  String routeSideChatTitle(int count);

  /// No description provided for @routeToolMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get routeToolMembers;

  /// No description provided for @routeToolPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview file'**
  String get routeToolPreview;

  /// No description provided for @routeToolQueue.
  ///
  /// In en, this message translates to:
  /// **'Message queue'**
  String get routeToolQueue;

  /// No description provided for @routeToolSubtasks.
  ///
  /// In en, this message translates to:
  /// **'Subtasks'**
  String get routeToolSubtasks;

  /// No description provided for @routeUndoFailed.
  ///
  /// In en, this message translates to:
  /// **'Undo failed: {error}'**
  String routeUndoFailed(String error);

  /// No description provided for @routeUnknownHostLink.
  ///
  /// In en, this message translates to:
  /// **'This link points to a device that hasn\'t been added yet'**
  String get routeUnknownHostLink;

  /// No description provided for @routeUnpinned.
  ///
  /// In en, this message translates to:
  /// **'Unpinned'**
  String get routeUnpinned;

  /// No description provided for @routeUnsupportedCommand.
  ///
  /// In en, this message translates to:
  /// **'Command not supported yet'**
  String get routeUnsupportedCommand;

  /// No description provided for @routeUpdateModelFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update model: {error}'**
  String routeUpdateModelFailed(String error);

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

  /// No description provided for @shellDetailEmpty.
  ///
  /// In en, this message translates to:
  /// **'Select a conversation on the left'**
  String get shellDetailEmpty;

  /// No description provided for @shellLoggedOutDraftsKept.
  ///
  /// In en, this message translates to:
  /// **'Signed out. Local drafts are kept'**
  String get shellLoggedOutDraftsKept;

  /// No description provided for @shellProjectsAddHost.
  ///
  /// In en, this message translates to:
  /// **'Add device'**
  String get shellProjectsAddHost;

  /// No description provided for @shellProjectsCollabHint.
  ///
  /// In en, this message translates to:
  /// **'Team projects are available in collab mode'**
  String get shellProjectsCollabHint;

  /// No description provided for @shellProjectsNoHost.
  ///
  /// In en, this message translates to:
  /// **'Add a device under Devices first'**
  String get shellProjectsNoHost;

  /// No description provided for @shellProjectsSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get shellProjectsSwitch;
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
