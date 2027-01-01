// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get accountActionDemote => '改为成员';

  @override
  String get accountActionDisable => '停用账号';

  @override
  String get accountActionEnable => '启用账号';

  @override
  String get accountActionPromote => '设为管理员';

  @override
  String get accountActionResetPassword => '重置密码';

  @override
  String get accountCopiedSnack => '已复制';

  @override
  String get accountCreateSubmit => '创建';

  @override
  String get accountCreateTitle => '新建账号';

  @override
  String get accountCreateTooltip => '新建账号';

  @override
  String get accountCreatedSnack => '账号已创建';

  @override
  String get accountCreating => '创建中…';

  @override
  String get accountDemotedSnack => '已改为成员';

  @override
  String get accountDisableConfirmAction => '停用';

  @override
  String get accountDisableConfirmBody => '停用后该成员将无法登录，之后可随时重新启用。';

  @override
  String get accountDisableConfirmTitle => '停用此账号？';

  @override
  String get accountDisabledSnack => '账号已停用';

  @override
  String get accountDisabledTag => ' · 已停用';

  @override
  String get accountEnabledSnack => '账号已启用';

  @override
  String get accountErrorCannotDisableSelf => '不能停用自己的账号';

  @override
  String get accountErrorInvalidInput => '请检查填写的内容';

  @override
  String get accountErrorLastAdmin => '至少需要保留一名管理员';

  @override
  String get accountErrorNetwork => '网络连接失败，请稍后重试';

  @override
  String get accountErrorOldPasswordMismatch => '当前密码不正确';

  @override
  String get accountErrorUnauthorized => '登录状态已失效，请重新登录';

  @override
  String get accountErrorUnknown => '操作失败，请稍后重试';

  @override
  String get accountErrorUserNotFound => '该成员不存在或已被删除';

  @override
  String get accountErrorUsernameTaken => '用户名已被使用';

  @override
  String get accountErrorWeakPassword => '密码太简单，请至少使用 8 位字符';

  @override
  String get accountInviteCopyCode => '复制邀请码';

  @override
  String get accountInviteCopyLink => '复制邀请链接';

  @override
  String get accountInviteCreateOpen => '新建邀请';

  @override
  String get accountInviteCreateSubmit => '生成邀请码';

  @override
  String get accountInviteCreateTitle => '新建邀请';

  @override
  String get accountInviteCreatedHint => '邀请码只显示这一次，请及时复制。';

  @override
  String get accountInviteCreatedTitle => '邀请码已生成';

  @override
  String get accountInviteCreating => '生成中…';

  @override
  String get accountInviteEmpty => '暂无邀请码';

  @override
  String get accountInviteExpired => '已过期';

  @override
  String accountInviteExpiresAt(int day, int month) {
    return '$month月$day日到期';
  }

  @override
  String get accountInviteExpiry24h => '24 小时';

  @override
  String get accountInviteExpiry72h => '72 小时';

  @override
  String get accountInviteExpiry7d => '7 天';

  @override
  String get accountInviteExpiryLabel => '有效期';

  @override
  String get accountInviteMaxUsesHint => '默认 1 次';

  @override
  String get accountInviteMaxUsesInvalid => '请输入 1 到 999 之间的次数';

  @override
  String get accountInviteMaxUsesLabel => '可使用次数';

  @override
  String get accountInviteRevokeAction => '撤销';

  @override
  String get accountInviteRevoked => '已撤销';

  @override
  String get accountInviteRevokedSnack => '邀请码已撤销';

  @override
  String get accountInviteRoleAdmin => '管理员邀请';

  @override
  String get accountInviteRoleMember => '成员邀请';

  @override
  String get accountInviteSectionTitle => '邀请码';

  @override
  String accountInviteUsage(int max, int used) {
    return '已用 $used/$max 次';
  }

  @override
  String get accountListEmpty => '暂无成员';

  @override
  String get accountListForbidden => '仅管理员账号可以管理成员';

  @override
  String get accountListLoadFailed => '加载失败 · 点重试';

  @override
  String get accountManagementTitle => '账号管理';

  @override
  String get accountMeSuffix => '（我）';

  @override
  String accountMemberCount(int count) {
    return '$count 位成员';
  }

  @override
  String get accountNewPasswordLabel => '新密码';

  @override
  String get accountPasswordHint => '至少 8 位';

  @override
  String get accountPasswordLabel => '初始密码';

  @override
  String get accountPasswordTooShort => '密码至少 8 位';

  @override
  String get accountPromotedSnack => '已设为管理员';

  @override
  String get accountResetPasswordDone => '密码已重置，该成员需重新登录';

  @override
  String get accountResetPasswordSubmit => '确认重置';

  @override
  String get accountResetPasswordTitle => '重置密码';

  @override
  String get accountRoleAdmin => '管理员';

  @override
  String get accountRoleLabel => '角色';

  @override
  String get accountRoleMember => '成员';

  @override
  String get accountSectionTitle => '成员账号';

  @override
  String get accountUserMenuTooltip => '管理成员';

  @override
  String get accountUsernameHint => '输入用户名';

  @override
  String get accountUsernameLabel => '用户名';

  @override
  String get accountUsernameRequired => '请输入用户名';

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
  String get adminSegConnections => '连接';

  @override
  String get adminSegDiagnostics => '诊断';

  @override
  String get adminSegEvents => '队列';

  @override
  String get adminSegOverview => '概览';

  @override
  String get adminSegProcess => '进程';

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
  String get adminUpdateApplyButton => '立即更新';

  @override
  String get adminUpdateApplying => '正在更新并重启连接服务…';

  @override
  String adminUpdateAvailable(String version) {
    return '发现新版本 $version';
  }

  @override
  String get adminUpdateCheckButton => '检查更新';

  @override
  String get adminUpdateChecking => '正在检查更新…';

  @override
  String get adminUpdateConfirmAction => '开始更新';

  @override
  String adminUpdateConfirmBody(String version) {
    return '将更新到 $version。更新只会短暂重启电脑上的连接服务（约 5–15 秒），不会中断或重启 Kimi CLI 正在运行的任务；若新版本启动异常会自动恢复原版本。';
  }

  @override
  String get adminUpdateConfirmTitle => '更新电脑端后台服务';

  @override
  String adminUpdateCurrentVersion(String version) {
    return '当前版本 $version';
  }

  @override
  String adminUpdateDetailLabel(String detail) {
    return '详情：$detail';
  }

  @override
  String get adminUpdateFailed => '更新未完成，当前版本继续运行';

  @override
  String get adminUpdateLoadFailed => '无法读取版本更新状态';

  @override
  String get adminUpdatePlatformUnsupported => '当前平台暂未提供自动更新包';

  @override
  String get adminUpdatePollingReconnectHint => '重启期间短暂断连属正常现象，正在自动恢复连接…';

  @override
  String adminUpdateRolledBack(String version) {
    return '新版本启动异常，已自动恢复原版本 $version';
  }

  @override
  String adminUpdateSucceeded(String version) {
    return '已更新到 $version';
  }

  @override
  String get adminUpdateSupervisedRequiredBody =>
      '将电脑上启动命令里的 serve 改为 supervise 并重启服务后，即可在此一键更新（Windows、macOS、Linux 通用）。';

  @override
  String get adminUpdateSupervisedRequiredTitle => '未开启托管更新模式';

  @override
  String get adminUpdateTimedOut => '更新状态确认超时，请稍后刷新查看';

  @override
  String get adminUpdateTitle => '版本更新';

  @override
  String get adminUpdateUpToDate => '已是最新版本';

  @override
  String adminUserLabel(String id) {
    return '用户 $id';
  }

  @override
  String get appTitle => 'Kimi';

  @override
  String get appUpdateAvailableTitle => '发现新版本';

  @override
  String get appUpdateCancelAction => '取消下载';

  @override
  String get appUpdateCheckAction => '检查更新';

  @override
  String get appUpdateChecking => '正在检查…';

  @override
  String appUpdateCurrentVersionLine(String version) {
    return '当前版本 $version';
  }

  @override
  String get appUpdateDownloadAction => '下载并安装';

  @override
  String get appUpdateDownloadDoneHint => '安装包已校验就绪，点击立即安装';

  @override
  String appUpdateDownloadingFooter(int percent) {
    return '更新下载中 $percent%';
  }

  @override
  String appUpdateDownloadingProgress(int percent) {
    return '正在下载 $percent%';
  }

  @override
  String get appUpdateErrorChecksum => '安装包校验未通过，请重新下载';

  @override
  String get appUpdateErrorDownload => '下载失败，请检查网络后重试';

  @override
  String get appUpdateErrorInstall => '无法调起安装，可在浏览器中打开下载页';

  @override
  String get appUpdateErrorNetwork => '检查失败，请检查网络后重试';

  @override
  String get appUpdateErrorNoApk => '当前设备暂不支持直接下载安装包';

  @override
  String get appUpdateInstallPermissionHint => '请在系统设置中允许本应用安装应用，返回后自动继续';

  @override
  String appUpdateNewVersionBadge(String version) {
    return '新版本 v$version';
  }

  @override
  String get appUpdateNotesLabel => '更新说明';

  @override
  String get appUpdateOpenReleasePage => '在浏览器中打开';

  @override
  String get appUpdateReadyAction => '立即安装';

  @override
  String get appUpdateRedownloadAction => '重新下载';

  @override
  String appUpdateSizeLabel(String size) {
    return '安装包大小约 $size';
  }

  @override
  String get appUpdateTitle => '应用更新';

  @override
  String get appUpdateUpToDate => '已是最新版本';

  @override
  String get archivedProjectsEmpty => '没有已归档的项目';

  @override
  String get attAlignOffsetFailed => '无法对齐服务端上传偏移，请稍后重试';

  @override
  String attBusinessError(int code) {
    return '业务错误 $code';
  }

  @override
  String get attCanceledByUser => '用户取消上传';

  @override
  String get attChecksumMismatch => '内容校验不一致';

  @override
  String attDirectNetworkFailed(String message) {
    return '网络不稳定，直连上传失败：$message';
  }

  @override
  String attDirectUploadException(String error) {
    return '直连上传异常：$error';
  }

  @override
  String get attExpiredReupload => '附件已过期，请重新上传';

  @override
  String get attFileTooLarge => '文件超出大小限制';

  @override
  String get attForbidden => '无权限';

  @override
  String get attInvalidRequest => '请求参数错误';

  @override
  String get attLocalLengthMismatch => '本地附件内容长度与预期不一致';

  @override
  String get attMissingFileId => '直连上传响应缺少 file id';

  @override
  String attNetworkConnectionError(String error) {
    return '网络连接异常：$error';
  }

  @override
  String attNetworkError(String message) {
    return '网络错误：$message';
  }

  @override
  String attNetworkRequestFailed(String error) {
    return '网络请求异常：$error';
  }

  @override
  String attNetworkTimeout(String message) {
    return '网络超时：$message';
  }

  @override
  String attNetworkUnstableUploadFailed(String message) {
    return '网络不稳定，上传失败：$message';
  }

  @override
  String get attNotFound => '附件不存在';

  @override
  String get attOffsetMismatch => '上传偏移不一致';

  @override
  String get attOffsetMismatchAborted => '上传偏移连续不一致，已中止本次上传（请重试）';

  @override
  String attOffsetNotAdvanced(int offset) {
    return '上传响应偏移未前进（当前 $offset）';
  }

  @override
  String attReadLocalFileChunkFailed(String error) {
    return '读取本地附件失败：$error';
  }

  @override
  String attReadLocalFileFailed(String error) {
    return '无法读取本地附件文件：$error';
  }

  @override
  String attServiceUnavailable(int status) {
    return '服务暂不可用（HTTP $status）';
  }

  @override
  String get attStatusResponseInvalid => '附件状态响应格式错误';

  @override
  String get attTransferFailed => '附件转存失败';

  @override
  String get attTransferTimeout => '等待附件转存超时，请稍后重试';

  @override
  String get attUnauthorized => '未授权';

  @override
  String get attUploadCancelled => '上传已取消';

  @override
  String attUploadException(String error) {
    return '上传异常：$error';
  }

  @override
  String get attUploadResponseInvalid => '上传响应格式错误';

  @override
  String attUploadSchedulingFailed(String error) {
    return '上传调度异常：$error';
  }

  @override
  String get authAddressLabel => '连接地址';

  @override
  String get authAdminUsernameHint => '例如：admin';

  @override
  String get authAdminUsernameLabel => '管理员用户名';

  @override
  String get authAdminUsernameRequired => '请输入管理员用户名';

  @override
  String get authApiLoginFormatError => '登录响应格式异常';

  @override
  String get authApiLoginMissingFields => '登录响应缺少必要字段';

  @override
  String get authApiMeFormatError => '获取用户信息响应格式异常';

  @override
  String get authApiRequestFailed => '请求失败';

  @override
  String get authApiUserMissingFields => '用户信息缺少必要字段';

  @override
  String get authBootstrapCodeHelp => '也可直接扫码或粘贴，不区分大小写';

  @override
  String get authBootstrapCodeHint => '电脑屏幕上显示的 8 位码，如 K7M9-2Q4X';

  @override
  String get authBootstrapCodeInvalid => '初始化码不对或已失效';

  @override
  String get authBootstrapCodeLabel => '初始化码';

  @override
  String get authBootstrapCodeRequired => '请输入初始化码';

  @override
  String get authBootstrapCodeTooShort => '初始化码应为 6 位以上';

  @override
  String get authBootstrapHideCode => '隐藏初始化码';

  @override
  String get authBootstrapLinkInvalidFormat => '初始化链接格式不正确';

  @override
  String get authBootstrapLinkMissingCode => '初始化链接缺少初始化码';

  @override
  String get authBootstrapLinkUnsupported =>
      '不支持的链接，请使用 kimiapp://bootstrap 链接';

  @override
  String get authBootstrapLinkUnsupportedScheme =>
      '仅支持 kimiapp://bootstrap 初始化链接';

  @override
  String get authBootstrapPasteTooltip => '从剪贴板粘贴';

  @override
  String get authBootstrapScanTooltip => '扫码填入初始化码';

  @override
  String get authBootstrapShowCode => '显示初始化码';

  @override
  String get authBootstrapSubmit => '完成初始化';

  @override
  String get authBootstrapSubmitting => '初始化中…';

  @override
  String get authClipboardEmpty => '剪贴板中没有可粘贴的内容';

  @override
  String get authConfirmPasswordHint => '再次输入密码';

  @override
  String get authConfirmPasswordLabel => '确认密码';

  @override
  String get authConfirmPasswordRequired => '请再次输入密码';

  @override
  String get authErrorCancelled => '请求已取消';

  @override
  String get authErrorFallback => '操作失败，请稍后重试';

  @override
  String get authErrorForbidden => '没有权限执行此操作';

  @override
  String get authErrorInvalidCredentials => '用户名或密码错误';

  @override
  String get authErrorNetwork => '无法连接服务器，请检查连接地址与网络';

  @override
  String get authErrorNotFound => '服务器未找到该接口，请检查连接地址是否正确';

  @override
  String authErrorRateLimited(int seconds) {
    return '尝试过于频繁，请 $seconds 秒后重试';
  }

  @override
  String get authErrorValidation => '输入信息有误，请检查后重试';

  @override
  String get authFlowProbing => '正在确认这台电脑的状态…';

  @override
  String get authFlowSubtitleBootstrap => '首次使用需要设置一个管理员账号。';

  @override
  String get authFlowSubtitleInvite => '用邀请码加入，设置你的账号。';

  @override
  String get authFlowSubtitleLogin => '登录你的账号，继续未完成的协作。';

  @override
  String get authFlowTabBootstrap => '初始化';

  @override
  String get authFlowTabInvite => '邀请';

  @override
  String get authFlowTabLogin => '登录';

  @override
  String get authFlowTitleBootstrap => '初始化这台电脑';

  @override
  String get authFlowTitleInvite => '使用邀请码注册';

  @override
  String get authFlowTitleLogin => 'Kimi 远程协同';

  @override
  String get authHidePassword => '隐藏密码';

  @override
  String get authInviteCodeEmpty => '邀请码不能为空';

  @override
  String get authInviteCodeHint => '邀请码或粘贴邀请链接';

  @override
  String get authInviteCodeLabel => '邀请码';

  @override
  String get authInviteCodeOrLinkInvalid => '请输入有效的邀请码或邀请链接';

  @override
  String get authInviteCodeRequired => '请输入邀请码';

  @override
  String get authInviteInvalid => '邀请码无效或已过期';

  @override
  String get authInviteLinkEmptyInput => '请输入邀请码或粘贴邀请链接';

  @override
  String get authInviteLinkInvalidFormat => '邀请链接格式不正确';

  @override
  String get authInviteLinkMissingCode => '邀请链接缺少邀请码';

  @override
  String authInviteLinkParseFailed(String message) {
    return '无法解析邀请链接：$message';
  }

  @override
  String get authInviteLinkQrMissingCode => '二维码内容缺少邀请码';

  @override
  String get authInviteLinkUnsupported => '不支持的邀请链接，请使用 kimiapp://invite 链接';

  @override
  String get authInviteLinkUnsupportedScheme => '仅支持 kimiapp://invite 邀请链接';

  @override
  String get authInvitePrefillCode => '已填入邀请码';

  @override
  String get authInvitePrefillLink => '已从邀请链接识别连接地址与邀请码';

  @override
  String get authInviteRegisterFailed => '注册失败，请检查邀请码是否有效';

  @override
  String get authInviteSubmit => '注册并登录';

  @override
  String get authInviteSubmitting => '注册中…';

  @override
  String get authInviteSubtitle => '向管理员索取邀请码，或直接粘贴邀请链接自动填入连接地址与邀请码。';

  @override
  String get authInviteUsernameHint => '设置你的用户名';

  @override
  String get authLoginOpenBootstrap => '首次使用初始化管理员';

  @override
  String get authLoginOpenInvite => '使用邀请码注册';

  @override
  String get authLoginSubmit => '登录';

  @override
  String get authLoginSubmitting => '登录中…';

  @override
  String get authPasswordAtLeast8Hint => '至少 8 位';

  @override
  String get authPasswordAtLeast8Label => '密码（至少 8 位）';

  @override
  String get authPasswordHint => '输入密码';

  @override
  String get authPasswordLabel => '密码';

  @override
  String get authPasswordMismatch => '两次输入的密码不一致';

  @override
  String get authPasswordRequired => '请输入密码';

  @override
  String get authPasswordTooShort => '密码至少需要 8 位';

  @override
  String authRetryCountdown(int seconds) {
    return '请 $seconds 秒后重试';
  }

  @override
  String get authShowPassword => '显示密码';

  @override
  String get authUsernameHint => '输入用户名';

  @override
  String get authUsernameLabel => '用户名';

  @override
  String get authUsernameRequired => '请输入用户名';

  @override
  String get bubbleAttCacheCleared => '已清除本机预览缓存';

  @override
  String get bubbleAttClearCache => '清除本机预览缓存';

  @override
  String get changePasswordConfirmLabel => '确认新密码';

  @override
  String get changePasswordMismatch => '两次输入的新密码不一致';

  @override
  String get changePasswordNewHint => '至少 8 位';

  @override
  String get changePasswordNewLabel => '新密码';

  @override
  String get changePasswordOldLabel => '当前密码';

  @override
  String get changePasswordOldRequired => '请输入当前密码';

  @override
  String get changePasswordSubmit => '确认修改';

  @override
  String get changePasswordSubmitting => '修改中…';

  @override
  String get changePasswordSuccessSnack => '密码已修改';

  @override
  String get changePasswordTitle => '修改密码';

  @override
  String chatActivityRanCommand(int count) {
    return '执行了 $count 条命令';
  }

  @override
  String chatActivityRanCommands(int count) {
    return '执行了 $count 条命令';
  }

  @override
  String chatActivityRunning(String summary) {
    return '正在执行 $summary';
  }

  @override
  String get chatApprovalAllowOnce => '允许一次';

  @override
  String get chatApprovalAllowSession => '本次会话允许';

  @override
  String get chatApprovalExpandParams => '展开参数';

  @override
  String get chatApprovalExpired => '已过期';

  @override
  String get chatApprovalNeedsConfirm => '需要你的确认';

  @override
  String get chatApprovalReject => '拒绝';

  @override
  String chatApprovalRemaining(String time) {
    return '剩余 $time';
  }

  @override
  String chatApprovalRisk(String risk) {
    return '风险：$risk';
  }

  @override
  String get chatApprovalToolFallback => '工具';

  @override
  String get chatAssistantReplying => '正在回复…';

  @override
  String get chatAttachmentFallback => '附件';

  @override
  String get chatBackToBottom => '回到底部';

  @override
  String chatBgTaskCountOnly(int count) {
    return '还有 $count 个后台任务在运行';
  }

  @override
  String chatBgTaskDuration(String duration) {
    return '已运行 $duration';
  }

  @override
  String get chatBgTaskRunning => '运行中';

  @override
  String get chatBgTaskStop => '停止';

  @override
  String get chatBgTaskStopping => '停止中…';

  @override
  String get chatBgTasksEmpty => '当前没有运行中的后台任务';

  @override
  String chatBgTasksPill(int count) {
    return '后台任务 $count';
  }

  @override
  String get chatBgTasksSheetTitle => '后台任务';

  @override
  String chatCodeExpandLines(int count) {
    return '展开全部（$count 行）';
  }

  @override
  String get chatCompactConfirm => '确认压缩';

  @override
  String get chatCompactDialogBody => '压缩后会话历史保留但模型上下文将精简';

  @override
  String get chatCompactDialogTitle => '压缩上下文';

  @override
  String chatCompactFailed(String error) {
    return '压缩失败：$error';
  }

  @override
  String get chatCompactInstructionHint => '可选：压缩指令（如重点保留未完成步骤）';

  @override
  String get chatCompactQueued => '已加入压缩队列';

  @override
  String get chatCompactStarted => '已开始压缩';

  @override
  String get chatCompactionAuto => '自动压缩';

  @override
  String chatCompactionCount(int count) {
    return '压缩 $count 条';
  }

  @override
  String chatCompactionFailed(String error) {
    return '压缩失败：$error';
  }

  @override
  String chatCompactionInstruction(String instruction) {
    return '指令：$instruction';
  }

  @override
  String get chatCompactionLabel => '已压缩上下文';

  @override
  String get chatCompactionManual => '手动压缩';

  @override
  String get chatConfirm => '确定';

  @override
  String get chatContextAutoCompactBuffer => '自动压缩缓冲';

  @override
  String get chatContextAutoCompactBufferHint => '达到此缓冲区间时将自动触发上下文压缩';

  @override
  String get chatContextBreakdown => '上下文构成';

  @override
  String get chatContextCompactAction => '压缩上下文';

  @override
  String get chatContextCompacting => '正在压缩上下文';

  @override
  String get chatContextCompactingShort => '正在压缩…';

  @override
  String get chatContextEmpty => '暂无上下文内容';

  @override
  String get chatContextFreeSpace => '可用空间';

  @override
  String get chatContextFreeSpaceHint => '触发自动压缩前仍可使用的空间';

  @override
  String get chatContextItemsEmpty => '暂无上下文条目';

  @override
  String chatContextItemsLoadFailed(String error) {
    return '条目加载失败：$error';
  }

  @override
  String get chatContextItemsLoading => '正在加载上下文条目…';

  @override
  String get chatContextItemsTitle => '上下文条目';

  @override
  String get chatContextItemsUnavailable => '上下文明细暂不可用';

  @override
  String get chatContextMaxUnknown => '上下文上限未知，仅展示已用 token';

  @override
  String get chatContextModelOnly => '只看模型可见上下文';

  @override
  String get chatContextModelOnlyHint => '隐藏压缩边界之前的历史对话（纯界面过滤）';

  @override
  String get chatContextNoPreview => '(无摘要)';

  @override
  String get chatContextRefreshUsage => '刷新用量';

  @override
  String chatContextRemainingTokens(int tokens) {
    return '剩余可用 $tokens tokens';
  }

  @override
  String get chatContextRoleAssistant => '模型回复';

  @override
  String get chatContextRoleCompaction => '压缩摘要';

  @override
  String get chatContextRoleDefinition => '工具定义';

  @override
  String get chatContextRoleOther => '其他';

  @override
  String get chatContextRoleReminder => '系统提醒';

  @override
  String get chatContextRoleSkill => '技能';

  @override
  String get chatContextRoleSystem => '系统提示词';

  @override
  String get chatContextRoleTool => '工具结果';

  @override
  String get chatContextRoleUser => '用户消息';

  @override
  String chatContextSegmentCount(int count, String label) {
    return '$label · $count 项';
  }

  @override
  String get chatContextSubmittingCompact => '正在提交压缩请求…';

  @override
  String chatContextTotalAmount(String amount) {
    return ' · 共 $amount';
  }

  @override
  String get chatContextUsageTitle => '上下文';

  @override
  String chatContextUsedShare(String share) {
    return '已用 $share';
  }

  @override
  String get chatCopied => '已复制';

  @override
  String get chatCopy => '复制';

  @override
  String get chatDraftHint => '描述你想完成的任务…';

  @override
  String chatErrorInParens(String message) {
    return '（$message）';
  }

  @override
  String get chatFirstMessageHint => '发送第一条消息后会在此处落盘会话';

  @override
  String get chatForkFromHere => 'Fork 从此处分叉';

  @override
  String get chatGoalPause => '暂停';

  @override
  String get chatGoalResume => '恢复';

  @override
  String get chatGoalStatusActive => '进行中';

  @override
  String get chatGoalStatusCancelled => '已取消';

  @override
  String get chatGoalStatusCompleted => '已完成';

  @override
  String get chatGoalStatusPaused => '已暂停';

  @override
  String chatGoalTime(String duration) {
    return '用时 $duration';
  }

  @override
  String get chatGoalTitle => '目标';

  @override
  String chatGoalTokens(String count) {
    return 'tokens $count';
  }

  @override
  String chatGoalTurns(int count) {
    return '轮次 $count';
  }

  @override
  String get chatGoalUntitled => '未命名目标';

  @override
  String get chatHeaderThinkingShort => '思考中';

  @override
  String chatHistoryLoadFailed(String error) {
    return '加载历史失败：$error';
  }

  @override
  String get chatImageOriginal => '原图';

  @override
  String get chatImageOutOfScope => '图片不在可访问目录内';

  @override
  String get chatImageUnavailable => '图片暂时无法显示';

  @override
  String get chatImageViewOriginal => '查看原图';

  @override
  String get chatInputHint => '输入消息…';

  @override
  String get chatInteractionApprovalEnded => '该审批已结束';

  @override
  String chatInteractionDecidedBy(String by, String label) {
    return '已由 $by 处理为 $label';
  }

  @override
  String get chatInteractionExpiredApproval => '该审批已过期';

  @override
  String get chatInteractionExpiredQuestion => '该问题已过期';

  @override
  String get chatInteractionOtherMember => '其他成员';

  @override
  String get chatInteractionQuestionEnded => '该问答已结束';

  @override
  String get chatInteractionRefreshHint => '不会自动重发，请刷新状态确认最新结果';

  @override
  String get chatInteractionRefreshStatus => '刷新状态';

  @override
  String get chatInteractionSubmitted => '已提交';

  @override
  String get chatInteractionSubmitting => '正在提交…';

  @override
  String get chatInteractionUnknownWarning => '提交结果未知，请先刷新状态核对';

  @override
  String get chatLinkCannotLocateFile => '暂时无法定位该文件所属的项目';

  @override
  String get chatLinkFolderPreviewUnsupported => '暂不支持预览文件夹';

  @override
  String get chatLinkOpenFailed => '暂时无法打开该链接';

  @override
  String get chatLinkPreviewFailed => '暂时无法打开预览';

  @override
  String get chatLinkSkillHint => '技能请通过 / 命令使用';

  @override
  String get chatLinkUnsupported => '暂不支持打开该链接';

  @override
  String get chatLoadEarlierHistory => '查看更早的消息';

  @override
  String get chatLoadOlderFailedReason => '网络连接异常，请稍后重试';

  @override
  String get chatLoadingOlderHistory => '正在加载更早的历史…';

  @override
  String chatMemberCursor(String cursor) {
    return '光标位置：$cursor';
  }

  @override
  String chatMemberTyping(String name) {
    return '$name 正在编辑草稿…';
  }

  @override
  String get chatModelPickerTitle => '模型与思考';

  @override
  String chatModelUpdateFailed(String error) {
    return '更新模型失败：$error';
  }

  @override
  String get chatNewSessionTitle => '新会话';

  @override
  String get chatNoMessages => '暂无消息';

  @override
  String get chatNoModels => '暂无可用模型';

  @override
  String get chatNoticeFallbackTitle => '提示';

  @override
  String get chatOffline => '实时连接已断开，可手动重连';

  @override
  String get chatOfflineQueued => '离线中，消息将保存在本机并在恢复后自动发送';

  @override
  String chatOnlineCount(int count) {
    return '$count 人在线';
  }

  @override
  String get chatOptimisticDispatching => '投递中…';

  @override
  String get chatOptimisticExpired => '已过期，已退回草稿';

  @override
  String get chatOptimisticFailed => '发送失败 · 点击重试';

  @override
  String get chatOptimisticLateDelivered => '已送达（迟到）';

  @override
  String get chatOptimisticQueued => '排队中';

  @override
  String chatOptimisticQueuedAt(int position) {
    return '排队中（第 $position 位）';
  }

  @override
  String get chatOptimisticSending => '发送中…';

  @override
  String get chatOptimisticSteer => '已插队引导';

  @override
  String get chatOptimisticStopped => '已停止';

  @override
  String get chatOptimisticSubmitted => '已送达';

  @override
  String get chatOptimisticWithdrawn => '已撤回';

  @override
  String chatOutboxPendingNotice(int count) {
    return '还有 $count 条未投递消息保留在发送队列中';
  }

  @override
  String get chatOutcomeAnswered => '已回答';

  @override
  String get chatOutcomeApproved => '批准';

  @override
  String get chatOutcomeCancelled => '取消';

  @override
  String get chatOutcomeDismissed => '已忽略';

  @override
  String get chatOutcomeHandled => '已处理';

  @override
  String get chatOutcomeRejected => '拒绝';

  @override
  String get chatPermissionAutoDesc => '所有操作和判断自动完成；只有计划模式下的计划仍会等你审阅';

  @override
  String get chatPermissionAutoTitle => '完全自动';

  @override
  String chatPermissionChangeFailed(String error) {
    return '切换权限模式失败：$error';
  }

  @override
  String get chatPermissionManualDesc => '仅自动读取，其余操作逐一向你确认';

  @override
  String get chatPermissionManualTitle => '始终询问';

  @override
  String get chatPermissionSheetTitle => '权限';

  @override
  String get chatPermissionTooltip => '权限模式';

  @override
  String get chatPermissionYoloDesc => '自动完成常规修改和命令；高危操作、提问和计划仍会问你';

  @override
  String get chatPermissionYoloTitle => '必要时询问';

  @override
  String get chatPhaseAwaitingApproval => '等待你的确认';

  @override
  String get chatPhaseAwaitingQuestion => '等待你的回答';

  @override
  String get chatPhaseBackgroundRunning => '后台任务运行中';

  @override
  String chatPhaseBackgroundRunningCount(int count) {
    return '后台任务运行中 · $count 个';
  }

  @override
  String get chatPhaseCompacting => '压缩上下文中';

  @override
  String get chatPhaseFailed => '回复失败';

  @override
  String get chatPhaseFailedRecoverable => '回复失败，可重试';

  @override
  String get chatPhaseGenerating => '正在生成回复';

  @override
  String get chatPhaseInterrupted => '已停止';

  @override
  String chatPhaseRetrying(int attempt) {
    return '连接中断，第 $attempt 次重试…';
  }

  @override
  String get chatPhaseScheduledCompaction => '已安排压缩，将在本轮结束后执行';

  @override
  String get chatPhaseStopping => '正在停止…';

  @override
  String get chatPhaseThinking => '思考中…';

  @override
  String get chatPhaseToolRunning => '正在运行工具';

  @override
  String chatPhaseToolRunningWithName(String tool) {
    return '正在运行工具 · $tool';
  }

  @override
  String get chatPlanFloatingLabel => 'Plan 模式';

  @override
  String get chatPresenceSheetTitle => '在线成员与正在编辑';

  @override
  String get chatQuestionAwaiting => '等待你的回答';

  @override
  String chatQuestionCount(int count) {
    return '$count 个问题';
  }

  @override
  String chatQuestionFallback(int number) {
    return '问题 $number';
  }

  @override
  String get chatQuestionMultiSelect => '可多选';

  @override
  String get chatQuestionOtherHint => '其他（自定义回答）';

  @override
  String get chatQuestionSkip => '跳过/忽略';

  @override
  String get chatQuestionSubmit => '提交回答';

  @override
  String chatQueueAhead(int count) {
    return '前方还有 $count 条排队消息 · 查看队列';
  }

  @override
  String chatQueueFloatingLabel(int count) {
    return '排队 $count 条';
  }

  @override
  String chatQueueWaitingCount(int count) {
    return '排队等待 $count 条';
  }

  @override
  String get chatReconnectNow => '立即重连';

  @override
  String get chatReconnecting => '连接中断，正在重连…';

  @override
  String chatRecoveryFeedbackTitle(int attempt) {
    return '运行时自愈反馈 · 第 $attempt 次';
  }

  @override
  String chatRecoveryRecord(String summary) {
    return '自动恢复记录 · $summary';
  }

  @override
  String chatRetryCountdown(int seconds) {
    return '$seconds 秒后重试';
  }

  @override
  String get chatRetryNow => '立即重试';

  @override
  String get chatSendTooltip => '发送';

  @override
  String get chatShowAll => '展开全部';

  @override
  String get chatShowLess => '收起';

  @override
  String get chatSkillFallback => '技能';

  @override
  String get chatStartNewChat => '开始新的对话';

  @override
  String get chatSteerAction => '插队';

  @override
  String get chatSteerBadge => '插队引导';

  @override
  String get chatStopActiveSubtitle => '仅停止当前正在生成的回复，队列中的消息继续执行';

  @override
  String get chatStopActiveTitle => '停止当前回复';

  @override
  String get chatStopAllPendingSubtitle => '同时撤回队列中的待执行消息';

  @override
  String get chatStopAllPendingTitle => '停止并撤回全部排队';

  @override
  String chatStopFailed(String error) {
    return '停止失败：$error';
  }

  @override
  String get chatStopSheetTitle => '停止';

  @override
  String get chatStopTooltip => '停止';

  @override
  String chatSwarmPill(int count) {
    return '子代理 $count';
  }

  @override
  String get chatSyncing => '连接不稳定，正在同步状态…';

  @override
  String get chatThinkingDone => '思考过程';

  @override
  String chatThinkingDuration(String duration) {
    return '思考过程 · $duration';
  }

  @override
  String get chatThinkingEmpty => '（暂无思考内容）';

  @override
  String get chatThinkingLevel => '思考等级';

  @override
  String get chatThinkingStreaming => '正在思考…';

  @override
  String get chatTimelineForkedConversation => '分叉会话';

  @override
  String get chatTimelineNotice => '通知';

  @override
  String get chatTimelineNotification => '通知';

  @override
  String get chatTimelineRuntimeFeedback => '运行时反馈';

  @override
  String get chatTimelineSystemEvent => '系统事件';

  @override
  String chatTodoShowAll(int count) {
    return '查看全部 $count 项';
  }

  @override
  String get chatTodoTitle => '任务清单';

  @override
  String get chatTodoUntitled => '未命名任务';

  @override
  String get chatToolAskQuestion => '提问';

  @override
  String get chatToolAwaitingApproval => '待审批';

  @override
  String chatToolDispatchMany(int count) {
    return '调度 $count 个子代理';
  }

  @override
  String get chatToolDispatchOne => '调度 1 个子代理';

  @override
  String get chatToolError => '错误';

  @override
  String get chatToolGoal => '目标';

  @override
  String chatToolMatches(int count, String target) {
    return '$target · $count 处匹配';
  }

  @override
  String chatToolMediaCount(int count) {
    return '媒体 $count 项';
  }

  @override
  String get chatToolNoDetails => '暂无更多详情';

  @override
  String get chatToolOutput => '输出';

  @override
  String get chatToolParams => '参数';

  @override
  String get chatToolPlanReview => '计划审阅';

  @override
  String chatToolPlanReviewWithState(String state) {
    return '计划审阅 · $state';
  }

  @override
  String chatToolPreparing(String tool) {
    return '$tool · 正在准备参数…';
  }

  @override
  String get chatToolSkill => '技能';

  @override
  String chatToolTaskId(String id) {
    return '任务 $id';
  }

  @override
  String chatToolTodoProgress(int done, int total) {
    return '$done/$total 已完成';
  }

  @override
  String get chatToolUpdateTodos => '更新任务清单';

  @override
  String get chatUntitledSession => '未命名会话';

  @override
  String get chatWithdraw => '撤回';

  @override
  String get chatWithdrawAll => '一并撤回';

  @override
  String chatWithdrawFailed(String error) {
    return '撤回未投递消息失败：$error';
  }

  @override
  String collabOnlineCount(int count) {
    return '$count 人在线';
  }

  @override
  String get collabSyncError => '同步异常';

  @override
  String get collabSyncIdle => '协同未连接';

  @override
  String get collabSyncOffline => '离线待同步';

  @override
  String get collabSyncReadOnly => '只读房间';

  @override
  String get collabSyncSynced => '已同步';

  @override
  String get collabSyncSyncing => '同步中…';

  @override
  String collabTypingSummary(String names) {
    return '$names 正在输入…';
  }

  @override
  String get commonAddDeviceFirst => '请先添加电脑';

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
  String compAddAttachmentFailed(String error) {
    return '添加附件失败：$error';
  }

  @override
  String get compAddAttachmentTooltip => '添加附件';

  @override
  String get compAttDeleteAttachment => '删除附件';

  @override
  String get compAttDeleteBody => '只会从当前草稿移除，不会删除电脑上的原始文件。';

  @override
  String get compAttDeleteTitle => '删除这个附件？';

  @override
  String get compAttDetailTitle => '附件详情';

  @override
  String get compAttKindArchive => '压缩包';

  @override
  String get compAttKindDocument => '文档';

  @override
  String get compAttKindFile => '文件';

  @override
  String get compAttKindImage => '图片';

  @override
  String get compAttKindVideo => '视频';

  @override
  String get compAttMetaDimensions => '尺寸';

  @override
  String get compAttMetaSize => '大小';

  @override
  String get compAttMetaStatus => '状态';

  @override
  String get compAttMetaType => '类型';

  @override
  String get compAttStatusFailed => '上传失败';

  @override
  String get compAttStatusLocal => '待上传';

  @override
  String get compAttStatusMissing => '本机文件已清理';

  @override
  String get compAttStatusReady => '已就绪';

  @override
  String get compAttStatusUploading => '上传中';

  @override
  String get compAttachCamera => '拍照';

  @override
  String compAttachEmpty(String name) {
    return '$name 文件为空或无法读取，未添加';
  }

  @override
  String get compAttachFile => '文件';

  @override
  String get compAttachGallery => '相册图片';

  @override
  String compAttachLimitImages(int max) {
    return '图片一次最多选择 $max 张，超出部分未添加';
  }

  @override
  String compAttachLimitTotal(int max) {
    return '最多同时添加 $max 个附件，超出部分未添加';
  }

  @override
  String compAttachTooLarge(String limit, String name) {
    return '$name 超过 $limit 大小限制，未添加';
  }

  @override
  String compAttachTooLargeMany(int count, String limit) {
    return '$count 个文件超过 $limit 大小限制，未添加';
  }

  @override
  String compAttachUnreadable(int count) {
    return '有 $count 个文件无法读取，已跳过';
  }

  @override
  String get compAttachmentPendingHint => '附件正在上传，请稍候';

  @override
  String get compBuiltinCommandsTitle => '内置命令';

  @override
  String get compCmdCompactArgHint => '可选的压缩指令';

  @override
  String get compCmdCompactDesc => '压缩当前会话上下文';

  @override
  String get compCmdCompactTitle => '压缩上下文';

  @override
  String get compCmdForkDesc => '分叉当前会话';

  @override
  String get compCmdForkTitle => '分叉会话';

  @override
  String get compCmdGoalArgHint => '目标描述';

  @override
  String get compCmdGoalDesc => '设置会话目标';

  @override
  String get compCmdGoalTitle => '设置目标';

  @override
  String get compCmdPlanDesc => '切换 Plan 模式';

  @override
  String get compCmdPlanTitle => '计划模式';

  @override
  String get compCmdReloadDesc => '重新加载会话';

  @override
  String get compCmdReloadTitle => '重新加载';

  @override
  String get compCmdSwarmDesc => '切换 Swarm 模式';

  @override
  String get compCmdSwarmTitle => '多代理';

  @override
  String get compCmdUndoDesc => '撤销最近一轮对话';

  @override
  String get compCmdUndoTitle => '撤销上轮';

  @override
  String compCommandMutexBuiltin(String name) {
    return '「$name」与已选命令互斥，请先移除当前命令';
  }

  @override
  String get compCommandMutexBuiltinWhenSkills => '已选技能时不能再添加内置命令，请先移除已选技能';

  @override
  String get compCommandMutexSkillWhenBuiltin => '已选命令时不能添加技能，请先移除当前命令';

  @override
  String get compCommandMutexTag => '互斥';

  @override
  String compCommandRemoveSkill(String name) {
    return '移除技能 $name';
  }

  @override
  String get compCommandSearchHint => '输入命令或搜索技能';

  @override
  String compCommandSkillAlreadyAdded(String name) {
    return '「$name」已添加';
  }

  @override
  String get compCommandTooltip => '命令';

  @override
  String get compConfirm => '确定';

  @override
  String get compDraftAutosaved => '草稿已自动保存';

  @override
  String get compEditImage => '编辑图片';

  @override
  String get compEditingStatus => '正在编辑…';

  @override
  String get compGoalAlreadyActive => '当前已有进行中的目标，可在目标卡片中管理';

  @override
  String get compGoalPlaceholder => '让智能体完成什么目标？';

  @override
  String get compIdleStatus => '空闲';

  @override
  String compImageEditFailed(String error) {
    return '图片编辑失败：$error';
  }

  @override
  String get compInputHint => '输入消息…';

  @override
  String get compLocalFileCleaned => '本地文件已清理';

  @override
  String compLocalFileCleanedWithName(String name) {
    return '本地文件已清理：$name';
  }

  @override
  String get compMentionEmpty => '无匹配结果';

  @override
  String compMentionSearchFailed(String error) {
    return '搜索失败：$error';
  }

  @override
  String get compMentionSearchHint => '搜索文件、文件夹、技能或会话';

  @override
  String get compMentionTabFile => '文件';

  @override
  String get compMentionTabFolder => '文件夹';

  @override
  String get compMentionTabSession => '会话';

  @override
  String get compMentionTooltip => '提及';

  @override
  String get compMissingBuiltinHandler => '缺少内置命令处理器';

  @override
  String get compModelThinkingTitle => '模型与思考等级';

  @override
  String get compNoSkills => '暂无技能';

  @override
  String get compOnlineSheetEmpty => '暂无在线成员';

  @override
  String compOnlineSheetTitle(int count) {
    return '当前在线（$count）';
  }

  @override
  String compOnlineSummaryMany(int count, String names) {
    return '$names 等 $count 人在线';
  }

  @override
  String compOnlineSummarySimple(String names) {
    return '$names 在线';
  }

  @override
  String get compPlanAlreadyActive => '计划模式已开启';

  @override
  String get compPlanPlaceholder => '让智能体先规划什么？';

  @override
  String get compRestoreOriginalImage => '恢复原图';

  @override
  String get compRetryUpload => '重传';

  @override
  String get compSaveDraftAndClose => '保存草稿并关闭';

  @override
  String get compSelectModel => '选择模型';

  @override
  String get compSendFailedRetry => '发送失败，请重试';

  @override
  String get compSendModeQueueShort => '排队';

  @override
  String get compSendModeQueueSubtitle => '会话运行中时排到队列尾部';

  @override
  String get compSendModeQueueTitle => '排队发送';

  @override
  String get compSendModeSteerShort => '插队';

  @override
  String get compSendModeSteerSubtitle => '当前工具批次结束后插入引导';

  @override
  String get compSendModeSteerTitle => '插队纠偏';

  @override
  String get compSendQueueTooltip => '排队发送';

  @override
  String get compSendSteerTooltip => '插队发送';

  @override
  String get compSendTooltip => '发送';

  @override
  String get compSkillsTitle => '技能';

  @override
  String get compStopTooltip => '停止';

  @override
  String get compThinkingLevelTitle => '思考等级';

  @override
  String get compTyping => '正在输入…';

  @override
  String get compUploadFailed => '上传失败';

  @override
  String get compWorkModeDismiss => '退出模式';

  @override
  String get compWorkModeGoalLabel => '目标';

  @override
  String get compWorkModePlanLabel => '计划';

  @override
  String get draftCloudUnavailable => '云端草稿摘要暂不可用，显示本机草稿';

  @override
  String get draftDeleteBody => '删除后无法恢复，确定删除这条草稿吗？';

  @override
  String get draftDeleteCloudOnlyBody => '该草稿仅在云端摘要中存在，本地删除不影响其他设备已同步内容。';

  @override
  String get draftDeleteFailed => '删除草稿失败';

  @override
  String draftDeleteFailedWith(String error) {
    return '删除草稿失败：$error';
  }

  @override
  String get draftDeleteSharedBody => '仅从本机移除草稿记录，不影响共享协作者。删除后无法恢复。';

  @override
  String get draftDeleteTitle => '删除草稿？';

  @override
  String get draftDeleteTooltip => '删除草稿';

  @override
  String get draftEmptySubtitle => '未发送的文字、图片与命令会自动保存在这里';

  @override
  String get draftEmptyTitle => '草稿箱空空如也';

  @override
  String get draftEmptyWithAttachments => '（空草稿 · 含附件或命令）';

  @override
  String get draftLoadError => '读取草稿失败';

  @override
  String get draftLoadFailed => '读取本机草稿失败';

  @override
  String draftLoadFailedWith(String error) {
    return '读取本机草稿失败：$error';
  }

  @override
  String get draftNewDraft => '返回会话新建草稿';

  @override
  String get draftRefresh => '刷新';

  @override
  String get draftRemoveLocalOnly => '仅移除本机记录';

  @override
  String get draftRemoveSharedTitle => '移除共享草稿？';

  @override
  String get draftRemoveSharedTooltip => '仅从本机移除草稿记录，不影响共享协作者';

  @override
  String get draftShowBoundRecords => '显示已绑定记录';

  @override
  String get draftTagBound => '已绑定';

  @override
  String get draftTagCloud => '云端草稿';

  @override
  String get draftTagShared => '共享草稿';

  @override
  String get draftTagSideChat => '侧聊';

  @override
  String get draftTagUnsent => '未发送';

  @override
  String draftTimeToday(String time) {
    return '今天 $time';
  }

  @override
  String draftTimeYesterday(String time) {
    return '昨天 $time';
  }

  @override
  String draftTitleFallback(String id) {
    return '草稿 · $id';
  }

  @override
  String draftTitleNewSession(String id) {
    return '新建会话草稿 · $id';
  }

  @override
  String get draftTitleNewSessionPlain => '新建会话草稿';

  @override
  String draftTitleSession(String id) {
    return '会话草稿 · $id';
  }

  @override
  String get gatewayMembersRowTitle => 'Gateway 成员与邀请';

  @override
  String hostAccountCardSubtitle(String host) {
    return '仅作用于「$host」';
  }

  @override
  String get hostAccountCardTitle => 'Gateway 账户';

  @override
  String get hostAccountDisconnectedHint => '暂时连不上这台电脑，请确认电脑已开机且网络可达';

  @override
  String get hostAccountLoggedInFallback => '已登录此电脑';

  @override
  String get hostAccountLoginButton => '登录 Gateway 账户';

  @override
  String get hostAccountLogoutDone => '已退出 Gateway 登录';

  @override
  String get hostAccountLogoutThisComputer => '退出 Gateway 登录';

  @override
  String get hostAccountRecheckButton => '重新检查连接';

  @override
  String get hostAccountReconnectButton => '重新连接';

  @override
  String get hostAccountSignInHint => '登录 Gateway 账户后即可使用这台电脑上的项目与协同功能';

  @override
  String get hostAddComputer => '添加电脑';

  @override
  String get hostAddressHint => '例如 192.168.1.8:18800';

  @override
  String get hostAddressIncompleteIp => 'IP 地址没输完整，需 4 段数字（如 192.168.1.20）';

  @override
  String get hostAddressInvalidFormat => '地址格式不正确，请检查后重试';

  @override
  String get hostAddressKindLan => ' · 本机网络';

  @override
  String get hostAddressKindPublic => ' · 外网';

  @override
  String get hostAddressLabel => '连接地址';

  @override
  String get hostAddressMissingHost => '地址缺少主机名或 IP';

  @override
  String get hostAddressNotSet => '未填写连接地址';

  @override
  String hostAddressPreview(String address) {
    return '将连接到 $address';
  }

  @override
  String get hostAddressProbeFailRetry => '暂时连不上，点图标重试';

  @override
  String get hostAddressProbeOk => '连接正常';

  @override
  String get hostAllAddressesUnreachable => '所有地址均不可达';

  @override
  String get hostCameraUnavailable => '无法打开相机，请改用「粘贴导入」或手动输入';

  @override
  String get hostCheckConnection => '检查连接';

  @override
  String get hostChecking => '检查中…';

  @override
  String get hostClipboardNoImport => '剪贴板里没有可导入的内容';

  @override
  String get hostConnect => '连接';

  @override
  String get hostConnected => '已连接';

  @override
  String get hostConnectionKeyLabel => '连接密钥（可选）';

  @override
  String get hostConnectionModeLabel => '连接方式';

  @override
  String get hostDeleteComputer => '删除电脑';

  @override
  String get hostDeleteDialogBody => '本机未发送的草稿会默认保留，之后可以随时重新添加这台电脑。';

  @override
  String hostDeleteDialogTitle(String name) {
    return '删除「$name」？';
  }

  @override
  String get hostDeletePurgeDrafts => '同时删除这台电脑上的本地草稿';

  @override
  String get hostDeleteWithDrafts => '删除电脑与草稿';

  @override
  String get hostDeletedKeptDrafts => '已删除电脑，本机草稿已保留';

  @override
  String get hostDeletedWithDrafts => '已删除电脑与本地草稿';

  @override
  String get hostDetailActionUnavailable => '暂时无法执行此操作，请稍后再试';

  @override
  String get hostDetailNotFound => '这台电脑已不存在';

  @override
  String get hostDetailSetActive => '设为当前电脑';

  @override
  String get hostDetailSetActiveDone => '已设为当前电脑';

  @override
  String hostDeviceId(String id) {
    return '设备标识 $id';
  }

  @override
  String get hostDualAddressMismatch => '两个地址指向不同的网关实例，不能设为同一主机的双线路';

  @override
  String hostDuplicateAlreadyAdded(String name) {
    return '这台电脑已在列表中（$name），无需重复添加';
  }

  @override
  String get hostEditComputer => '编辑电脑';

  @override
  String get hostEmptyTitle => '还没有电脑';

  @override
  String get hostErrorAddressUnreachable => '地址无法访问，请检查是否填写正确';

  @override
  String get hostErrorCannotConnect => '无法连接这台电脑，请检查地址与网络';

  @override
  String get hostErrorDifferentDevices => '这两个地址属于不同的电脑，不能保存为同一台设备';

  @override
  String get hostErrorFallback => '请检查地址与网络后重试';

  @override
  String get hostErrorForbidden => '电脑端拒绝了这次连接';

  @override
  String get hostErrorInvalidKey => '密钥不正确，请检查后重试';

  @override
  String get hostErrorMissingAddress => '请填写连接地址';

  @override
  String get hostErrorMissingKey => '请输入连接密钥';

  @override
  String get hostErrorTimeout => '连接超时，请检查地址或网络';

  @override
  String get hostHideKey => '隐藏密钥';

  @override
  String get hostImportEmpty => '请粘贴主机地址、邀请链接或配对内容';

  @override
  String get hostImportEmptyInput => '请先粘贴连接文本';

  @override
  String get hostImportFilled => '已填入连接信息';

  @override
  String get hostImportHint => '粘贴链接或配对文本';

  @override
  String hostImportInviteCode(String code) {
    return '已识别邀请链接（邀请码：$code）';
  }

  @override
  String get hostImportInviteLinkLabel => '邀请链接';

  @override
  String get hostImportInviteMissingCode => '邀请链接缺少邀请码';

  @override
  String get hostImportInviteRedirect => '已识别邀请链接，正在前往邀请码注册';

  @override
  String get hostImportInviteUnsupported => '不支持的邀请链接，请使用 kimiapp://invite 链接';

  @override
  String get hostImportQrInvalidJson => '无法解析二维码内容，请检查 JSON 格式';

  @override
  String get hostImportQrMissingUrl => '二维码内容缺少 url 字段';

  @override
  String get hostImportQrNotObject => '二维码内容需为 JSON 对象';

  @override
  String get hostImportSchemeRequired => '地址需以 http:// 或 https:// 开头';

  @override
  String get hostImportServerAddressRequired => '请输入服务器地址';

  @override
  String get hostImportUnrecognized => '无法识别的内容，请检查链接格式';

  @override
  String get hostImportUnsupportedScheme => '仅支持 http:// 或 https:// 地址';

  @override
  String get hostImportUnsupportedSchemeOrInvite =>
      '仅支持 http:// 或 https:// 地址或邀请链接';

  @override
  String get hostKeyHint => '粘贴或填写连接密钥';

  @override
  String get hostKeySavedHint => '已保存密钥，留空表示保留';

  @override
  String get hostKeyStorageHint => '连接密钥只保存在系统安全存储中';

  @override
  String get hostListLoadFailed => '加载主机列表失败，请稍后重试';

  @override
  String get hostLoadFailed => '加载设备信息失败，请稍后重试';

  @override
  String hostLogoutConfirmAccount(String account) {
    return '当前账号：$account';
  }

  @override
  String get hostLogoutConfirmAction => '退出';

  @override
  String get hostLogoutConfirmBody =>
      '仅退出当前 Gateway 账户在这台电脑上的会话，其他设备与本机草稿不受影响。';

  @override
  String get hostLogoutConfirmNoAccount => '当前登录账号';

  @override
  String hostLogoutConfirmTitle(String host) {
    return '退出「$host」的 Gateway 登录？';
  }

  @override
  String get hostModeDirectHint => '单机快速连接';

  @override
  String get hostModeDirectLabel => '直连';

  @override
  String get hostModeGatewayHint => '多人 / 远程';

  @override
  String get hostModeGatewayLabel => '协同';

  @override
  String get hostMoreOptions => '更多选项';

  @override
  String get hostMyComputers => '我的电脑';

  @override
  String get hostNameHint => '例如：我的电脑';

  @override
  String get hostNameLabel => '设备名称（可选）';

  @override
  String get hostNetworkLanShort => '本机网络';

  @override
  String get hostNetworkOffline => '离线';

  @override
  String get hostNetworkPublicShort => '外网';

  @override
  String get hostOffline => '离线';

  @override
  String get hostOtherAddressHint => '例如 home.example.com';

  @override
  String get hostOtherAddressLabel => '其他网络地址（可选）';

  @override
  String get hostParseAction => '解析';

  @override
  String get hostProbeCancelled => '已取消';

  @override
  String get hostProbeFailed => '连接失败';

  @override
  String get hostProbeFailedFallback => '无法连接，请检查地址与网络';

  @override
  String get hostProbeFailedState => '探测失败，请检查网络与地址';

  @override
  String get hostProbeForbidden => '服务器拒绝访问（403）';

  @override
  String get hostProbeNotFound => '该地址不是有效的 Kimi 服务（404）';

  @override
  String hostProbeOkLatency(int latency) {
    return '连接正常 · 延迟 $latency ms';
  }

  @override
  String hostProbeTimeout(String detail) {
    return '连接超时（$detail）';
  }

  @override
  String get hostProbeUnauthorized => '鉴权失败（401），请检查访问令牌';

  @override
  String hostProbeUnavailable(String status) {
    return '服务器暂不可用（$status）';
  }

  @override
  String get hostProbeUnreachable => '无法连接该地址，请检查网络与地址';

  @override
  String get hostQrHint => '对准电脑屏幕上的配对或邀请二维码';

  @override
  String get hostQrManualButton => '改用手动粘贴或输入';

  @override
  String get hostQrPermissionDenied => '未获得相机权限，请改用「从粘贴链接导入」或手动输入地址';

  @override
  String get hostQrStartFailed => '无法启动相机，请改用「从粘贴链接导入」或手动输入地址';

  @override
  String get hostQrTitle => '扫码添加电脑';

  @override
  String get hostQrUnsupported => '当前设备不支持摄像头，请改用手动输入';

  @override
  String get hostQuickPasteImport => '粘贴导入';

  @override
  String get hostQuickScan => '扫码';

  @override
  String get hostQuickTextImport => '文本导入';

  @override
  String get hostRefreshTooltip => '刷新设备状态';

  @override
  String get hostSaveFailed => '保存失败，请检查地址与网络后重试';

  @override
  String get hostSaving => '保存中…';

  @override
  String get hostScanCancelledManual => '未能扫码，已切换为手动输入';

  @override
  String get hostServiceCannotConnect => '无法连接服务器';

  @override
  String get hostServiceNoAddress => '请至少填写一个服务器地址';

  @override
  String get hostServiceNoAddressConfigured => '未配置服务器地址';

  @override
  String get hostServiceNoAddressFirst => '请先填写至少一个服务器地址';

  @override
  String hostServiceTestOk(int latency) {
    return '连接成功 · 延迟 ${latency}ms';
  }

  @override
  String get hostServiceUnnamed => '未命名主机';

  @override
  String get hostShowKey => '显示密钥';

  @override
  String get hostStatusConnectedAuthenticated => '已连接 · 已认证';

  @override
  String get hostStatusConnectedUnauthenticated => '已连接 · 未认证';

  @override
  String get hostStatusDisconnected => '未连接';

  @override
  String get hostTagActive => '当前';

  @override
  String get hostTestConnectionFailed => '检查连接失败，请检查网络与地址';

  @override
  String get hostViewExistingComputer => '查看已有电脑';

  @override
  String get kimiAccountLoggedOutSub => '登录后可使用 Kimi 订阅模型并同步套餐额度';

  @override
  String get kimiAccountLoggedOutTitle => '未登录 Kimi 官方账户';

  @override
  String get kimiAccountLoginAction => '登录 Kimi';

  @override
  String get kimiAccountLogoutAction => '退出登录';

  @override
  String get kimiAccountLogoutConfirmBody =>
      '退出后，这台电脑上的 Kimi 订阅模型将断开，所有使用订阅模型的会话都会受影响。';

  @override
  String get kimiAccountLogoutConfirmTitle => '退出 Kimi 官方账户？';

  @override
  String get kimiAccountLogoutDone => '已退出 Kimi 官方账户';

  @override
  String get kimiAccountPageTitle => 'Kimi 官方账户';

  @override
  String get kimiAccountRegionCn => '中国大陆';

  @override
  String get kimiAccountRegionGlobal => '全球';

  @override
  String get kimiAccountRegionLabel => '站点';

  @override
  String get kimiAccountSectionEntry => '账户与套餐';

  @override
  String get kimiAccountStatusChecking => '检查中…';

  @override
  String get kimiAccountStatusLoggedIn => '已登录';

  @override
  String get kimiBoosterBalance => '余额';

  @override
  String get kimiBoosterMonthlyLimit => '每月上限';

  @override
  String get kimiBoosterMonthlyUsed => '本月已用';

  @override
  String get kimiBoosterTitle => '加油包';

  @override
  String get kimiBoosterUnlimited => '不限';

  @override
  String get kimiOauthCancelAction => '取消登录';

  @override
  String get kimiOauthCancelOtherConfirm => '取消正在进行的登录？';

  @override
  String get kimiOauthCancelled => '登录已取消';

  @override
  String get kimiOauthContinueFlow => '继续此流程';

  @override
  String get kimiOauthCopied => '已复制授权码';

  @override
  String get kimiOauthCopyCode => '复制';

  @override
  String get kimiOauthDenied => '授权被拒绝';

  @override
  String get kimiOauthExpired => '授权码已过期';

  @override
  String kimiOauthExpiresIn(String time) {
    return '有效期剩余 $time';
  }

  @override
  String get kimiOauthLoginSuccess => 'Kimi 官方账户登录成功';

  @override
  String get kimiOauthOpenBrowser => '打开浏览器授权';

  @override
  String get kimiOauthRestartAction => '重新发起登录';

  @override
  String get kimiOauthSharedInProgress => '另一管理员已发起登录';

  @override
  String get kimiOauthStepHint => '在任意设备的浏览器中完成授权即可';

  @override
  String get kimiOauthTitle => '登录 Kimi 官方账户';

  @override
  String get kimiOauthUserCodeLabel => '授权码';

  @override
  String get kimiOauthWaiting => '等待授权完成…';

  @override
  String get kimiPlanEmpty => '暂无用量数据';

  @override
  String get kimiPlanFreeHint => '当前套餐暂不支持 Kimi 模型，升级会员后可用';

  @override
  String get kimiPlanFreeTitle => '免费账户';

  @override
  String kimiPlanHourLimit(int n) {
    return '$n 小时限额';
  }

  @override
  String get kimiPlanMonthlyLimit => '每月限额';

  @override
  String get kimiPlanResetDone => '已重置';

  @override
  String kimiPlanResetsIn(String duration) {
    return '$duration后重置';
  }

  @override
  String get kimiPlanUsageTitle => '套餐用量';

  @override
  String kimiPlanUsedPct(int pct) {
    return '已使用 $pct%';
  }

  @override
  String get kimiPlanWeekLimit => '每周限额';

  @override
  String kimiResetCardAvailableCount(int count) {
    return '可用 $count 张';
  }

  @override
  String kimiResetCardConfirmTitle(String name) {
    return '使用$name';
  }

  @override
  String get kimiResetCardEmptyAvailable => '暂无可用重置卡';

  @override
  String get kimiResetCardEmptyHistory => '过去 90 天没有使用或过期的重置卡';

  @override
  String kimiResetCardExpireAt(String time) {
    return '$time 到期';
  }

  @override
  String kimiResetCardExpiredAt(String time) {
    return '已于 $time 到期';
  }

  @override
  String get kimiResetCardGotIt => '我知道了';

  @override
  String get kimiResetCardHistory => '历史记录';

  @override
  String get kimiResetCardHistoryFooter => '仅显示过去 90 天的记录';

  @override
  String get kimiResetCardHistoryTitle => '重置卡历史记录';

  @override
  String get kimiResetCardNoQuotaUsed => '当前额度未消耗，无需使用重置卡';

  @override
  String kimiResetCardRuleMonthly(String pct) {
    return '恢复相当于套餐月额度 $pct 的可用额度，最多恢复至满额';
  }

  @override
  String get kimiResetCardRuleMonthlyFallback => '按卡面比例恢复套餐月额度的可用额度，最多恢复至满额';

  @override
  String get kimiResetCardRuleSchedule => '各项额度的原自动恢复时间不变';

  @override
  String get kimiResetCardRuleWindows => 'Code 的 5 小时用量清零；旧版套餐的每周用量同时清零';

  @override
  String get kimiResetCardStatusExpired => '已过期';

  @override
  String get kimiResetCardStatusUsed => '已使用';

  @override
  String get kimiResetCardTitle => '额度重置卡';

  @override
  String get kimiResetCardToastFailed => '重置失败，请稍后重试';

  @override
  String get kimiResetCardToastRefreshed => '额度已自然恢复，未消耗重置卡';

  @override
  String get kimiResetCardToastSuccess => '重置成功，额度已恢复';

  @override
  String get kimiResetCardUse => '使用';

  @override
  String kimiResetCardUsedAt(String time) {
    return '已于 $time 使用';
  }

  @override
  String get kimiWorkspaceLabel => '账户空间';

  @override
  String kimiWorkspaceSwitchFailed(String msg) {
    return '切换空间失败：$msg';
  }

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageTitle => '语言';

  @override
  String get modeStatusOn => '已开启';

  @override
  String get modeTurnOff => '关闭模式';

  @override
  String get modelAllModels => '全部模型';

  @override
  String get modelProviderAll => '全部';

  @override
  String get modelProviderDefault => '默认';

  @override
  String get modelProviderRow => '服务商';

  @override
  String get modelRecentlyUsed => '最近使用';

  @override
  String get modelSearchHint => '搜索模型';

  @override
  String get modelSwitchTitle => '切换模型';

  @override
  String get modelThinkingRow => '思考';

  @override
  String get museProjectsSessionsLoadFailed => '会话加载失败';

  @override
  String museTimeDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String museTimeHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String get museTimeJustNow => '刚刚';

  @override
  String museTimeMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String museTimeMonthDay(int day, int month) {
    return '$month月$day日';
  }

  @override
  String get museTimeYesterday => '昨天';

  @override
  String get navDrafts => '草稿箱';

  @override
  String get navHosts => '电脑';

  @override
  String get navNotifications => '通知';

  @override
  String get navProjects => '项目';

  @override
  String get navSettings => '设置';

  @override
  String get notifCompletedBody => '这一轮回复已完成';

  @override
  String get notifEmptyBody => '需要你处理的事会出现在这里';

  @override
  String get notifEmptyTitle => '现在很清静';

  @override
  String get notifLiveApprovalBody => '有个权限请求在等你确认';

  @override
  String get notifLiveBgDoneBody => '后台任务已完成，点击查看结果';

  @override
  String get notifLiveChannelName => '会话提醒';

  @override
  String get notifLiveErrorBody => '任务出错中断了，点进来查看原因';

  @override
  String get notifLiveInterruptedBody => '运行中断了，点击查看详情';

  @override
  String get notifLiveQuestionBody => 'AI 有个问题等你回复';

  @override
  String get notifLiveTurnDoneBody => '这一轮任务已完成，点击查看回复';

  @override
  String get notifLoadFailed => '暂时没能加载通知';

  @override
  String get notifMarkAllRead => '全部标为已读';

  @override
  String get notifPendingApprovalBody => '有个操作在等你确认，点进来处理吧';

  @override
  String get notifPendingQuestionBody => '有个问题等你回复';

  @override
  String get notifRunningBody => '正在处理中，完成后告诉你';

  @override
  String get notifSwipeDismissLabel => '移除';

  @override
  String get onbAcceptInvite => '接受邀请';

  @override
  String get onbAddressHint => '电脑地址，例如 192.168.1.8:18800';

  @override
  String get onbBootPrefillHint => '已识别初始化码，补全账号密码即可登录';

  @override
  String get onbConnect => '连接';

  @override
  String get onbConnectFailed => '暂时连不上，检查一下网络后再试';

  @override
  String get onbConnectTitle => '连上电脑';

  @override
  String get onbConnecting => '连接中…';

  @override
  String get onbDefaultComputerName => '我的电脑';

  @override
  String get onbDirectKeyHint => '连接密钥';

  @override
  String get onbInvitePrefillHint => '已识别邀请码，设置账号密码即可加入';

  @override
  String get onbInviteReceived => '收到一份邀请';

  @override
  String get onbKeyHint => '连接密钥（可选）';

  @override
  String get onbLoginConnectSubmit => '登录并连接';

  @override
  String get onbMethodHintManual => '输入地址，自动识别并补全';

  @override
  String get onbMethodHintPaste => '复制链接后点一下粘贴';

  @override
  String get onbMethodHintScan => '对准电脑屏幕上的二维码';

  @override
  String get onbMethodManualSubtitle => '输入地址，自动补全';

  @override
  String get onbMethodManualTitle => '手动输入';

  @override
  String get onbMethodPasteSubtitle => '粘贴邀请或连接链接';

  @override
  String get onbMethodPasteTitle => '粘贴链接';

  @override
  String get onbMethodScanSubtitle => '扫电脑屏幕二维码';

  @override
  String get onbMethodScanTitle => '扫码连接';

  @override
  String get onbMethodsTitle => '怎么连这台电脑？';

  @override
  String get onbMoreLabel => '更多';

  @override
  String get onbMoreTooltip => '更多选项';

  @override
  String get onbNicknameHint => '昵称（可选）';

  @override
  String get onbPasteBoxLabel => '粘贴链接或邀请码';

  @override
  String get onbPasteInviteTooltip => '粘贴邀请链接';

  @override
  String get onbPreviewBadge => '预览';

  @override
  String get onbPreviewChecking => '检测中…';

  @override
  String get onbPreviewOffline => '连不上';

  @override
  String get onbPreviewUnverified => '未验证';

  @override
  String get onbScanButton => '扫一扫';

  @override
  String get onbSegmentPaste => '粘贴邀请';

  @override
  String get onbSegmentScan => '扫码';

  @override
  String get onbSkip => '跳过';

  @override
  String get onbStart => '开始';

  @override
  String get onbSubtitle => '随时连上你的电脑';

  @override
  String get onbTitle => '灵感，接着聊';

  @override
  String get onbUnrecognizedInput => '没认出这段内容';

  @override
  String get permAccessDenied => '禁止访问';

  @override
  String get permAccessDeniedSub => '不能使用这台电脑上的项目与会话';

  @override
  String get permAccessInherit => '跟随默认与项目规则';

  @override
  String get permAccessReadOnly => '全电脑只读';

  @override
  String get permAccessReadOnlySub => '即使项目给了编辑权限也只能看';

  @override
  String get permChooseRole => '选择权限角色';

  @override
  String get permCollapseProjects => '收起项目权限';

  @override
  String permConclusionLine(String outcome, String source) {
    return '我当前：$outcome · $source';
  }

  @override
  String get permConclusionUnknown => '当前角色未完整获取，规则如下';

  @override
  String get permExpandProjects => '设置项目权限';

  @override
  String get permFollowInstanceDefault => '跟随电脑默认';

  @override
  String get permGroupClearRole => '不授予';

  @override
  String get permGroupCreate => '新建用户组';

  @override
  String permGroupDeleteConfirm(String name) {
    return '删除「$name」？将同时移除该组的所有项目授权。';
  }

  @override
  String get permGroupDescLabel => '备注（可选）';

  @override
  String get permGroupDuplicate => '组名称已存在';

  @override
  String get permGroupEditTitle => '编辑用户组';

  @override
  String get permGroupManageMembers => '管理成员';

  @override
  String permGroupMembersLabel(int count) {
    return '$count 人';
  }

  @override
  String get permGroupMergeNote => '个人与组角色取较高者；组仅授予只读或读写';

  @override
  String get permGroupNameLabel => '组名称';

  @override
  String get permGroupNotFound => '该用户组已被删除';

  @override
  String get permGroupProjectGrants => '项目权限';

  @override
  String get permGroupUserInvalid => '包含不存在的成员，未保存';

  @override
  String get permGroupsEmpty => '暂无用户组，点上方按钮创建';

  @override
  String get permInstancePolicyLabel => '成员默认权限';

  @override
  String get permInstancePolicySub => '作用于未单独设置成员的项目';

  @override
  String get permLastAdminBlocked => '不能降级或停用最后一名管理员';

  @override
  String get permLastOwnerBlocked => '需至少保留一名项目所有者，无法移除或降级';

  @override
  String get permLoadFailed => '权限数据加载失败';

  @override
  String permMemberCountUnit(int count) {
    return '$count 个项目授权';
  }

  @override
  String get permOutcomeAdminFull => '系统管理员全权';

  @override
  String get permOutcomeManageOnly => '可管理权限但不可发言';

  @override
  String get permOutcomeNoAccess => '无访问权限';

  @override
  String get permOutcomeReadOnly => '仅可查看';

  @override
  String get permOutcomeReadWrite => '可读写';

  @override
  String get permOverviewCurrentAdmin => '当前：管理员';

  @override
  String get permOverviewCurrentMember => '当前：普通成员';

  @override
  String get permOverviewInstanceDesc =>
      '管理员拥有全部权限，可管理所有项目、会话与成员；普通成员继续按下面的项目与会话权限判断。';

  @override
  String get permOverviewInstanceTitle => '实例（电脑）';

  @override
  String permOverviewProjectCurrent(String role) {
    return '当前：$role';
  }

  @override
  String get permOverviewProjectDesc =>
      '只读成员仅可查看；可编辑成员可读写项目内容；所有者可管理成员与权限名单。未加入项目时通常无法访问，需管理员认领或邀请加入（管理员可设默认开放）。';

  @override
  String get permOverviewProjectTitle => '项目权限';

  @override
  String get permOverviewRoleEditor => '可编辑';

  @override
  String get permOverviewRoleNone => '未加入';

  @override
  String get permOverviewRoleOwner => '所有者';

  @override
  String get permOverviewRoleViewer => '只读';

  @override
  String get permOverviewSessionDesc =>
      '默认继承项目权限；设为「指定成员」后以会话名单为准，不在名单内无法读写会话内容，项目所有者仅保留管理权限。';

  @override
  String permOverviewSessionInList(String role) {
    return '我的角色：$role';
  }

  @override
  String get permOverviewSessionInherited => '当前：继承项目';

  @override
  String get permOverviewSessionMembers => '当前：指定成员';

  @override
  String get permOverviewSessionNotInList => '我不在名单内';

  @override
  String get permOverviewSessionTitle => '会话权限';

  @override
  String get permPolicyAdminOnly => '仅管理员可用';

  @override
  String get permPolicyAdminOnlySub => '普通成员默认不可访问';

  @override
  String get permPolicyOpen => '成员默认可读写';

  @override
  String get permPolicyOpenSub => '普通成员可读写（不含成员管理）';

  @override
  String get permPolicyViewer => '成员默认可看';

  @override
  String get permPolicyViewerSub => '普通成员默认只读查看';

  @override
  String get permProjectRoleEditor => '可读写';

  @override
  String get permProjectRoleNone => '未加入';

  @override
  String get permProjectRoleOwner => '所有者';

  @override
  String get permProjectRoleViewer => '只读';

  @override
  String get permProjectRolesLabel => '各项目角色';

  @override
  String get permRemoveRole => '移除（不设个人角色）';

  @override
  String get permRoleAdmin => '管理员';

  @override
  String get permRoleMember => '普通成员';

  @override
  String get permSaveChanges => '保存修改';

  @override
  String get permSavedToast => '权限规则已保存，立即生效';

  @override
  String get permSheetTitle => '权限规则说明';

  @override
  String get permSourceInstanceAdmin => '来自实例管理员';

  @override
  String get permSourceNotJoined => '未加入项目';

  @override
  String get permSourceProjectRole => '来自项目角色';

  @override
  String get permSourceSessionMembers => '来自会话成员名单';

  @override
  String get permSourceSessionRestricted => '被会话成员限制';

  @override
  String get permStatusTagBlocked => '已限制';

  @override
  String get permStatusTagCustomDefault => '自定义默认';

  @override
  String get permStatusTagReadOnly => '只读';

  @override
  String get permSystemRoleAdminNote => '管理员始终拥有全部权限';

  @override
  String get permSystemRoleLabel => '系统角色';

  @override
  String get permTabDefault => '默认规则';

  @override
  String get permTabGroups => '用户组';

  @override
  String get permTabMembers => '成员';

  @override
  String get permUserAccessLabel => '个人访问规则';

  @override
  String get permUserDefaultLabel => '个人默认权限';

  @override
  String get permissionManageTitle => '权限管理';

  @override
  String get permissionRulesTitle => '权限规则说明';

  @override
  String get pickerErrorHint => '可以重试，或手动输入文件夹路径';

  @override
  String get prevCloseTab => '关闭标签';

  @override
  String get prevCollapseLine => '收起该行';

  @override
  String get prevConversionConverting => '正在转换预览…';

  @override
  String prevConversionEngine(String engine) {
    return '转换引擎：$engine';
  }

  @override
  String get prevConversionFailed => '文档转换失败';

  @override
  String get prevConversionQueued => '已排队，正在准备转换…';

  @override
  String get prevCopiedAll => '已复制全部内容';

  @override
  String get prevCopy => '复制';

  @override
  String get prevDataImageNotLoaded => '内联 data 图片未自动加载';

  @override
  String prevDocumentLink(String url) {
    return '文档内链接：$url';
  }

  @override
  String get prevDownload => '下载';

  @override
  String get prevDownloadOriginal => '下载原文件';

  @override
  String prevDownloaded(String size) {
    return '已下载 $size';
  }

  @override
  String get prevDownloading => '正在下载…';

  @override
  String get prevEmptyFile => '空文件（0 B）';

  @override
  String get prevErrorCrossOrigin => '预览资源地址与当前连接 Host 不同源，已拒绝加载';

  @override
  String get prevErrorForbidden => '无权限预览此文件或路径不在白名单内';

  @override
  String get prevErrorImageUnsupported => '该图片暂不支持在线预览';

  @override
  String prevErrorInvalidBaseUrl(String url) {
    return '无效的预览服务地址：$url';
  }

  @override
  String get prevErrorInvalidManifestFormat => '预览清单响应格式无效';

  @override
  String prevErrorLoadFailedCode(String code) {
    return '加载预览失败（$code）';
  }

  @override
  String prevErrorLoadFileFailed(String status) {
    return '加载文件失败（$status）';
  }

  @override
  String prevErrorLoadFileHttp(String status) {
    return '加载文件失败（HTTP $status）';
  }

  @override
  String get prevErrorLoadPreview => '加载预览失败，请重试';

  @override
  String get prevErrorMaxSize => '已达到最大预览大小（20 MB）';

  @override
  String get prevErrorMissingImage => '预览清单未提供图片资源';

  @override
  String get prevErrorMissingText => '预览清单缺少文本资源';

  @override
  String get prevErrorNetwork => '网络连接失败，请检查网络后重试';

  @override
  String get prevErrorNetworkRequestFailed => '网络请求失败';

  @override
  String get prevErrorNoDownloadResource => '当前文件未提供下载资源';

  @override
  String prevErrorNonHttpResource(String url) {
    return '拒绝加载非 http(s) 预览资源：$url';
  }

  @override
  String get prevErrorNotFound => '文件不存在或已被移动';

  @override
  String get prevErrorNothingToDownload => '当前没有可下载的预览内容';

  @override
  String prevErrorParseResourceUrl(String url) {
    return '无法解析预览资源地址：$url';
  }

  @override
  String get prevErrorRangeInvalid => '请求的文件范围无效';

  @override
  String get prevErrorResourceUrlEmpty => '预览资源地址为空';

  @override
  String get prevErrorTicketExpired => '预览票据已过期或无效，请重试';

  @override
  String get prevErrorTicketInvalid => '预览票据已过期或无效';

  @override
  String get prevErrorUnsafeUrl => '预览资源地址不安全，已拒绝加载';

  @override
  String get prevExpandLine => '展开该行';

  @override
  String prevExternalImageNotLoaded(String url) {
    return '外部图片未自动加载：$url';
  }

  @override
  String get prevFilePreview => '文件预览';

  @override
  String prevFileTooLargeLoaded(String size) {
    return '文件过大，已加载 $size';
  }

  @override
  String prevFileTooLargeTruncated(String size) {
    return '文件过大，仅显示前 $size（已截断）';
  }

  @override
  String get prevHighlightOff => '高亮 关';

  @override
  String get prevHighlightOn => '高亮 开';

  @override
  String get prevIgnoredUnsafeLink => '已忽略不安全的链接';

  @override
  String get prevImageDecodeFailed => '图片数据无法解码';

  @override
  String get prevImageLoadFailed => '图片加载失败';

  @override
  String get prevJump => '跳转';

  @override
  String get prevLineNumberHint => '行号';

  @override
  String get prevLoadMore => '加载更多';

  @override
  String prevLoadMoreError(String error) {
    return '后续内容加载失败：$error';
  }

  @override
  String prevLoadedOfTotal(String loaded, String total) {
    return '已加载 $loaded / $total';
  }

  @override
  String prevLoadedSize(String size) {
    return '已加载 $size';
  }

  @override
  String get prevLoadingImage => '正在加载图片…';

  @override
  String get prevLoadingMarkdown => '正在加载 Markdown…';

  @override
  String get prevLoadingPreview => '正在加载预览…';

  @override
  String get prevLoadingSource => '正在加载源码…';

  @override
  String get prevLongLineExpanded => '长行已展开';

  @override
  String get prevLongLineExpandedTruncated => '长行已展开（仅前 50000 字符）';

  @override
  String get prevLongLineTruncated => '此行过长已截断，点击展开';

  @override
  String get prevModeRendered => '渲染';

  @override
  String get prevModeSource => '源码';

  @override
  String get prevNextImage => '下一张';

  @override
  String get prevNoDownloadable => '暂无可下载的资源';

  @override
  String get prevNoFileOpen => '未打开任何文件';

  @override
  String get prevOpenInBrowser => '在浏览器打开';

  @override
  String get prevOpenInOtherApp => '用其他应用打开';

  @override
  String prevOpenLinkExternally(String url) {
    return '将在外部打开链接：$url';
  }

  @override
  String prevPluginMissing(String renderer) {
    return '未安装对应的预览插件（$renderer）';
  }

  @override
  String get prevPreviousImage => '上一张';

  @override
  String get prevReadyInOtherApp => '已准备用其他应用打开';

  @override
  String get prevRefresh => '刷新';

  @override
  String get prevRefreshStatus => '刷新状态';

  @override
  String prevRelativeImageFailed(String path) {
    return '相对图片加载失败：$path';
  }

  @override
  String get prevUnsupportedOnline => '当前版本暂未支持此类文件的在线预览';

  @override
  String get prevUntitledFile => '未命名文件';

  @override
  String get prevWrapOff => '换行 关';

  @override
  String get prevWrapOn => '换行 开';

  @override
  String get projAdd => '添加';

  @override
  String get projAddFolder => '添加文件夹';

  @override
  String get projAddMember => '添加成员';

  @override
  String get projAddMemberUserIdRequired => '请输入用户 ID 或用户名';

  @override
  String projAdditionalFolders(int count) {
    return '+$count 个文件夹';
  }

  @override
  String get projApprove => '同意';

  @override
  String get projArchived => '已归档';

  @override
  String get projAuthRequiredBody => '当前登录已失效或未登录，登录后即可查看项目';

  @override
  String get projAuthRequiredTitle => '需要先登录这台电脑';

  @override
  String get projBackToStart => '回到起始位置';

  @override
  String get projChooseDefaultDir => '请选择默认文件夹';

  @override
  String get projChooseFolder => '选择文件夹';

  @override
  String get projComposeHostPickerTitle => '选择电脑';

  @override
  String projCreateFolderFailed(String error) {
    return '新建文件夹失败：$error';
  }

  @override
  String get projDefaultDirNotice => '修改默认文件夹只影响新会话，已有会话的工作目录保持不变';

  @override
  String get projDefaultDirectory => '默认目录';

  @override
  String get projDefaultFolder => '默认文件夹';

  @override
  String get projDirAlreadyAdded => '该目录已在列表中';

  @override
  String get projDiscardChanges => '放弃更改';

  @override
  String get projEditProject => '编辑项目';

  @override
  String get projEmpty => '还没有项目';

  @override
  String get projErrorDuplicateDir => '存在重复目录';

  @override
  String get projErrorLastOwner => '至少需要保留一位项目所有者';

  @override
  String get projErrorPathForbidden => '目录不在允许范围内';

  @override
  String projErrorRequestFailed(int code) {
    return '请求失败（$code）';
  }

  @override
  String get projFolderEmpty => '此文件夹为空';

  @override
  String get projFolderForbidden => '该文件夹不在可访问范围内';

  @override
  String get projFolderNameDots => '文件夹名称不能包含 ..';

  @override
  String get projFolderNameEmpty => '文件夹名称不能为空';

  @override
  String get projFolderNameHint => '文件夹名称';

  @override
  String get projFolderNameInvalid => '文件夹名称不合法';

  @override
  String get projFolderNameSlash => '文件夹名称不能包含 / 或 \\';

  @override
  String get projFolderNotFound => '文件夹不存在';

  @override
  String get projForbiddenMessage => '当前账号没有查看项目的权限，可联系电脑管理员邀请你加入';

  @override
  String get projGo => '前往';

  @override
  String get projGoLogin => '去登录';

  @override
  String get projGroupForbidden => '没有查看权限';

  @override
  String get projGroupLoadFailed => '加载失败';

  @override
  String get projGroupNeedsLogin => '需要登录';

  @override
  String get projHasDraft => '项目有草稿';

  @override
  String get projHideArchived => '隐藏已归档';

  @override
  String get projInvalidBrowseResponse => '目录浏览响应格式错误';

  @override
  String get projInvalidCreateResponse => '创建项目响应格式错误';

  @override
  String get projInvalidHomeResponse => '宿主目录响应格式错误';

  @override
  String get projInvalidJoinRequestResponse => '加入申请响应格式错误';

  @override
  String get projInvalidPrimaryDirResponse => '更新主目录响应格式错误';

  @override
  String get projInvalidUpdateResponse => '更新项目响应格式错误';

  @override
  String get projJoinRequestsNoPermission => '仅项目所有者可查看加入申请';

  @override
  String get projKeepEditing => '继续编辑';

  @override
  String get projLoadFailedRetry => '加载失败 · 点击重试';

  @override
  String projLoadFailedRetryDetail(String error) {
    return '加载失败 · 点击重试（$error）';
  }

  @override
  String get projLoadFolderFailed => '加载文件夹失败';

  @override
  String get projManualPath => '手动输入路径';

  @override
  String get projManualPathHint => '输入完整路径';

  @override
  String get projMemberAdded => '已添加成员';

  @override
  String get projMembersSaved => '已保存更改';

  @override
  String get projMembersTitle => '成员';

  @override
  String get projMenuClaim => '认领项目';

  @override
  String get projMenuEdit => '编辑';

  @override
  String get projMenuJoinRequests => '加入申请';

  @override
  String get projMenuMembers => '成员';

  @override
  String get projMenuRequestJoin => '申请加入';

  @override
  String get projMenuRestore => '恢复';

  @override
  String get projMenuTooltip => '项目菜单';

  @override
  String get projMenuViewMembers => '查看成员';

  @override
  String get projMenuViewSessions => '查看全部会话';

  @override
  String get projNameHint => '留空则使用文件夹名称';

  @override
  String get projNameLabel => '项目名称（可选）';

  @override
  String get projNewFolder => '新建文件夹';

  @override
  String get projNewProject => '新建项目';

  @override
  String get projNoFolderSelected => '未选择文件夹';

  @override
  String get projNoFolders => '暂无文件夹';

  @override
  String get projNoJoinRequests => '暂无待处理的加入申请';

  @override
  String get projNoMatch => '没有匹配的项目';

  @override
  String get projNoMembers => '暂无项目成员';

  @override
  String get projNoOtherFolders => '暂无其他文件夹';

  @override
  String projOtherFolders(int count) {
    return '其他文件夹（$count）';
  }

  @override
  String projPendingRemove(String name) {
    return '待移除：$name';
  }

  @override
  String get projProcessing => '处理中…';

  @override
  String projProjectMembersTitle(String name) {
    return '$name · 成员';
  }

  @override
  String get projRecheck => '重新检查';

  @override
  String projRefreshFailed(String error) {
    return '刷新失败：$error';
  }

  @override
  String get projReject => '拒绝';

  @override
  String get projReload => '重新加载';

  @override
  String get projRemoveFolder => '移除文件夹';

  @override
  String get projRemoveMember => '移除成员';

  @override
  String get projRequestApproved => '已同意加入申请';

  @override
  String get projRequestRejected => '已拒绝加入申请';

  @override
  String get projRoleAdmin => '管理员';

  @override
  String get projRoleEditor => '可编辑';

  @override
  String get projRoleLabel => '角色';

  @override
  String get projRoleMember => '成员';

  @override
  String get projRoleNone => '未加入';

  @override
  String get projRoleOwner => '所有者';

  @override
  String get projRoleViewer => '只读';

  @override
  String projSaveChanges(int count) {
    return '保存 $count 项更改';
  }

  @override
  String get projSearchHint => '搜索项目名称或文件夹';

  @override
  String get projSelectCurrentFolder => '选择当前文件夹';

  @override
  String projSessionCount(int count) {
    return '$count 个会话';
  }

  @override
  String get projSetDefault => '设默认';

  @override
  String projSnackArchiveFailed(String error) {
    return '归档失败：$error';
  }

  @override
  String get projSnackArchived => '已归档项目';

  @override
  String projSnackClaimFailed(String error) {
    return '认领失败：$error';
  }

  @override
  String get projSnackClaimed => '已认领项目';

  @override
  String projSnackJoinFailed(String error) {
    return '申请失败：$error';
  }

  @override
  String get projSnackJoinRequested => '已提交加入申请';

  @override
  String projSnackRestoreFailed(String error) {
    return '恢复失败：$error';
  }

  @override
  String get projSnackRestored => '已恢复项目';

  @override
  String get projUndo => '撤销';

  @override
  String get projUnsavedBody => '离开后，这些成员更改将不会保留。';

  @override
  String get projUnsavedTitle => '还有未保存的更改';

  @override
  String get projUntitled => '未命名项目';

  @override
  String get projUserIdLabel => '用户 ID / 用户名';

  @override
  String get providerAddAction => '添加供应商';

  @override
  String get providerAddModel => '添加模型';

  @override
  String get providerAddTitle => '添加供应商';

  @override
  String get providerAddedToast => '已添加';

  @override
  String get providerAdminLockTag => '仅管理员';

  @override
  String get providerAdminOnlyHint => '此页面仅对这台电脑的 Gateway 管理员开放';

  @override
  String get providerAdvancedTitle => '模型配置';

  @override
  String get providerApiKeySetPlaceholder => '已设置，输入以更换';

  @override
  String get providerBreadcrumbParent => '模型供应商';

  @override
  String get providerBuiltinTag => '内置';

  @override
  String get providerCapDynamicTools => '动态加载工具';

  @override
  String get providerCapImageIn => '读图能力';

  @override
  String get providerCapVideoIn => '读视频能力';

  @override
  String get providerCapabilitiesLabel => '能力';

  @override
  String get providerCatalogApplyConfirm => '用所选目录替换当前模型列表？';

  @override
  String get providerCatalogCardTitle => 'models.dev 快速补全';

  @override
  String get providerCatalogEmpty => '没有匹配的供应商';

  @override
  String get providerCatalogLoadError => '目录加载失败，请检查网络后重试';

  @override
  String get providerCatalogNeedsUrlTag => '需填 Base URL';

  @override
  String get providerCatalogRejectedTag => '不可导入';

  @override
  String get providerCatalogSearchHint => '搜索供应商或模型';

  @override
  String get providerCatalogSheetTitle => '从 models.dev 选择供应商';

  @override
  String get providerColContext => '上下文';

  @override
  String get providerColDisplayName => '显示名';

  @override
  String get providerColModelId => '模型 ID';

  @override
  String get providerCustomGroup => '自定义供应商';

  @override
  String get providerDefaultModelLabel => '默认模型';

  @override
  String get providerDeleteAction => '删除供应商';

  @override
  String get providerDeleteConfirmAction => '确认删除';

  @override
  String providerDeleteConfirmBody(int count) {
    return '将删除该供应商及其 $count 个模型配置。';
  }

  @override
  String providerDeleteConfirmTitle(String name) {
    return '删除 $name？';
  }

  @override
  String get providerDeleteDefaultWarning => '当前全局默认模型来自此供应商，删除后请重新选择默认模型。';

  @override
  String get providerEditTitle => '编辑供应商';

  @override
  String get providerEffortAdd => '添加思考等级';

  @override
  String get providerEffortsLabel => '思考等级';

  @override
  String get providerEmptyCustom => '暂无自定义供应商';

  @override
  String get providerEmptyCustomHint => '点击「添加供应商」或从 models.dev 快速导入';

  @override
  String get providerErrorAlreadyExists => '同名或同 ID 供应商已存在，请直接编辑或更换 ID';

  @override
  String get providerErrorApiKeyRequired => 'API Key 不能为空';

  @override
  String get providerErrorAuthRequired => '请先登录这台电脑的 Gateway 账户';

  @override
  String get providerErrorBaseUrlInvalid => 'Base URL 格式无效或含环境变量占位符';

  @override
  String get providerErrorBaseUrlRequired => 'Base URL 不能为空';

  @override
  String get providerErrorCatalogUnavailable => 'models.dev 目录暂不可用，请稍后重试';

  @override
  String get providerErrorConflictBody =>
      '在你编辑期间，此供应商已被其他人修改。可载入最新配置重新编辑，或保留当前输入并强制保存。';

  @override
  String get providerErrorConflictOverwrite => '强制覆盖保存';

  @override
  String get providerErrorConflictReload => '载入最新配置';

  @override
  String get providerErrorConflictTitle => '配置已被其他管理员更新';

  @override
  String get providerErrorContextInvalid => '上下文长度需为正整数';

  @override
  String get providerErrorContextRequired => '上下文长度不能为空';

  @override
  String providerErrorGeneric(String msg) {
    return '操作失败：$msg';
  }

  @override
  String get providerErrorIdDuplicate => '该标识 ID 已存在，请换一个';

  @override
  String get providerErrorIdInvalid => 'ID 需以字母或数字开头，只能包含字母、数字、\"-\"、\"_\" 和空格';

  @override
  String get providerErrorIdRequired => '标识 ID 不能为空';

  @override
  String get providerErrorManagedOauth => 'Kimi 订阅为 OAuth 托管，请通过登录或退出管理';

  @override
  String get providerErrorMaxOutputInvalid => '最大输出 Token 需为正整数或留空';

  @override
  String providerErrorModelDuplicate(String model) {
    return '模型 $model 重复';
  }

  @override
  String get providerErrorModelRequired => '模型 ID 不能为空';

  @override
  String get providerErrorNameRequired => '名称不能为空';

  @override
  String get providerErrorNetwork => '网络不稳定，请稍后重试';

  @override
  String get providerErrorNotFound => '供应商不存在或已被其他管理员移除';

  @override
  String get providerFetchModels => '获取模型列表';

  @override
  String get providerFetchModelsAuth => '认证失败，请检查 API Key';

  @override
  String providerFetchModelsDone(int count) {
    return '已更新模型表（新增 $count 个模型）';
  }

  @override
  String get providerFetchModelsEmpty => '该端点未返回任何模型';

  @override
  String providerFetchModelsHttp(int status) {
    return '请求失败（HTTP $status）';
  }

  @override
  String get providerFetchModelsNetwork => '请求失败，请检查网络与 Base URL';

  @override
  String get providerFetchModelsNoNew => '远端模型均已存在，无需更新';

  @override
  String get providerFetchModelsNotFound => '未找到模型列表端点，请检查 Base URL';

  @override
  String get providerFetchModelsParse => '响应格式无法识别';

  @override
  String get providerFetchModelsRequest => '获取模型列表失败';

  @override
  String get providerFetchModelsTimeout => '请求超时，请稍后重试';

  @override
  String get providerFetchModelsTooLarge => '模型列表响应过大';

  @override
  String get providerFetchModelsUnsupported => 'Vertex AI 不支持拉取模型列表';

  @override
  String get providerFieldIdLabel => '标识 ID';

  @override
  String get providerFieldName => '名称';

  @override
  String get providerFieldSource => '来源';

  @override
  String get providerFieldType => 'API 协议';

  @override
  String get providerGlobalDefaultModelLabel => '全局默认模型';

  @override
  String get providerGoGatewayLogin => '登录 Gateway 管理员账户';

  @override
  String get providerImportRegistryTitle => '从 api.json 源导入';

  @override
  String get providerKeyNotSet => '未设置 key';

  @override
  String get providerKimiSubscriptionName => 'Kimi 订阅';

  @override
  String get providerLoginToSeeModels => '登录后可见';

  @override
  String get providerManagedReadonly => '内置供应商，配置为只读';

  @override
  String get providerMaxOutputLabel => '最大输出 Token';

  @override
  String providerModelCount(int count) {
    return '$count 个模型';
  }

  @override
  String get providerModelNameHint => '可选';

  @override
  String get providerModelsLabel => '模型';

  @override
  String get providerOauthTag => 'OAuth';

  @override
  String get providerRefreshModelsDone => '模型已刷新';

  @override
  String providerRefreshModelsFailed(String msg) {
    return '模型刷新失败：$msg';
  }

  @override
  String get providerRegistryApiKeyLabel => '访问密钥（可选）';

  @override
  String get providerRegistryImportAction => '导入';

  @override
  String providerRegistryImportedToast(int count) {
    return '已导入 $count 个供应商';
  }

  @override
  String providerRegistryReadonlyHint(String host) {
    return '来自 $host 的托管源，配置只读';
  }

  @override
  String get providerRegistryUrlLabel => 'api.json 地址';

  @override
  String get providerRemoteUpdatedNotice => '其他管理员更新了此配置，列表已同步最新数据';

  @override
  String get providerRemoveModel => '移除模型';

  @override
  String get providerSaveAction => '保存';

  @override
  String providerSavedDefaultPartialError(String msg) {
    return '供应商已保存，但默认模型更新失败：$msg';
  }

  @override
  String get providerSavedToast => '已保存';

  @override
  String get providerSourceCatalog => '从 models.dev 添加';

  @override
  String get providerSourceManual => '手动添加';

  @override
  String get providerSourceOtherGroup => '其他方式';

  @override
  String get providerSourcePresetGroup => '预设供应商';

  @override
  String get providerSourceRegistry => 'api.json 源';

  @override
  String get providerStatusConnected => '已连接';

  @override
  String get providerStatusError => '错误';

  @override
  String get providerStatusUnconfigured => '未配置';

  @override
  String get providersManageEntry => '模型供应商';

  @override
  String get providersOverviewTitle => '模型供应商';

  @override
  String get queueDismissTooltip => '关闭提示';

  @override
  String get queueEmptySubtitle => '当前没有排队中的消息';

  @override
  String get queueEmptyText => '（无文本内容）';

  @override
  String get queueEmptyTitle => '队列为空';

  @override
  String get queueErrorNoCommandPort => '未配置命令端口，无法调整队列顺序';

  @override
  String get queueErrorReloadFailed => '刷新队列失败，请稍后重试';

  @override
  String get queueErrorReorderFailed => '队列排序失败，请检查网络后重试';

  @override
  String queueErrorReorderFailedWithReason(String message) {
    return '队列排序失败：$message';
  }

  @override
  String get queueErrorReorderNotApplied => '队列顺序调整未生效';

  @override
  String queueErrorReorderNotAppliedWithReason(String reason) {
    return '队列顺序调整未生效（$reason）';
  }

  @override
  String get queueErrorSteerFailed => '插队失败，请稍后重试';

  @override
  String get queueErrorSteerUnavailable => '当前无法插队';

  @override
  String get queueErrorWithdrawFailed => '撤回失败，请重试';

  @override
  String queueErrorWithdrawSomeFailed(int count) {
    return '有 $count 条消息撤回失败，请重试';
  }

  @override
  String queueErrorWithdrawSomeFailedOne(int count) {
    return '有 $count 条消息撤回失败，请重试';
  }

  @override
  String get queueMoveDown => '下移';

  @override
  String get queueMoveToBottom => '移到队尾';

  @override
  String get queueMoveToTop => '移到队首';

  @override
  String get queueMoveUp => '上移';

  @override
  String get queueNoticeAlreadyStartedOrEnded => '该消息已开始或已结束';

  @override
  String get queueNoticeReorderMerged => '已合并队列中的新消息并调整顺序';

  @override
  String get queueNoticeReorderPromptGone => '部分消息已开始执行或已不在队列中，已为你刷新顺序';

  @override
  String get queueNoticeReorderStaleRev => '队列已被其他成员更新，已为你刷新最新顺序';

  @override
  String get queueNoticeWithdrawn => '已撤回该排队消息';

  @override
  String get queueNoticeWithdrawnAll => '已撤回全部排队消息';

  @override
  String get queueRefresh => '刷新队列';

  @override
  String queueStaleTooltip(int minutes) {
    return '已排队超过 $minutes 分钟';
  }

  @override
  String get queueSteer => '插队';

  @override
  String get queueSteerChecking => '插队评估中…';

  @override
  String get queueSteerRefused => '插队未通过 · 已回退排队';

  @override
  String get queueSteering => '插队中…';

  @override
  String queueTitle(int count) {
    return '消息队列（$count）';
  }

  @override
  String queueWaitHours(int hours) {
    return '$hours 小时';
  }

  @override
  String queueWaitHoursMinutes(int hours, int minutes) {
    return '$hours 小时 $minutes 分钟';
  }

  @override
  String queueWaitMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String get queueWaitUnderMinute => '不到 1 分钟';

  @override
  String queueWaiting(String duration) {
    return '等待 $duration';
  }

  @override
  String get queueWithdraw => '撤回';

  @override
  String get queueWithdrawAll => '撤回全部';

  @override
  String queueWithdrawAllBody(int count) {
    return '将依次撤回队列中的 $count 条消息，当前正在执行的轮次不会停止。';
  }

  @override
  String get queueWithdrawAllConfirm => '确认撤回';

  @override
  String get queueWithdrawAllTitle => '撤回全部排队消息？';

  @override
  String get queueWithdrawBody => '撤回后这条消息不会进入执行，你可以重新编辑或发送。';

  @override
  String get queueWithdrawTitle => '撤回这条排队消息？';

  @override
  String routeActionFailed(String error) {
    return '操作失败：$error';
  }

  @override
  String get routeAddHostFirst => '请先添加电脑';

  @override
  String get routeCreateSideChatFailed => '创建侧聊失败，请稍后再试';

  @override
  String routeCreateSideChatFailedWithError(String error) {
    return '创建侧聊失败：$error';
  }

  @override
  String get routeDefaultHostName => '我的电脑';

  @override
  String routeDeleteFailed(String error) {
    return '删除失败：$error';
  }

  @override
  String get routeDeleteSessionBody => '删除后无法恢复。';

  @override
  String get routeDeleteSessionTitle => '删除会话？';

  @override
  String routeForkFailed(String error) {
    return '分叉失败：$error';
  }

  @override
  String get routeForkStarted => '已开始分叉，请稍候查看新会话';

  @override
  String get routeForkSubmitted => '分叉任务已提交';

  @override
  String routeGoalActionFailed(String error) {
    return '目标操作失败：$error';
  }

  @override
  String get routeGoalEmpty => '请先写下目标内容';

  @override
  String get routeHostNoAddress => '这台电脑还没有连接地址';

  @override
  String get routeInvalidLink => '链接无效或已损坏';

  @override
  String get routeLoadFailedRetry => '加载失败，请稍后重试';

  @override
  String get routeLocalAdminTitle => '本机管理';

  @override
  String get routeMainConversationTitle => '对话';

  @override
  String get routeMissingDraftId => '缺少草稿标识，无法创建会话';

  @override
  String get routeMissingDraftInfo => '缺少草稿信息，请返回重试';

  @override
  String get routeNetworkUnstable => '网络不稳定，请稍后重试';

  @override
  String get routeNewSessionTitle => '新会话';

  @override
  String get routeNothingToUndo => '当前没有可撤销的对话';

  @override
  String get routeOpenPreview => '打开预览';

  @override
  String get routePageClosed => '页面已关闭';

  @override
  String routePermissionModeFailed(String error) {
    return '切换权限模式失败：$error';
  }

  @override
  String get routePinned => '已置顶';

  @override
  String get routePreviewPathHint => '输入文件路径，例如 src/main.dart';

  @override
  String routeRenameFailed(String error) {
    return '重命名失败：$error';
  }

  @override
  String get routeRenameSessionTitle => '重命名会话';

  @override
  String get routeRenamed => '已重命名';

  @override
  String get routeRequestFailed => '请求失败';

  @override
  String get routeRequestFailedRetry => '请求失败，请稍后重试';

  @override
  String routeRequestFailedWithCode(int code) {
    return '请求失败（$code）';
  }

  @override
  String get routeSelfName => '我';

  @override
  String get routeSendFirstBeforeCreate => '请先发送一条消息创建会话';

  @override
  String get routeSendFirstMessage => '请先发送第一条消息创建会话';

  @override
  String get routeSessionArchived => '已归档会话';

  @override
  String get routeSessionDeleted => '已删除会话';

  @override
  String get routeSessionNameHint => '会话名称';

  @override
  String get routeSessionRestored => '已恢复会话';

  @override
  String get routeSessionTitle => '会话';

  @override
  String routeSideChatTitle(int count) {
    return '侧聊 $count';
  }

  @override
  String get routeToolMembers => '权限成员';

  @override
  String get routeToolPreview => '预览文件';

  @override
  String get routeToolQueue => '消息队列';

  @override
  String get routeToolSubtasks => '子任务';

  @override
  String routeUndoFailed(String error) {
    return '撤销失败：$error';
  }

  @override
  String get routeUnknownHostLink => '该链接指向的电脑尚未添加';

  @override
  String get routeUnpinned => '已取消置顶';

  @override
  String get routeUnsupportedCommand => '暂不支持该命令';

  @override
  String routeUpdateModelFailed(String error) {
    return '更新模型失败：$error';
  }

  @override
  String get scopeDefaultValue => '使用默认配置';

  @override
  String get scopeFollowParent => '跟随上级';

  @override
  String get scopeHasCustom => '本级已自定义';

  @override
  String scopeInheritedFrom(String source) {
    return '继承自：$source';
  }

  @override
  String get scopeLabelGlobal => '全局';

  @override
  String get scopeLabelHost => '电脑';

  @override
  String get scopeLabelProject => '项目';

  @override
  String get scopeLabelSession => '对话';

  @override
  String get sessAclAdd => '添加';

  @override
  String get sessAclAddMember => '添加成员';

  @override
  String get sessAclCannotAddMember => '无法添加该成员';

  @override
  String get sessAclDirty => '有未保存更改';

  @override
  String get sessAclDiscard => '放弃更改';

  @override
  String get sessAclErrorTitle => '暂时无法读取权限设置';

  @override
  String get sessAclInheritedHint => '当前继承项目权限，成员由所属项目决定';

  @override
  String get sessAclInheritedSubtitle => '继承所属项目成员与角色';

  @override
  String get sessAclInheritedTitle => '跟随项目权限';

  @override
  String get sessAclInvalidResponse => '会话权限响应格式异常';

  @override
  String get sessAclLoadForbidden => '没有权限查看会话权限（需要会话所有者或项目所有者权限）';

  @override
  String get sessAclLoadingHint => '正在加载会话权限…';

  @override
  String get sessAclLocked => '会话权限当前被其他操作占用，请稍后重试';

  @override
  String sessAclLockedBy(String holder) {
    return '会话权限当前被 $holder 占用，请稍后重试';
  }

  @override
  String get sessAclMemberExists => '该成员已在列表中';

  @override
  String get sessAclMembersEmpty => '还没有指定成员，仅添加的成员与管理员可访问此会话';

  @override
  String get sessAclMembersHeading => '会话成员';

  @override
  String get sessAclMembersSubtitle => '仅添加的成员与管理员可访问此会话';

  @override
  String get sessAclMembersTitle => '指定成员可见';

  @override
  String get sessAclOwner => '会话所有者';

  @override
  String get sessAclReadOnlyHint => '仅会话所有者或项目管理员可修改会话权限';

  @override
  String get sessAclRemoveMember => '移除成员';

  @override
  String sessAclRequestFailed(int code) {
    return '请求失败（$code）';
  }

  @override
  String get sessAclRequestFailedPlain => '请求失败';

  @override
  String get sessAclRoleEditor => '编辑者（可发消息）';

  @override
  String get sessAclRoleEditorShort => '编辑者';

  @override
  String get sessAclRoleViewer => '查看者（只读）';

  @override
  String get sessAclRoleViewerShort => '查看者';

  @override
  String get sessAclSave => '保存权限';

  @override
  String get sessAclSaveForbidden => '没有权限修改会话权限（需要会话所有者或项目所有者权限）';

  @override
  String get sessAclSaved => '权限已保存';

  @override
  String get sessAclSaving => '保存中...';

  @override
  String get sessAclSearchHint => '搜索用户名或输入用户 ID';

  @override
  String get sessAclSearching => '搜索中…';

  @override
  String get sessAclStalePayload => '请求内容已变化，请重新保存';

  @override
  String get sessAclTitle => '会话权限';

  @override
  String get sessAclUserIdHint => '输入用户 ID';

  @override
  String get sessAclUserIdRequired => '请输入用户 ID';

  @override
  String get sessAclVisibilityTitle => '访问方式';

  @override
  String sessArchiveFailed(String error) {
    return '归档失败：$error';
  }

  @override
  String get sessArchived => '已归档';

  @override
  String get sessCloseSearch => '关闭搜索';

  @override
  String sessDeleteFailed(String error) {
    return '删除失败：$error';
  }

  @override
  String sessDeleteMessage(String title) {
    return '删除后将移除会话记录（磁盘文件不会被自动删除），确认删除会话 $title？';
  }

  @override
  String get sessDeleteTitle => '删除会话？';

  @override
  String get sessDeleted => '已删除会话';

  @override
  String get sessEmpty => '还没有会话，点击右上角新建对话';

  @override
  String sessErrorRequestFailed(int code) {
    return '请求失败（$code）';
  }

  @override
  String get sessFilterAll => '全部';

  @override
  String get sessFilterDraft => '草稿';

  @override
  String get sessFilterRunning => '运行中';

  @override
  String get sessForkAfterSubtitle => '保留到所选轮结束为止的完整历史（含该轮回复），输入框为空。';

  @override
  String get sessForkAfterTitle => '保留到此轮结束（继续干别的）';

  @override
  String get sessForkCloneOnlyHint => '当前入口仅支持克隆会话；如需按轮次分叉，请在会话内选择具体轮次分叉。';

  @override
  String get sessForkCloneSubtitle => '完整复制当前进度；进行中的步骤标记为已停止，不会重跑。';

  @override
  String get sessForkCloneTitle => '克隆当前进度为新会话';

  @override
  String get sessForkConfirm => '确认分叉';

  @override
  String get sessForkEditSubtitle => '移除该轮旧问答，并把原问题填回新会话输入框供修改。';

  @override
  String get sessForkEditTitle => '修改这条问题重新问（推荐）';

  @override
  String sessForkFailed(String error) {
    return '分叉失败：$error';
  }

  @override
  String get sessForkNeedTurn => '请在会话内选择具体轮次分叉';

  @override
  String get sessForkTitleField => '新会话标题（可选）';

  @override
  String get sessLoadFailedRetry => '加载失败 · 点击重试';

  @override
  String get sessLoadMore => '加载更多';

  @override
  String get sessNewSession => '新建会话';

  @override
  String get sessNoMatch => '没有匹配的会话';

  @override
  String get sessOptionsUnpin => '取消置顶';

  @override
  String get sessPageTitle => '会话';

  @override
  String sessPinFailed(String error) {
    return '置顶失败：$error';
  }

  @override
  String sessRefreshFailed(String error) {
    return '刷新失败：$error';
  }

  @override
  String sessRenameFailed(String error) {
    return '重命名失败：$error';
  }

  @override
  String get sessRenameHint => '输入会话标题';

  @override
  String sessRestoreFailed(String error) {
    return '恢复失败：$error';
  }

  @override
  String get sessRestored => '已恢复';

  @override
  String get sessRowDraftPrefix => '[草稿]';

  @override
  String get sessRowOptionsTooltip => '选项';

  @override
  String get sessRowOtherMember => '其他成员';

  @override
  String get sessRowRestore => '恢复';

  @override
  String sessRowTypingDrafting(String name) {
    return '$name 正在起草…';
  }

  @override
  String get sessSearchHint => '搜索会话标题或草稿';

  @override
  String get sessSearchSessions => '搜索会话';

  @override
  String get sessSideChatTag => '侧聊';

  @override
  String get sessUndo => '撤销';

  @override
  String get sessUntitledSession => '未命名会话';

  @override
  String get sessionChangesBinary => '二进制';

  @override
  String get sessionChangesCollapse => '收起';

  @override
  String sessionChangesExpandAll(int count) {
    return '展开全部 $count 个';
  }

  @override
  String sessionChangesFileCount(int count) {
    return '$count 个文件';
  }

  @override
  String get sessionChangesNoContent => '该阶段无文件内容';

  @override
  String get sessionChangesOversize => '过大';

  @override
  String get sessionChangesStatusAdded => '新增';

  @override
  String get sessionChangesStatusDeleted => '删除';

  @override
  String get sessionChangesStatusModified => '修改';

  @override
  String get sessionChangesTitle => '文件变动';

  @override
  String get sessionConfigConflictNotice => '这项设置正在被其他成员修改，请稍后重试';

  @override
  String get sessionConfigMergedNotice => '其他成员刚更新了这项设置，已按你的最新选择生效';

  @override
  String get sessionDiffAfter => '修改后';

  @override
  String get sessionDiffBefore => '修改前';

  @override
  String get sessionDiffBinaryNotice => '二进制文件暂不支持文本差异';

  @override
  String get sessionDiffLoadFailed => '版本内容加载失败';

  @override
  String get sessionDiffLoading => '加载版本内容…';

  @override
  String get sessionDiffOversizeNotice => '文件较大暂不展示内容差异';

  @override
  String get sessionDiffTitle => '差异';

  @override
  String sessionDiffTruncated(int count) {
    return '… 内容较长，仅展示前 $count 行差异';
  }

  @override
  String get sessionDiffViewCurrent => '查看当前文件';

  @override
  String get sessionLoadAuthExpired => '登录状态已失效，请重新登录后查看';

  @override
  String get sessionLoadLoginAction => '去登录';

  @override
  String get sessionLoadTimeout => '会话内容加载超时，请检查网络后重试';

  @override
  String get sessionLockBannerNoHolder => '正被其他客户端占用，暂时无法发送';

  @override
  String sessionLockBannerWithHolder(String holder) {
    return '正被$holder占用，只能查看';
  }

  @override
  String get sessionLockHolderOther => '其他客户端';

  @override
  String get sessionLockHolderTerminal => '电脑终端';

  @override
  String get sessionLockSendBlocked => '会话正被其他客户端占用，请先接管后再试';

  @override
  String get sessionLockStrongerBody => '继续接管会打断对方正在进行的操作，请选择方式';

  @override
  String get sessionLockStrongerDismiss => '先不接管';

  @override
  String get sessionLockStrongerTitle => '对方仍在操作';

  @override
  String get sessionLockTakenOver => '已接管会话';

  @override
  String get sessionLockTakeoverAction => '接管';

  @override
  String get sessionLockTakeoverCancelMode => '取消对方当前操作并接管';

  @override
  String get sessionLockTakeoverDeclined => '对方暂未完成让出，可选择其他接管方式';

  @override
  String get sessionLockTakeoverFailed => '接管失败，请稍后重试';

  @override
  String get sessionLockTakeoverKillBackgroundMode => '停止后台任务并接管';

  @override
  String get sessionLockTakeoverTimeout => '对方响应超时，可稍后重试';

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
  String get settingsClearConfirmAction => '清理';

  @override
  String get settingsClearConfirmBody => '清理后下次会自动重新加载，草稿与未发送消息不受影响。';

  @override
  String get settingsClearConfirmTitle => '清理临时缓存？';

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
  String get settingsManageThisComputer => '管理这台电脑';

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
  String get settingsReconnectFailed => '重连失败，请稍后重试';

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

  @override
  String get shellDetailEmpty => '在左侧选择一个会话';

  @override
  String get shellLoggedOutDraftsKept => '已退出登录，本地草稿已保留';

  @override
  String get shellProjectsAddHost => '去添加';

  @override
  String get shellProjectsCollabHint => '协同模式可管理团队项目';

  @override
  String get shellProjectsNoHost => '先在「电脑」里添加一台电脑';

  @override
  String get shellProjectsSwitch => '去切换';

  @override
  String get swarmCloseSideChatBody => '关闭侧聊将结束该侧聊会话（历史记录保留在会话记录中）';

  @override
  String get swarmCloseSideChatTitle => '关闭侧聊？';

  @override
  String get swarmDetailTitle => '子 agent 详情';

  @override
  String get swarmDetails => '详情';

  @override
  String swarmDurationChip(String duration) {
    return '耗时 $duration';
  }

  @override
  String get swarmEmptySubtitle => '开启 Swarm 模式后，子任务将在这里显示';

  @override
  String get swarmEmptyTitle => '当前暂无子 agent 任务';

  @override
  String swarmEndedChip(String time) {
    return '结束 $time';
  }

  @override
  String swarmErrorBackgroundCode(int code) {
    return '后台运行请求失败（code $code）';
  }

  @override
  String get swarmErrorBackgroundFailed => '后台运行请求失败，请稍后重试';

  @override
  String swarmErrorBackgroundMessage(String message) {
    return '后台运行请求失败：$message';
  }

  @override
  String get swarmErrorStopFailed => '停止子 agent 失败，请稍后重试';

  @override
  String get swarmKindSubagent => '子 Agent';

  @override
  String get swarmMainChat => '主对话';

  @override
  String get swarmModeLabel => 'Swarm 模式';

  @override
  String get swarmNoOutput => '暂无输出';

  @override
  String get swarmNoticeStopFailedFallback => '停止请求失败，正在尝试兜底取消…';

  @override
  String get swarmNoticeStopUnconfirmed => '停止请求未确认，正在尝试兜底取消…';

  @override
  String get swarmOutcomeCompleted => '已完成';

  @override
  String get swarmOutcomeEnded => '已结束';

  @override
  String get swarmOutcomeFailed => '失败';

  @override
  String get swarmOutcomeKilled => '已终止';

  @override
  String get swarmOutcomeLost => '已丢失';

  @override
  String get swarmOutcomeTimedOut => '已超时';

  @override
  String swarmPhaseChip(String phase) {
    return '阶段：$phase';
  }

  @override
  String get swarmPhaseSuspended => '已挂起';

  @override
  String get swarmPhaseWorking => '工作中';

  @override
  String swarmReadOffset(int offset) {
    return '已读偏移 $offset 字节';
  }

  @override
  String swarmResultSummaryTitle(String outcome) {
    return '结果摘要（$outcome）';
  }

  @override
  String get swarmRoleAssistant => '助手';

  @override
  String get swarmRoleUser => '用户';

  @override
  String get swarmRunInBackground => '后台运行';

  @override
  String get swarmSideChat => '侧聊';

  @override
  String swarmStartedChip(String time) {
    return '开始 $time';
  }

  @override
  String get swarmStatusRunning => '运行中';

  @override
  String get swarmStatusSuspended => '挂起中';

  @override
  String get swarmStop => '停止';

  @override
  String get swarmStopDialogBody =>
      '确认停止该子 agent？将尝试优雅停止，若 3 秒内未响应将取消该子 agent 的后续任务。';

  @override
  String get swarmStopDialogConfirm => '确认停止';

  @override
  String get swarmStopDialogTitle => '停止子 agent？';

  @override
  String swarmStopDialogTitleWithName(String title) {
    return '停止子 agent「$title」？';
  }

  @override
  String get swarmStopSubagent => '停止子 agent';

  @override
  String get swarmStopping => '正在停止…';

  @override
  String get swarmStoppingShort => '停止中…';

  @override
  String swarmSubagentIdChip(String id) {
    return '子 agent $id';
  }

  @override
  String swarmSummary(int running, int total) {
    return '共 $total 个子 agent · 运行中 $running';
  }

  @override
  String get swarmTabInfo => '任务信息';

  @override
  String get swarmTabOutput => '输出日志';

  @override
  String get swarmTabTurns => '对话轮次';

  @override
  String get swarmTaskMissing => '任务不存在或尚未加载';

  @override
  String get swarmTurnEmpty => '（空轮次）';

  @override
  String swarmTurnHeader(String status, int turn) {
    return '第 $turn 轮$status';
  }

  @override
  String get swarmTurnsEmpty => '暂无对话记录';

  @override
  String get swarmTurnsLoading => '加载对话记录…';

  @override
  String get swarmWatchFailed => '订阅任务输出失败';

  @override
  String get swarmWatchTaskMissing => '任务不存在或已结束';

  @override
  String get todoAllDoneCompact => '已完成全部任务';

  @override
  String get todoStatusActive => '进行中';

  @override
  String get todoStatusDone => '已完成';

  @override
  String get todoStatusPending => '待开始';

  @override
  String get towerModeLabel => 'Tower 模式';

  @override
  String get workspaceAttachmentsAction => '图片与附件';

  @override
  String get workspaceCommandAction => '快捷命令';

  @override
  String get workspaceMembersAcl => '成员与权限';

  @override
  String get workspaceMentionAction => '提及文件';

  @override
  String get workspaceSideChatAction => '新建侧聊';
}
