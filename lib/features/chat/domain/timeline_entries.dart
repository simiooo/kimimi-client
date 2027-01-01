/// Layer 3 UI 时间线条目模型（§20.2(A) 纯呈现投影：不进模型上下文）。
///
/// 由 `timeline_projection.dart` 统一导出，调用方无需直接依赖本文件。
library;

/// Layer 3 UI 时间线条目（§20.2(A) 纯呈现投影：不进模型上下文）。
sealed class UiTimelineEntry {
  const UiTimelineEntry();

  /// 稳定 key，供 Flutter `ValueKey` 使用，避免流式更新时滚动跳动。
  String get key;
}

/// 普通用户/助手文本气泡。
class TurnMessageEntry extends UiTimelineEntry {
  const TurnMessageEntry({
    required this.key,
    required this.turnId,
    required this.itemId,
    required this.role,
    required this.text,
    required this.isStreaming,
    this.placement = 'opener',
    this.promptIds = const <String>[],
    this.originKind = 'user',
    this.skills = const <Map<String, dynamic>>[],
    this.attachments = const <Map<String, dynamic>>[],
  });

  @override
  final String key;
  final String turnId;
  final String itemId;

  /// `user` | `assistant`。
  final String role;
  final String text;
  final bool isStreaming;

  /// 用户消息：`opener` | `steer`。
  final String placement;
  final List<String> promptIds;
  final String originKind;
  final List<Map<String, dynamic>> skills;
  final List<Map<String, dynamic>> attachments;

  bool get isSteer => placement == 'steer';
  bool get isUser => role == 'user';
}

/// 思考块折叠卡（key: `thinking:<item_id>`，默认不展开）。
class ThinkingFoldEntry extends UiTimelineEntry {
  const ThinkingFoldEntry({
    required this.key,
    required this.turnId,
    required this.itemId,
    required this.text,
    required this.summaryLine,
    required this.isStreaming,
    required this.expanded,
    this.durationMs,
    this.startedAt,
  });

  @override
  final String key;
  final String turnId;
  final String itemId;
  final String text;
  final String summaryLine;
  final bool isStreaming;
  final bool expanded;
  final int? durationMs;
  final String? startedAt;
}

/// 单个工具折叠卡（key: `tool:<item_id>`，默认不展开单行）。
class ToolFoldEntry extends UiTimelineEntry {
  const ToolFoldEntry({
    required this.key,
    required this.turnId,
    required this.itemId,
    required this.toolName,
    required this.normalizedToolName,
    required this.summary,
    required this.stage,
    required this.isRunning,
    required this.isAwaitingApproval,
    required this.isError,
    required this.expanded,
    this.durationMs,
    this.durationLabel,
    this.input,
    this.inputText = '',
    this.display,
    this.fields,
    this.output = '',
    this.error,
    this.note,
    this.taskId,
    this.interactionId,
    this.agentRefs = const <Map<String, dynamic>>[],
    this.media = const <Map<String, dynamic>>[],
    this.startedAt,
    this.endedAt,
  });

  @override
  final String key;
  final String turnId;
  final String itemId;
  final String toolName;

  /// 归一化工具名（小写去下划线/连字符，对齐官方 `normalizeToolName`）。
  final String normalizedToolName;

  /// 折叠行一行摘要。
  final String summary;
  final String? stage;
  final bool isRunning;
  final bool isAwaitingApproval;
  final bool isError;
  final bool expanded;
  final int? durationMs;
  final String? durationLabel;

  /// 完整详情（展开时渲染；引用不可变模型字段，不额外拷贝）。
  final Object? input;
  final String inputText;
  final Object? display;
  final Map<String, dynamic>? fields;
  final String output;
  final String? error;
  final String? note;
  final String? taskId;
  final String? interactionId;
  final List<Map<String, dynamic>> agentRefs;
  final List<Map<String, dynamic>> media;
  final String? startedAt;
  final String? endedAt;

  String get callId => itemId;
}

/// 连续工具调用聚合行（key: `activity:<first_item_id>`）。
///
/// 标题对齐官方截图：英文 `Ran 1 command` / `Ran 3 commands`，中文
/// `执行了 1 条命令` / `执行了 3 条命令`；运行中显示当前活动摘要。
class ActivityRunGroupEntry extends UiTimelineEntry {
  const ActivityRunGroupEntry({
    required this.key,
    required this.turnId,
    required this.tools,
    required this.title,
    required this.isRunning,
    required this.expanded,
    this.durationMs,
    this.durationLabel,
    this.activeSummary,
  });

  @override
  final String key;
  final String turnId;
  final List<ToolFoldEntry> tools;
  final String title;
  final bool isRunning;
  final bool expanded;
  final int? durationMs;
  final String? durationLabel;

  /// 运行中组的当前活动摘要（来自 running 工具折叠行）。
  final String? activeSummary;

  int get toolCount => tools.length;

  /// `durationLabel` 的别名（对齐 UI 工单字段命名）。
  String? get subtitle => durationLabel;
}

/// 上下文压缩分割线 + 折叠摘要卡（key: `compaction:<item_id>`）。
class CompactionDividerEntry extends UiTimelineEntry {
  const CompactionDividerEntry({
    required this.key,
    required this.turnId,
    required this.itemId,
    required this.summary,
    required this.expanded,
    this.tokensBefore,
    this.tokensAfter,
    this.trigger,
    this.compactedCount,
    this.instruction,
    this.error,
  });

  @override
  final String key;
  final String turnId;
  final String itemId;
  final String summary;
  final bool expanded;
  final int? tokensBefore;
  final int? tokensAfter;
  final String? trigger;
  final int? compactedCount;
  final String? instruction;
  final Map<String, dynamic>? error;
}

/// 轻量系统提示行（`recovery_feedback` 自愈反馈卡 / notification / Gateway notice）。
class SystemNoticeEntry extends UiTimelineEntry {
  const SystemNoticeEntry({
    required this.key,
    required this.kind,
    required this.title,
    required this.summaryLine,
    required this.body,
    required this.severity,
    required this.expanded,
    this.turnId,
    this.sourceItemId,
    this.noticeId,
    this.recoveryAttempt,
  });

  @override
  final String key;

  /// `recovery_feedback` | `notification` | `gateway_notice` | `system`。
  final String kind;
  final String title;
  final String summaryLine;
  final String body;

  /// `info` | `warning` | `error`。
  final String severity;
  final bool expanded;
  final String? turnId;
  final String? sourceItemId;
  final String? noticeId;

  /// 自愈反馈序号（标题「运行时自愈反馈 · 第 N 次」）。
  final int? recoveryAttempt;
}

/// 乐观气泡阶段。
enum OptimisticBubblePhase {
  sending,
  queued,
  dispatching,
  submitted,
  steer,
  failed,
  withdrawn,
  stopped,
  expiredToDraft,
  lateDelivered,
}

/// 乐观发送/排队气泡（key: `optimistic:<prompt_id>`）。
class OptimisticBubbleEntry extends UiTimelineEntry {
  const OptimisticBubbleEntry({
    required this.key,
    required this.promptId,
    required this.text,
    required this.phase,
    required this.retryAttempt,
    required this.maxAttempts,
    required this.canSteer,
    required this.canWithdraw,
    required this.canRetry,
    this.attachmentsPreview = const <Map<String, dynamic>>[],
    this.queuePosition,
    this.errorMessage,
    this.errorCode,
    this.lateDelivered = false,
  });

  @override
  final String key;
  final String promptId;
  final String text;
  final List<Map<String, dynamic>> attachmentsPreview;
  final OptimisticBubblePhase phase;
  final int? queuePosition;
  final int retryAttempt;
  final int maxAttempts;
  final String? errorMessage;
  final int? errorCode;

  /// 排队卡片操作数据（插队 / 撤回）。
  final bool canSteer;
  final bool canWithdraw;
  final bool canRetry;
  final bool lateDelivered;

  /// 重试进度文案（如 `Attempt 2/5`）；`maxAttempts <= 1` 时返回 null。
  String? get retryProgressLabel =>
      maxAttempts > 1 ? 'Attempt $retryAttempt/$maxAttempts' : null;

  bool get isTerminal =>
      phase == OptimisticBubblePhase.failed ||
      phase == OptimisticBubblePhase.withdrawn ||
      phase == OptimisticBubblePhase.stopped ||
      phase == OptimisticBubblePhase.expiredToDraft ||
      phase == OptimisticBubblePhase.submitted ||
      phase == OptimisticBubblePhase.steer ||
      phase == OptimisticBubblePhase.lateDelivered;
}

/// 未被乐观气泡/正式 turn 跟踪的上游排队项轻量卡（key: `queue:<prompt_id>`）。
class QueueInlineEntry extends UiTimelineEntry {
  const QueueInlineEntry({
    required this.key,
    required this.promptId,
    required this.textPreview,
    required this.queuePosition,
    required this.canSteer,
    required this.canWithdraw,
    this.steer,
    this.skills = const <Map<String, dynamic>>[],
  });

  @override
  final String key;
  final String promptId;
  final String textPreview;
  final int queuePosition;

  /// `checking` | `refused` | null。
  final String? steer;
  final List<Map<String, dynamic>> skills;
  final bool canSteer;
  final bool canWithdraw;
}
