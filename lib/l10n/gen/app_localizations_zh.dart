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
  String get chatContextBreakdown => '上下文构成';

  @override
  String get chatContextCompactAction => '压缩上下文（Compact）';

  @override
  String get chatContextCompacting => '正在压缩上下文';

  @override
  String get chatContextCompactingShort => '压缩中…';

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
  String get chatContextUsageTitle => '上下文占用';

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
  String chatHistoryLoadFailed(String error) {
    return '加载历史失败：$error';
  }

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
  String get chatOffline => '当前离线，请检查网络连接';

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
}
