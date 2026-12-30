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
  String get compAttachCamera => 'Camera';

  @override
  String get compAttachFile => 'File';

  @override
  String get compAttachGallery => 'Photo library';

  @override
  String get compAttachmentPendingHint => 'Uploading attachments, please wait';

  @override
  String get compBuiltinCommandsTitle => 'Built-in commands';

  @override
  String get compCmdCompactArgHint => 'Optional compaction instructions';

  @override
  String get compCmdCompactDesc => 'Compact the current session context';

  @override
  String get compCmdForkDesc => 'Fork the current session';

  @override
  String get compCmdGoalArgHint => 'Goal description';

  @override
  String get compCmdGoalDesc => 'Set the session goal';

  @override
  String get compCmdPlanDesc => 'Toggle Plan mode';

  @override
  String get compCmdReloadDesc => 'Reload the session';

  @override
  String get compCmdSwarmDesc => 'Toggle Swarm mode';

  @override
  String get compCmdUndoDesc => 'Undo the last turn';

  @override
  String get compCommandSearchHint => 'Type a command or search skills';

  @override
  String get compCommandTooltip => 'Commands';

  @override
  String get compConfirm => 'Confirm';

  @override
  String get compDraftAutosaved => 'Draft saved automatically';

  @override
  String get compEditingStatus => 'Editing…';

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
}
