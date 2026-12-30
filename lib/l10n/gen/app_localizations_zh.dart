// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Kimi';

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
  String get compAttachCamera => '拍照';

  @override
  String get compAttachFile => '文件';

  @override
  String get compAttachGallery => '相册图片';

  @override
  String get compAttachmentPendingHint => '附件正在上传，请稍候';

  @override
  String get compBuiltinCommandsTitle => '内置命令';

  @override
  String get compCmdCompactArgHint => '可选的压缩指令';

  @override
  String get compCmdCompactDesc => '压缩当前会话上下文';

  @override
  String get compCmdForkDesc => '分叉当前会话';

  @override
  String get compCmdGoalArgHint => '目标描述';

  @override
  String get compCmdGoalDesc => '设置会话目标';

  @override
  String get compCmdPlanDesc => '切换 Plan 模式';

  @override
  String get compCmdReloadDesc => '重新加载会话';

  @override
  String get compCmdSwarmDesc => '切换 Swarm 模式';

  @override
  String get compCmdUndoDesc => '撤销最近一轮对话';

  @override
  String get compCommandSearchHint => '输入命令或搜索技能';

  @override
  String get compCommandTooltip => '命令';

  @override
  String get compConfirm => '确定';

  @override
  String get compDraftAutosaved => '草稿已自动保存';

  @override
  String get compEditingStatus => '正在编辑…';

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
}
