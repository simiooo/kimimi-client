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

  /// No description provided for @accountActionDemote.
  ///
  /// In en, this message translates to:
  /// **'Make member'**
  String get accountActionDemote;

  /// No description provided for @accountActionDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable account'**
  String get accountActionDisable;

  /// No description provided for @accountActionEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable account'**
  String get accountActionEnable;

  /// No description provided for @accountActionPromote.
  ///
  /// In en, this message translates to:
  /// **'Make admin'**
  String get accountActionPromote;

  /// No description provided for @accountActionResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get accountActionResetPassword;

  /// No description provided for @accountCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get accountCopiedSnack;

  /// No description provided for @accountCreateSubmit.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get accountCreateSubmit;

  /// No description provided for @accountCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get accountCreateTitle;

  /// No description provided for @accountCreateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get accountCreateTooltip;

  /// No description provided for @accountCreatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Account created'**
  String get accountCreatedSnack;

  /// No description provided for @accountCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating…'**
  String get accountCreating;

  /// No description provided for @accountDemotedSnack.
  ///
  /// In en, this message translates to:
  /// **'Now a member'**
  String get accountDemotedSnack;

  /// No description provided for @accountDisableConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get accountDisableConfirmAction;

  /// No description provided for @accountDisableConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The member won\'t be able to sign in until you enable the account again.'**
  String get accountDisableConfirmBody;

  /// No description provided for @accountDisableConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable this account?'**
  String get accountDisableConfirmTitle;

  /// No description provided for @accountDisabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Account disabled'**
  String get accountDisabledSnack;

  /// No description provided for @accountDisabledTag.
  ///
  /// In en, this message translates to:
  /// **' · Disabled'**
  String get accountDisabledTag;

  /// No description provided for @accountEnabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Account enabled'**
  String get accountEnabledSnack;

  /// No description provided for @accountErrorCannotDisableSelf.
  ///
  /// In en, this message translates to:
  /// **'You can\'t disable your own account'**
  String get accountErrorCannotDisableSelf;

  /// No description provided for @accountErrorInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Please check what you entered'**
  String get accountErrorInvalidInput;

  /// No description provided for @accountErrorLastAdmin.
  ///
  /// In en, this message translates to:
  /// **'At least one admin must remain'**
  String get accountErrorLastAdmin;

  /// No description provided for @accountErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network connection failed. Please try again.'**
  String get accountErrorNetwork;

  /// No description provided for @accountErrorOldPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Current password is incorrect'**
  String get accountErrorOldPasswordMismatch;

  /// No description provided for @accountErrorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get accountErrorUnauthorized;

  /// No description provided for @accountErrorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get accountErrorUnknown;

  /// No description provided for @accountErrorUserNotFound.
  ///
  /// In en, this message translates to:
  /// **'That member no longer exists'**
  String get accountErrorUserNotFound;

  /// No description provided for @accountErrorUsernameTaken.
  ///
  /// In en, this message translates to:
  /// **'That username is already taken'**
  String get accountErrorUsernameTaken;

  /// No description provided for @accountErrorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'That password is too weak. Use at least 8 characters.'**
  String get accountErrorWeakPassword;

  /// No description provided for @accountInviteCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy invite code'**
  String get accountInviteCopyCode;

  /// No description provided for @accountInviteCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy invite link'**
  String get accountInviteCopyLink;

  /// No description provided for @accountInviteCreateOpen.
  ///
  /// In en, this message translates to:
  /// **'New invite'**
  String get accountInviteCreateOpen;

  /// No description provided for @accountInviteCreateSubmit.
  ///
  /// In en, this message translates to:
  /// **'Create invite code'**
  String get accountInviteCreateSubmit;

  /// No description provided for @accountInviteCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'New invite'**
  String get accountInviteCreateTitle;

  /// No description provided for @accountInviteCreatedHint.
  ///
  /// In en, this message translates to:
  /// **'This code is shown only once. Copy it now.'**
  String get accountInviteCreatedHint;

  /// No description provided for @accountInviteCreatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite code created'**
  String get accountInviteCreatedTitle;

  /// No description provided for @accountInviteCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating…'**
  String get accountInviteCreating;

  /// No description provided for @accountInviteEmpty.
  ///
  /// In en, this message translates to:
  /// **'No invite codes yet'**
  String get accountInviteEmpty;

  /// No description provided for @accountInviteExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get accountInviteExpired;

  /// No description provided for @accountInviteExpiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires {month}/{day}'**
  String accountInviteExpiresAt(int day, int month);

  /// No description provided for @accountInviteExpiry24h.
  ///
  /// In en, this message translates to:
  /// **'24 hours'**
  String get accountInviteExpiry24h;

  /// No description provided for @accountInviteExpiry72h.
  ///
  /// In en, this message translates to:
  /// **'72 hours'**
  String get accountInviteExpiry72h;

  /// No description provided for @accountInviteExpiry7d.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get accountInviteExpiry7d;

  /// No description provided for @accountInviteExpiryLabel.
  ///
  /// In en, this message translates to:
  /// **'Valid for'**
  String get accountInviteExpiryLabel;

  /// No description provided for @accountInviteMaxUsesHint.
  ///
  /// In en, this message translates to:
  /// **'Default is 1'**
  String get accountInviteMaxUsesHint;

  /// No description provided for @accountInviteMaxUsesInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to 999'**
  String get accountInviteMaxUsesInvalid;

  /// No description provided for @accountInviteMaxUsesLabel.
  ///
  /// In en, this message translates to:
  /// **'Number of uses'**
  String get accountInviteMaxUsesLabel;

  /// No description provided for @accountInviteRevokeAction.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get accountInviteRevokeAction;

  /// No description provided for @accountInviteRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get accountInviteRevoked;

  /// No description provided for @accountInviteRevokedSnack.
  ///
  /// In en, this message translates to:
  /// **'Invite revoked'**
  String get accountInviteRevokedSnack;

  /// No description provided for @accountInviteRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin invite'**
  String get accountInviteRoleAdmin;

  /// No description provided for @accountInviteRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member invite'**
  String get accountInviteRoleMember;

  /// No description provided for @accountInviteSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite codes'**
  String get accountInviteSectionTitle;

  /// No description provided for @accountInviteUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} of {max} used'**
  String accountInviteUsage(int max, int used);

  /// No description provided for @accountListEmpty.
  ///
  /// In en, this message translates to:
  /// **'No members yet'**
  String get accountListEmpty;

  /// No description provided for @accountListForbidden.
  ///
  /// In en, this message translates to:
  /// **'Only admins can manage members'**
  String get accountListForbidden;

  /// No description provided for @accountListLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load · Tap to retry'**
  String get accountListLoadFailed;

  /// No description provided for @accountManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'Account management'**
  String get accountManagementTitle;

  /// No description provided for @accountMeSuffix.
  ///
  /// In en, this message translates to:
  /// **' (you)'**
  String get accountMeSuffix;

  /// No description provided for @accountMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count} members'**
  String accountMemberCount(int count);

  /// No description provided for @accountNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get accountNewPasswordLabel;

  /// No description provided for @accountPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get accountPasswordHint;

  /// No description provided for @accountPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Initial password'**
  String get accountPasswordLabel;

  /// No description provided for @accountPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get accountPasswordTooShort;

  /// No description provided for @accountPromotedSnack.
  ///
  /// In en, this message translates to:
  /// **'Now an admin'**
  String get accountPromotedSnack;

  /// No description provided for @accountResetPasswordDone.
  ///
  /// In en, this message translates to:
  /// **'Password reset. The member needs to sign in again.'**
  String get accountResetPasswordDone;

  /// No description provided for @accountResetPasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get accountResetPasswordSubmit;

  /// No description provided for @accountResetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get accountResetPasswordTitle;

  /// No description provided for @accountRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get accountRoleAdmin;

  /// No description provided for @accountRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get accountRoleLabel;

  /// No description provided for @accountRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get accountRoleMember;

  /// No description provided for @accountSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get accountSectionTitle;

  /// No description provided for @accountUserMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'Manage member'**
  String get accountUserMenuTooltip;

  /// No description provided for @accountUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a username'**
  String get accountUsernameHint;

  /// No description provided for @accountUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get accountUsernameLabel;

  /// No description provided for @accountUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a username'**
  String get accountUsernameRequired;

  /// No description provided for @adminAllowInterruptLabel.
  ///
  /// In en, this message translates to:
  /// **'Allow interrupting running sessions on restart'**
  String get adminAllowInterruptLabel;

  /// No description provided for @adminAutoScrollLogs.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll to bottom'**
  String get adminAutoScrollLogs;

  /// No description provided for @adminBacklogFrames.
  ///
  /// In en, this message translates to:
  /// **'Backlog {lag}'**
  String adminBacklogFrames(String lag);

  /// No description provided for @adminBusyRestartBodyCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sessions are currently running:'**
  String adminBusyRestartBodyCount(int count);

  /// No description provided for @adminBusyRestartBodyEmpty.
  ///
  /// In en, this message translates to:
  /// **'A session is currently running.'**
  String get adminBusyRestartBodyEmpty;

  /// No description provided for @adminBusyRestartConfirm.
  ///
  /// In en, this message translates to:
  /// **'Forcing a restart will interrupt these turns. Continue with the restart?'**
  String get adminBusyRestartConfirm;

  /// No description provided for @adminBusyRestartTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions are still running'**
  String get adminBusyRestartTitle;

  /// No description provided for @adminConnectedDuration.
  ///
  /// In en, this message translates to:
  /// **'Connected {duration}'**
  String adminConnectedDuration(String duration);

  /// No description provided for @adminConnectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Online connections ({count})'**
  String adminConnectionsTitle(int count);

  /// No description provided for @adminDiagnosticsSaved.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics bundle ready ({size}): {fileName}'**
  String adminDiagnosticsSaved(String fileName, String size);

  /// No description provided for @adminDisconnectAction.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get adminDisconnectAction;

  /// No description provided for @adminDisconnectBody.
  ///
  /// In en, this message translates to:
  /// **'This will disconnect \"{device}\".'**
  String adminDisconnectBody(String device);

  /// No description provided for @adminDisconnectDone.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get adminDisconnectDone;

  /// No description provided for @adminDisconnectDoneRevoked.
  ///
  /// In en, this message translates to:
  /// **'Disconnected and signed the user out everywhere'**
  String get adminDisconnectDoneRevoked;

  /// No description provided for @adminDisconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Disconnect failed: {error}'**
  String adminDisconnectFailed(String error);

  /// No description provided for @adminDisconnectLocalTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect this device?'**
  String get adminDisconnectLocalTitle;

  /// No description provided for @adminDisconnectLocalWarning.
  ///
  /// In en, this message translates to:
  /// **'This is the current device\'s connection. Disconnecting will take it offline immediately.'**
  String get adminDisconnectLocalWarning;

  /// No description provided for @adminDisconnectRevokeLabel.
  ///
  /// In en, this message translates to:
  /// **'Also sign this user out everywhere'**
  String get adminDisconnectRevokeLabel;

  /// No description provided for @adminDisconnectRevokeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The user will need to sign in again'**
  String get adminDisconnectRevokeSubtitle;

  /// No description provided for @adminDisconnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect?'**
  String get adminDisconnectTitle;

  /// No description provided for @adminDownloadAndShare.
  ///
  /// In en, this message translates to:
  /// **'Download & save/share'**
  String get adminDownloadAndShare;

  /// No description provided for @adminDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to download diagnostics bundle: {error}'**
  String adminDownloadFailed(String error);

  /// No description provided for @adminDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get adminDownloading;

  /// No description provided for @adminEnterSessionId.
  ///
  /// In en, this message translates to:
  /// **'Enter a session ID'**
  String get adminEnterSessionId;

  /// No description provided for @adminErrorSeparator.
  ///
  /// In en, this message translates to:
  /// **'; '**
  String get adminErrorSeparator;

  /// No description provided for @adminEventsTitle.
  ///
  /// In en, this message translates to:
  /// **'Governance events'**
  String get adminEventsTitle;

  /// No description provided for @adminExportCardBody.
  ///
  /// In en, this message translates to:
  /// **'Generates a redacted diagnostics bundle (summary, config, runtime state, metrics, connection records, events and log excerpts). Valid for 10 minutes; at most 2 exports per 5 minutes.'**
  String get adminExportCardBody;

  /// No description provided for @adminExportCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Export diagnostics ZIP'**
  String get adminExportCardTitle;

  /// No description provided for @adminExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String adminExportFailed(String error);

  /// No description provided for @adminExportId.
  ///
  /// In en, this message translates to:
  /// **'Bundle ID: {id}'**
  String adminExportId(String id);

  /// No description provided for @adminExportRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics exports are too frequent. Please try again in 5 minutes.'**
  String get adminExportRateLimited;

  /// No description provided for @adminExportReady.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics bundle ready'**
  String get adminExportReady;

  /// No description provided for @adminExportReadyUntil.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics bundle ready, valid until {time}'**
  String adminExportReadyUntil(String time);

  /// No description provided for @adminExporting.
  ///
  /// In en, this message translates to:
  /// **'Generating diagnostics bundle…'**
  String get adminExporting;

  /// No description provided for @adminExternalModeHint.
  ///
  /// In en, this message translates to:
  /// **'The service is managed externally, so it cannot be started or stopped here. Restart it via systemd / Docker.'**
  String get adminExternalModeHint;

  /// No description provided for @adminFailedJobsTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed jobs ({count})'**
  String adminFailedJobsTitle(int count);

  /// No description provided for @adminForbiddenDescription.
  ///
  /// In en, this message translates to:
  /// **'This account is not an administrator and cannot view admin data.'**
  String get adminForbiddenDescription;

  /// No description provided for @adminForbiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator access required (403)'**
  String get adminForbiddenTitle;

  /// No description provided for @adminForceRestart.
  ///
  /// In en, this message translates to:
  /// **'Force restart'**
  String get adminForceRestart;

  /// No description provided for @adminForceResubscribe.
  ///
  /// In en, this message translates to:
  /// **'Force resubscribe'**
  String get adminForceResubscribe;

  /// No description provided for @adminHideArgs.
  ///
  /// In en, this message translates to:
  /// **'Hide args'**
  String get adminHideArgs;

  /// No description provided for @adminInfoPair.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String adminInfoPair(String label, String value);

  /// No description provided for @adminJobErrors.
  ///
  /// In en, this message translates to:
  /// **'Error: {errors}'**
  String adminJobErrors(String errors);

  /// No description provided for @adminJobMeta.
  ///
  /// In en, this message translates to:
  /// **'Job #{jobId} · Queue {queue} · {state} · Attempt {attempt}/{maxAttempts}'**
  String adminJobMeta(
    String attempt,
    String jobId,
    String maxAttempts,
    String queue,
    String state,
  );

  /// No description provided for @adminJobRetrySubmitted.
  ///
  /// In en, this message translates to:
  /// **'Job retry submitted'**
  String get adminJobRetrySubmitted;

  /// No description provided for @adminLabelHostConnection.
  ///
  /// In en, this message translates to:
  /// **'Device connection'**
  String get adminLabelHostConnection;

  /// No description provided for @adminLabelHostVersion.
  ///
  /// In en, this message translates to:
  /// **'Device version'**
  String get adminLabelHostVersion;

  /// No description provided for @adminLabelMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get adminLabelMode;

  /// No description provided for @adminLabelRestartTotal.
  ///
  /// In en, this message translates to:
  /// **'Restarts'**
  String get adminLabelRestartTotal;

  /// No description provided for @adminLabelStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminLabelStatus;

  /// No description provided for @adminLabelUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get adminLabelUptime;

  /// No description provided for @adminLatencyValue.
  ///
  /// In en, this message translates to:
  /// **'Latency {rtt}'**
  String adminLatencyValue(String rtt);

  /// No description provided for @adminLiveDiagOff.
  ///
  /// In en, this message translates to:
  /// **'Receives live metrics only on this page and stops when you leave'**
  String get adminLiveDiagOff;

  /// No description provided for @adminLiveDiagOn.
  ///
  /// In en, this message translates to:
  /// **'Live diagnostics on (continuously reporting runtime metrics)'**
  String get adminLiveDiagOn;

  /// No description provided for @adminLiveDiagTitle.
  ///
  /// In en, this message translates to:
  /// **'On-demand live diagnostics stream'**
  String get adminLiveDiagTitle;

  /// No description provided for @adminLoadEarlier.
  ///
  /// In en, this message translates to:
  /// **'Load earlier'**
  String get adminLoadEarlier;

  /// No description provided for @adminLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get adminLoadFailed;

  /// No description provided for @adminLoadMoreEventsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load earlier events: {error}'**
  String adminLoadMoreEventsFailed(String error);

  /// No description provided for @adminLogsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load logs: {error}'**
  String adminLogsLoadFailed(String error);

  /// No description provided for @adminLogsTailLabel.
  ///
  /// In en, this message translates to:
  /// **'Line count'**
  String get adminLogsTailLabel;

  /// No description provided for @adminMoreSessions.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more sessions'**
  String adminMoreSessions(int count);

  /// No description provided for @adminNoConnections.
  ///
  /// In en, this message translates to:
  /// **'No online connections'**
  String get adminNoConnections;

  /// No description provided for @adminNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No governance events'**
  String get adminNoEvents;

  /// No description provided for @adminNoFailedJobs.
  ///
  /// In en, this message translates to:
  /// **'No failed jobs'**
  String get adminNoFailedJobs;

  /// No description provided for @adminNoLogs.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get adminNoLogs;

  /// No description provided for @adminNoQueues.
  ///
  /// In en, this message translates to:
  /// **'No queue data'**
  String get adminNoQueues;

  /// No description provided for @adminNoSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'No subscribed sessions'**
  String get adminNoSubscriptions;

  /// No description provided for @adminOverviewCacheSize.
  ///
  /// In en, this message translates to:
  /// **'Cache size'**
  String get adminOverviewCacheSize;

  /// No description provided for @adminOverviewDbSize.
  ///
  /// In en, this message translates to:
  /// **'Database size'**
  String get adminOverviewDbSize;

  /// No description provided for @adminOverviewDiskAvailable.
  ///
  /// In en, this message translates to:
  /// **'Disk available'**
  String get adminOverviewDiskAvailable;

  /// No description provided for @adminOverviewHealthTitle.
  ///
  /// In en, this message translates to:
  /// **'Process health'**
  String get adminOverviewHealthTitle;

  /// No description provided for @adminOverviewMetricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Runtime metrics'**
  String get adminOverviewMetricsTitle;

  /// No description provided for @adminOverviewOnlineClients.
  ///
  /// In en, this message translates to:
  /// **'Online connections'**
  String get adminOverviewOnlineClients;

  /// No description provided for @adminOverviewOutboxBacklog.
  ///
  /// In en, this message translates to:
  /// **'Undelivered backlog'**
  String get adminOverviewOutboxBacklog;

  /// No description provided for @adminOverviewOutboxFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed deliveries'**
  String get adminOverviewOutboxFailed;

  /// No description provided for @adminOverviewUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get adminOverviewUptime;

  /// No description provided for @adminOverviewVersion.
  ///
  /// In en, this message translates to:
  /// **'Service version'**
  String get adminOverviewVersion;

  /// No description provided for @adminProbeLiveness.
  ///
  /// In en, this message translates to:
  /// **'Liveness check'**
  String get adminProbeLiveness;

  /// No description provided for @adminProbeReadiness.
  ///
  /// In en, this message translates to:
  /// **'Readiness check'**
  String get adminProbeReadiness;

  /// No description provided for @adminProbeStartup.
  ///
  /// In en, this message translates to:
  /// **'Startup check'**
  String get adminProbeStartup;

  /// No description provided for @adminProcessCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Process status'**
  String get adminProcessCardTitle;

  /// No description provided for @adminProcessLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'Process logs'**
  String get adminProcessLogsTitle;

  /// No description provided for @adminProcessRestartAccepted.
  ///
  /// In en, this message translates to:
  /// **'Process restart accepted'**
  String get adminProcessRestartAccepted;

  /// No description provided for @adminProcessRestartButton.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get adminProcessRestartButton;

  /// No description provided for @adminProcessRestartFailed.
  ///
  /// In en, this message translates to:
  /// **'Restart failed: {error}'**
  String adminProcessRestartFailed(String error);

  /// No description provided for @adminProcessRestarted.
  ///
  /// In en, this message translates to:
  /// **'Process restarted'**
  String get adminProcessRestarted;

  /// No description provided for @adminProcessRestartingAction.
  ///
  /// In en, this message translates to:
  /// **'Restarting process…'**
  String get adminProcessRestartingAction;

  /// No description provided for @adminProcessStartAccepted.
  ///
  /// In en, this message translates to:
  /// **'Process start accepted'**
  String get adminProcessStartAccepted;

  /// No description provided for @adminProcessStartButton.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get adminProcessStartButton;

  /// No description provided for @adminProcessStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Start failed: {error}'**
  String adminProcessStartFailed(String error);

  /// No description provided for @adminProcessStarted.
  ///
  /// In en, this message translates to:
  /// **'Process started'**
  String get adminProcessStarted;

  /// No description provided for @adminProcessStartingAction.
  ///
  /// In en, this message translates to:
  /// **'Starting process…'**
  String get adminProcessStartingAction;

  /// No description provided for @adminProcessStopAccepted.
  ///
  /// In en, this message translates to:
  /// **'Process stop accepted'**
  String get adminProcessStopAccepted;

  /// No description provided for @adminProcessStopButton.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get adminProcessStopButton;

  /// No description provided for @adminProcessStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Stop failed: {error}'**
  String adminProcessStopFailed(String error);

  /// No description provided for @adminProcessStopped.
  ///
  /// In en, this message translates to:
  /// **'Process stopped'**
  String get adminProcessStopped;

  /// No description provided for @adminProcessStoppingAction.
  ///
  /// In en, this message translates to:
  /// **'Stopping process…'**
  String get adminProcessStoppingAction;

  /// No description provided for @adminQueueAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get adminQueueAvailable;

  /// No description provided for @adminQueuesTitle.
  ///
  /// In en, this message translates to:
  /// **'Queues & failed jobs'**
  String get adminQueuesTitle;

  /// No description provided for @adminRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get adminRefresh;

  /// No description provided for @adminRefreshEvents.
  ///
  /// In en, this message translates to:
  /// **'Refresh events'**
  String get adminRefreshEvents;

  /// No description provided for @adminRefreshLogs.
  ///
  /// In en, this message translates to:
  /// **'Refresh logs'**
  String get adminRefreshLogs;

  /// No description provided for @adminRefreshQueues.
  ///
  /// In en, this message translates to:
  /// **'Refresh queues'**
  String get adminRefreshQueues;

  /// No description provided for @adminRemoteAddrLabel.
  ///
  /// In en, this message translates to:
  /// **'Remote {addr}'**
  String adminRemoteAddrLabel(String addr);

  /// No description provided for @adminRequestFailedWithCode.
  ///
  /// In en, this message translates to:
  /// **'Request failed (code {code})'**
  String adminRequestFailedWithCode(int code);

  /// No description provided for @adminResubscribeCardBody.
  ///
  /// In en, this message translates to:
  /// **'Forces the session to resubscribe and resend its snapshot, recovering a single stuck session in place.'**
  String get adminResubscribeCardBody;

  /// No description provided for @adminResubscribeCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Force resubscribe session'**
  String get adminResubscribeCardTitle;

  /// No description provided for @adminResubscribeDone.
  ///
  /// In en, this message translates to:
  /// **'Forced resubscribe triggered for session {id}'**
  String adminResubscribeDone(String id);

  /// No description provided for @adminResubscribeError.
  ///
  /// In en, this message translates to:
  /// **'Resubscribe failed: {error}'**
  String adminResubscribeError(String error);

  /// No description provided for @adminResubscribeFailed.
  ///
  /// In en, this message translates to:
  /// **'Session {id} could not be resubscribed'**
  String adminResubscribeFailed(String id);

  /// No description provided for @adminResubscribing.
  ///
  /// In en, this message translates to:
  /// **'Resubscribing…'**
  String get adminResubscribing;

  /// No description provided for @adminRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed: {error}'**
  String adminRetryFailed(String error);

  /// No description provided for @adminSegConnections.
  ///
  /// In en, this message translates to:
  /// **'Clients'**
  String get adminSegConnections;

  /// No description provided for @adminSegDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get adminSegDiagnostics;

  /// No description provided for @adminSegEvents.
  ///
  /// In en, this message translates to:
  /// **'Queues'**
  String get adminSegEvents;

  /// No description provided for @adminSegOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminSegOverview;

  /// No description provided for @adminSegProcess.
  ///
  /// In en, this message translates to:
  /// **'Process'**
  String get adminSegProcess;

  /// No description provided for @adminSessionCandidates.
  ///
  /// In en, this message translates to:
  /// **'Candidate sessions'**
  String get adminSessionCandidates;

  /// No description provided for @adminSessionIdHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the session ID to recover'**
  String get adminSessionIdHint;

  /// No description provided for @adminSessionIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Session ID'**
  String get adminSessionIdLabel;

  /// No description provided for @adminSessionLabel.
  ///
  /// In en, this message translates to:
  /// **'Session {id}'**
  String adminSessionLabel(String id);

  /// No description provided for @adminSessionTitleWithId.
  ///
  /// In en, this message translates to:
  /// **'{id} ({title})'**
  String adminSessionTitleWithId(String id, String title);

  /// No description provided for @adminShowArgs.
  ///
  /// In en, this message translates to:
  /// **'View args'**
  String get adminShowArgs;

  /// No description provided for @adminStopConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop now'**
  String get adminStopConfirm;

  /// No description provided for @adminStopDialogBody.
  ///
  /// In en, this message translates to:
  /// **'A graceful stop signal is sent first; the process group is then terminated forcibly after the timeout.'**
  String get adminStopDialogBody;

  /// No description provided for @adminStopDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop service process'**
  String get adminStopDialogTitle;

  /// No description provided for @adminStopGraceError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number of seconds'**
  String get adminStopGraceError;

  /// No description provided for @adminStopGraceLabel.
  ///
  /// In en, this message translates to:
  /// **'Graceful stop wait (seconds)'**
  String get adminStopGraceLabel;

  /// No description provided for @adminSubscriptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions ({count})'**
  String adminSubscriptionsTitle(int count);

  /// No description provided for @adminTabConnections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get adminTabConnections;

  /// No description provided for @adminTabDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get adminTabDiagnostics;

  /// No description provided for @adminTabEvents.
  ///
  /// In en, this message translates to:
  /// **'Events & Queues'**
  String get adminTabEvents;

  /// No description provided for @adminTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminTabOverview;

  /// No description provided for @adminTabProcess.
  ///
  /// In en, this message translates to:
  /// **'Process'**
  String get adminTabProcess;

  /// No description provided for @adminTagCurrentUser.
  ///
  /// In en, this message translates to:
  /// **'Current user'**
  String get adminTagCurrentUser;

  /// No description provided for @adminTagLocalConnection.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get adminTagLocalConnection;

  /// No description provided for @adminTagSlowClient.
  ///
  /// In en, this message translates to:
  /// **'Slow client'**
  String get adminTagSlowClient;

  /// No description provided for @adminUnknownDevice.
  ///
  /// In en, this message translates to:
  /// **'Unknown device'**
  String get adminUnknownDevice;

  /// No description provided for @adminUnnamedSession.
  ///
  /// In en, this message translates to:
  /// **'Untitled session'**
  String get adminUnnamedSession;

  /// No description provided for @adminUpdateApplyButton.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get adminUpdateApplyButton;

  /// No description provided for @adminUpdateApplying.
  ///
  /// In en, this message translates to:
  /// **'Updating and restarting connection service…'**
  String get adminUpdateApplying;

  /// No description provided for @adminUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Version {version} available'**
  String adminUpdateAvailable(String version);

  /// No description provided for @adminUpdateCheckButton.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get adminUpdateCheckButton;

  /// No description provided for @adminUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get adminUpdateChecking;

  /// No description provided for @adminUpdateConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get adminUpdateConfirmAction;

  /// No description provided for @adminUpdateConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Updates to {version}. Only the connection service on your computer restarts briefly (about 5–15 seconds). Running Kimi CLI tasks are not interrupted or restarted, and a failed start rolls back automatically.'**
  String adminUpdateConfirmBody(String version);

  /// No description provided for @adminUpdateConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Update background service'**
  String get adminUpdateConfirmTitle;

  /// No description provided for @adminUpdateCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current {version}'**
  String adminUpdateCurrentVersion(String version);

  /// No description provided for @adminUpdateDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'Detail: {detail}'**
  String adminUpdateDetailLabel(String detail);

  /// No description provided for @adminUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update didn\'t complete; current version is still running'**
  String get adminUpdateFailed;

  /// No description provided for @adminUpdateLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load update status'**
  String get adminUpdateLoadFailed;

  /// No description provided for @adminUpdatePlatformUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Automatic update package is unavailable for this platform'**
  String get adminUpdatePlatformUnsupported;

  /// No description provided for @adminUpdatePollingReconnectHint.
  ///
  /// In en, this message translates to:
  /// **'Brief disconnection during restart is normal; reconnecting…'**
  String get adminUpdatePollingReconnectHint;

  /// No description provided for @adminUpdateRolledBack.
  ///
  /// In en, this message translates to:
  /// **'New version failed to start; restored {version}'**
  String adminUpdateRolledBack(String version);

  /// No description provided for @adminUpdateSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Updated to {version}'**
  String adminUpdateSucceeded(String version);

  /// No description provided for @adminUpdateSupervisedRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'Change serve to supervise in the startup command on your computer and restart the service to enable one-tap updates here (works on Windows, macOS, and Linux).'**
  String get adminUpdateSupervisedRequiredBody;

  /// No description provided for @adminUpdateSupervisedRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Managed update mode not enabled'**
  String get adminUpdateSupervisedRequiredTitle;

  /// No description provided for @adminUpdateTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Timed out confirming update status; refresh later to check'**
  String get adminUpdateTimedOut;

  /// No description provided for @adminUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Version update'**
  String get adminUpdateTitle;

  /// No description provided for @adminUpdateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date'**
  String get adminUpdateUpToDate;

  /// No description provided for @adminUserLabel.
  ///
  /// In en, this message translates to:
  /// **'User {id}'**
  String adminUserLabel(String id);

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Kimi'**
  String get appTitle;

  /// No description provided for @appUpdateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'New version available'**
  String get appUpdateAvailableTitle;

  /// No description provided for @appUpdateCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get appUpdateCancelAction;

  /// No description provided for @appUpdateCheckAction.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get appUpdateCheckAction;

  /// No description provided for @appUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get appUpdateChecking;

  /// No description provided for @appUpdateCurrentVersionLine.
  ///
  /// In en, this message translates to:
  /// **'Current version {version}'**
  String appUpdateCurrentVersionLine(String version);

  /// No description provided for @appUpdateDownloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download & install'**
  String get appUpdateDownloadAction;

  /// No description provided for @appUpdateDownloadDoneHint.
  ///
  /// In en, this message translates to:
  /// **'Package verified and ready. Tap Install now.'**
  String get appUpdateDownloadDoneHint;

  /// No description provided for @appUpdateDownloadingFooter.
  ///
  /// In en, this message translates to:
  /// **'Updating {percent}%'**
  String appUpdateDownloadingFooter(int percent);

  /// No description provided for @appUpdateDownloadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String appUpdateDownloadingProgress(int percent);

  /// No description provided for @appUpdateErrorChecksum.
  ///
  /// In en, this message translates to:
  /// **'Package verification failed. Please download again.'**
  String get appUpdateErrorChecksum;

  /// No description provided for @appUpdateErrorDownload.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check your connection and try again.'**
  String get appUpdateErrorDownload;

  /// No description provided for @appUpdateErrorInstall.
  ///
  /// In en, this message translates to:
  /// **'Could not start installer. Open the download page in a browser.'**
  String get appUpdateErrorInstall;

  /// No description provided for @appUpdateErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Check failed. Check your connection and try again.'**
  String get appUpdateErrorNetwork;

  /// No description provided for @appUpdateErrorNoApk.
  ///
  /// In en, this message translates to:
  /// **'No matching package for this device'**
  String get appUpdateErrorNoApk;

  /// No description provided for @appUpdateInstallPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'Allow this app to install apps in system settings, then return to continue.'**
  String get appUpdateInstallPermissionHint;

  /// No description provided for @appUpdateNewVersionBadge.
  ///
  /// In en, this message translates to:
  /// **'v{version} available'**
  String appUpdateNewVersionBadge(String version);

  /// No description provided for @appUpdateNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get appUpdateNotesLabel;

  /// No description provided for @appUpdateOpenReleasePage.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get appUpdateOpenReleasePage;

  /// No description provided for @appUpdateReadyAction.
  ///
  /// In en, this message translates to:
  /// **'Install now'**
  String get appUpdateReadyAction;

  /// No description provided for @appUpdateRedownloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get appUpdateRedownloadAction;

  /// No description provided for @appUpdateSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Package size ~{size}'**
  String appUpdateSizeLabel(String size);

  /// No description provided for @appUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'App update'**
  String get appUpdateTitle;

  /// No description provided for @appUpdateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date'**
  String get appUpdateUpToDate;

  /// No description provided for @archivedProjectsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived projects'**
  String get archivedProjectsEmpty;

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

  /// No description provided for @authAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get authAddressLabel;

  /// No description provided for @authAdminUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. admin'**
  String get authAdminUsernameHint;

  /// No description provided for @authAdminUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Admin username'**
  String get authAdminUsernameLabel;

  /// No description provided for @authAdminUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an admin username'**
  String get authAdminUsernameRequired;

  /// No description provided for @authApiLoginFormatError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected sign-in response'**
  String get authApiLoginFormatError;

  /// No description provided for @authApiLoginMissingFields.
  ///
  /// In en, this message translates to:
  /// **'Sign-in response is missing required fields'**
  String get authApiLoginMissingFields;

  /// No description provided for @authApiMeFormatError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected response when loading user info'**
  String get authApiMeFormatError;

  /// No description provided for @authApiRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed'**
  String get authApiRequestFailed;

  /// No description provided for @authApiUserMissingFields.
  ///
  /// In en, this message translates to:
  /// **'User info is missing required fields'**
  String get authApiUserMissingFields;

  /// No description provided for @authBootstrapCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'You can also scan or paste it; case doesn\'t matter'**
  String get authBootstrapCodeHelp;

  /// No description provided for @authBootstrapCodeHint.
  ///
  /// In en, this message translates to:
  /// **'8-character code on your computer screen, e.g. K7M9-2Q4X'**
  String get authBootstrapCodeHint;

  /// No description provided for @authBootstrapCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Setup code is wrong or expired'**
  String get authBootstrapCodeInvalid;

  /// No description provided for @authBootstrapCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Setup code'**
  String get authBootstrapCodeLabel;

  /// No description provided for @authBootstrapCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the setup code'**
  String get authBootstrapCodeRequired;

  /// No description provided for @authBootstrapCodeTooShort.
  ///
  /// In en, this message translates to:
  /// **'Setup code must be at least 6 characters'**
  String get authBootstrapCodeTooShort;

  /// No description provided for @authBootstrapHideCode.
  ///
  /// In en, this message translates to:
  /// **'Hide setup code'**
  String get authBootstrapHideCode;

  /// No description provided for @authBootstrapLinkInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid setup link'**
  String get authBootstrapLinkInvalidFormat;

  /// No description provided for @authBootstrapLinkMissingCode.
  ///
  /// In en, this message translates to:
  /// **'Setup link is missing the setup code'**
  String get authBootstrapLinkMissingCode;

  /// No description provided for @authBootstrapLinkUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported link. Use a kimiapp://bootstrap link.'**
  String get authBootstrapLinkUnsupported;

  /// No description provided for @authBootstrapLinkUnsupportedScheme.
  ///
  /// In en, this message translates to:
  /// **'Only kimiapp://bootstrap links are supported'**
  String get authBootstrapLinkUnsupportedScheme;

  /// No description provided for @authBootstrapPasteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste from clipboard'**
  String get authBootstrapPasteTooltip;

  /// No description provided for @authBootstrapScanTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scan to fill the setup code'**
  String get authBootstrapScanTooltip;

  /// No description provided for @authBootstrapShowCode.
  ///
  /// In en, this message translates to:
  /// **'Show setup code'**
  String get authBootstrapShowCode;

  /// No description provided for @authBootstrapSubmit.
  ///
  /// In en, this message translates to:
  /// **'Finish setup'**
  String get authBootstrapSubmit;

  /// No description provided for @authBootstrapSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Setting up…'**
  String get authBootstrapSubmitting;

  /// No description provided for @authClipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to paste from the clipboard'**
  String get authClipboardEmpty;

  /// No description provided for @authConfirmPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Re-enter password'**
  String get authConfirmPasswordHint;

  /// No description provided for @authConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get authConfirmPasswordLabel;

  /// No description provided for @authConfirmPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password'**
  String get authConfirmPasswordRequired;

  /// No description provided for @authErrorCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get authErrorCancelled;

  /// No description provided for @authErrorFallback.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again later.'**
  String get authErrorFallback;

  /// No description provided for @authErrorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to do this'**
  String get authErrorForbidden;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong username or password'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check the address and network.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Server endpoint not found. Check that the address is correct.'**
  String get authErrorNotFound;

  /// No description provided for @authErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s.'**
  String authErrorRateLimited(int seconds);

  /// No description provided for @authErrorValidation.
  ///
  /// In en, this message translates to:
  /// **'Some details are incorrect. Check and try again.'**
  String get authErrorValidation;

  /// No description provided for @authFlowProbing.
  ///
  /// In en, this message translates to:
  /// **'Checking this computer…'**
  String get authFlowProbing;

  /// No description provided for @authFlowSubtitleBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Create an admin account for first-time use.'**
  String get authFlowSubtitleBootstrap;

  /// No description provided for @authFlowSubtitleInvite.
  ///
  /// In en, this message translates to:
  /// **'Join with an invite code and set up your account.'**
  String get authFlowSubtitleInvite;

  /// No description provided for @authFlowSubtitleLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue where you left off.'**
  String get authFlowSubtitleLogin;

  /// No description provided for @authFlowTabBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get authFlowTabBootstrap;

  /// No description provided for @authFlowTabInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get authFlowTabInvite;

  /// No description provided for @authFlowTabLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authFlowTabLogin;

  /// No description provided for @authFlowTitleBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Set up this computer'**
  String get authFlowTitleBootstrap;

  /// No description provided for @authFlowTitleInvite.
  ///
  /// In en, this message translates to:
  /// **'Register with an invite code'**
  String get authFlowTitleInvite;

  /// No description provided for @authFlowTitleLogin.
  ///
  /// In en, this message translates to:
  /// **'Kimi Remote'**
  String get authFlowTitleLogin;

  /// No description provided for @authHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get authHidePassword;

  /// No description provided for @authInviteCodeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Invite code can\'t be empty'**
  String get authInviteCodeEmpty;

  /// No description provided for @authInviteCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Invite code or paste an invite link'**
  String get authInviteCodeHint;

  /// No description provided for @authInviteCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get authInviteCodeLabel;

  /// No description provided for @authInviteCodeOrLinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid invite code or invite link'**
  String get authInviteCodeOrLinkInvalid;

  /// No description provided for @authInviteCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the invite code'**
  String get authInviteCodeRequired;

  /// No description provided for @authInviteInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invite code is invalid or expired'**
  String get authInviteInvalid;

  /// No description provided for @authInviteLinkEmptyInput.
  ///
  /// In en, this message translates to:
  /// **'Enter an invite code or paste an invite link'**
  String get authInviteLinkEmptyInput;

  /// No description provided for @authInviteLinkInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid invite link'**
  String get authInviteLinkInvalidFormat;

  /// No description provided for @authInviteLinkMissingCode.
  ///
  /// In en, this message translates to:
  /// **'Invite link is missing the invite code'**
  String get authInviteLinkMissingCode;

  /// No description provided for @authInviteLinkParseFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the invite link: {message}'**
  String authInviteLinkParseFailed(String message);

  /// No description provided for @authInviteLinkQrMissingCode.
  ///
  /// In en, this message translates to:
  /// **'The QR code is missing an invite code'**
  String get authInviteLinkQrMissingCode;

  /// No description provided for @authInviteLinkUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported invite link. Use a kimiapp://invite link.'**
  String get authInviteLinkUnsupported;

  /// No description provided for @authInviteLinkUnsupportedScheme.
  ///
  /// In en, this message translates to:
  /// **'Only kimiapp://invite links are supported'**
  String get authInviteLinkUnsupportedScheme;

  /// No description provided for @authInvitePrefillCode.
  ///
  /// In en, this message translates to:
  /// **'Filled in the invite code'**
  String get authInvitePrefillCode;

  /// No description provided for @authInvitePrefillLink.
  ///
  /// In en, this message translates to:
  /// **'Filled in the address and invite code from the link'**
  String get authInvitePrefillLink;

  /// No description provided for @authInviteRegisterFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed. Check that the invite code is valid.'**
  String get authInviteRegisterFailed;

  /// No description provided for @authInviteSubmit.
  ///
  /// In en, this message translates to:
  /// **'Register and sign in'**
  String get authInviteSubmit;

  /// No description provided for @authInviteSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Registering…'**
  String get authInviteSubmitting;

  /// No description provided for @authInviteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask an admin for an invite code, or paste an invite link to fill in the address and code.'**
  String get authInviteSubtitle;

  /// No description provided for @authInviteUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Choose your username'**
  String get authInviteUsernameHint;

  /// No description provided for @authLoginOpenBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Set up admin account'**
  String get authLoginOpenBootstrap;

  /// No description provided for @authLoginOpenInvite.
  ///
  /// In en, this message translates to:
  /// **'Register with invite code'**
  String get authLoginOpenInvite;

  /// No description provided for @authLoginSubmit.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authLoginSubmit;

  /// No description provided for @authLoginSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get authLoginSubmitting;

  /// No description provided for @authPasswordAtLeast8Hint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get authPasswordAtLeast8Hint;

  /// No description provided for @authPasswordAtLeast8Label.
  ///
  /// In en, this message translates to:
  /// **'Password (8+ characters)'**
  String get authPasswordAtLeast8Label;

  /// No description provided for @authPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get authPasswordHint;

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get authPasswordMismatch;

  /// No description provided for @authPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get authPasswordRequired;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get authPasswordTooShort;

  /// No description provided for @authRetryCountdown.
  ///
  /// In en, this message translates to:
  /// **'Try again in {seconds}s'**
  String authRetryCountdown(int seconds);

  /// No description provided for @authShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get authShowPassword;

  /// No description provided for @authUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter username'**
  String get authUsernameHint;

  /// No description provided for @authUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get authUsernameLabel;

  /// No description provided for @authUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your username'**
  String get authUsernameRequired;

  /// No description provided for @bubbleAttCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Local preview cache cleared'**
  String get bubbleAttCacheCleared;

  /// No description provided for @bubbleAttClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear local preview cache'**
  String get bubbleAttClearCache;

  /// No description provided for @changePasswordConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get changePasswordConfirmLabel;

  /// No description provided for @changePasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The new passwords don\'t match'**
  String get changePasswordMismatch;

  /// No description provided for @changePasswordNewHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get changePasswordNewHint;

  /// No description provided for @changePasswordNewLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get changePasswordNewLabel;

  /// No description provided for @changePasswordOldLabel.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get changePasswordOldLabel;

  /// No description provided for @changePasswordOldRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password'**
  String get changePasswordOldRequired;

  /// No description provided for @changePasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordSubmit;

  /// No description provided for @changePasswordSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get changePasswordSubmitting;

  /// No description provided for @changePasswordSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'Password changed'**
  String get changePasswordSuccessSnack;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordTitle;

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

  /// No description provided for @chatBgTaskCountOnly.
  ///
  /// In en, this message translates to:
  /// **'{count} more background tasks are running'**
  String chatBgTaskCountOnly(int count);

  /// No description provided for @chatBgTaskDuration.
  ///
  /// In en, this message translates to:
  /// **'Running for {duration}'**
  String chatBgTaskDuration(String duration);

  /// No description provided for @chatBgTaskRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get chatBgTaskRunning;

  /// No description provided for @chatBgTaskStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get chatBgTaskStop;

  /// No description provided for @chatBgTaskStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get chatBgTaskStopping;

  /// No description provided for @chatBgTasksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No background tasks are running'**
  String get chatBgTasksEmpty;

  /// No description provided for @chatBgTasksPill.
  ///
  /// In en, this message translates to:
  /// **'Tasks {count}'**
  String chatBgTasksPill(int count);

  /// No description provided for @chatBgTasksSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Background tasks'**
  String get chatBgTasksSheetTitle;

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

  /// No description provided for @chatContextAutoCompactBuffer.
  ///
  /// In en, this message translates to:
  /// **'Auto-compact buffer'**
  String get chatContextAutoCompactBuffer;

  /// No description provided for @chatContextAutoCompactBufferHint.
  ///
  /// In en, this message translates to:
  /// **'Context compaction triggers automatically in this buffer zone'**
  String get chatContextAutoCompactBufferHint;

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

  /// No description provided for @chatContextEmpty.
  ///
  /// In en, this message translates to:
  /// **'No context content yet'**
  String get chatContextEmpty;

  /// No description provided for @chatContextFreeSpace.
  ///
  /// In en, this message translates to:
  /// **'Free space'**
  String get chatContextFreeSpace;

  /// No description provided for @chatContextFreeSpaceHint.
  ///
  /// In en, this message translates to:
  /// **'Space available before auto-compaction triggers'**
  String get chatContextFreeSpaceHint;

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

  /// No description provided for @chatContextTotalAmount.
  ///
  /// In en, this message translates to:
  /// **' · {amount} total'**
  String chatContextTotalAmount(String amount);

  /// No description provided for @chatContextUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get chatContextUsageTitle;

  /// No description provided for @chatContextUsedShare.
  ///
  /// In en, this message translates to:
  /// **'Used {share}'**
  String chatContextUsedShare(String share);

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

  /// No description provided for @chatHeaderThinkingShort.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get chatHeaderThinkingShort;

  /// No description provided for @chatHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load history: {error}'**
  String chatHistoryLoadFailed(String error);

  /// No description provided for @chatImageOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get chatImageOriginal;

  /// No description provided for @chatImageOutOfScope.
  ///
  /// In en, this message translates to:
  /// **'Image isn\'t in an accessible folder'**
  String get chatImageOutOfScope;

  /// No description provided for @chatImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get chatImageUnavailable;

  /// No description provided for @chatImageViewOriginal.
  ///
  /// In en, this message translates to:
  /// **'View original'**
  String get chatImageViewOriginal;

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

  /// No description provided for @chatLinkCannotLocateFile.
  ///
  /// In en, this message translates to:
  /// **'Can\'t tell which project this file belongs to yet'**
  String get chatLinkCannotLocateFile;

  /// No description provided for @chatLinkFolderPreviewUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Folder preview isn\'t supported yet'**
  String get chatLinkFolderPreviewUnsupported;

  /// No description provided for @chatLinkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this link right now'**
  String get chatLinkOpenFailed;

  /// No description provided for @chatLinkPreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the preview right now'**
  String get chatLinkPreviewFailed;

  /// No description provided for @chatLinkSkillHint.
  ///
  /// In en, this message translates to:
  /// **'Use skills through the / command'**
  String get chatLinkSkillHint;

  /// No description provided for @chatLinkUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This link type isn\'t supported yet'**
  String get chatLinkUnsupported;

  /// No description provided for @chatLoadEarlierHistory.
  ///
  /// In en, this message translates to:
  /// **'Load earlier messages'**
  String get chatLoadEarlierHistory;

  /// No description provided for @chatLoadOlderFailedReason.
  ///
  /// In en, this message translates to:
  /// **'Network connection failed. Please try again shortly.'**
  String get chatLoadOlderFailedReason;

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
  /// **'Realtime connection lost. Tap to reconnect.'**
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

  /// No description provided for @chatPlanFloatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Plan mode'**
  String get chatPlanFloatingLabel;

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

  /// No description provided for @chatQueueFloatingLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String chatQueueFloatingLabel(int count);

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

  /// No description provided for @chatSwarmPill.
  ///
  /// In en, this message translates to:
  /// **'Subagents {count}'**
  String chatSwarmPill(int count);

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

  /// No description provided for @commonAddDeviceFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a computer first'**
  String get commonAddDeviceFirst;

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

  /// No description provided for @compAttDeleteAttachment.
  ///
  /// In en, this message translates to:
  /// **'Delete attachment'**
  String get compAttDeleteAttachment;

  /// No description provided for @compAttDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Only removes it from this draft. Your original file on your computer is not deleted.'**
  String get compAttDeleteBody;

  /// No description provided for @compAttDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this attachment?'**
  String get compAttDeleteTitle;

  /// No description provided for @compAttDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Attachment details'**
  String get compAttDetailTitle;

  /// No description provided for @compAttKindArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get compAttKindArchive;

  /// No description provided for @compAttKindDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get compAttKindDocument;

  /// No description provided for @compAttKindFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get compAttKindFile;

  /// No description provided for @compAttKindImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get compAttKindImage;

  /// No description provided for @compAttKindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get compAttKindVideo;

  /// No description provided for @compAttMetaDimensions.
  ///
  /// In en, this message translates to:
  /// **'Dimensions'**
  String get compAttMetaDimensions;

  /// No description provided for @compAttMetaSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get compAttMetaSize;

  /// No description provided for @compAttMetaStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get compAttMetaStatus;

  /// No description provided for @compAttMetaType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get compAttMetaType;

  /// No description provided for @compAttStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get compAttStatusFailed;

  /// No description provided for @compAttStatusLocal.
  ///
  /// In en, this message translates to:
  /// **'Pending upload'**
  String get compAttStatusLocal;

  /// No description provided for @compAttStatusMissing.
  ///
  /// In en, this message translates to:
  /// **'Local file cleaned'**
  String get compAttStatusMissing;

  /// No description provided for @compAttStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get compAttStatusReady;

  /// No description provided for @compAttStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get compAttStatusUploading;

  /// No description provided for @compAttachCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get compAttachCamera;

  /// No description provided for @compAttachEmpty.
  ///
  /// In en, this message translates to:
  /// **'{name} is empty or unreadable and was not added'**
  String compAttachEmpty(String name);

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

  /// No description provided for @compAttachLimitImages.
  ///
  /// In en, this message translates to:
  /// **'You can pick up to {max} images at a time. Extra images were not added'**
  String compAttachLimitImages(int max);

  /// No description provided for @compAttachLimitTotal.
  ///
  /// In en, this message translates to:
  /// **'You can add up to {max} attachments at a time. Extra items were not added'**
  String compAttachLimitTotal(int max);

  /// No description provided for @compAttachTooLarge.
  ///
  /// In en, this message translates to:
  /// **'{name} exceeds the {limit} size limit and was not added'**
  String compAttachTooLarge(String limit, String name);

  /// No description provided for @compAttachTooLargeMany.
  ///
  /// In en, this message translates to:
  /// **'{count} files exceed the {limit} size limit and were not added'**
  String compAttachTooLargeMany(int count, String limit);

  /// No description provided for @compAttachUnreadable.
  ///
  /// In en, this message translates to:
  /// **'{count} files couldn\'t be read and were skipped'**
  String compAttachUnreadable(int count);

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

  /// No description provided for @compCmdCompactTitle.
  ///
  /// In en, this message translates to:
  /// **'Compact context'**
  String get compCmdCompactTitle;

  /// No description provided for @compCmdForkDesc.
  ///
  /// In en, this message translates to:
  /// **'Fork the current session'**
  String get compCmdForkDesc;

  /// No description provided for @compCmdForkTitle.
  ///
  /// In en, this message translates to:
  /// **'Fork session'**
  String get compCmdForkTitle;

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

  /// No description provided for @compCmdGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Set goal'**
  String get compCmdGoalTitle;

  /// No description provided for @compCmdPlanDesc.
  ///
  /// In en, this message translates to:
  /// **'Toggle Plan mode'**
  String get compCmdPlanDesc;

  /// No description provided for @compCmdPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan mode'**
  String get compCmdPlanTitle;

  /// No description provided for @compCmdReloadDesc.
  ///
  /// In en, this message translates to:
  /// **'Reload the session'**
  String get compCmdReloadDesc;

  /// No description provided for @compCmdReloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get compCmdReloadTitle;

  /// No description provided for @compCmdSwarmDesc.
  ///
  /// In en, this message translates to:
  /// **'Toggle Swarm mode'**
  String get compCmdSwarmDesc;

  /// No description provided for @compCmdSwarmTitle.
  ///
  /// In en, this message translates to:
  /// **'Swarm mode'**
  String get compCmdSwarmTitle;

  /// No description provided for @compCmdUndoDesc.
  ///
  /// In en, this message translates to:
  /// **'Undo the last turn'**
  String get compCmdUndoDesc;

  /// No description provided for @compCmdUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo turn'**
  String get compCmdUndoTitle;

  /// No description provided for @compCommandMutexBuiltin.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" conflicts with the active command. Remove it first'**
  String compCommandMutexBuiltin(String name);

  /// No description provided for @compCommandMutexBuiltinWhenSkills.
  ///
  /// In en, this message translates to:
  /// **'Remove selected skills before adding a built-in command'**
  String get compCommandMutexBuiltinWhenSkills;

  /// No description provided for @compCommandMutexSkillWhenBuiltin.
  ///
  /// In en, this message translates to:
  /// **'Remove the active command before adding a skill'**
  String get compCommandMutexSkillWhenBuiltin;

  /// No description provided for @compCommandMutexTag.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get compCommandMutexTag;

  /// No description provided for @compCommandRemoveSkill.
  ///
  /// In en, this message translates to:
  /// **'Remove skill {name}'**
  String compCommandRemoveSkill(String name);

  /// No description provided for @compCommandSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a command or search skills'**
  String get compCommandSearchHint;

  /// No description provided for @compCommandSkillAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is already added'**
  String compCommandSkillAlreadyAdded(String name);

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

  /// No description provided for @compEditImage.
  ///
  /// In en, this message translates to:
  /// **'Edit image'**
  String get compEditImage;

  /// No description provided for @compEditingStatus.
  ///
  /// In en, this message translates to:
  /// **'Editing…'**
  String get compEditingStatus;

  /// No description provided for @compGoalAlreadyActive.
  ///
  /// In en, this message translates to:
  /// **'A goal is already active. Manage it from the goal card'**
  String get compGoalAlreadyActive;

  /// No description provided for @compGoalPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'What should the agent achieve?'**
  String get compGoalPlaceholder;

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

  /// No description provided for @compPlanAlreadyActive.
  ///
  /// In en, this message translates to:
  /// **'Plan mode is already on'**
  String get compPlanAlreadyActive;

  /// No description provided for @compPlanPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'What should the agent plan for?'**
  String get compPlanPlaceholder;

  /// No description provided for @compRestoreOriginalImage.
  ///
  /// In en, this message translates to:
  /// **'Restore original'**
  String get compRestoreOriginalImage;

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

  /// No description provided for @compWorkModeDismiss.
  ///
  /// In en, this message translates to:
  /// **'Exit mode'**
  String get compWorkModeDismiss;

  /// No description provided for @compWorkModeGoalLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get compWorkModeGoalLabel;

  /// No description provided for @compWorkModePlanLabel.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get compWorkModePlanLabel;

  /// No description provided for @draftCloudUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cloud draft summaries are unavailable. Showing local drafts'**
  String get draftCloudUnavailable;

  /// No description provided for @draftDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. Delete this draft?'**
  String get draftDeleteBody;

  /// No description provided for @draftDeleteCloudOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'This draft only exists in the cloud summary; removing it locally does not affect content synced on other devices.'**
  String get draftDeleteCloudOnlyBody;

  /// No description provided for @draftDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete draft'**
  String get draftDeleteFailed;

  /// No description provided for @draftDeleteFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete draft: {error}'**
  String draftDeleteFailedWith(String error);

  /// No description provided for @draftDeleteSharedBody.
  ///
  /// In en, this message translates to:
  /// **'Removes the draft record from this device only and does not affect collaborators. This cannot be undone.'**
  String get draftDeleteSharedBody;

  /// No description provided for @draftDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete draft?'**
  String get draftDeleteTitle;

  /// No description provided for @draftDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete draft'**
  String get draftDeleteTooltip;

  /// No description provided for @draftEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unsent text, images, and commands are saved here automatically'**
  String get draftEmptySubtitle;

  /// No description provided for @draftEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No drafts yet'**
  String get draftEmptyTitle;

  /// No description provided for @draftEmptyWithAttachments.
  ///
  /// In en, this message translates to:
  /// **'(Empty draft · has attachments or commands)'**
  String get draftEmptyWithAttachments;

  /// No description provided for @draftLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load drafts'**
  String get draftLoadError;

  /// No description provided for @draftLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to read local drafts'**
  String get draftLoadFailed;

  /// No description provided for @draftLoadFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Failed to read local drafts: {error}'**
  String draftLoadFailedWith(String error);

  /// No description provided for @draftNewDraft.
  ///
  /// In en, this message translates to:
  /// **'Start a new draft'**
  String get draftNewDraft;

  /// No description provided for @draftRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get draftRefresh;

  /// No description provided for @draftRemoveLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Remove from this device'**
  String get draftRemoveLocalOnly;

  /// No description provided for @draftRemoveSharedTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove shared draft?'**
  String get draftRemoveSharedTitle;

  /// No description provided for @draftRemoveSharedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove the draft record from this device only; collaborators are unaffected'**
  String get draftRemoveSharedTooltip;

  /// No description provided for @draftShowBoundRecords.
  ///
  /// In en, this message translates to:
  /// **'Show bound records'**
  String get draftShowBoundRecords;

  /// No description provided for @draftTagBound.
  ///
  /// In en, this message translates to:
  /// **'Bound'**
  String get draftTagBound;

  /// No description provided for @draftTagCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get draftTagCloud;

  /// No description provided for @draftTagShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get draftTagShared;

  /// No description provided for @draftTagSideChat.
  ///
  /// In en, this message translates to:
  /// **'Side Chat'**
  String get draftTagSideChat;

  /// No description provided for @draftTagUnsent.
  ///
  /// In en, this message translates to:
  /// **'Unsent'**
  String get draftTagUnsent;

  /// No description provided for @draftTimeToday.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String draftTimeToday(String time);

  /// No description provided for @draftTimeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String draftTimeYesterday(String time);

  /// No description provided for @draftTitleFallback.
  ///
  /// In en, this message translates to:
  /// **'Draft · {id}'**
  String draftTitleFallback(String id);

  /// No description provided for @draftTitleNewSession.
  ///
  /// In en, this message translates to:
  /// **'New session draft · {id}'**
  String draftTitleNewSession(String id);

  /// No description provided for @draftTitleNewSessionPlain.
  ///
  /// In en, this message translates to:
  /// **'New session draft'**
  String get draftTitleNewSessionPlain;

  /// No description provided for @draftTitleSession.
  ///
  /// In en, this message translates to:
  /// **'Session draft · {id}'**
  String draftTitleSession(String id);

  /// No description provided for @gatewayMembersRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Gateway members & invites'**
  String get gatewayMembersRowTitle;

  /// No description provided for @hostAccountCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Applies only to \"{host}\"'**
  String hostAccountCardSubtitle(String host);

  /// No description provided for @hostAccountCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Gateway account'**
  String get hostAccountCardTitle;

  /// No description provided for @hostAccountDisconnectedHint.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach this computer right now. Make sure it\'s on and the network is available.'**
  String get hostAccountDisconnectedHint;

  /// No description provided for @hostAccountLoggedInFallback.
  ///
  /// In en, this message translates to:
  /// **'Signed in on this computer'**
  String get hostAccountLoggedInFallback;

  /// No description provided for @hostAccountLoginButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Gateway'**
  String get hostAccountLoginButton;

  /// No description provided for @hostAccountLogoutDone.
  ///
  /// In en, this message translates to:
  /// **'Signed out of Gateway'**
  String get hostAccountLogoutDone;

  /// No description provided for @hostAccountLogoutThisComputer.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Gateway'**
  String get hostAccountLogoutThisComputer;

  /// No description provided for @hostAccountRecheckButton.
  ///
  /// In en, this message translates to:
  /// **'Check connection again'**
  String get hostAccountRecheckButton;

  /// No description provided for @hostAccountReconnectButton.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get hostAccountReconnectButton;

  /// No description provided for @hostAccountSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Gateway to use projects and collaboration on this computer'**
  String get hostAccountSignInHint;

  /// No description provided for @hostAddComputer.
  ///
  /// In en, this message translates to:
  /// **'Add computer'**
  String get hostAddComputer;

  /// No description provided for @hostAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.8:18800'**
  String get hostAddressHint;

  /// No description provided for @hostAddressIncompleteIp.
  ///
  /// In en, this message translates to:
  /// **'Incomplete IP address (use 4 numbers like 192.168.1.20)'**
  String get hostAddressIncompleteIp;

  /// No description provided for @hostAddressInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid address format. Check and try again.'**
  String get hostAddressInvalidFormat;

  /// No description provided for @hostAddressKindLan.
  ///
  /// In en, this message translates to:
  /// **' · Local network'**
  String get hostAddressKindLan;

  /// No description provided for @hostAddressKindPublic.
  ///
  /// In en, this message translates to:
  /// **' · Internet'**
  String get hostAddressKindPublic;

  /// No description provided for @hostAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get hostAddressLabel;

  /// No description provided for @hostAddressMissingHost.
  ///
  /// In en, this message translates to:
  /// **'Address is missing a host name or IP'**
  String get hostAddressMissingHost;

  /// No description provided for @hostAddressNotSet.
  ///
  /// In en, this message translates to:
  /// **'No address set'**
  String get hostAddressNotSet;

  /// No description provided for @hostAddressPreview.
  ///
  /// In en, this message translates to:
  /// **'Will connect to {address}'**
  String hostAddressPreview(String address);

  /// No description provided for @hostAddressProbeFailRetry.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect now. Tap the icon to retry.'**
  String get hostAddressProbeFailRetry;

  /// No description provided for @hostAddressProbeOk.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get hostAddressProbeOk;

  /// No description provided for @hostAllAddressesUnreachable.
  ///
  /// In en, this message translates to:
  /// **'No address is reachable'**
  String get hostAllAddressesUnreachable;

  /// No description provided for @hostCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t open the camera. Use \"Paste import\" or enter details manually.'**
  String get hostCameraUnavailable;

  /// No description provided for @hostCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get hostCheckConnection;

  /// No description provided for @hostChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get hostChecking;

  /// No description provided for @hostClipboardNoImport.
  ///
  /// In en, this message translates to:
  /// **'Nothing to import from the clipboard'**
  String get hostClipboardNoImport;

  /// No description provided for @hostConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get hostConnect;

  /// No description provided for @hostConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get hostConnected;

  /// No description provided for @hostConnectionKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Connection key (optional)'**
  String get hostConnectionKeyLabel;

  /// No description provided for @hostConnectionModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Connection type'**
  String get hostConnectionModeLabel;

  /// No description provided for @hostDeleteComputer.
  ///
  /// In en, this message translates to:
  /// **'Delete computer'**
  String get hostDeleteComputer;

  /// No description provided for @hostDeleteDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Unsent drafts on this device are kept by default. You can add this computer again anytime.'**
  String get hostDeleteDialogBody;

  /// No description provided for @hostDeleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String hostDeleteDialogTitle(String name);

  /// No description provided for @hostDeletePurgeDrafts.
  ///
  /// In en, this message translates to:
  /// **'Also delete local drafts for this computer'**
  String get hostDeletePurgeDrafts;

  /// No description provided for @hostDeleteWithDrafts.
  ///
  /// In en, this message translates to:
  /// **'Delete computer and drafts'**
  String get hostDeleteWithDrafts;

  /// No description provided for @hostDeletedKeptDrafts.
  ///
  /// In en, this message translates to:
  /// **'Deleted the computer. Local drafts were kept.'**
  String get hostDeletedKeptDrafts;

  /// No description provided for @hostDeletedWithDrafts.
  ///
  /// In en, this message translates to:
  /// **'Deleted the computer and local drafts'**
  String get hostDeletedWithDrafts;

  /// No description provided for @hostDetailActionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This action isn\'t available right now. Try again later.'**
  String get hostDetailActionUnavailable;

  /// No description provided for @hostDetailNotFound.
  ///
  /// In en, this message translates to:
  /// **'This computer is no longer available'**
  String get hostDetailNotFound;

  /// No description provided for @hostDetailSetActive.
  ///
  /// In en, this message translates to:
  /// **'Use this computer'**
  String get hostDetailSetActive;

  /// No description provided for @hostDetailSetActiveDone.
  ///
  /// In en, this message translates to:
  /// **'Switched to this computer'**
  String get hostDetailSetActiveDone;

  /// No description provided for @hostDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID {id}'**
  String hostDeviceId(String id);

  /// No description provided for @hostDualAddressMismatch.
  ///
  /// In en, this message translates to:
  /// **'Both addresses point to different server instances and can\'t be two routes for the same computer'**
  String get hostDualAddressMismatch;

  /// No description provided for @hostDuplicateAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This computer is already in your list ({name})'**
  String hostDuplicateAlreadyAdded(String name);

  /// No description provided for @hostEditComputer.
  ///
  /// In en, this message translates to:
  /// **'Edit computer'**
  String get hostEditComputer;

  /// No description provided for @hostEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No computers yet'**
  String get hostEmptyTitle;

  /// No description provided for @hostErrorAddressUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Address can\'t be reached. Check that it\'s correct.'**
  String get hostErrorAddressUnreachable;

  /// No description provided for @hostErrorCannotConnect.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect to this computer. Check the address and network.'**
  String get hostErrorCannotConnect;

  /// No description provided for @hostErrorDifferentDevices.
  ///
  /// In en, this message translates to:
  /// **'These addresses belong to different computers and can\'t be saved as one device'**
  String get hostErrorDifferentDevices;

  /// No description provided for @hostErrorFallback.
  ///
  /// In en, this message translates to:
  /// **'Check the address and network, then try again'**
  String get hostErrorFallback;

  /// No description provided for @hostErrorForbidden.
  ///
  /// In en, this message translates to:
  /// **'The computer refused this connection'**
  String get hostErrorForbidden;

  /// No description provided for @hostErrorInvalidKey.
  ///
  /// In en, this message translates to:
  /// **'Incorrect connection key. Check and try again.'**
  String get hostErrorInvalidKey;

  /// No description provided for @hostErrorMissingAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter an address'**
  String get hostErrorMissingAddress;

  /// No description provided for @hostErrorMissingKey.
  ///
  /// In en, this message translates to:
  /// **'Enter the connection key'**
  String get hostErrorMissingKey;

  /// No description provided for @hostErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out. Check the address or network.'**
  String get hostErrorTimeout;

  /// No description provided for @hostHideKey.
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get hostHideKey;

  /// No description provided for @hostImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Paste a computer address, invite link or pairing text'**
  String get hostImportEmpty;

  /// No description provided for @hostImportEmptyInput.
  ///
  /// In en, this message translates to:
  /// **'Paste the connection text first'**
  String get hostImportEmptyInput;

  /// No description provided for @hostImportFilled.
  ///
  /// In en, this message translates to:
  /// **'Connection details filled in'**
  String get hostImportFilled;

  /// No description provided for @hostImportHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a link or pairing text'**
  String get hostImportHint;

  /// No description provided for @hostImportInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite link detected (code: {code})'**
  String hostImportInviteCode(String code);

  /// No description provided for @hostImportInviteLinkLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite link'**
  String get hostImportInviteLinkLabel;

  /// No description provided for @hostImportInviteMissingCode.
  ///
  /// In en, this message translates to:
  /// **'Invite link is missing the invite code'**
  String get hostImportInviteMissingCode;

  /// No description provided for @hostImportInviteRedirect.
  ///
  /// In en, this message translates to:
  /// **'Invite link detected. Opening invite sign-up…'**
  String get hostImportInviteRedirect;

  /// No description provided for @hostImportInviteUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported invite link. Use a kimiapp://invite link.'**
  String get hostImportInviteUnsupported;

  /// No description provided for @hostImportQrInvalidJson.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the QR code. Check the content format.'**
  String get hostImportQrInvalidJson;

  /// No description provided for @hostImportQrMissingUrl.
  ///
  /// In en, this message translates to:
  /// **'QR code is missing the address field'**
  String get hostImportQrMissingUrl;

  /// No description provided for @hostImportQrNotObject.
  ///
  /// In en, this message translates to:
  /// **'QR code content must be a JSON object'**
  String get hostImportQrNotObject;

  /// No description provided for @hostImportSchemeRequired.
  ///
  /// In en, this message translates to:
  /// **'Address must start with http:// or https://'**
  String get hostImportSchemeRequired;

  /// No description provided for @hostImportServerAddressRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the server address'**
  String get hostImportServerAddressRequired;

  /// No description provided for @hostImportUnrecognized.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t recognize this content. Check the link format.'**
  String get hostImportUnrecognized;

  /// No description provided for @hostImportUnsupportedScheme.
  ///
  /// In en, this message translates to:
  /// **'Only http:// or https:// addresses are supported'**
  String get hostImportUnsupportedScheme;

  /// No description provided for @hostImportUnsupportedSchemeOrInvite.
  ///
  /// In en, this message translates to:
  /// **'Only http:// or https:// addresses or invite links are supported'**
  String get hostImportUnsupportedSchemeOrInvite;

  /// No description provided for @hostKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste or enter the connection key'**
  String get hostKeyHint;

  /// No description provided for @hostKeySavedHint.
  ///
  /// In en, this message translates to:
  /// **'Key saved. Leave blank to keep it.'**
  String get hostKeySavedHint;

  /// No description provided for @hostKeyStorageHint.
  ///
  /// In en, this message translates to:
  /// **'The connection key is only stored in the system\'s secure storage.'**
  String get hostKeyStorageHint;

  /// No description provided for @hostListLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the device list. Try again later.'**
  String get hostListLoadFailed;

  /// No description provided for @hostLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load device info. Try again later.'**
  String get hostLoadFailed;

  /// No description provided for @hostLogoutConfirmAccount.
  ///
  /// In en, this message translates to:
  /// **'Current account: {account}'**
  String hostLogoutConfirmAccount(String account);

  /// No description provided for @hostLogoutConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get hostLogoutConfirmAction;

  /// No description provided for @hostLogoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Signs out only this Gateway session. Other devices and local drafts stay as they are.'**
  String get hostLogoutConfirmBody;

  /// No description provided for @hostLogoutConfirmNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Current account'**
  String get hostLogoutConfirmNoAccount;

  /// No description provided for @hostLogoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Gateway on \"{host}\"?'**
  String hostLogoutConfirmTitle(String host);

  /// No description provided for @hostModeDirectHint.
  ///
  /// In en, this message translates to:
  /// **'Quick single-device link'**
  String get hostModeDirectHint;

  /// No description provided for @hostModeDirectLabel.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get hostModeDirectLabel;

  /// No description provided for @hostModeGatewayHint.
  ///
  /// In en, this message translates to:
  /// **'Multi-user / Remote'**
  String get hostModeGatewayHint;

  /// No description provided for @hostModeGatewayLabel.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get hostModeGatewayLabel;

  /// No description provided for @hostMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get hostMoreOptions;

  /// No description provided for @hostMyComputers.
  ///
  /// In en, this message translates to:
  /// **'My computers'**
  String get hostMyComputers;

  /// No description provided for @hostNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. My computer'**
  String get hostNameHint;

  /// No description provided for @hostNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Device name (optional)'**
  String get hostNameLabel;

  /// No description provided for @hostNetworkLanShort.
  ///
  /// In en, this message translates to:
  /// **'Local network'**
  String get hostNetworkLanShort;

  /// No description provided for @hostNetworkOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get hostNetworkOffline;

  /// No description provided for @hostNetworkPublicShort.
  ///
  /// In en, this message translates to:
  /// **'Internet'**
  String get hostNetworkPublicShort;

  /// No description provided for @hostOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get hostOffline;

  /// No description provided for @hostOtherAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. home.example.com'**
  String get hostOtherAddressHint;

  /// No description provided for @hostOtherAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Other network address (optional)'**
  String get hostOtherAddressLabel;

  /// No description provided for @hostParseAction.
  ///
  /// In en, this message translates to:
  /// **'Parse'**
  String get hostParseAction;

  /// No description provided for @hostProbeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get hostProbeCancelled;

  /// No description provided for @hostProbeFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get hostProbeFailed;

  /// No description provided for @hostProbeFailedFallback.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect. Check the address and network.'**
  String get hostProbeFailedFallback;

  /// No description provided for @hostProbeFailedState.
  ///
  /// In en, this message translates to:
  /// **'Check failed. Check the network and address.'**
  String get hostProbeFailedState;

  /// No description provided for @hostProbeForbidden.
  ///
  /// In en, this message translates to:
  /// **'Server denied access (403)'**
  String get hostProbeForbidden;

  /// No description provided for @hostProbeNotFound.
  ///
  /// In en, this message translates to:
  /// **'This address isn\'t a valid Kimi service (404)'**
  String get hostProbeNotFound;

  /// No description provided for @hostProbeOkLatency.
  ///
  /// In en, this message translates to:
  /// **'Connected · {latency} ms latency'**
  String hostProbeOkLatency(int latency);

  /// No description provided for @hostProbeTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out ({detail})'**
  String hostProbeTimeout(String detail);

  /// No description provided for @hostProbeUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed (401). Check the connection key.'**
  String get hostProbeUnauthorized;

  /// No description provided for @hostProbeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Server temporarily unavailable ({status})'**
  String hostProbeUnavailable(String status);

  /// No description provided for @hostProbeUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach this address. Check the network and address.'**
  String get hostProbeUnreachable;

  /// No description provided for @hostQrHint.
  ///
  /// In en, this message translates to:
  /// **'Point at the pairing or invite QR code on your computer screen'**
  String get hostQrHint;

  /// No description provided for @hostQrManualButton.
  ///
  /// In en, this message translates to:
  /// **'Paste or enter manually'**
  String get hostQrManualButton;

  /// No description provided for @hostQrPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'No camera permission. Use \"Paste link import\" or enter the address manually.'**
  String get hostQrPermissionDenied;

  /// No description provided for @hostQrStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Can\'t start the camera. Use \"Paste link import\" or enter the address manually.'**
  String get hostQrStartFailed;

  /// No description provided for @hostQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan to add a computer'**
  String get hostQrTitle;

  /// No description provided for @hostQrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device has no camera. Enter details manually instead.'**
  String get hostQrUnsupported;

  /// No description provided for @hostQuickPasteImport.
  ///
  /// In en, this message translates to:
  /// **'Paste import'**
  String get hostQuickPasteImport;

  /// No description provided for @hostQuickScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get hostQuickScan;

  /// No description provided for @hostQuickTextImport.
  ///
  /// In en, this message translates to:
  /// **'Text import'**
  String get hostQuickTextImport;

  /// No description provided for @hostRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh device status'**
  String get hostRefreshTooltip;

  /// No description provided for @hostSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed. Check the address and network and try again.'**
  String get hostSaveFailed;

  /// No description provided for @hostSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get hostSaving;

  /// No description provided for @hostScanCancelledManual.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t scan. Switched to manual input.'**
  String get hostScanCancelledManual;

  /// No description provided for @hostServiceCannotConnect.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect to the server'**
  String get hostServiceCannotConnect;

  /// No description provided for @hostServiceNoAddress.
  ///
  /// In en, this message translates to:
  /// **'Please fill in at least one server address'**
  String get hostServiceNoAddress;

  /// No description provided for @hostServiceNoAddressConfigured.
  ///
  /// In en, this message translates to:
  /// **'No server address configured'**
  String get hostServiceNoAddressConfigured;

  /// No description provided for @hostServiceNoAddressFirst.
  ///
  /// In en, this message translates to:
  /// **'Please fill in at least one server address first'**
  String get hostServiceNoAddressFirst;

  /// No description provided for @hostServiceTestOk.
  ///
  /// In en, this message translates to:
  /// **'Connected · {latency} ms latency'**
  String hostServiceTestOk(int latency);

  /// No description provided for @hostServiceUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Unnamed computer'**
  String get hostServiceUnnamed;

  /// No description provided for @hostShowKey.
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get hostShowKey;

  /// No description provided for @hostStatusConnectedAuthenticated.
  ///
  /// In en, this message translates to:
  /// **'Connected · Signed in'**
  String get hostStatusConnectedAuthenticated;

  /// No description provided for @hostStatusConnectedUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Connected · Not signed in'**
  String get hostStatusConnectedUnauthenticated;

  /// No description provided for @hostStatusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get hostStatusDisconnected;

  /// No description provided for @hostTagActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get hostTagActive;

  /// No description provided for @hostTestConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection check failed. Check the network and address.'**
  String get hostTestConnectionFailed;

  /// No description provided for @hostViewExistingComputer.
  ///
  /// In en, this message translates to:
  /// **'View existing computer'**
  String get hostViewExistingComputer;

  /// No description provided for @kimiAccountLoggedOutSub.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use Kimi subscription models with synced quota'**
  String get kimiAccountLoggedOutSub;

  /// No description provided for @kimiAccountLoggedOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Kimi account not signed in'**
  String get kimiAccountLoggedOutTitle;

  /// No description provided for @kimiAccountLoginAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Kimi'**
  String get kimiAccountLoginAction;

  /// No description provided for @kimiAccountLogoutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get kimiAccountLogoutAction;

  /// No description provided for @kimiAccountLogoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Signing out disconnects Kimi subscription models on this computer for all sessions.'**
  String get kimiAccountLogoutConfirmBody;

  /// No description provided for @kimiAccountLogoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Kimi account?'**
  String get kimiAccountLogoutConfirmTitle;

  /// No description provided for @kimiAccountLogoutDone.
  ///
  /// In en, this message translates to:
  /// **'Signed out of Kimi account'**
  String get kimiAccountLogoutDone;

  /// No description provided for @kimiAccountPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Kimi account'**
  String get kimiAccountPageTitle;

  /// No description provided for @kimiAccountRegionCn.
  ///
  /// In en, this message translates to:
  /// **'Mainland China'**
  String get kimiAccountRegionCn;

  /// No description provided for @kimiAccountRegionGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get kimiAccountRegionGlobal;

  /// No description provided for @kimiAccountRegionLabel.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get kimiAccountRegionLabel;

  /// No description provided for @kimiAccountSectionEntry.
  ///
  /// In en, this message translates to:
  /// **'Account & plan'**
  String get kimiAccountSectionEntry;

  /// No description provided for @kimiAccountStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get kimiAccountStatusChecking;

  /// No description provided for @kimiAccountStatusLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get kimiAccountStatusLoggedIn;

  /// No description provided for @kimiBoosterBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get kimiBoosterBalance;

  /// No description provided for @kimiBoosterMonthlyLimit.
  ///
  /// In en, this message translates to:
  /// **'Monthly cap'**
  String get kimiBoosterMonthlyLimit;

  /// No description provided for @kimiBoosterMonthlyUsed.
  ///
  /// In en, this message translates to:
  /// **'Used this month'**
  String get kimiBoosterMonthlyUsed;

  /// No description provided for @kimiBoosterTitle.
  ///
  /// In en, this message translates to:
  /// **'Extra usage'**
  String get kimiBoosterTitle;

  /// No description provided for @kimiBoosterUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get kimiBoosterUnlimited;

  /// No description provided for @kimiOauthCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel sign-in'**
  String get kimiOauthCancelAction;

  /// No description provided for @kimiOauthCancelOtherConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel in-progress sign-in?'**
  String get kimiOauthCancelOtherConfirm;

  /// No description provided for @kimiOauthCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sign-in cancelled'**
  String get kimiOauthCancelled;

  /// No description provided for @kimiOauthContinueFlow.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get kimiOauthContinueFlow;

  /// No description provided for @kimiOauthCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get kimiOauthCopied;

  /// No description provided for @kimiOauthCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get kimiOauthCopyCode;

  /// No description provided for @kimiOauthDenied.
  ///
  /// In en, this message translates to:
  /// **'Authorization denied'**
  String get kimiOauthDenied;

  /// No description provided for @kimiOauthExpired.
  ///
  /// In en, this message translates to:
  /// **'Code expired'**
  String get kimiOauthExpired;

  /// No description provided for @kimiOauthExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Expires in {time}'**
  String kimiOauthExpiresIn(String time);

  /// No description provided for @kimiOauthLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Signed in to Kimi account'**
  String get kimiOauthLoginSuccess;

  /// No description provided for @kimiOauthOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open browser to authorize'**
  String get kimiOauthOpenBrowser;

  /// No description provided for @kimiOauthRestartAction.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get kimiOauthRestartAction;

  /// No description provided for @kimiOauthSharedInProgress.
  ///
  /// In en, this message translates to:
  /// **'Another admin started a sign-in'**
  String get kimiOauthSharedInProgress;

  /// No description provided for @kimiOauthStepHint.
  ///
  /// In en, this message translates to:
  /// **'Authorize in a browser on any device'**
  String get kimiOauthStepHint;

  /// No description provided for @kimiOauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Kimi account'**
  String get kimiOauthTitle;

  /// No description provided for @kimiOauthUserCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get kimiOauthUserCodeLabel;

  /// No description provided for @kimiOauthWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for authorization…'**
  String get kimiOauthWaiting;

  /// No description provided for @kimiPlanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No usage data'**
  String get kimiPlanEmpty;

  /// No description provided for @kimiPlanFreeHint.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to unlock Kimi models'**
  String get kimiPlanFreeHint;

  /// No description provided for @kimiPlanFreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Free plan'**
  String get kimiPlanFreeTitle;

  /// No description provided for @kimiPlanHourLimit.
  ///
  /// In en, this message translates to:
  /// **'{n}-hour limit'**
  String kimiPlanHourLimit(int n);

  /// No description provided for @kimiPlanMonthlyLimit.
  ///
  /// In en, this message translates to:
  /// **'Monthly limit'**
  String get kimiPlanMonthlyLimit;

  /// No description provided for @kimiPlanResetDone.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get kimiPlanResetDone;

  /// No description provided for @kimiPlanResetsIn.
  ///
  /// In en, this message translates to:
  /// **'Resets in {duration}'**
  String kimiPlanResetsIn(String duration);

  /// No description provided for @kimiPlanUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan usage'**
  String get kimiPlanUsageTitle;

  /// No description provided for @kimiPlanUsedPct.
  ///
  /// In en, this message translates to:
  /// **'{pct}% used'**
  String kimiPlanUsedPct(int pct);

  /// No description provided for @kimiPlanWeekLimit.
  ///
  /// In en, this message translates to:
  /// **'Weekly limit'**
  String get kimiPlanWeekLimit;

  /// No description provided for @kimiResetCardAvailableCount.
  ///
  /// In en, this message translates to:
  /// **'{count} available'**
  String kimiResetCardAvailableCount(int count);

  /// No description provided for @kimiResetCardConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Use {name}'**
  String kimiResetCardConfirmTitle(String name);

  /// No description provided for @kimiResetCardEmptyAvailable.
  ///
  /// In en, this message translates to:
  /// **'No reset cards available'**
  String get kimiResetCardEmptyAvailable;

  /// No description provided for @kimiResetCardEmptyHistory.
  ///
  /// In en, this message translates to:
  /// **'No used or expired cards in the last 90 days'**
  String get kimiResetCardEmptyHistory;

  /// No description provided for @kimiResetCardExpireAt.
  ///
  /// In en, this message translates to:
  /// **'Expires {time}'**
  String kimiResetCardExpireAt(String time);

  /// No description provided for @kimiResetCardExpiredAt.
  ///
  /// In en, this message translates to:
  /// **'Expired {time}'**
  String kimiResetCardExpiredAt(String time);

  /// No description provided for @kimiResetCardGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get kimiResetCardGotIt;

  /// No description provided for @kimiResetCardHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get kimiResetCardHistory;

  /// No description provided for @kimiResetCardHistoryFooter.
  ///
  /// In en, this message translates to:
  /// **'Showing the last 90 days only'**
  String get kimiResetCardHistoryFooter;

  /// No description provided for @kimiResetCardHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset card history'**
  String get kimiResetCardHistoryTitle;

  /// No description provided for @kimiResetCardNoQuotaUsed.
  ///
  /// In en, this message translates to:
  /// **'No quota has been used, no need to reset'**
  String get kimiResetCardNoQuotaUsed;

  /// No description provided for @kimiResetCardRuleMonthly.
  ///
  /// In en, this message translates to:
  /// **'Restores {pct} of your monthly plan quota, up to full'**
  String kimiResetCardRuleMonthly(String pct);

  /// No description provided for @kimiResetCardRuleMonthlyFallback.
  ///
  /// In en, this message translates to:
  /// **'Restores the card\'s share of monthly plan quota, up to full'**
  String get kimiResetCardRuleMonthlyFallback;

  /// No description provided for @kimiResetCardRuleSchedule.
  ///
  /// In en, this message translates to:
  /// **'Original reset schedules stay unchanged'**
  String get kimiResetCardRuleSchedule;

  /// No description provided for @kimiResetCardRuleWindows.
  ///
  /// In en, this message translates to:
  /// **'Resets Code 5-hour usage and weekly usage on legacy plans'**
  String get kimiResetCardRuleWindows;

  /// No description provided for @kimiResetCardStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get kimiResetCardStatusExpired;

  /// No description provided for @kimiResetCardStatusUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get kimiResetCardStatusUsed;

  /// No description provided for @kimiResetCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Quota reset card'**
  String get kimiResetCardTitle;

  /// No description provided for @kimiResetCardToastFailed.
  ///
  /// In en, this message translates to:
  /// **'Reset failed, please try again later'**
  String get kimiResetCardToastFailed;

  /// No description provided for @kimiResetCardToastRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Quota had already recovered; card not used'**
  String get kimiResetCardToastRefreshed;

  /// No description provided for @kimiResetCardToastSuccess.
  ///
  /// In en, this message translates to:
  /// **'Quota reset successfully'**
  String get kimiResetCardToastSuccess;

  /// No description provided for @kimiResetCardUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get kimiResetCardUse;

  /// No description provided for @kimiResetCardUsedAt.
  ///
  /// In en, this message translates to:
  /// **'Used {time}'**
  String kimiResetCardUsedAt(String time);

  /// No description provided for @kimiWorkspaceLabel.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get kimiWorkspaceLabel;

  /// No description provided for @kimiWorkspaceSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not switch workspace: {msg}'**
  String kimiWorkspaceSwitchFailed(String msg);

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

  /// No description provided for @modeStatusOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get modeStatusOn;

  /// No description provided for @modeTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off mode'**
  String get modeTurnOff;

  /// No description provided for @modelAllModels.
  ///
  /// In en, this message translates to:
  /// **'All models'**
  String get modelAllModels;

  /// No description provided for @modelProviderAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get modelProviderAll;

  /// No description provided for @modelProviderDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get modelProviderDefault;

  /// No description provided for @modelProviderRow.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get modelProviderRow;

  /// No description provided for @modelRecentlyUsed.
  ///
  /// In en, this message translates to:
  /// **'Recently used'**
  String get modelRecentlyUsed;

  /// No description provided for @modelSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search models'**
  String get modelSearchHint;

  /// No description provided for @modelSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch model'**
  String get modelSwitchTitle;

  /// No description provided for @modelThinkingRow.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get modelThinkingRow;

  /// No description provided for @museProjectsSessionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load sessions'**
  String get museProjectsSessionsLoadFailed;

  /// No description provided for @museTimeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String museTimeDaysAgo(int count);

  /// No description provided for @museTimeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String museTimeHoursAgo(int count);

  /// No description provided for @museTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get museTimeJustNow;

  /// No description provided for @museTimeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String museTimeMinutesAgo(int count);

  /// No description provided for @museTimeMonthDay.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day}'**
  String museTimeMonthDay(int day, int month);

  /// No description provided for @museTimeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get museTimeYesterday;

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

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get navNotifications;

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

  /// No description provided for @notifCompletedBody.
  ///
  /// In en, this message translates to:
  /// **'This reply is finished'**
  String get notifCompletedBody;

  /// No description provided for @notifEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Things that need your attention will show up here'**
  String get notifEmptyBody;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'All quiet for now'**
  String get notifEmptyTitle;

  /// No description provided for @notifLiveApprovalBody.
  ///
  /// In en, this message translates to:
  /// **'A permission request is waiting for you'**
  String get notifLiveApprovalBody;

  /// No description provided for @notifLiveBgDoneBody.
  ///
  /// In en, this message translates to:
  /// **'Background task finished, tap to see the result'**
  String get notifLiveBgDoneBody;

  /// No description provided for @notifLiveChannelName.
  ///
  /// In en, this message translates to:
  /// **'Session alerts'**
  String get notifLiveChannelName;

  /// No description provided for @notifLiveErrorBody.
  ///
  /// In en, this message translates to:
  /// **'The task stopped with an error, tap to see what happened'**
  String get notifLiveErrorBody;

  /// No description provided for @notifLiveInterruptedBody.
  ///
  /// In en, this message translates to:
  /// **'The run was interrupted, tap to view details'**
  String get notifLiveInterruptedBody;

  /// No description provided for @notifLiveQuestionBody.
  ///
  /// In en, this message translates to:
  /// **'A question is waiting for your reply'**
  String get notifLiveQuestionBody;

  /// No description provided for @notifLiveTurnDoneBody.
  ///
  /// In en, this message translates to:
  /// **'This round is complete, tap to see the reply'**
  String get notifLiveTurnDoneBody;

  /// No description provided for @notifLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load notifications'**
  String get notifLoadFailed;

  /// No description provided for @notifMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get notifMarkAllRead;

  /// No description provided for @notifPendingApprovalBody.
  ///
  /// In en, this message translates to:
  /// **'An action is waiting for your confirmation'**
  String get notifPendingApprovalBody;

  /// No description provided for @notifPendingQuestionBody.
  ///
  /// In en, this message translates to:
  /// **'A question is waiting for your reply'**
  String get notifPendingQuestionBody;

  /// No description provided for @notifRunningBody.
  ///
  /// In en, this message translates to:
  /// **'Working on it, will let you know when it\'s done'**
  String get notifRunningBody;

  /// No description provided for @notifSwipeDismissLabel.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get notifSwipeDismissLabel;

  /// No description provided for @onbAcceptInvite.
  ///
  /// In en, this message translates to:
  /// **'Accept invite'**
  String get onbAcceptInvite;

  /// No description provided for @onbAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Computer address, e.g. 192.168.1.8:18800'**
  String get onbAddressHint;

  /// No description provided for @onbBootPrefillHint.
  ///
  /// In en, this message translates to:
  /// **'Setup code recognized. Enter account and password to sign in.'**
  String get onbBootPrefillHint;

  /// No description provided for @onbConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get onbConnect;

  /// No description provided for @onbConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect right now. Check your network and try again.'**
  String get onbConnectFailed;

  /// No description provided for @onbConnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to your computer'**
  String get onbConnectTitle;

  /// No description provided for @onbConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get onbConnecting;

  /// No description provided for @onbDefaultComputerName.
  ///
  /// In en, this message translates to:
  /// **'My computer'**
  String get onbDefaultComputerName;

  /// No description provided for @onbDirectKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Access key'**
  String get onbDirectKeyHint;

  /// No description provided for @onbInvitePrefillHint.
  ///
  /// In en, this message translates to:
  /// **'Invite code recognized. Set account and password to join.'**
  String get onbInvitePrefillHint;

  /// No description provided for @onbInviteReceived.
  ///
  /// In en, this message translates to:
  /// **'You\'ve got an invite'**
  String get onbInviteReceived;

  /// No description provided for @onbKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Connection key (optional)'**
  String get onbKeyHint;

  /// No description provided for @onbLoginConnectSubmit.
  ///
  /// In en, this message translates to:
  /// **'Log in and connect'**
  String get onbLoginConnectSubmit;

  /// No description provided for @onbMethodHintManual.
  ///
  /// In en, this message translates to:
  /// **'Enter an address; the rest fills in automatically'**
  String get onbMethodHintManual;

  /// No description provided for @onbMethodHintPaste.
  ///
  /// In en, this message translates to:
  /// **'Copy the link and tap to paste'**
  String get onbMethodHintPaste;

  /// No description provided for @onbMethodHintScan.
  ///
  /// In en, this message translates to:
  /// **'Point at the QR code on your computer screen'**
  String get onbMethodHintScan;

  /// No description provided for @onbMethodManualSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter an address to autocomplete'**
  String get onbMethodManualSubtitle;

  /// No description provided for @onbMethodManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter manually'**
  String get onbMethodManualTitle;

  /// No description provided for @onbMethodPasteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste an invite or connection link'**
  String get onbMethodPasteSubtitle;

  /// No description provided for @onbMethodPasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste link'**
  String get onbMethodPasteTitle;

  /// No description provided for @onbMethodScanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code on your computer'**
  String get onbMethodScanSubtitle;

  /// No description provided for @onbMethodScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get onbMethodScanTitle;

  /// No description provided for @onbMethodsTitle.
  ///
  /// In en, this message translates to:
  /// **'How do you want to connect?'**
  String get onbMethodsTitle;

  /// No description provided for @onbMoreLabel.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get onbMoreLabel;

  /// No description provided for @onbMoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get onbMoreTooltip;

  /// No description provided for @onbNicknameHint.
  ///
  /// In en, this message translates to:
  /// **'Nickname (optional)'**
  String get onbNicknameHint;

  /// No description provided for @onbPasteBoxLabel.
  ///
  /// In en, this message translates to:
  /// **'Paste a link or invite code'**
  String get onbPasteBoxLabel;

  /// No description provided for @onbPasteInviteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste invite link'**
  String get onbPasteInviteTooltip;

  /// No description provided for @onbPreviewBadge.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get onbPreviewBadge;

  /// No description provided for @onbPreviewChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get onbPreviewChecking;

  /// No description provided for @onbPreviewOffline.
  ///
  /// In en, this message translates to:
  /// **'Unreachable'**
  String get onbPreviewOffline;

  /// No description provided for @onbPreviewUnverified.
  ///
  /// In en, this message translates to:
  /// **'Not checked'**
  String get onbPreviewUnverified;

  /// No description provided for @onbScanButton.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get onbScanButton;

  /// No description provided for @onbSegmentPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste invite'**
  String get onbSegmentPaste;

  /// No description provided for @onbSegmentScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get onbSegmentScan;

  /// No description provided for @onbSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onbSkip;

  /// No description provided for @onbStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get onbStart;

  /// No description provided for @onbSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to your computer anytime'**
  String get onbSubtitle;

  /// No description provided for @onbTitle.
  ///
  /// In en, this message translates to:
  /// **'Ideas, continued'**
  String get onbTitle;

  /// No description provided for @onbUnrecognizedInput.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t recognize this input'**
  String get onbUnrecognizedInput;

  /// No description provided for @permAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get permAccessDenied;

  /// No description provided for @permAccessDeniedSub.
  ///
  /// In en, this message translates to:
  /// **'Cannot use projects or sessions on this computer'**
  String get permAccessDeniedSub;

  /// No description provided for @permAccessInherit.
  ///
  /// In en, this message translates to:
  /// **'Follow defaults & project rules'**
  String get permAccessInherit;

  /// No description provided for @permAccessReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only on this computer'**
  String get permAccessReadOnly;

  /// No description provided for @permAccessReadOnlySub.
  ///
  /// In en, this message translates to:
  /// **'Can view only, even with project edit rights'**
  String get permAccessReadOnlySub;

  /// No description provided for @permChooseRole.
  ///
  /// In en, this message translates to:
  /// **'Choose permission role'**
  String get permChooseRole;

  /// No description provided for @permCollapseProjects.
  ///
  /// In en, this message translates to:
  /// **'Hide project access'**
  String get permCollapseProjects;

  /// No description provided for @permConclusionLine.
  ///
  /// In en, this message translates to:
  /// **'You now: {outcome} · {source}'**
  String permConclusionLine(String outcome, String source);

  /// No description provided for @permConclusionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Your role info is incomplete; the rules are below'**
  String get permConclusionUnknown;

  /// No description provided for @permExpandProjects.
  ///
  /// In en, this message translates to:
  /// **'Project access'**
  String get permExpandProjects;

  /// No description provided for @permFollowInstanceDefault.
  ///
  /// In en, this message translates to:
  /// **'Follow computer default'**
  String get permFollowInstanceDefault;

  /// No description provided for @permGroupClearRole.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get permGroupClearRole;

  /// No description provided for @permGroupCreate.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get permGroupCreate;

  /// No description provided for @permGroupDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? All of its project grants will also be removed.'**
  String permGroupDeleteConfirm(String name);

  /// No description provided for @permGroupDescLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get permGroupDescLabel;

  /// No description provided for @permGroupDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Group name already exists'**
  String get permGroupDuplicate;

  /// No description provided for @permGroupEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit group'**
  String get permGroupEditTitle;

  /// No description provided for @permGroupManageMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get permGroupManageMembers;

  /// No description provided for @permGroupMembersLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} members'**
  String permGroupMembersLabel(int count);

  /// No description provided for @permGroupMergeNote.
  ///
  /// In en, this message translates to:
  /// **'Highest of personal and group role applies; groups grant read or write only'**
  String get permGroupMergeNote;

  /// No description provided for @permGroupNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get permGroupNameLabel;

  /// No description provided for @permGroupNotFound.
  ///
  /// In en, this message translates to:
  /// **'This group has already been deleted'**
  String get permGroupNotFound;

  /// No description provided for @permGroupProjectGrants.
  ///
  /// In en, this message translates to:
  /// **'Project access'**
  String get permGroupProjectGrants;

  /// No description provided for @permGroupUserInvalid.
  ///
  /// In en, this message translates to:
  /// **'Some selected users no longer exist; nothing saved'**
  String get permGroupUserInvalid;

  /// No description provided for @permGroupsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No groups yet. Create one above.'**
  String get permGroupsEmpty;

  /// No description provided for @permInstancePolicyLabel.
  ///
  /// In en, this message translates to:
  /// **'Default member access'**
  String get permInstancePolicyLabel;

  /// No description provided for @permInstancePolicySub.
  ///
  /// In en, this message translates to:
  /// **'Applies to projects without member settings'**
  String get permInstancePolicySub;

  /// No description provided for @permLastAdminBlocked.
  ///
  /// In en, this message translates to:
  /// **'Cannot demote or disable the last admin'**
  String get permLastAdminBlocked;

  /// No description provided for @permLastOwnerBlocked.
  ///
  /// In en, this message translates to:
  /// **'At least one project owner must remain'**
  String get permLastOwnerBlocked;

  /// No description provided for @permLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load permissions'**
  String get permLoadFailed;

  /// No description provided for @permMemberCountUnit.
  ///
  /// In en, this message translates to:
  /// **'{count} project grants'**
  String permMemberCountUnit(int count);

  /// No description provided for @permOutcomeAdminFull.
  ///
  /// In en, this message translates to:
  /// **'Full access as admin'**
  String get permOutcomeAdminFull;

  /// No description provided for @permOutcomeManageOnly.
  ///
  /// In en, this message translates to:
  /// **'Can manage access, cannot post'**
  String get permOutcomeManageOnly;

  /// No description provided for @permOutcomeNoAccess.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get permOutcomeNoAccess;

  /// No description provided for @permOutcomeReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get permOutcomeReadOnly;

  /// No description provided for @permOutcomeReadWrite.
  ///
  /// In en, this message translates to:
  /// **'Read and write'**
  String get permOutcomeReadWrite;

  /// No description provided for @permOverviewCurrentAdmin.
  ///
  /// In en, this message translates to:
  /// **'Current: Admin'**
  String get permOverviewCurrentAdmin;

  /// No description provided for @permOverviewCurrentMember.
  ///
  /// In en, this message translates to:
  /// **'Current: Member'**
  String get permOverviewCurrentMember;

  /// No description provided for @permOverviewInstanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Admins have full access to every project, session and member. Regular members follow the project and session rules below.'**
  String get permOverviewInstanceDesc;

  /// No description provided for @permOverviewInstanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Instance (computer)'**
  String get permOverviewInstanceTitle;

  /// No description provided for @permOverviewProjectCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: {role}'**
  String permOverviewProjectCurrent(String role);

  /// No description provided for @permOverviewProjectDesc.
  ///
  /// In en, this message translates to:
  /// **'Viewers can only read; editors can read and write; owners can manage members and the permission list. If you have not joined a project you usually cannot access it until invited or claimed by an admin (admins can open it by default).'**
  String get permOverviewProjectDesc;

  /// No description provided for @permOverviewProjectTitle.
  ///
  /// In en, this message translates to:
  /// **'Project permissions'**
  String get permOverviewProjectTitle;

  /// No description provided for @permOverviewRoleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get permOverviewRoleEditor;

  /// No description provided for @permOverviewRoleNone.
  ///
  /// In en, this message translates to:
  /// **'Not joined'**
  String get permOverviewRoleNone;

  /// No description provided for @permOverviewRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get permOverviewRoleOwner;

  /// No description provided for @permOverviewRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get permOverviewRoleViewer;

  /// No description provided for @permOverviewSessionDesc.
  ///
  /// In en, this message translates to:
  /// **'Inherits project permissions by default. When set to selected members, the session list takes priority: anyone not on the list cannot read or write session content, and the project owner keeps management access only.'**
  String get permOverviewSessionDesc;

  /// No description provided for @permOverviewSessionInList.
  ///
  /// In en, this message translates to:
  /// **'My role: {role}'**
  String permOverviewSessionInList(String role);

  /// No description provided for @permOverviewSessionInherited.
  ///
  /// In en, this message translates to:
  /// **'Current: inherits project'**
  String get permOverviewSessionInherited;

  /// No description provided for @permOverviewSessionMembers.
  ///
  /// In en, this message translates to:
  /// **'Current: selected members'**
  String get permOverviewSessionMembers;

  /// No description provided for @permOverviewSessionNotInList.
  ///
  /// In en, this message translates to:
  /// **'Not on the list'**
  String get permOverviewSessionNotInList;

  /// No description provided for @permOverviewSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session permissions'**
  String get permOverviewSessionTitle;

  /// No description provided for @permPolicyAdminOnly.
  ///
  /// In en, this message translates to:
  /// **'Admins only'**
  String get permPolicyAdminOnly;

  /// No description provided for @permPolicyAdminOnlySub.
  ///
  /// In en, this message translates to:
  /// **'Members cannot access by default'**
  String get permPolicyAdminOnlySub;

  /// No description provided for @permPolicyOpen.
  ///
  /// In en, this message translates to:
  /// **'Members read & write'**
  String get permPolicyOpen;

  /// No description provided for @permPolicyOpenSub.
  ///
  /// In en, this message translates to:
  /// **'Members can read & write (no member management)'**
  String get permPolicyOpenSub;

  /// No description provided for @permPolicyViewer.
  ///
  /// In en, this message translates to:
  /// **'Members read-only'**
  String get permPolicyViewer;

  /// No description provided for @permPolicyViewerSub.
  ///
  /// In en, this message translates to:
  /// **'Members can view by default'**
  String get permPolicyViewerSub;

  /// No description provided for @permProjectRoleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get permProjectRoleEditor;

  /// No description provided for @permProjectRoleNone.
  ///
  /// In en, this message translates to:
  /// **'Not a member'**
  String get permProjectRoleNone;

  /// No description provided for @permProjectRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get permProjectRoleOwner;

  /// No description provided for @permProjectRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get permProjectRoleViewer;

  /// No description provided for @permProjectRolesLabel.
  ///
  /// In en, this message translates to:
  /// **'Project roles'**
  String get permProjectRolesLabel;

  /// No description provided for @permRemoveRole.
  ///
  /// In en, this message translates to:
  /// **'Remove personal role'**
  String get permRemoveRole;

  /// No description provided for @permRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get permRoleAdmin;

  /// No description provided for @permRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get permRoleMember;

  /// No description provided for @permSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get permSaveChanges;

  /// No description provided for @permSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Permission rules saved and effective now'**
  String get permSavedToast;

  /// No description provided for @permSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission rules'**
  String get permSheetTitle;

  /// No description provided for @permSourceInstanceAdmin.
  ///
  /// In en, this message translates to:
  /// **'From instance admin'**
  String get permSourceInstanceAdmin;

  /// No description provided for @permSourceNotJoined.
  ///
  /// In en, this message translates to:
  /// **'Not joined to project'**
  String get permSourceNotJoined;

  /// No description provided for @permSourceProjectRole.
  ///
  /// In en, this message translates to:
  /// **'From project role'**
  String get permSourceProjectRole;

  /// No description provided for @permSourceSessionMembers.
  ///
  /// In en, this message translates to:
  /// **'From session member list'**
  String get permSourceSessionMembers;

  /// No description provided for @permSourceSessionRestricted.
  ///
  /// In en, this message translates to:
  /// **'Restricted by session member list'**
  String get permSourceSessionRestricted;

  /// No description provided for @permStatusTagBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get permStatusTagBlocked;

  /// No description provided for @permStatusTagCustomDefault.
  ///
  /// In en, this message translates to:
  /// **'Custom default'**
  String get permStatusTagCustomDefault;

  /// No description provided for @permStatusTagReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get permStatusTagReadOnly;

  /// No description provided for @permSystemRoleAdminNote.
  ///
  /// In en, this message translates to:
  /// **'Admins always have full access'**
  String get permSystemRoleAdminNote;

  /// No description provided for @permSystemRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'System role'**
  String get permSystemRoleLabel;

  /// No description provided for @permTabDefault.
  ///
  /// In en, this message translates to:
  /// **'Default rule'**
  String get permTabDefault;

  /// No description provided for @permTabGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get permTabGroups;

  /// No description provided for @permTabMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get permTabMembers;

  /// No description provided for @permUserAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal access rule'**
  String get permUserAccessLabel;

  /// No description provided for @permUserDefaultLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal default access'**
  String get permUserDefaultLabel;

  /// No description provided for @permissionManageTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissionManageTitle;

  /// No description provided for @permissionRulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission rules'**
  String get permissionRulesTitle;

  /// No description provided for @pickerErrorHint.
  ///
  /// In en, this message translates to:
  /// **'Try again, or enter the folder path manually'**
  String get pickerErrorHint;

  /// No description provided for @prevCloseTab.
  ///
  /// In en, this message translates to:
  /// **'Close tab'**
  String get prevCloseTab;

  /// No description provided for @prevCollapseLine.
  ///
  /// In en, this message translates to:
  /// **'Collapse line'**
  String get prevCollapseLine;

  /// No description provided for @prevConversionConverting.
  ///
  /// In en, this message translates to:
  /// **'Converting preview…'**
  String get prevConversionConverting;

  /// No description provided for @prevConversionEngine.
  ///
  /// In en, this message translates to:
  /// **'Conversion engine: {engine}'**
  String prevConversionEngine(String engine);

  /// No description provided for @prevConversionFailed.
  ///
  /// In en, this message translates to:
  /// **'Document conversion failed'**
  String get prevConversionFailed;

  /// No description provided for @prevConversionQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued, preparing conversion…'**
  String get prevConversionQueued;

  /// No description provided for @prevCopiedAll.
  ///
  /// In en, this message translates to:
  /// **'Copied all content'**
  String get prevCopiedAll;

  /// No description provided for @prevCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get prevCopy;

  /// No description provided for @prevDataImageNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Inline data image not loaded automatically'**
  String get prevDataImageNotLoaded;

  /// No description provided for @prevDocumentLink.
  ///
  /// In en, this message translates to:
  /// **'Link in document: {url}'**
  String prevDocumentLink(String url);

  /// No description provided for @prevDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get prevDownload;

  /// No description provided for @prevDownloadOriginal.
  ///
  /// In en, this message translates to:
  /// **'Download original'**
  String get prevDownloadOriginal;

  /// No description provided for @prevDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {size}'**
  String prevDownloaded(String size);

  /// No description provided for @prevDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get prevDownloading;

  /// No description provided for @prevEmptyFile.
  ///
  /// In en, this message translates to:
  /// **'Empty file (0 B)'**
  String get prevEmptyFile;

  /// No description provided for @prevErrorCrossOrigin.
  ///
  /// In en, this message translates to:
  /// **'Preview resource is not from the connected device; blocked'**
  String get prevErrorCrossOrigin;

  /// No description provided for @prevErrorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to preview this file or its path isn\'t allowed'**
  String get prevErrorForbidden;

  /// No description provided for @prevErrorImageUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This image can\'t be previewed online yet'**
  String get prevErrorImageUnsupported;

  /// No description provided for @prevErrorInvalidBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid preview service address: {url}'**
  String prevErrorInvalidBaseUrl(String url);

  /// No description provided for @prevErrorInvalidManifestFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid preview manifest response format'**
  String get prevErrorInvalidManifestFormat;

  /// No description provided for @prevErrorLoadFailedCode.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load preview ({code})'**
  String prevErrorLoadFailedCode(String code);

  /// No description provided for @prevErrorLoadFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load file ({status})'**
  String prevErrorLoadFileFailed(String status);

  /// No description provided for @prevErrorLoadFileHttp.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load file (HTTP {status})'**
  String prevErrorLoadFileHttp(String status);

  /// No description provided for @prevErrorLoadPreview.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load preview. Try again.'**
  String get prevErrorLoadPreview;

  /// No description provided for @prevErrorMaxSize.
  ///
  /// In en, this message translates to:
  /// **'Reached the maximum preview size (20 MB)'**
  String get prevErrorMaxSize;

  /// No description provided for @prevErrorMissingImage.
  ///
  /// In en, this message translates to:
  /// **'Preview manifest didn\'t provide an image resource'**
  String get prevErrorMissingImage;

  /// No description provided for @prevErrorMissingText.
  ///
  /// In en, this message translates to:
  /// **'Preview manifest is missing the text resource'**
  String get prevErrorMissingText;

  /// No description provided for @prevErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network connection failed. Check your connection and try again.'**
  String get prevErrorNetwork;

  /// No description provided for @prevErrorNetworkRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Network request failed'**
  String get prevErrorNetworkRequestFailed;

  /// No description provided for @prevErrorNoDownloadResource.
  ///
  /// In en, this message translates to:
  /// **'This file has no download available'**
  String get prevErrorNoDownloadResource;

  /// No description provided for @prevErrorNonHttpResource.
  ///
  /// In en, this message translates to:
  /// **'Refused to load non-http(s) preview resource: {url}'**
  String prevErrorNonHttpResource(String url);

  /// No description provided for @prevErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'The file doesn\'t exist or has been moved'**
  String get prevErrorNotFound;

  /// No description provided for @prevErrorNothingToDownload.
  ///
  /// In en, this message translates to:
  /// **'Nothing to download right now'**
  String get prevErrorNothingToDownload;

  /// No description provided for @prevErrorParseResourceUrl.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t parse preview resource address: {url}'**
  String prevErrorParseResourceUrl(String url);

  /// No description provided for @prevErrorRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid file range requested'**
  String get prevErrorRangeInvalid;

  /// No description provided for @prevErrorResourceUrlEmpty.
  ///
  /// In en, this message translates to:
  /// **'Preview resource address is empty'**
  String get prevErrorResourceUrlEmpty;

  /// No description provided for @prevErrorTicketExpired.
  ///
  /// In en, this message translates to:
  /// **'Preview link expired or is invalid. Try again.'**
  String get prevErrorTicketExpired;

  /// No description provided for @prevErrorTicketInvalid.
  ///
  /// In en, this message translates to:
  /// **'Preview ticket is expired or invalid'**
  String get prevErrorTicketInvalid;

  /// No description provided for @prevErrorUnsafeUrl.
  ///
  /// In en, this message translates to:
  /// **'Unsafe preview resource address blocked'**
  String get prevErrorUnsafeUrl;

  /// No description provided for @prevExpandLine.
  ///
  /// In en, this message translates to:
  /// **'Expand line'**
  String get prevExpandLine;

  /// No description provided for @prevExternalImageNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'External image not loaded automatically: {url}'**
  String prevExternalImageNotLoaded(String url);

  /// No description provided for @prevFilePreview.
  ///
  /// In en, this message translates to:
  /// **'File preview'**
  String get prevFilePreview;

  /// No description provided for @prevFileTooLargeLoaded.
  ///
  /// In en, this message translates to:
  /// **'File too large — loaded {size}'**
  String prevFileTooLargeLoaded(String size);

  /// No description provided for @prevFileTooLargeTruncated.
  ///
  /// In en, this message translates to:
  /// **'File too large — showing the first {size} (truncated)'**
  String prevFileTooLargeTruncated(String size);

  /// No description provided for @prevHighlightOff.
  ///
  /// In en, this message translates to:
  /// **'Highlight off'**
  String get prevHighlightOff;

  /// No description provided for @prevHighlightOn.
  ///
  /// In en, this message translates to:
  /// **'Highlight on'**
  String get prevHighlightOn;

  /// No description provided for @prevIgnoredUnsafeLink.
  ///
  /// In en, this message translates to:
  /// **'Ignored unsafe link'**
  String get prevIgnoredUnsafeLink;

  /// No description provided for @prevImageDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t decode image data'**
  String get prevImageDecodeFailed;

  /// No description provided for @prevImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load image'**
  String get prevImageLoadFailed;

  /// No description provided for @prevJump.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get prevJump;

  /// No description provided for @prevLineNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get prevLineNumberHint;

  /// No description provided for @prevLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get prevLoadMore;

  /// No description provided for @prevLoadMoreError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the rest: {error}'**
  String prevLoadMoreError(String error);

  /// No description provided for @prevLoadedOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Loaded {loaded} / {total}'**
  String prevLoadedOfTotal(String loaded, String total);

  /// No description provided for @prevLoadedSize.
  ///
  /// In en, this message translates to:
  /// **'Loaded {size}'**
  String prevLoadedSize(String size);

  /// No description provided for @prevLoadingImage.
  ///
  /// In en, this message translates to:
  /// **'Loading image…'**
  String get prevLoadingImage;

  /// No description provided for @prevLoadingMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Loading Markdown…'**
  String get prevLoadingMarkdown;

  /// No description provided for @prevLoadingPreview.
  ///
  /// In en, this message translates to:
  /// **'Loading preview…'**
  String get prevLoadingPreview;

  /// No description provided for @prevLoadingSource.
  ///
  /// In en, this message translates to:
  /// **'Loading source…'**
  String get prevLoadingSource;

  /// No description provided for @prevLongLineExpanded.
  ///
  /// In en, this message translates to:
  /// **'Long line expanded'**
  String get prevLongLineExpanded;

  /// No description provided for @prevLongLineExpandedTruncated.
  ///
  /// In en, this message translates to:
  /// **'Long line expanded (first 50000 chars only)'**
  String get prevLongLineExpandedTruncated;

  /// No description provided for @prevLongLineTruncated.
  ///
  /// In en, this message translates to:
  /// **'Line is too long, truncated — tap to expand'**
  String get prevLongLineTruncated;

  /// No description provided for @prevModeRendered.
  ///
  /// In en, this message translates to:
  /// **'Rendered'**
  String get prevModeRendered;

  /// No description provided for @prevModeSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get prevModeSource;

  /// No description provided for @prevNextImage.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get prevNextImage;

  /// No description provided for @prevNoDownloadable.
  ///
  /// In en, this message translates to:
  /// **'Nothing available to download'**
  String get prevNoDownloadable;

  /// No description provided for @prevNoFileOpen.
  ///
  /// In en, this message translates to:
  /// **'No file open'**
  String get prevNoFileOpen;

  /// No description provided for @prevOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get prevOpenInBrowser;

  /// No description provided for @prevOpenInOtherApp.
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get prevOpenInOtherApp;

  /// No description provided for @prevOpenLinkExternally.
  ///
  /// In en, this message translates to:
  /// **'Opening link externally: {url}'**
  String prevOpenLinkExternally(String url);

  /// No description provided for @prevPluginMissing.
  ///
  /// In en, this message translates to:
  /// **'Preview plugin not installed ({renderer})'**
  String prevPluginMissing(String renderer);

  /// No description provided for @prevPreviousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get prevPreviousImage;

  /// No description provided for @prevReadyInOtherApp.
  ///
  /// In en, this message translates to:
  /// **'Ready to open in another app'**
  String get prevReadyInOtherApp;

  /// No description provided for @prevRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get prevRefresh;

  /// No description provided for @prevRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get prevRefreshStatus;

  /// No description provided for @prevRelativeImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load relative image: {path}'**
  String prevRelativeImageFailed(String path);

  /// No description provided for @prevUnsupportedOnline.
  ///
  /// In en, this message translates to:
  /// **'This file type can\'t be previewed online yet'**
  String get prevUnsupportedOnline;

  /// No description provided for @prevUntitledFile.
  ///
  /// In en, this message translates to:
  /// **'Untitled file'**
  String get prevUntitledFile;

  /// No description provided for @prevWrapOff.
  ///
  /// In en, this message translates to:
  /// **'Wrap off'**
  String get prevWrapOff;

  /// No description provided for @prevWrapOn.
  ///
  /// In en, this message translates to:
  /// **'Wrap on'**
  String get prevWrapOn;

  /// No description provided for @projAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get projAdd;

  /// No description provided for @projAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add folder'**
  String get projAddFolder;

  /// No description provided for @projAddMember.
  ///
  /// In en, this message translates to:
  /// **'Add member'**
  String get projAddMember;

  /// No description provided for @projAddMemberUserIdRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a user ID or username'**
  String get projAddMemberUserIdRequired;

  /// No description provided for @projAdditionalFolders.
  ///
  /// In en, this message translates to:
  /// **'+{count} folders'**
  String projAdditionalFolders(int count);

  /// No description provided for @projApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get projApprove;

  /// No description provided for @projArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get projArchived;

  /// No description provided for @projAuthRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in expired or you\'re not signed in. Sign in to view projects.'**
  String get projAuthRequiredBody;

  /// No description provided for @projAuthRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to this computer first'**
  String get projAuthRequiredTitle;

  /// No description provided for @projBackToStart.
  ///
  /// In en, this message translates to:
  /// **'Back to starting folder'**
  String get projBackToStart;

  /// No description provided for @projChooseDefaultDir.
  ///
  /// In en, this message translates to:
  /// **'Select a default folder'**
  String get projChooseDefaultDir;

  /// No description provided for @projChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get projChooseFolder;

  /// No description provided for @projComposeHostPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose computer'**
  String get projComposeHostPickerTitle;

  /// No description provided for @projCreateFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create folder: {error}'**
  String projCreateFolderFailed(String error);

  /// No description provided for @projDefaultDirNotice.
  ///
  /// In en, this message translates to:
  /// **'Changing the default folder only affects new sessions; existing sessions keep their working directory'**
  String get projDefaultDirNotice;

  /// No description provided for @projDefaultDirectory.
  ///
  /// In en, this message translates to:
  /// **'Default directory'**
  String get projDefaultDirectory;

  /// No description provided for @projDefaultFolder.
  ///
  /// In en, this message translates to:
  /// **'Default folder'**
  String get projDefaultFolder;

  /// No description provided for @projDirAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This folder is already in the list'**
  String get projDirAlreadyAdded;

  /// No description provided for @projDiscardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get projDiscardChanges;

  /// No description provided for @projEditProject.
  ///
  /// In en, this message translates to:
  /// **'Edit project'**
  String get projEditProject;

  /// No description provided for @projEmpty.
  ///
  /// In en, this message translates to:
  /// **'No projects yet'**
  String get projEmpty;

  /// No description provided for @projErrorDuplicateDir.
  ///
  /// In en, this message translates to:
  /// **'Duplicate directory'**
  String get projErrorDuplicateDir;

  /// No description provided for @projErrorLastOwner.
  ///
  /// In en, this message translates to:
  /// **'At least one project owner is required'**
  String get projErrorLastOwner;

  /// No description provided for @projErrorPathForbidden.
  ///
  /// In en, this message translates to:
  /// **'Directory is outside the allowed range'**
  String get projErrorPathForbidden;

  /// No description provided for @projErrorRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String projErrorRequestFailed(int code);

  /// No description provided for @projFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get projFolderEmpty;

  /// No description provided for @projFolderForbidden.
  ///
  /// In en, this message translates to:
  /// **'This folder is outside the accessible range'**
  String get projFolderForbidden;

  /// No description provided for @projFolderNameDots.
  ///
  /// In en, this message translates to:
  /// **'Folder name cannot contain ..'**
  String get projFolderNameDots;

  /// No description provided for @projFolderNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Folder name cannot be empty'**
  String get projFolderNameEmpty;

  /// No description provided for @projFolderNameHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get projFolderNameHint;

  /// No description provided for @projFolderNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid folder name'**
  String get projFolderNameInvalid;

  /// No description provided for @projFolderNameSlash.
  ///
  /// In en, this message translates to:
  /// **'Folder name cannot contain / or \\'**
  String get projFolderNameSlash;

  /// No description provided for @projFolderNotFound.
  ///
  /// In en, this message translates to:
  /// **'Folder not found'**
  String get projFolderNotFound;

  /// No description provided for @projForbiddenMessage.
  ///
  /// In en, this message translates to:
  /// **'This account doesn\'t have permission to view projects. Ask the computer\'s admin to invite you.'**
  String get projForbiddenMessage;

  /// No description provided for @projGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get projGo;

  /// No description provided for @projGoLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get projGoLogin;

  /// No description provided for @projGroupForbidden.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get projGroupForbidden;

  /// No description provided for @projGroupLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load'**
  String get projGroupLoadFailed;

  /// No description provided for @projGroupNeedsLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign-in required'**
  String get projGroupNeedsLogin;

  /// No description provided for @projHasDraft.
  ///
  /// In en, this message translates to:
  /// **'Project has drafts'**
  String get projHasDraft;

  /// No description provided for @projHideArchived.
  ///
  /// In en, this message translates to:
  /// **'Hide archived'**
  String get projHideArchived;

  /// No description provided for @projInvalidBrowseResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid directory browse response'**
  String get projInvalidBrowseResponse;

  /// No description provided for @projInvalidCreateResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid create project response'**
  String get projInvalidCreateResponse;

  /// No description provided for @projInvalidHomeResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid home directory response'**
  String get projInvalidHomeResponse;

  /// No description provided for @projInvalidJoinRequestResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid join request response'**
  String get projInvalidJoinRequestResponse;

  /// No description provided for @projInvalidPrimaryDirResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid set primary directory response'**
  String get projInvalidPrimaryDirResponse;

  /// No description provided for @projInvalidUpdateResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid update project response'**
  String get projInvalidUpdateResponse;

  /// No description provided for @projJoinRequestsNoPermission.
  ///
  /// In en, this message translates to:
  /// **'Only project owners can view join requests'**
  String get projJoinRequestsNoPermission;

  /// No description provided for @projKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get projKeepEditing;

  /// No description provided for @projLoadFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Load failed · Tap to retry'**
  String get projLoadFailedRetry;

  /// No description provided for @projLoadFailedRetryDetail.
  ///
  /// In en, this message translates to:
  /// **'Load failed · Tap to retry ({error})'**
  String projLoadFailedRetryDetail(String error);

  /// No description provided for @projLoadFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load folders'**
  String get projLoadFolderFailed;

  /// No description provided for @projManualPath.
  ///
  /// In en, this message translates to:
  /// **'Enter path manually'**
  String get projManualPath;

  /// No description provided for @projManualPathHint.
  ///
  /// In en, this message translates to:
  /// **'Enter full path'**
  String get projManualPathHint;

  /// No description provided for @projMemberAdded.
  ///
  /// In en, this message translates to:
  /// **'Member added'**
  String get projMemberAdded;

  /// No description provided for @projMembersSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get projMembersSaved;

  /// No description provided for @projMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get projMembersTitle;

  /// No description provided for @projMenuClaim.
  ///
  /// In en, this message translates to:
  /// **'Claim project'**
  String get projMenuClaim;

  /// No description provided for @projMenuEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get projMenuEdit;

  /// No description provided for @projMenuJoinRequests.
  ///
  /// In en, this message translates to:
  /// **'Join requests'**
  String get projMenuJoinRequests;

  /// No description provided for @projMenuMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get projMenuMembers;

  /// No description provided for @projMenuRequestJoin.
  ///
  /// In en, this message translates to:
  /// **'Request to join'**
  String get projMenuRequestJoin;

  /// No description provided for @projMenuRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get projMenuRestore;

  /// No description provided for @projMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'Project menu'**
  String get projMenuTooltip;

  /// No description provided for @projMenuViewMembers.
  ///
  /// In en, this message translates to:
  /// **'View members'**
  String get projMenuViewMembers;

  /// No description provided for @projMenuViewSessions.
  ///
  /// In en, this message translates to:
  /// **'All sessions'**
  String get projMenuViewSessions;

  /// No description provided for @projNameHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the folder name'**
  String get projNameHint;

  /// No description provided for @projNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Project name (optional)'**
  String get projNameLabel;

  /// No description provided for @projNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get projNewFolder;

  /// No description provided for @projNewProject.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get projNewProject;

  /// No description provided for @projNoFolderSelected.
  ///
  /// In en, this message translates to:
  /// **'No folder selected'**
  String get projNoFolderSelected;

  /// No description provided for @projNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders'**
  String get projNoFolders;

  /// No description provided for @projNoJoinRequests.
  ///
  /// In en, this message translates to:
  /// **'No pending join requests'**
  String get projNoJoinRequests;

  /// No description provided for @projNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching projects'**
  String get projNoMatch;

  /// No description provided for @projNoMembers.
  ///
  /// In en, this message translates to:
  /// **'No project members yet'**
  String get projNoMembers;

  /// No description provided for @projNoOtherFolders.
  ///
  /// In en, this message translates to:
  /// **'No other folders'**
  String get projNoOtherFolders;

  /// No description provided for @projOtherFolders.
  ///
  /// In en, this message translates to:
  /// **'Other folders ({count})'**
  String projOtherFolders(int count);

  /// No description provided for @projPendingRemove.
  ///
  /// In en, this message translates to:
  /// **'Pending removal: {name}'**
  String projPendingRemove(String name);

  /// No description provided for @projProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get projProcessing;

  /// No description provided for @projProjectMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} · Members'**
  String projProjectMembersTitle(String name);

  /// No description provided for @projRecheck.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get projRecheck;

  /// No description provided for @projRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String projRefreshFailed(String error);

  /// No description provided for @projReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get projReject;

  /// No description provided for @projReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get projReload;

  /// No description provided for @projRemoveFolder.
  ///
  /// In en, this message translates to:
  /// **'Remove folder'**
  String get projRemoveFolder;

  /// No description provided for @projRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove member'**
  String get projRemoveMember;

  /// No description provided for @projRequestApproved.
  ///
  /// In en, this message translates to:
  /// **'Join request approved'**
  String get projRequestApproved;

  /// No description provided for @projRequestRejected.
  ///
  /// In en, this message translates to:
  /// **'Join request rejected'**
  String get projRequestRejected;

  /// No description provided for @projRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get projRoleAdmin;

  /// No description provided for @projRoleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get projRoleEditor;

  /// No description provided for @projRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get projRoleLabel;

  /// No description provided for @projRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get projRoleMember;

  /// No description provided for @projRoleNone.
  ///
  /// In en, this message translates to:
  /// **'Not joined'**
  String get projRoleNone;

  /// No description provided for @projRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get projRoleOwner;

  /// No description provided for @projRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get projRoleViewer;

  /// No description provided for @projSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save {count} changes'**
  String projSaveChanges(int count);

  /// No description provided for @projSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search project names or folders'**
  String get projSearchHint;

  /// No description provided for @projSelectCurrentFolder.
  ///
  /// In en, this message translates to:
  /// **'Select this folder'**
  String get projSelectCurrentFolder;

  /// No description provided for @projSessionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sessions'**
  String projSessionCount(int count);

  /// No description provided for @projSetDefault.
  ///
  /// In en, this message translates to:
  /// **'Make default'**
  String get projSetDefault;

  /// No description provided for @projSnackArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Archive failed: {error}'**
  String projSnackArchiveFailed(String error);

  /// No description provided for @projSnackArchived.
  ///
  /// In en, this message translates to:
  /// **'Project archived'**
  String get projSnackArchived;

  /// No description provided for @projSnackClaimFailed.
  ///
  /// In en, this message translates to:
  /// **'Claim failed: {error}'**
  String projSnackClaimFailed(String error);

  /// No description provided for @projSnackClaimed.
  ///
  /// In en, this message translates to:
  /// **'Project claimed'**
  String get projSnackClaimed;

  /// No description provided for @projSnackJoinFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed: {error}'**
  String projSnackJoinFailed(String error);

  /// No description provided for @projSnackJoinRequested.
  ///
  /// In en, this message translates to:
  /// **'Join request submitted'**
  String get projSnackJoinRequested;

  /// No description provided for @projSnackRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String projSnackRestoreFailed(String error);

  /// No description provided for @projSnackRestored.
  ///
  /// In en, this message translates to:
  /// **'Project restored'**
  String get projSnackRestored;

  /// No description provided for @projUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get projUndo;

  /// No description provided for @projUnsavedBody.
  ///
  /// In en, this message translates to:
  /// **'Your member changes will be lost if you leave.'**
  String get projUnsavedBody;

  /// No description provided for @projUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get projUnsavedTitle;

  /// No description provided for @projUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled project'**
  String get projUntitled;

  /// No description provided for @projUserIdLabel.
  ///
  /// In en, this message translates to:
  /// **'User ID / Username'**
  String get projUserIdLabel;

  /// No description provided for @providerAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add provider'**
  String get providerAddAction;

  /// No description provided for @providerAddModel.
  ///
  /// In en, this message translates to:
  /// **'Add model'**
  String get providerAddModel;

  /// No description provided for @providerAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add provider'**
  String get providerAddTitle;

  /// No description provided for @providerAddedToast.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get providerAddedToast;

  /// No description provided for @providerAdminLockTag.
  ///
  /// In en, this message translates to:
  /// **'Admin only'**
  String get providerAdminLockTag;

  /// No description provided for @providerAdminOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Only the Gateway admin of this computer can manage this'**
  String get providerAdminOnlyHint;

  /// No description provided for @providerAdvancedTitle.
  ///
  /// In en, this message translates to:
  /// **'Model settings'**
  String get providerAdvancedTitle;

  /// No description provided for @providerApiKeySetPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Set — enter to replace'**
  String get providerApiKeySetPlaceholder;

  /// No description provided for @providerBreadcrumbParent.
  ///
  /// In en, this message translates to:
  /// **'Model providers'**
  String get providerBreadcrumbParent;

  /// No description provided for @providerBuiltinTag.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get providerBuiltinTag;

  /// No description provided for @providerCapDynamicTools.
  ///
  /// In en, this message translates to:
  /// **'Dynamic tool loading'**
  String get providerCapDynamicTools;

  /// No description provided for @providerCapImageIn.
  ///
  /// In en, this message translates to:
  /// **'Image input'**
  String get providerCapImageIn;

  /// No description provided for @providerCapVideoIn.
  ///
  /// In en, this message translates to:
  /// **'Video input'**
  String get providerCapVideoIn;

  /// No description provided for @providerCapabilitiesLabel.
  ///
  /// In en, this message translates to:
  /// **'Capabilities'**
  String get providerCapabilitiesLabel;

  /// No description provided for @providerCatalogApplyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Replace current model list with catalog models?'**
  String get providerCatalogApplyConfirm;

  /// No description provided for @providerCatalogCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick fill from models.dev'**
  String get providerCatalogCardTitle;

  /// No description provided for @providerCatalogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching providers'**
  String get providerCatalogEmpty;

  /// No description provided for @providerCatalogLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load catalog. Check network and retry'**
  String get providerCatalogLoadError;

  /// No description provided for @providerCatalogNeedsUrlTag.
  ///
  /// In en, this message translates to:
  /// **'Base URL needed'**
  String get providerCatalogNeedsUrlTag;

  /// No description provided for @providerCatalogRejectedTag.
  ///
  /// In en, this message translates to:
  /// **'Unsupported'**
  String get providerCatalogRejectedTag;

  /// No description provided for @providerCatalogSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search providers or models'**
  String get providerCatalogSearchHint;

  /// No description provided for @providerCatalogSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick provider from models.dev'**
  String get providerCatalogSheetTitle;

  /// No description provided for @providerColContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get providerColContext;

  /// No description provided for @providerColDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get providerColDisplayName;

  /// No description provided for @providerColModelId.
  ///
  /// In en, this message translates to:
  /// **'Model ID'**
  String get providerColModelId;

  /// No description provided for @providerCustomGroup.
  ///
  /// In en, this message translates to:
  /// **'Custom providers'**
  String get providerCustomGroup;

  /// No description provided for @providerDefaultModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Default model'**
  String get providerDefaultModelLabel;

  /// No description provided for @providerDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete provider'**
  String get providerDeleteAction;

  /// No description provided for @providerDeleteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get providerDeleteConfirmAction;

  /// No description provided for @providerDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the provider and its {count} model entries.'**
  String providerDeleteConfirmBody(int count);

  /// No description provided for @providerDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String providerDeleteConfirmTitle(String name);

  /// No description provided for @providerDeleteDefaultWarning.
  ///
  /// In en, this message translates to:
  /// **'The global default model belongs to this provider. Pick a new default model afterwards.'**
  String get providerDeleteDefaultWarning;

  /// No description provided for @providerEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit provider'**
  String get providerEditTitle;

  /// No description provided for @providerEffortAdd.
  ///
  /// In en, this message translates to:
  /// **'Add thinking level'**
  String get providerEffortAdd;

  /// No description provided for @providerEffortsLabel.
  ///
  /// In en, this message translates to:
  /// **'Thinking levels'**
  String get providerEffortsLabel;

  /// No description provided for @providerEmptyCustom.
  ///
  /// In en, this message translates to:
  /// **'No custom providers'**
  String get providerEmptyCustom;

  /// No description provided for @providerEmptyCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Add a provider or import from models.dev'**
  String get providerEmptyCustomHint;

  /// No description provided for @providerErrorAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Provider with this ID already exists'**
  String get providerErrorAlreadyExists;

  /// No description provided for @providerErrorApiKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'API Key is required'**
  String get providerErrorApiKeyRequired;

  /// No description provided for @providerErrorAuthRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to the Gateway account on this computer first'**
  String get providerErrorAuthRequired;

  /// No description provided for @providerErrorBaseUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Base URL is invalid or contains an env placeholder'**
  String get providerErrorBaseUrlInvalid;

  /// No description provided for @providerErrorBaseUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Base URL is required'**
  String get providerErrorBaseUrlRequired;

  /// No description provided for @providerErrorCatalogUnavailable.
  ///
  /// In en, this message translates to:
  /// **'models.dev catalog is temporarily unavailable'**
  String get providerErrorCatalogUnavailable;

  /// No description provided for @providerErrorConflictBody.
  ///
  /// In en, this message translates to:
  /// **'This provider was updated by another admin while you were editing. Reload latest values or overwrite with your current form.'**
  String get providerErrorConflictBody;

  /// No description provided for @providerErrorConflictOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite anyway'**
  String get providerErrorConflictOverwrite;

  /// No description provided for @providerErrorConflictReload.
  ///
  /// In en, this message translates to:
  /// **'Reload latest'**
  String get providerErrorConflictReload;

  /// No description provided for @providerErrorConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Changed by another admin'**
  String get providerErrorConflictTitle;

  /// No description provided for @providerErrorContextInvalid.
  ///
  /// In en, this message translates to:
  /// **'Context size must be a positive integer'**
  String get providerErrorContextInvalid;

  /// No description provided for @providerErrorContextRequired.
  ///
  /// In en, this message translates to:
  /// **'Context size is required'**
  String get providerErrorContextRequired;

  /// No description provided for @providerErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Operation failed: {msg}'**
  String providerErrorGeneric(String msg);

  /// No description provided for @providerErrorIdDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This ID already exists. Choose another'**
  String get providerErrorIdDuplicate;

  /// No description provided for @providerErrorIdInvalid.
  ///
  /// In en, this message translates to:
  /// **'ID must start with a letter or digit and only use letters, digits, \"-\", \"_\" or spaces'**
  String get providerErrorIdInvalid;

  /// No description provided for @providerErrorIdRequired.
  ///
  /// In en, this message translates to:
  /// **'ID is required'**
  String get providerErrorIdRequired;

  /// No description provided for @providerErrorManagedOauth.
  ///
  /// In en, this message translates to:
  /// **'Kimi subscription is OAuth-managed; sign in or out instead'**
  String get providerErrorManagedOauth;

  /// No description provided for @providerErrorMaxOutputInvalid.
  ///
  /// In en, this message translates to:
  /// **'Max output must be a positive integer or empty'**
  String get providerErrorMaxOutputInvalid;

  /// No description provided for @providerErrorModelDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate model {model}'**
  String providerErrorModelDuplicate(String model);

  /// No description provided for @providerErrorModelRequired.
  ///
  /// In en, this message translates to:
  /// **'Model ID is required'**
  String get providerErrorModelRequired;

  /// No description provided for @providerErrorNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get providerErrorNameRequired;

  /// No description provided for @providerErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network unstable. Please try again later'**
  String get providerErrorNetwork;

  /// No description provided for @providerErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Provider does not exist or was removed by another admin'**
  String get providerErrorNotFound;

  /// No description provided for @providerFetchModels.
  ///
  /// In en, this message translates to:
  /// **'Fetch models'**
  String get providerFetchModels;

  /// No description provided for @providerFetchModelsAuth.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Check the API key'**
  String get providerFetchModelsAuth;

  /// No description provided for @providerFetchModelsDone.
  ///
  /// In en, this message translates to:
  /// **'Updated model list ({count} added)'**
  String providerFetchModelsDone(int count);

  /// No description provided for @providerFetchModelsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Endpoint returned no models'**
  String get providerFetchModelsEmpty;

  /// No description provided for @providerFetchModelsHttp.
  ///
  /// In en, this message translates to:
  /// **'Request failed (HTTP {status})'**
  String providerFetchModelsHttp(int status);

  /// No description provided for @providerFetchModelsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Request failed. Check network and Base URL'**
  String get providerFetchModelsNetwork;

  /// No description provided for @providerFetchModelsNoNew.
  ///
  /// In en, this message translates to:
  /// **'All remote models already added'**
  String get providerFetchModelsNoNew;

  /// No description provided for @providerFetchModelsNotFound.
  ///
  /// In en, this message translates to:
  /// **'Models endpoint not found. Check Base URL'**
  String get providerFetchModelsNotFound;

  /// No description provided for @providerFetchModelsParse.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized response format'**
  String get providerFetchModelsParse;

  /// No description provided for @providerFetchModelsRequest.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch model list'**
  String get providerFetchModelsRequest;

  /// No description provided for @providerFetchModelsTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out. Try again later'**
  String get providerFetchModelsTimeout;

  /// No description provided for @providerFetchModelsTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Model list response is too large'**
  String get providerFetchModelsTooLarge;

  /// No description provided for @providerFetchModelsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Fetching model list is not supported for Vertex AI'**
  String get providerFetchModelsUnsupported;

  /// No description provided for @providerFieldIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get providerFieldIdLabel;

  /// No description provided for @providerFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get providerFieldName;

  /// No description provided for @providerFieldSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get providerFieldSource;

  /// No description provided for @providerFieldType.
  ///
  /// In en, this message translates to:
  /// **'API protocol'**
  String get providerFieldType;

  /// No description provided for @providerGlobalDefaultModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Global default model'**
  String get providerGlobalDefaultModelLabel;

  /// No description provided for @providerGoGatewayLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a Gateway admin account'**
  String get providerGoGatewayLogin;

  /// No description provided for @providerImportRegistryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from api.json'**
  String get providerImportRegistryTitle;

  /// No description provided for @providerKeyNotSet.
  ///
  /// In en, this message translates to:
  /// **'Key not set'**
  String get providerKeyNotSet;

  /// No description provided for @providerKimiSubscriptionName.
  ///
  /// In en, this message translates to:
  /// **'Kimi subscription'**
  String get providerKimiSubscriptionName;

  /// No description provided for @providerLoginToSeeModels.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view models'**
  String get providerLoginToSeeModels;

  /// No description provided for @providerManagedReadonly.
  ///
  /// In en, this message translates to:
  /// **'Built-in provider; settings are read-only'**
  String get providerManagedReadonly;

  /// No description provided for @providerMaxOutputLabel.
  ///
  /// In en, this message translates to:
  /// **'Max output tokens'**
  String get providerMaxOutputLabel;

  /// No description provided for @providerModelCount.
  ///
  /// In en, this message translates to:
  /// **'{count} models'**
  String providerModelCount(int count);

  /// No description provided for @providerModelNameHint.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get providerModelNameHint;

  /// No description provided for @providerModelsLabel.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get providerModelsLabel;

  /// No description provided for @providerOauthTag.
  ///
  /// In en, this message translates to:
  /// **'OAuth'**
  String get providerOauthTag;

  /// No description provided for @providerRefreshModelsDone.
  ///
  /// In en, this message translates to:
  /// **'Models refreshed'**
  String get providerRefreshModelsDone;

  /// No description provided for @providerRefreshModelsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to refresh models: {msg}'**
  String providerRefreshModelsFailed(String msg);

  /// No description provided for @providerRegistryApiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Access key (optional)'**
  String get providerRegistryApiKeyLabel;

  /// No description provided for @providerRegistryImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get providerRegistryImportAction;

  /// No description provided for @providerRegistryImportedToast.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} providers'**
  String providerRegistryImportedToast(int count);

  /// No description provided for @providerRegistryReadonlyHint.
  ///
  /// In en, this message translates to:
  /// **'Managed by registry {host}; read-only'**
  String providerRegistryReadonlyHint(String host);

  /// No description provided for @providerRegistryUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'api.json URL'**
  String get providerRegistryUrlLabel;

  /// No description provided for @providerRemoteUpdatedNotice.
  ///
  /// In en, this message translates to:
  /// **'Another admin updated this configuration. Latest values are shown.'**
  String get providerRemoteUpdatedNotice;

  /// No description provided for @providerRemoveModel.
  ///
  /// In en, this message translates to:
  /// **'Remove model'**
  String get providerRemoveModel;

  /// No description provided for @providerSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get providerSaveAction;

  /// No description provided for @providerSavedDefaultPartialError.
  ///
  /// In en, this message translates to:
  /// **'Provider saved, but setting default model failed: {msg}'**
  String providerSavedDefaultPartialError(String msg);

  /// No description provided for @providerSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get providerSavedToast;

  /// No description provided for @providerSourceCatalog.
  ///
  /// In en, this message translates to:
  /// **'From models.dev'**
  String get providerSourceCatalog;

  /// No description provided for @providerSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get providerSourceManual;

  /// No description provided for @providerSourceOtherGroup.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get providerSourceOtherGroup;

  /// No description provided for @providerSourcePresetGroup.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get providerSourcePresetGroup;

  /// No description provided for @providerSourceRegistry.
  ///
  /// In en, this message translates to:
  /// **'api.json source'**
  String get providerSourceRegistry;

  /// No description provided for @providerStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get providerStatusConnected;

  /// No description provided for @providerStatusError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get providerStatusError;

  /// No description provided for @providerStatusUnconfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get providerStatusUnconfigured;

  /// No description provided for @providersManageEntry.
  ///
  /// In en, this message translates to:
  /// **'Model providers'**
  String get providersManageEntry;

  /// No description provided for @providersOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Model providers'**
  String get providersOverviewTitle;

  /// No description provided for @queueDismissTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get queueDismissTooltip;

  /// No description provided for @queueEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'No messages are queued'**
  String get queueEmptySubtitle;

  /// No description provided for @queueEmptyText.
  ///
  /// In en, this message translates to:
  /// **'(No text content)'**
  String get queueEmptyText;

  /// No description provided for @queueEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get queueEmptyTitle;

  /// No description provided for @queueErrorNoCommandPort.
  ///
  /// In en, this message translates to:
  /// **'Queue controls aren\'t configured, so the order can\'t change'**
  String get queueErrorNoCommandPort;

  /// No description provided for @queueErrorReloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh the queue. Try again later.'**
  String get queueErrorReloadFailed;

  /// No description provided for @queueErrorReorderFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reorder queue. Check your connection and try again.'**
  String get queueErrorReorderFailed;

  /// No description provided for @queueErrorReorderFailedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reorder queue: {message}'**
  String queueErrorReorderFailedWithReason(String message);

  /// No description provided for @queueErrorReorderNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Queue order change didn\'t take effect'**
  String get queueErrorReorderNotApplied;

  /// No description provided for @queueErrorReorderNotAppliedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Queue order change didn\'t take effect ({reason})'**
  String queueErrorReorderNotAppliedWithReason(String reason);

  /// No description provided for @queueErrorSteerFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t steer. Try again later.'**
  String get queueErrorSteerFailed;

  /// No description provided for @queueErrorSteerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t steer right now'**
  String get queueErrorSteerUnavailable;

  /// No description provided for @queueErrorWithdrawFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t withdraw. Try again.'**
  String get queueErrorWithdrawFailed;

  /// No description provided for @queueErrorWithdrawSomeFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} messages couldn\'t be withdrawn. Try again.'**
  String queueErrorWithdrawSomeFailed(int count);

  /// No description provided for @queueErrorWithdrawSomeFailedOne.
  ///
  /// In en, this message translates to:
  /// **'{count} message couldn\'t be withdrawn. Try again.'**
  String queueErrorWithdrawSomeFailedOne(int count);

  /// No description provided for @queueMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get queueMoveDown;

  /// No description provided for @queueMoveToBottom.
  ///
  /// In en, this message translates to:
  /// **'Move to bottom'**
  String get queueMoveToBottom;

  /// No description provided for @queueMoveToTop.
  ///
  /// In en, this message translates to:
  /// **'Move to top'**
  String get queueMoveToTop;

  /// No description provided for @queueMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get queueMoveUp;

  /// No description provided for @queueNoticeAlreadyStartedOrEnded.
  ///
  /// In en, this message translates to:
  /// **'That message already started or ended'**
  String get queueNoticeAlreadyStartedOrEnded;

  /// No description provided for @queueNoticeReorderMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged new messages and updated the order'**
  String get queueNoticeReorderMerged;

  /// No description provided for @queueNoticeReorderPromptGone.
  ///
  /// In en, this message translates to:
  /// **'Some messages started or left the queue; order refreshed'**
  String get queueNoticeReorderPromptGone;

  /// No description provided for @queueNoticeReorderStaleRev.
  ///
  /// In en, this message translates to:
  /// **'Someone else updated the queue; latest order loaded'**
  String get queueNoticeReorderStaleRev;

  /// No description provided for @queueNoticeWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Queued message withdrawn'**
  String get queueNoticeWithdrawn;

  /// No description provided for @queueNoticeWithdrawnAll.
  ///
  /// In en, this message translates to:
  /// **'All queued messages withdrawn'**
  String get queueNoticeWithdrawnAll;

  /// No description provided for @queueRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh queue'**
  String get queueRefresh;

  /// No description provided for @queueStaleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Queued for over {minutes} min'**
  String queueStaleTooltip(int minutes);

  /// No description provided for @queueSteer.
  ///
  /// In en, this message translates to:
  /// **'Steer'**
  String get queueSteer;

  /// No description provided for @queueSteerChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking steer…'**
  String get queueSteerChecking;

  /// No description provided for @queueSteerRefused.
  ///
  /// In en, this message translates to:
  /// **'Steer declined · Back in queue'**
  String get queueSteerRefused;

  /// No description provided for @queueSteering.
  ///
  /// In en, this message translates to:
  /// **'Steering…'**
  String get queueSteering;

  /// No description provided for @queueTitle.
  ///
  /// In en, this message translates to:
  /// **'Message queue ({count})'**
  String queueTitle(int count);

  /// No description provided for @queueWaitHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String queueWaitHours(int hours);

  /// No description provided for @queueWaitHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String queueWaitHoursMinutes(int hours, int minutes);

  /// No description provided for @queueWaitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String queueWaitMinutes(int count);

  /// No description provided for @queueWaitUnderMinute.
  ///
  /// In en, this message translates to:
  /// **'under 1 min'**
  String get queueWaitUnderMinute;

  /// No description provided for @queueWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting {duration}'**
  String queueWaiting(String duration);

  /// No description provided for @queueWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get queueWithdraw;

  /// No description provided for @queueWithdrawAll.
  ///
  /// In en, this message translates to:
  /// **'Withdraw all'**
  String get queueWithdrawAll;

  /// No description provided for @queueWithdrawAllBody.
  ///
  /// In en, this message translates to:
  /// **'This withdraws all {count} queued messages one by one. The running turn won\'t stop.'**
  String queueWithdrawAllBody(int count);

  /// No description provided for @queueWithdrawAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Withdraw all'**
  String get queueWithdrawAllConfirm;

  /// No description provided for @queueWithdrawAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw all queued messages?'**
  String get queueWithdrawAllTitle;

  /// No description provided for @queueWithdrawBody.
  ///
  /// In en, this message translates to:
  /// **'It won\'t be executed. You can edit and send it again.'**
  String get queueWithdrawBody;

  /// No description provided for @queueWithdrawTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw this queued message?'**
  String get queueWithdrawTitle;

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

  /// No description provided for @scopeDefaultValue.
  ///
  /// In en, this message translates to:
  /// **'Using default settings'**
  String get scopeDefaultValue;

  /// No description provided for @scopeFollowParent.
  ///
  /// In en, this message translates to:
  /// **'Follow parent'**
  String get scopeFollowParent;

  /// No description provided for @scopeHasCustom.
  ///
  /// In en, this message translates to:
  /// **'Customized at this level'**
  String get scopeHasCustom;

  /// No description provided for @scopeInheritedFrom.
  ///
  /// In en, this message translates to:
  /// **'Inherited from: {source}'**
  String scopeInheritedFrom(String source);

  /// No description provided for @scopeLabelGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get scopeLabelGlobal;

  /// No description provided for @scopeLabelHost.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get scopeLabelHost;

  /// No description provided for @scopeLabelProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get scopeLabelProject;

  /// No description provided for @scopeLabelSession.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get scopeLabelSession;

  /// No description provided for @sessAclAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get sessAclAdd;

  /// No description provided for @sessAclAddMember.
  ///
  /// In en, this message translates to:
  /// **'Add member'**
  String get sessAclAddMember;

  /// No description provided for @sessAclCannotAddMember.
  ///
  /// In en, this message translates to:
  /// **'Cannot add this member'**
  String get sessAclCannotAddMember;

  /// No description provided for @sessAclDirty.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get sessAclDirty;

  /// No description provided for @sessAclDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get sessAclDiscard;

  /// No description provided for @sessAclErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load permission settings'**
  String get sessAclErrorTitle;

  /// No description provided for @sessAclInheritedHint.
  ///
  /// In en, this message translates to:
  /// **'Currently following project permissions; members are determined by the project'**
  String get sessAclInheritedHint;

  /// No description provided for @sessAclInheritedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Inherit members and roles from the project'**
  String get sessAclInheritedSubtitle;

  /// No description provided for @sessAclInheritedTitle.
  ///
  /// In en, this message translates to:
  /// **'Follow project permissions'**
  String get sessAclInheritedTitle;

  /// No description provided for @sessAclInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid session permissions response'**
  String get sessAclInvalidResponse;

  /// No description provided for @sessAclLoadForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to view session permissions (requires session owner or project owner)'**
  String get sessAclLoadForbidden;

  /// No description provided for @sessAclLoadingHint.
  ///
  /// In en, this message translates to:
  /// **'Loading session permissions…'**
  String get sessAclLoadingHint;

  /// No description provided for @sessAclLocked.
  ///
  /// In en, this message translates to:
  /// **'Session permissions are currently locked by another operation. Try again later'**
  String get sessAclLocked;

  /// No description provided for @sessAclLockedBy.
  ///
  /// In en, this message translates to:
  /// **'Session permissions are currently locked by {holder}. Try again later'**
  String sessAclLockedBy(String holder);

  /// No description provided for @sessAclMemberExists.
  ///
  /// In en, this message translates to:
  /// **'This member is already in the list'**
  String get sessAclMemberExists;

  /// No description provided for @sessAclMembersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No specific members yet. Only added members and admins can access this session'**
  String get sessAclMembersEmpty;

  /// No description provided for @sessAclMembersHeading.
  ///
  /// In en, this message translates to:
  /// **'Session members'**
  String get sessAclMembersHeading;

  /// No description provided for @sessAclMembersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only added members and admins can access this session'**
  String get sessAclMembersSubtitle;

  /// No description provided for @sessAclMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'Specific members'**
  String get sessAclMembersTitle;

  /// No description provided for @sessAclOwner.
  ///
  /// In en, this message translates to:
  /// **'Session owner'**
  String get sessAclOwner;

  /// No description provided for @sessAclReadOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Only the session owner or project admin can change session permissions'**
  String get sessAclReadOnlyHint;

  /// No description provided for @sessAclRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove member'**
  String get sessAclRemoveMember;

  /// No description provided for @sessAclRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String sessAclRequestFailed(int code);

  /// No description provided for @sessAclRequestFailedPlain.
  ///
  /// In en, this message translates to:
  /// **'Request failed'**
  String get sessAclRequestFailedPlain;

  /// No description provided for @sessAclRoleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor (can send messages)'**
  String get sessAclRoleEditor;

  /// No description provided for @sessAclRoleEditorShort.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get sessAclRoleEditorShort;

  /// No description provided for @sessAclRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer (read-only)'**
  String get sessAclRoleViewer;

  /// No description provided for @sessAclRoleViewerShort.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get sessAclRoleViewerShort;

  /// No description provided for @sessAclSave.
  ///
  /// In en, this message translates to:
  /// **'Save permissions'**
  String get sessAclSave;

  /// No description provided for @sessAclSaveForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to change session permissions (requires session owner or project owner)'**
  String get sessAclSaveForbidden;

  /// No description provided for @sessAclSaved.
  ///
  /// In en, this message translates to:
  /// **'Permissions saved'**
  String get sessAclSaved;

  /// No description provided for @sessAclSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get sessAclSaving;

  /// No description provided for @sessAclSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search usernames or enter a user ID'**
  String get sessAclSearchHint;

  /// No description provided for @sessAclSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get sessAclSearching;

  /// No description provided for @sessAclStalePayload.
  ///
  /// In en, this message translates to:
  /// **'The request content has changed. Please save again'**
  String get sessAclStalePayload;

  /// No description provided for @sessAclTitle.
  ///
  /// In en, this message translates to:
  /// **'Session permissions'**
  String get sessAclTitle;

  /// No description provided for @sessAclUserIdHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a user ID'**
  String get sessAclUserIdHint;

  /// No description provided for @sessAclUserIdRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a user ID'**
  String get sessAclUserIdRequired;

  /// No description provided for @sessAclVisibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get sessAclVisibilityTitle;

  /// No description provided for @sessArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Archive failed: {error}'**
  String sessArchiveFailed(String error);

  /// No description provided for @sessArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get sessArchived;

  /// No description provided for @sessCloseSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get sessCloseSearch;

  /// No description provided for @sessDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String sessDeleteFailed(String error);

  /// No description provided for @sessDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes the session record (files on disk are not deleted automatically). Delete session {title}?'**
  String sessDeleteMessage(String title);

  /// No description provided for @sessDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete session?'**
  String get sessDeleteTitle;

  /// No description provided for @sessDeleted.
  ///
  /// In en, this message translates to:
  /// **'Session deleted'**
  String get sessDeleted;

  /// No description provided for @sessEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet. Tap + at the top right to start a new one'**
  String get sessEmpty;

  /// No description provided for @sessErrorRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String sessErrorRequestFailed(int code);

  /// No description provided for @sessFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get sessFilterAll;

  /// No description provided for @sessFilterDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get sessFilterDraft;

  /// No description provided for @sessFilterRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get sessFilterRunning;

  /// No description provided for @sessForkAfterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the complete history through the selected turn (including its reply), with an empty input box.'**
  String get sessForkAfterSubtitle;

  /// No description provided for @sessForkAfterTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep up to this turn (then continue elsewhere)'**
  String get sessForkAfterTitle;

  /// No description provided for @sessForkCloneOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'From here you can only clone the session. To fork by turn, choose a specific turn inside the session.'**
  String get sessForkCloneOnlyHint;

  /// No description provided for @sessForkCloneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Copy the current progress in full; in-progress steps are marked stopped and will not re-run.'**
  String get sessForkCloneSubtitle;

  /// No description provided for @sessForkCloneTitle.
  ///
  /// In en, this message translates to:
  /// **'Clone current progress as a new session'**
  String get sessForkCloneTitle;

  /// No description provided for @sessForkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Fork'**
  String get sessForkConfirm;

  /// No description provided for @sessForkEditSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the old Q&A for that turn and put the original question back in the new session\'s input box for editing.'**
  String get sessForkEditSubtitle;

  /// No description provided for @sessForkEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit this question and ask again (Recommended)'**
  String get sessForkEditTitle;

  /// No description provided for @sessForkFailed.
  ///
  /// In en, this message translates to:
  /// **'Fork failed: {error}'**
  String sessForkFailed(String error);

  /// No description provided for @sessForkNeedTurn.
  ///
  /// In en, this message translates to:
  /// **'Select a specific turn in the session to fork'**
  String get sessForkNeedTurn;

  /// No description provided for @sessForkTitleField.
  ///
  /// In en, this message translates to:
  /// **'New session title (optional)'**
  String get sessForkTitleField;

  /// No description provided for @sessLoadFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Load failed · Tap to retry'**
  String get sessLoadFailedRetry;

  /// No description provided for @sessLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get sessLoadMore;

  /// No description provided for @sessNewSession.
  ///
  /// In en, this message translates to:
  /// **'New session'**
  String get sessNewSession;

  /// No description provided for @sessNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching sessions'**
  String get sessNoMatch;

  /// No description provided for @sessOptionsUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get sessOptionsUnpin;

  /// No description provided for @sessPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessPageTitle;

  /// No description provided for @sessPinFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to pin: {error}'**
  String sessPinFailed(String error);

  /// No description provided for @sessRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String sessRefreshFailed(String error);

  /// No description provided for @sessRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Rename failed: {error}'**
  String sessRenameFailed(String error);

  /// No description provided for @sessRenameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter session title'**
  String get sessRenameHint;

  /// No description provided for @sessRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String sessRestoreFailed(String error);

  /// No description provided for @sessRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get sessRestored;

  /// No description provided for @sessRowDraftPrefix.
  ///
  /// In en, this message translates to:
  /// **'[Draft]'**
  String get sessRowDraftPrefix;

  /// No description provided for @sessRowOptionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get sessRowOptionsTooltip;

  /// No description provided for @sessRowOtherMember.
  ///
  /// In en, this message translates to:
  /// **'Another member'**
  String get sessRowOtherMember;

  /// No description provided for @sessRowRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get sessRowRestore;

  /// No description provided for @sessRowTypingDrafting.
  ///
  /// In en, this message translates to:
  /// **'{name} is drafting…'**
  String sessRowTypingDrafting(String name);

  /// No description provided for @sessSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search session titles or drafts'**
  String get sessSearchHint;

  /// No description provided for @sessSearchSessions.
  ///
  /// In en, this message translates to:
  /// **'Search sessions'**
  String get sessSearchSessions;

  /// No description provided for @sessSideChatTag.
  ///
  /// In en, this message translates to:
  /// **'Side Chat'**
  String get sessSideChatTag;

  /// No description provided for @sessUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get sessUndo;

  /// No description provided for @sessUntitledSession.
  ///
  /// In en, this message translates to:
  /// **'Untitled session'**
  String get sessUntitledSession;

  /// No description provided for @sessionChangesBinary.
  ///
  /// In en, this message translates to:
  /// **'Binary'**
  String get sessionChangesBinary;

  /// No description provided for @sessionChangesCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get sessionChangesCollapse;

  /// No description provided for @sessionChangesExpandAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String sessionChangesExpandAll(int count);

  /// No description provided for @sessionChangesFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String sessionChangesFileCount(int count);

  /// No description provided for @sessionChangesNoContent.
  ///
  /// In en, this message translates to:
  /// **'No file content for this stage'**
  String get sessionChangesNoContent;

  /// No description provided for @sessionChangesOversize.
  ///
  /// In en, this message translates to:
  /// **'Too large'**
  String get sessionChangesOversize;

  /// No description provided for @sessionChangesStatusAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get sessionChangesStatusAdded;

  /// No description provided for @sessionChangesStatusDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get sessionChangesStatusDeleted;

  /// No description provided for @sessionChangesStatusModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get sessionChangesStatusModified;

  /// No description provided for @sessionChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'File changes'**
  String get sessionChangesTitle;

  /// No description provided for @sessionConfigConflictNotice.
  ///
  /// In en, this message translates to:
  /// **'This setting is being changed by another member. Please try again shortly'**
  String get sessionConfigConflictNotice;

  /// No description provided for @sessionConfigMergedNotice.
  ///
  /// In en, this message translates to:
  /// **'Another member just changed this setting; your latest choice was applied'**
  String get sessionConfigMergedNotice;

  /// No description provided for @sessionDiffAfter.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get sessionDiffAfter;

  /// No description provided for @sessionDiffBefore.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get sessionDiffBefore;

  /// No description provided for @sessionDiffBinaryNotice.
  ///
  /// In en, this message translates to:
  /// **'Text diff is not available for binary files'**
  String get sessionDiffBinaryNotice;

  /// No description provided for @sessionDiffLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load version content'**
  String get sessionDiffLoadFailed;

  /// No description provided for @sessionDiffLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading versions…'**
  String get sessionDiffLoading;

  /// No description provided for @sessionDiffOversizeNotice.
  ///
  /// In en, this message translates to:
  /// **'File is too large to show a text diff'**
  String get sessionDiffOversizeNotice;

  /// No description provided for @sessionDiffTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get sessionDiffTitle;

  /// No description provided for @sessionDiffTruncated.
  ///
  /// In en, this message translates to:
  /// **'… Content is long; showing the first {count} diff lines'**
  String sessionDiffTruncated(int count);

  /// No description provided for @sessionDiffViewCurrent.
  ///
  /// In en, this message translates to:
  /// **'View current file'**
  String get sessionDiffViewCurrent;

  /// No description provided for @sessionLoadAuthExpired.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in has expired. Sign in again to view this conversation.'**
  String get sessionLoadAuthExpired;

  /// No description provided for @sessionLoadLoginAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get sessionLoadLoginAction;

  /// No description provided for @sessionLoadTimeout.
  ///
  /// In en, this message translates to:
  /// **'Loading this conversation timed out. Check your connection and try again.'**
  String get sessionLoadTimeout;

  /// No description provided for @sessionLockBannerNoHolder.
  ///
  /// In en, this message translates to:
  /// **'In use by another client · sending is paused'**
  String get sessionLockBannerNoHolder;

  /// No description provided for @sessionLockBannerWithHolder.
  ///
  /// In en, this message translates to:
  /// **'In use by {holder} · view only'**
  String sessionLockBannerWithHolder(String holder);

  /// No description provided for @sessionLockHolderOther.
  ///
  /// In en, this message translates to:
  /// **'Another client'**
  String get sessionLockHolderOther;

  /// No description provided for @sessionLockHolderTerminal.
  ///
  /// In en, this message translates to:
  /// **'Computer terminal'**
  String get sessionLockHolderTerminal;

  /// No description provided for @sessionLockSendBlocked.
  ///
  /// In en, this message translates to:
  /// **'This session is in use by another client. Take over first, then try again.'**
  String get sessionLockSendBlocked;

  /// No description provided for @sessionLockStrongerBody.
  ///
  /// In en, this message translates to:
  /// **'Taking over will interrupt what the other client is doing. Choose how to proceed.'**
  String get sessionLockStrongerBody;

  /// No description provided for @sessionLockStrongerDismiss.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get sessionLockStrongerDismiss;

  /// No description provided for @sessionLockStrongerTitle.
  ///
  /// In en, this message translates to:
  /// **'The other client is still active'**
  String get sessionLockStrongerTitle;

  /// No description provided for @sessionLockTakenOver.
  ///
  /// In en, this message translates to:
  /// **'Session taken over'**
  String get sessionLockTakenOver;

  /// No description provided for @sessionLockTakeoverAction.
  ///
  /// In en, this message translates to:
  /// **'Take over'**
  String get sessionLockTakeoverAction;

  /// No description provided for @sessionLockTakeoverCancelMode.
  ///
  /// In en, this message translates to:
  /// **'Cancel their current action and take over'**
  String get sessionLockTakeoverCancelMode;

  /// No description provided for @sessionLockTakeoverDeclined.
  ///
  /// In en, this message translates to:
  /// **'The other client hasn\'t yielded yet. Choose another way to take over.'**
  String get sessionLockTakeoverDeclined;

  /// No description provided for @sessionLockTakeoverFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t take over. Try again later.'**
  String get sessionLockTakeoverFailed;

  /// No description provided for @sessionLockTakeoverKillBackgroundMode.
  ///
  /// In en, this message translates to:
  /// **'Stop background tasks and take over'**
  String get sessionLockTakeoverKillBackgroundMode;

  /// No description provided for @sessionLockTakeoverTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out waiting for the other client. Try again later.'**
  String get sessionLockTakeoverTimeout;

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

  /// No description provided for @settingsAccountSection.
  ///
  /// In en, this message translates to:
  /// **'Account & Security'**
  String get settingsAccountSection;

  /// No description provided for @settingsAdminNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Admin page has no data source configured yet'**
  String get settingsAdminNotConfigured;

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceSection;

  /// No description provided for @settingsAuthRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign-in required'**
  String get settingsAuthRequired;

  /// No description provided for @settingsAuthStatus.
  ///
  /// In en, this message translates to:
  /// **'Sign-in status'**
  String get settingsAuthStatus;

  /// No description provided for @settingsCacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear cache. Please try again later.'**
  String get settingsCacheClearFailed;

  /// No description provided for @settingsCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared. Drafts and pending messages were kept intact.'**
  String get settingsCacheCleared;

  /// No description provided for @settingsCacheSummary.
  ///
  /// In en, this message translates to:
  /// **'Cached projects {projects} · Cached sessions {sessions} · Cached turns {turns}'**
  String settingsCacheSummary(String projects, String sessions, String turns);

  /// No description provided for @settingsChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// No description provided for @settingsChangePasswordOnLogin.
  ///
  /// In en, this message translates to:
  /// **'Please change your password on the sign-in page'**
  String get settingsChangePasswordOnLogin;

  /// No description provided for @settingsClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get settingsClearCache;

  /// No description provided for @settingsClearConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get settingsClearConfirmAction;

  /// No description provided for @settingsClearConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Temporary cache reloads automatically next time. Drafts and unsent messages are unaffected.'**
  String get settingsClearConfirmBody;

  /// No description provided for @settingsClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear temporary cache?'**
  String get settingsClearConfirmTitle;

  /// No description provided for @settingsClearing.
  ///
  /// In en, this message translates to:
  /// **'Clearing…'**
  String get settingsClearing;

  /// No description provided for @settingsConnectedAt.
  ///
  /// In en, this message translates to:
  /// **'Connected at'**
  String get settingsConnectedAt;

  /// No description provided for @settingsConnectionDetails.
  ///
  /// In en, this message translates to:
  /// **'Connection details'**
  String get settingsConnectionDetails;

  /// No description provided for @settingsConnectionSection.
  ///
  /// In en, this message translates to:
  /// **'Connection & Devices'**
  String get settingsConnectionSection;

  /// No description provided for @settingsConnectionStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check latency and network stability'**
  String get settingsConnectionStatusSubtitle;

  /// No description provided for @settingsConnectionStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection status'**
  String get settingsConnectionStatusTitle;

  /// No description provided for @settingsDeviceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Device ID {id}'**
  String settingsDeviceIdLabel(String id);

  /// No description provided for @settingsDurationDays.
  ///
  /// In en, this message translates to:
  /// **'{value}d'**
  String settingsDurationDays(int value);

  /// No description provided for @settingsDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{value}h'**
  String settingsDurationHours(int value);

  /// No description provided for @settingsDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{value}m'**
  String settingsDurationMinutes(int value);

  /// No description provided for @settingsDurationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{value}s'**
  String settingsDurationSeconds(int value);

  /// No description provided for @settingsGuestUser.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get settingsGuestUser;

  /// No description provided for @settingsHostResponse.
  ///
  /// In en, this message translates to:
  /// **'Device response'**
  String get settingsHostResponse;

  /// No description provided for @settingsJobStateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get settingsJobStateAvailable;

  /// No description provided for @settingsJobStateCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get settingsJobStateCompleted;

  /// No description provided for @settingsJobStateDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Discarded'**
  String get settingsJobStateDiscarded;

  /// No description provided for @settingsJobStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get settingsJobStateFailed;

  /// No description provided for @settingsJobStateRetryable.
  ///
  /// In en, this message translates to:
  /// **'Retryable'**
  String get settingsJobStateRetryable;

  /// No description provided for @settingsJobStateScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get settingsJobStateScheduled;

  /// No description provided for @settingsLastDataReceived.
  ///
  /// In en, this message translates to:
  /// **'Last data received'**
  String get settingsLastDataReceived;

  /// No description provided for @settingsLastIssue.
  ///
  /// In en, this message translates to:
  /// **'Last issue'**
  String get settingsLastIssue;

  /// No description provided for @settingsLatency.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get settingsLatency;

  /// No description provided for @settingsLatencyHigh.
  ///
  /// In en, this message translates to:
  /// **'High latency'**
  String get settingsLatencyHigh;

  /// No description provided for @settingsLocalAttachments.
  ///
  /// In en, this message translates to:
  /// **'Local attachments'**
  String get settingsLocalAttachments;

  /// No description provided for @settingsLogoutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsLogoutAction;

  /// No description provided for @settingsLogoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Signing out will not delete drafts or unsent messages saved on this device. They will be restored automatically when you sign back in with the same account.'**
  String get settingsLogoutConfirmBody;

  /// No description provided for @settingsLogoutCurrentAccount.
  ///
  /// In en, this message translates to:
  /// **'Current account: {name}'**
  String settingsLogoutCurrentAccount(String name);

  /// No description provided for @settingsLogoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keeps drafts and unsent messages'**
  String get settingsLogoutSubtitle;

  /// No description provided for @settingsLogoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of this account'**
  String get settingsLogoutTitle;

  /// No description provided for @settingsMaintenanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Runtime status, connection records and diagnostics'**
  String get settingsMaintenanceSubtitle;

  /// No description provided for @settingsMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection & Device Maintenance'**
  String get settingsMaintenanceTitle;

  /// No description provided for @settingsManageThisComputer.
  ///
  /// In en, this message translates to:
  /// **'Manage computer'**
  String get settingsManageThisComputer;

  /// No description provided for @settingsNextRetry.
  ///
  /// In en, this message translates to:
  /// **'Next retry'**
  String get settingsNextRetry;

  /// No description provided for @settingsNoHost.
  ///
  /// In en, this message translates to:
  /// **'No devices added'**
  String get settingsNoHost;

  /// No description provided for @settingsNoRttHistory.
  ///
  /// In en, this message translates to:
  /// **'No latency history yet'**
  String get settingsNoRttHistory;

  /// No description provided for @settingsPendingMessages.
  ///
  /// In en, this message translates to:
  /// **'Pending messages'**
  String get settingsPendingMessages;

  /// No description provided for @settingsPhaseConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get settingsPhaseConnecting;

  /// No description provided for @settingsPhaseDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get settingsPhaseDisconnected;

  /// No description provided for @settingsPhaseOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get settingsPhaseOffline;

  /// No description provided for @settingsPhaseOnline.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get settingsPhaseOnline;

  /// No description provided for @settingsPhaseReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting'**
  String get settingsPhaseReconnecting;

  /// No description provided for @settingsPhaseReconnectingAttempt.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting (attempt {attempt})'**
  String settingsPhaseReconnectingAttempt(int attempt);

  /// No description provided for @settingsProbeFailing.
  ///
  /// In en, this message translates to:
  /// **'Failing'**
  String get settingsProbeFailing;

  /// No description provided for @settingsProbePassing.
  ///
  /// In en, this message translates to:
  /// **'Passing'**
  String get settingsProbePassing;

  /// No description provided for @settingsProcessModeExternal.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get settingsProcessModeExternal;

  /// No description provided for @settingsProcessModeManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed'**
  String get settingsProcessModeManaged;

  /// No description provided for @settingsProcessStateBackoff.
  ///
  /// In en, this message translates to:
  /// **'Backing off'**
  String get settingsProcessStateBackoff;

  /// No description provided for @settingsProcessStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get settingsProcessStateFailed;

  /// No description provided for @settingsProcessStateRestarting.
  ///
  /// In en, this message translates to:
  /// **'Restarting'**
  String get settingsProcessStateRestarting;

  /// No description provided for @settingsProcessStateRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get settingsProcessStateRunning;

  /// No description provided for @settingsProcessStateStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get settingsProcessStateStarting;

  /// No description provided for @settingsProcessStateStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get settingsProcessStateStopped;

  /// No description provided for @settingsProcessStateStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping'**
  String get settingsProcessStateStopping;

  /// No description provided for @settingsProtectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clearing cache will not affect these'**
  String get settingsProtectedSubtitle;

  /// No description provided for @settingsProtectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your drafts and unsent content'**
  String get settingsProtectedTitle;

  /// No description provided for @settingsReading.
  ///
  /// In en, this message translates to:
  /// **'Reading…'**
  String get settingsReading;

  /// No description provided for @settingsReadingData.
  ///
  /// In en, this message translates to:
  /// **'Reading data…'**
  String get settingsReadingData;

  /// No description provided for @settingsReauthButton.
  ///
  /// In en, this message translates to:
  /// **'Session expired · Sign in again'**
  String get settingsReauthButton;

  /// No description provided for @settingsReconnectAttempts.
  ///
  /// In en, this message translates to:
  /// **'Reconnect attempts'**
  String get settingsReconnectAttempts;

  /// No description provided for @settingsReconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Reconnect failed. Please try again later.'**
  String get settingsReconnectFailed;

  /// No description provided for @settingsReconnectNow.
  ///
  /// In en, this message translates to:
  /// **'Reconnect now'**
  String get settingsReconnectNow;

  /// No description provided for @settingsReconnectingNow.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get settingsReconnectingNow;

  /// No description provided for @settingsRefreshDone.
  ///
  /// In en, this message translates to:
  /// **'Refresh complete'**
  String get settingsRefreshDone;

  /// No description provided for @settingsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed. Please try again later.'**
  String get settingsRefreshFailed;

  /// No description provided for @settingsRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get settingsRefreshStatus;

  /// No description provided for @settingsRefreshUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Refresh is unavailable right now'**
  String get settingsRefreshUnavailable;

  /// No description provided for @settingsRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing…'**
  String get settingsRefreshing;

  /// No description provided for @settingsResetAllData.
  ///
  /// In en, this message translates to:
  /// **'Reset all data on this device'**
  String get settingsResetAllData;

  /// No description provided for @settingsResetConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get settingsResetConfirmDelete;

  /// No description provided for @settingsResetConfirmPhrase.
  ///
  /// In en, this message translates to:
  /// **'RESET'**
  String get settingsResetConfirmPhrase;

  /// No description provided for @settingsResetCountFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to read unsent content. Please try again later.'**
  String get settingsResetCountFailed;

  /// No description provided for @settingsResetDangerBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently deletes all drafts, attachments, pending messages, cache and added devices on this device. This cannot be undone.'**
  String get settingsResetDangerBody;

  /// No description provided for @settingsResetDialogFootnote.
  ///
  /// In en, this message translates to:
  /// **'Resetting will remove all drafts, attachments, pending messages and added devices on this device.'**
  String get settingsResetDialogFootnote;

  /// No description provided for @settingsResetDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset all data on this device?'**
  String get settingsResetDialogTitle;

  /// No description provided for @settingsResetDone.
  ///
  /// In en, this message translates to:
  /// **'Device data has been reset'**
  String get settingsResetDone;

  /// No description provided for @settingsResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Reset failed. Please try again later.'**
  String get settingsResetFailed;

  /// No description provided for @settingsResetPrompt.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone. Type \"{phrase}\" to continue:'**
  String settingsResetPrompt(String phrase);

  /// No description provided for @settingsResetWarningNoUnsynced.
  ///
  /// In en, this message translates to:
  /// **'There are no unsent drafts or messages right now, but resetting will still permanently wipe all drafts, attachments, added devices and local data on this device. This cannot be undone!'**
  String get settingsResetWarningNoUnsynced;

  /// No description provided for @settingsResetWarningWithUnsynced.
  ///
  /// In en, this message translates to:
  /// **'This device still has {drafts} unsent drafts and {pending} pending messages. Resetting will permanently delete them and cannot be undone!'**
  String settingsResetWarningWithUnsynced(int drafts, int pending);

  /// No description provided for @settingsResetting.
  ///
  /// In en, this message translates to:
  /// **'Resetting…'**
  String get settingsResetting;

  /// No description provided for @settingsResponseSlow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get settingsResponseSlow;

  /// No description provided for @settingsRetryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get settingsRetryNow;

  /// No description provided for @settingsRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get settingsRoleAdmin;

  /// No description provided for @settingsRoleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get settingsRoleGuest;

  /// No description provided for @settingsRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get settingsRoleMember;

  /// No description provided for @settingsRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get settingsRoleOwner;

  /// No description provided for @settingsRttHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent latency (last 20)'**
  String get settingsRttHistoryTitle;

  /// No description provided for @settingsScopeAllHosts.
  ///
  /// In en, this message translates to:
  /// **'Scope: all devices'**
  String get settingsScopeAllHosts;

  /// No description provided for @settingsScopeCurrentHost.
  ///
  /// In en, this message translates to:
  /// **'Scope: this device'**
  String get settingsScopeCurrentHost;

  /// No description provided for @settingsSecondsLater.
  ///
  /// In en, this message translates to:
  /// **'in {seconds}s'**
  String settingsSecondsLater(int seconds);

  /// No description provided for @settingsStatsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load statistics. Please try again later.'**
  String get settingsStatsLoadFailed;

  /// No description provided for @settingsStatusNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsStatusNormal;

  /// No description provided for @settingsStorageNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Storage page is not configured yet'**
  String get settingsStorageNotConfigured;

  /// No description provided for @settingsStorageSection.
  ///
  /// In en, this message translates to:
  /// **'Storage & Cache'**
  String get settingsStorageSection;

  /// No description provided for @settingsStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clear temporary cache without affecting drafts or unsent messages'**
  String get settingsStorageSubtitle;

  /// No description provided for @settingsTempCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cleared data reloads automatically next time; drafts and pending messages are unaffected.'**
  String get settingsTempCacheSubtitle;

  /// No description provided for @settingsTempCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Temporary cache'**
  String get settingsTempCacheTitle;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme mode'**
  String get settingsThemeModeTitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get settingsUnknown;

  /// No description provided for @settingsUnsentDrafts.
  ///
  /// In en, this message translates to:
  /// **'Unsent drafts'**
  String get settingsUnsentDrafts;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersionLabel(String version);

  /// No description provided for @settingsWeakNetworkBanner.
  ///
  /// In en, this message translates to:
  /// **'Network is weak or the device is responding slowly. Switched to a lighter sync mode automatically.'**
  String get settingsWeakNetworkBanner;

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

  /// No description provided for @swarmCloseSideChatBody.
  ///
  /// In en, this message translates to:
  /// **'Closing the side chat ends that session (history stays in the session log)'**
  String get swarmCloseSideChatBody;

  /// No description provided for @swarmCloseSideChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Close side chat?'**
  String get swarmCloseSideChatTitle;

  /// No description provided for @swarmDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Subagent details'**
  String get swarmDetailTitle;

  /// No description provided for @swarmDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get swarmDetails;

  /// No description provided for @swarmDurationChip.
  ///
  /// In en, this message translates to:
  /// **'Duration {duration}'**
  String swarmDurationChip(String duration);

  /// No description provided for @swarmEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Subtasks will show up here once Swarm mode is on'**
  String get swarmEmptySubtitle;

  /// No description provided for @swarmEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No subagent tasks yet'**
  String get swarmEmptyTitle;

  /// No description provided for @swarmEndedChip.
  ///
  /// In en, this message translates to:
  /// **'Ended {time}'**
  String swarmEndedChip(String time);

  /// No description provided for @swarmErrorBackgroundCode.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move to background (code {code})'**
  String swarmErrorBackgroundCode(int code);

  /// No description provided for @swarmErrorBackgroundFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move to background. Try again later.'**
  String get swarmErrorBackgroundFailed;

  /// No description provided for @swarmErrorBackgroundMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move to background: {message}'**
  String swarmErrorBackgroundMessage(String message);

  /// No description provided for @swarmErrorStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t stop the subagent. Try again later.'**
  String get swarmErrorStopFailed;

  /// No description provided for @swarmKindSubagent.
  ///
  /// In en, this message translates to:
  /// **'Subagent'**
  String get swarmKindSubagent;

  /// No description provided for @swarmMainChat.
  ///
  /// In en, this message translates to:
  /// **'Main chat'**
  String get swarmMainChat;

  /// No description provided for @swarmModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Swarm mode'**
  String get swarmModeLabel;

  /// No description provided for @swarmNoOutput.
  ///
  /// In en, this message translates to:
  /// **'No output yet'**
  String get swarmNoOutput;

  /// No description provided for @swarmNoticeStopFailedFallback.
  ///
  /// In en, this message translates to:
  /// **'Stop request failed; trying to cancel directly…'**
  String get swarmNoticeStopFailedFallback;

  /// No description provided for @swarmNoticeStopUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Stop not confirmed; trying to cancel directly…'**
  String get swarmNoticeStopUnconfirmed;

  /// No description provided for @swarmOutcomeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get swarmOutcomeCompleted;

  /// No description provided for @swarmOutcomeEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get swarmOutcomeEnded;

  /// No description provided for @swarmOutcomeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get swarmOutcomeFailed;

  /// No description provided for @swarmOutcomeKilled.
  ///
  /// In en, this message translates to:
  /// **'Terminated'**
  String get swarmOutcomeKilled;

  /// No description provided for @swarmOutcomeLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get swarmOutcomeLost;

  /// No description provided for @swarmOutcomeTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get swarmOutcomeTimedOut;

  /// No description provided for @swarmPhaseChip.
  ///
  /// In en, this message translates to:
  /// **'Phase: {phase}'**
  String swarmPhaseChip(String phase);

  /// No description provided for @swarmPhaseSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get swarmPhaseSuspended;

  /// No description provided for @swarmPhaseWorking.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get swarmPhaseWorking;

  /// No description provided for @swarmReadOffset.
  ///
  /// In en, this message translates to:
  /// **'Read offset: {offset} bytes'**
  String swarmReadOffset(int offset);

  /// No description provided for @swarmResultSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Result summary ({outcome})'**
  String swarmResultSummaryTitle(String outcome);

  /// No description provided for @swarmRoleAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get swarmRoleAssistant;

  /// No description provided for @swarmRoleUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get swarmRoleUser;

  /// No description provided for @swarmRunInBackground.
  ///
  /// In en, this message translates to:
  /// **'Run in background'**
  String get swarmRunInBackground;

  /// No description provided for @swarmSideChat.
  ///
  /// In en, this message translates to:
  /// **'Side chat'**
  String get swarmSideChat;

  /// No description provided for @swarmStartedChip.
  ///
  /// In en, this message translates to:
  /// **'Started {time}'**
  String swarmStartedChip(String time);

  /// No description provided for @swarmStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get swarmStatusRunning;

  /// No description provided for @swarmStatusSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get swarmStatusSuspended;

  /// No description provided for @swarmStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get swarmStop;

  /// No description provided for @swarmStopDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Stop this subagent? We\'ll try a graceful stop, and cancel its remaining tasks if it doesn\'t respond within 3 seconds.'**
  String get swarmStopDialogBody;

  /// No description provided for @swarmStopDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm stop'**
  String get swarmStopDialogConfirm;

  /// No description provided for @swarmStopDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop subagent?'**
  String get swarmStopDialogTitle;

  /// No description provided for @swarmStopDialogTitleWithName.
  ///
  /// In en, this message translates to:
  /// **'Stop subagent \"{title}\"?'**
  String swarmStopDialogTitleWithName(String title);

  /// No description provided for @swarmStopSubagent.
  ///
  /// In en, this message translates to:
  /// **'Stop subagent'**
  String get swarmStopSubagent;

  /// No description provided for @swarmStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get swarmStopping;

  /// No description provided for @swarmStoppingShort.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get swarmStoppingShort;

  /// No description provided for @swarmSubagentIdChip.
  ///
  /// In en, this message translates to:
  /// **'Subagent {id}'**
  String swarmSubagentIdChip(String id);

  /// No description provided for @swarmSummary.
  ///
  /// In en, this message translates to:
  /// **'Subagents: {total} · Running: {running}'**
  String swarmSummary(int running, int total);

  /// No description provided for @swarmTabInfo.
  ///
  /// In en, this message translates to:
  /// **'Task info'**
  String get swarmTabInfo;

  /// No description provided for @swarmTabOutput.
  ///
  /// In en, this message translates to:
  /// **'Output log'**
  String get swarmTabOutput;

  /// No description provided for @swarmTabTurns.
  ///
  /// In en, this message translates to:
  /// **'Turns'**
  String get swarmTabTurns;

  /// No description provided for @swarmTaskMissing.
  ///
  /// In en, this message translates to:
  /// **'Task not found or not loaded yet'**
  String get swarmTaskMissing;

  /// No description provided for @swarmTurnEmpty.
  ///
  /// In en, this message translates to:
  /// **'(Empty turn)'**
  String get swarmTurnEmpty;

  /// No description provided for @swarmTurnHeader.
  ///
  /// In en, this message translates to:
  /// **'Turn {turn}{status}'**
  String swarmTurnHeader(String status, int turn);

  /// No description provided for @swarmTurnsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversation yet'**
  String get swarmTurnsEmpty;

  /// No description provided for @swarmTurnsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading conversation…'**
  String get swarmTurnsLoading;

  /// No description provided for @swarmWatchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t subscribe to task output'**
  String get swarmWatchFailed;

  /// No description provided for @swarmWatchTaskMissing.
  ///
  /// In en, this message translates to:
  /// **'Task not found or already ended'**
  String get swarmWatchTaskMissing;

  /// No description provided for @todoAllDoneCompact.
  ///
  /// In en, this message translates to:
  /// **'All tasks completed'**
  String get todoAllDoneCompact;

  /// No description provided for @todoStatusActive.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get todoStatusActive;

  /// No description provided for @todoStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get todoStatusDone;

  /// No description provided for @todoStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get todoStatusPending;

  /// No description provided for @towerModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Tower mode'**
  String get towerModeLabel;

  /// No description provided for @workspaceAttachmentsAction.
  ///
  /// In en, this message translates to:
  /// **'Photos & files'**
  String get workspaceAttachmentsAction;

  /// No description provided for @workspaceCommandAction.
  ///
  /// In en, this message translates to:
  /// **'Quick commands'**
  String get workspaceCommandAction;

  /// No description provided for @workspaceMembersAcl.
  ///
  /// In en, this message translates to:
  /// **'Members & permissions'**
  String get workspaceMembersAcl;

  /// No description provided for @workspaceMentionAction.
  ///
  /// In en, this message translates to:
  /// **'Mention a file'**
  String get workspaceMentionAction;

  /// No description provided for @workspaceSideChatAction.
  ///
  /// In en, this message translates to:
  /// **'New side chat'**
  String get workspaceSideChatAction;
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
