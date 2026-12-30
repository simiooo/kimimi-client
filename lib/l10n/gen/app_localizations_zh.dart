// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get adminAllowInterruptLabel => '重启时允许中断运行中的会话';

  @override
  String get adminAutoScrollLogs => '自动滚动到底部';

  @override
  String adminBacklogFrames(String lag) {
    return '积压帧 $lag';
  }

  @override
  String adminBusyRestartBodyCount(int count) {
    return '当前有 $count 个会话正在运行中：';
  }

  @override
  String get adminBusyRestartBodyEmpty => '当前有会话正在运行中。';

  @override
  String get adminBusyRestartConfirm => '强制重启会中断这些轮次。确定继续重启吗？';

  @override
  String get adminBusyRestartTitle => '有会话正在运行';

  @override
  String adminConnectedDuration(String duration) {
    return '连接时长 $duration';
  }

  @override
  String adminConnectionsTitle(int count) {
    return '在线连接（$count）';
  }

  @override
  String adminDiagnosticsSaved(String fileName, String size) {
    return '已生成诊断包（$size）：$fileName';
  }

  @override
  String get adminDisconnectAction => '断开';

  @override
  String adminDisconnectBody(String device) {
    return '将断开设备「$device」的连接。';
  }

  @override
  String get adminDisconnectDone => '已断开连接';

  @override
  String get adminDisconnectDoneRevoked => '已断开连接并注销该用户登录';

  @override
  String adminDisconnectFailed(String error) {
    return '断开失败：$error';
  }

  @override
  String get adminDisconnectLocalTitle => '断开本机连接？';

  @override
  String get adminDisconnectLocalWarning => '这是当前设备的连接，断开后本机将立即掉线。';

  @override
  String get adminDisconnectRevokeLabel => '同时注销该用户的全部登录';

  @override
  String get adminDisconnectRevokeSubtitle => '该用户需要重新登录';

  @override
  String get adminDisconnectTitle => '断开连接？';

  @override
  String get adminDownloadAndShare => '下载并保存/分享';

  @override
  String adminDownloadFailed(String error) {
    return '下载诊断包失败：$error';
  }

  @override
  String get adminDownloading => '正在下载…';

  @override
  String get adminEnterSessionId => '请输入会话 ID';

  @override
  String get adminErrorSeparator => '；';

  @override
  String get adminEventsTitle => '治理事件';

  @override
  String get adminExportCardBody =>
      '生成脱敏诊断包（概要、配置、运行状态、指标、连接记录、事件与日志片段），有效期 10 分钟；5 分钟内最多导出 2 次。';

  @override
  String get adminExportCardTitle => '导出诊断 ZIP 包';

  @override
  String adminExportFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String adminExportId(String id) {
    return '诊断包 ID：$id';
  }

  @override
  String get adminExportRateLimited => '诊断导出过于频繁，请 5 分钟后再试';

  @override
  String get adminExportReady => '诊断包已生成';

  @override
  String adminExportReadyUntil(String time) {
    return '诊断包已生成，有效期至 $time';
  }

  @override
  String get adminExporting => '正在生成诊断包…';

  @override
  String get adminExternalModeHint =>
      '当前服务由外部托管，无法在此启停，请通过 systemd / Docker 重启。';

  @override
  String adminFailedJobsTitle(int count) {
    return '失败任务（$count）';
  }

  @override
  String get adminForbiddenDescription => '当前账号不是系统管理员，无法查看网关管理数据。';

  @override
  String get adminForbiddenTitle => '需要系统管理员权限（403）';

  @override
  String get adminForceRestart => '强制重启';

  @override
  String get adminForceResubscribe => '强制重订阅';

  @override
  String get adminHideArgs => '收起参数';

  @override
  String adminInfoPair(String label, String value) {
    return '$label：$value';
  }

  @override
  String adminJobErrors(String errors) {
    return '错误：$errors';
  }

  @override
  String adminJobMeta(
    String attempt,
    String jobId,
    String maxAttempts,
    String queue,
    String state,
  ) {
    return '任务 #$jobId · 队列 $queue · 状态 $state · 重试 $attempt/$maxAttempts';
  }

  @override
  String get adminJobRetrySubmitted => '已提交任务重试';

  @override
  String get adminLabelHostConnection => '电脑端连接';

  @override
  String get adminLabelHostVersion => '电脑端版本';

  @override
  String get adminLabelMode => '模式';

  @override
  String get adminLabelRestartTotal => '累计重启';

  @override
  String get adminLabelStatus => '状态';

  @override
  String get adminLabelUptime => '运行时长';

  @override
  String adminLatencyValue(String rtt) {
    return '延迟 $rtt';
  }

  @override
  String get adminLiveDiagOff => '仅在当前页面接收实时指标，离开即停止';

  @override
  String get adminLiveDiagOn => '实时诊断已开启（持续上报运行指标）';

  @override
  String get adminLiveDiagTitle => '按需实时诊断流';

  @override
  String get adminLoadEarlier => '加载更早';

  @override
  String get adminLoadFailed => '加载失败';

  @override
  String adminLoadMoreEventsFailed(String error) {
    return '加载更早事件失败：$error';
  }

  @override
  String adminLogsLoadFailed(String error) {
    return '日志加载失败：$error';
  }

  @override
  String get adminLogsTailLabel => 'Tail 行数';

  @override
  String adminMoreSessions(int count) {
    return '…还有 $count 个会话';
  }

  @override
  String get adminNoConnections => '当前没有在线连接';

  @override
  String get adminNoEvents => '暂无治理事件';

  @override
  String get adminNoFailedJobs => '当前没有失败任务';

  @override
  String get adminNoLogs => '暂无日志';

  @override
  String get adminNoQueues => '暂无队列数据';

  @override
  String get adminNoSubscriptions => '暂无订阅会话';

  @override
  String get adminOverviewCacheSize => '缓存大小';

  @override
  String get adminOverviewDbSize => '数据库大小';

  @override
  String get adminOverviewDiskAvailable => '磁盘可用';

  @override
  String get adminOverviewHealthTitle => '进程健康';

  @override
  String get adminOverviewMetricsTitle => '运行指标';

  @override
  String get adminOverviewOnlineClients => '在线连接数';

  @override
  String get adminOverviewOutboxBacklog => '未投递消息积压';

  @override
  String get adminOverviewOutboxFailed => '投递失败数';

  @override
  String get adminOverviewUptime => '运行时长';

  @override
  String get adminOverviewVersion => '服务版本';

  @override
  String get adminProbeLiveness => '存活检查';

  @override
  String get adminProbeReadiness => '就绪检查';

  @override
  String get adminProbeStartup => '启动检查';

  @override
  String get adminProcessCardTitle => '进程状态';

  @override
  String get adminProcessLogsTitle => '进程日志';

  @override
  String get adminProcessRestartAccepted => '进程重启任务已受理';

  @override
  String get adminProcessRestartButton => '重启';

  @override
  String adminProcessRestartFailed(String error) {
    return '重启失败：$error';
  }

  @override
  String get adminProcessRestarted => '进程已重启';

  @override
  String get adminProcessRestartingAction => '正在重启进程…';

  @override
  String get adminProcessStartAccepted => '进程启动任务已受理';

  @override
  String get adminProcessStartButton => '启动';

  @override
  String adminProcessStartFailed(String error) {
    return '启动失败：$error';
  }

  @override
  String get adminProcessStarted => '进程已启动';

  @override
  String get adminProcessStartingAction => '正在启动进程…';

  @override
  String get adminProcessStopAccepted => '进程停止任务已受理';

  @override
  String get adminProcessStopButton => '停止';

  @override
  String adminProcessStopFailed(String error) {
    return '停止失败：$error';
  }

  @override
  String get adminProcessStopped => '进程已停止';

  @override
  String get adminProcessStoppingAction => '正在停止进程…';

  @override
  String get adminQueueAvailable => '可用';

  @override
  String get adminQueuesTitle => '任务队列与失败记录';

  @override
  String get adminRefresh => '刷新';

  @override
  String get adminRefreshEvents => '刷新事件';

  @override
  String get adminRefreshLogs => '刷新日志';

  @override
  String get adminRefreshQueues => '刷新队列';

  @override
  String adminRemoteAddrLabel(String addr) {
    return '远端 $addr';
  }

  @override
  String adminRequestFailedWithCode(int code) {
    return '请求失败（code $code）';
  }

  @override
  String get adminResubscribeCardBody => '强制该会话重新订阅并重发快照，用于单个会话卡顿时原地恢复。';

  @override
  String get adminResubscribeCardTitle => '强制重订阅会话';

  @override
  String adminResubscribeDone(String id) {
    return '已触发会话 $id 强制重订阅';
  }

  @override
  String adminResubscribeError(String error) {
    return '重订阅失败：$error';
  }

  @override
  String adminResubscribeFailed(String id) {
    return '会话 $id 未能重订阅';
  }

  @override
  String get adminResubscribing => '重订阅中…';

  @override
  String adminRetryFailed(String error) {
    return '重试失败：$error';
  }

  @override
  String get adminSessionCandidates => '候选会话';

  @override
  String get adminSessionIdHint => '输入要恢复的会话 ID';

  @override
  String get adminSessionIdLabel => '会话 ID';

  @override
  String adminSessionLabel(String id) {
    return '会话 $id';
  }

  @override
  String adminSessionTitleWithId(String id, String title) {
    return '$id（$title）';
  }

  @override
  String get adminShowArgs => '查看参数';

  @override
  String get adminStopConfirm => '确认停止';

  @override
  String get adminStopDialogBody => '将先发送优雅停止信号，超时后强制终止进程组。';

  @override
  String get adminStopDialogTitle => '停止服务进程';

  @override
  String get adminStopGraceError => '请输入有效的秒数';

  @override
  String get adminStopGraceLabel => '优雅停止等待秒数（grace_period_sec）';

  @override
  String adminSubscriptionsTitle(int count) {
    return '订阅会话（$count）';
  }

  @override
  String get adminTabConnections => '连接';

  @override
  String get adminTabDiagnostics => '诊断工具';

  @override
  String get adminTabEvents => '事件与队列';

  @override
  String get adminTabOverview => '概览';

  @override
  String get adminTabProcess => '运行进程';

  @override
  String get adminTagCurrentUser => '当前用户';

  @override
  String get adminTagLocalConnection => '本机连接';

  @override
  String get adminTagSlowClient => '慢客户端';

  @override
  String get adminUnknownDevice => '未知设备';

  @override
  String get adminUnnamedSession => '未命名会话';

  @override
  String adminUserLabel(String id) {
    return '用户 $id';
  }

  @override
  String get appTitle => 'Kimi';

  @override
  String get commonBack => '返回';

  @override
  String get commonCancel => '取消';

  @override
  String get commonClose => '关闭';

  @override
  String get commonConfirm => '确认';

  @override
  String get commonDelete => '删除';

  @override
  String get commonDone => '完成';

  @override
  String get commonLoading => '加载中…';

  @override
  String get commonNext => '下一步';

  @override
  String get commonOk => '好';

  @override
  String get commonRetry => '重试';

  @override
  String get commonSave => '保存';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageTitle => '语言';

  @override
  String get navDrafts => '草稿箱';

  @override
  String get navHosts => '电脑';

  @override
  String get navInbox => '收件箱';

  @override
  String get navProjects => '项目';

  @override
  String get navSettings => '设置';

  @override
  String get sessionOptionsArchive => '归档';

  @override
  String get sessionOptionsDelete => '删除';

  @override
  String get sessionOptionsFork => '分叉会话';

  @override
  String get sessionOptionsPin => '置顶';

  @override
  String get sessionOptionsRename => '重命名';

  @override
  String get sessionOptionsRestore => '取消归档';

  @override
  String get sessionOptionsSideChat => '侧聊';

  @override
  String get sessionOptionsTitle => '会话选项';

  @override
  String get settingsAccountSection => '账号与安全';

  @override
  String get settingsAdminNotConfigured => '管理页面尚未配置数据源';

  @override
  String get settingsAppearanceSection => '外观';

  @override
  String get settingsAuthRequired => '需要重新登录';

  @override
  String get settingsAuthStatus => '登录状态';

  @override
  String get settingsCacheClearFailed => '清理缓存失败，请稍后重试';

  @override
  String get settingsCacheCleared => '缓存已清理，草稿与待发消息已完整保留';

  @override
  String settingsCacheSummary(String projects, String sessions, String turns) {
    return '缓存项目 $projects · 缓存会话 $sessions · 缓存轮次 $turns';
  }

  @override
  String get settingsChangePassword => '修改密码';

  @override
  String get settingsChangePasswordOnLogin => '请在登录页修改密码';

  @override
  String get settingsClearCache => '清理缓存';

  @override
  String get settingsClearing => '清理中…';

  @override
  String get settingsConnectedAt => '连接时间';

  @override
  String get settingsConnectionDetails => '连接详情';

  @override
  String get settingsConnectionSection => '连接与设备';

  @override
  String get settingsConnectionStatusSubtitle => '查看延迟与网络波动';

  @override
  String get settingsConnectionStatusTitle => '连接状态';

  @override
  String settingsDeviceIdLabel(String id) {
    return '设备标识 $id';
  }

  @override
  String settingsDurationDays(int value) {
    return '$value天';
  }

  @override
  String settingsDurationHours(int value) {
    return '$value时';
  }

  @override
  String settingsDurationMinutes(int value) {
    return '$value分';
  }

  @override
  String settingsDurationSeconds(int value) {
    return '$value秒';
  }

  @override
  String get settingsGuestUser => '未登录用户';

  @override
  String get settingsHostResponse => '电脑端响应';

  @override
  String get settingsJobStateAvailable => '可执行';

  @override
  String get settingsJobStateCompleted => '已完成';

  @override
  String get settingsJobStateDiscarded => '已丢弃';

  @override
  String get settingsJobStateFailed => '失败';

  @override
  String get settingsJobStateRetryable => '可重试';

  @override
  String get settingsJobStateScheduled => '已安排';

  @override
  String get settingsLastDataReceived => '最近收到数据';

  @override
  String get settingsLastIssue => '最近问题';

  @override
  String get settingsLatency => '延迟';

  @override
  String get settingsLatencyHigh => '延迟偏高';

  @override
  String get settingsLocalAttachments => '本地附件';

  @override
  String get settingsLogoutAction => '退出登录';

  @override
  String get settingsLogoutConfirmBody =>
      '退出登录不会删除本机已保存的草稿与未发送消息，重新登录同一账号后会自动恢复。';

  @override
  String settingsLogoutCurrentAccount(String name) {
    return '当前账号：$name';
  }

  @override
  String get settingsLogoutSubtitle => '不会删除草稿与未发送消息';

  @override
  String get settingsLogoutTitle => '退出当前账号';

  @override
  String get settingsMaintenanceSubtitle => '运行状态、连接记录与诊断';

  @override
  String get settingsMaintenanceTitle => '连接与设备维护';

  @override
  String get settingsNextRetry => '下次重试';

  @override
  String get settingsNoHost => '未添加电脑';

  @override
  String get settingsNoRttHistory => '暂无延迟记录';

  @override
  String get settingsPendingMessages => '待发送消息';

  @override
  String get settingsPhaseConnecting => '连接中';

  @override
  String get settingsPhaseDisconnected => '未连接';

  @override
  String get settingsPhaseOffline => '离线';

  @override
  String get settingsPhaseOnline => '已连接';

  @override
  String get settingsPhaseReconnecting => '重连中';

  @override
  String settingsPhaseReconnectingAttempt(int attempt) {
    return '重连中（第 $attempt 次）';
  }

  @override
  String get settingsProbeFailing => '异常';

  @override
  String get settingsProbePassing => '通过';

  @override
  String get settingsProcessModeExternal => '外部托管';

  @override
  String get settingsProcessModeManaged => '托管模式';

  @override
  String get settingsProcessStateBackoff => '退避中';

  @override
  String get settingsProcessStateFailed => '已熔断';

  @override
  String get settingsProcessStateRestarting => '重启中';

  @override
  String get settingsProcessStateRunning => '运行中';

  @override
  String get settingsProcessStateStarting => '启动中';

  @override
  String get settingsProcessStateStopped => '未运行';

  @override
  String get settingsProcessStateStopping => '停止中';

  @override
  String get settingsProtectedSubtitle => '清理缓存不会影响这些';

  @override
  String get settingsProtectedTitle => '你的草稿与未发送内容';

  @override
  String get settingsReading => '读取中…';

  @override
  String get settingsReadingData => '正在读取数据…';

  @override
  String get settingsReauthButton => '登录状态已失效 · 去重新登录';

  @override
  String get settingsReconnectAttempts => '重连次数';

  @override
  String get settingsReconnectNow => '立即重连';

  @override
  String get settingsReconnectingNow => '重连中…';

  @override
  String get settingsRefreshDone => '刷新完成';

  @override
  String get settingsRefreshFailed => '刷新失败，请稍后重试';

  @override
  String get settingsRefreshStatus => '刷新状态';

  @override
  String get settingsRefreshUnavailable => '当前不可刷新';

  @override
  String get settingsRefreshing => '刷新中…';

  @override
  String get settingsResetAllData => '重置本机全部数据';

  @override
  String get settingsResetConfirmDelete => '永久删除';

  @override
  String get settingsResetConfirmPhrase => '确认重置';

  @override
  String get settingsResetCountFailed => '读取未发送内容失败，请稍后重试';

  @override
  String get settingsResetDangerBody => '将永久删除本机全部草稿、附件、待发送消息、缓存与已添加的电脑，且无法恢复。';

  @override
  String get settingsResetDialogFootnote => '重置后将清除本机全部草稿、附件、待发送消息与已添加的电脑。';

  @override
  String get settingsResetDialogTitle => '重置本机全部数据？';

  @override
  String get settingsResetDone => '本机数据已重置';

  @override
  String get settingsResetFailed => '重置失败，请稍后重试';

  @override
  String settingsResetPrompt(String phrase) {
    return '此操作不可撤销。请输入「$phrase」以继续：';
  }

  @override
  String get settingsResetWarningNoUnsynced =>
      '当前没有未发送的草稿或消息；重置仍会永久清空本机所有草稿、附件、已添加的电脑与本地数据，且无法恢复！';

  @override
  String settingsResetWarningWithUnsynced(int drafts, int pending) {
    return '本机还有 $drafts 份未发送草稿、$pending 条待发送消息。重置将永久删除这些数据且无法恢复！';
  }

  @override
  String get settingsResetting => '正在重置…';

  @override
  String get settingsResponseSlow => '响应较慢';

  @override
  String get settingsRetryNow => '立即重试';

  @override
  String get settingsRoleAdmin => '管理员';

  @override
  String get settingsRoleGuest => '访客';

  @override
  String get settingsRoleMember => '成员';

  @override
  String get settingsRoleOwner => '所有者';

  @override
  String get settingsRttHistoryTitle => '最近延迟（最近 20 次）';

  @override
  String get settingsScopeAllHosts => '清理范围：全部电脑';

  @override
  String get settingsScopeCurrentHost => '清理范围：当前电脑';

  @override
  String settingsSecondsLater(int seconds) {
    return '$seconds 秒后';
  }

  @override
  String get settingsStatsLoadFailed => '统计加载失败，请稍后重试';

  @override
  String get settingsStatusNormal => '正常';

  @override
  String get settingsStorageNotConfigured => '存储页面尚未配置';

  @override
  String get settingsStorageSection => '存储与缓存';

  @override
  String get settingsStorageSubtitle => '清理临时缓存，不影响草稿与待发送消息';

  @override
  String get settingsTempCacheSubtitle => '清理后下次会自动重新加载，不影响草稿与待发送消息。';

  @override
  String get settingsTempCacheTitle => '临时缓存';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeModeTitle => '主题模式';

  @override
  String get settingsThemeSystem => '系统';

  @override
  String get settingsUnknown => '未知';

  @override
  String get settingsUnsentDrafts => '未发送草稿';

  @override
  String settingsVersionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get settingsWeakNetworkBanner => '网络较弱或电脑端响应较慢，已自动改用更省流量的同步方式';
}
