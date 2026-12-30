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

  /// No description provided for @projGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get projGo;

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
  /// **'No sessions yet. Tap the button at the bottom right to start a new one'**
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
