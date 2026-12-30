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
