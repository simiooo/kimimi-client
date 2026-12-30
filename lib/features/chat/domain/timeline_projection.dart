import 'dart:convert';

import '../../../l10n/l10n.dart';

import 'conversation_state.dart';
import 'item_model.dart';
import 'json_read.dart';
import 'optimistic_model.dart';
import 'turn_model.dart';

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

/// 耗时格式化：`<1s` / `14s` / `2m 5s`（秒向下取整，分钟/小时按余数）。
String? formatDurationLabel(int? durationMs) {
  if (durationMs == null) return null;
  if (durationMs < 1000) return '<1s';
  final seconds = durationMs ~/ 1000;
  if (seconds < 60) return '${seconds}s';
  final minutes = seconds ~/ 60;
  final secs = seconds % 60;
  if (minutes < 60) return secs == 0 ? '${minutes}m' : '${minutes}m ${secs}s';
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  return mins == 0 ? '${hours}h' : '${hours}h ${mins}m';
}

/// Layer 3 纯函数投影：把 [ConversationState] 的 turns/items、乐观消息、队列与
/// continue notice 投影为 `ListView` 可直接消费的不可变条目列表。
///
/// 折叠默认策略：所有折叠块（思考/工具/工具聚合组/压缩卡/系统提示）默认
/// `expanded = false`，仅当 `state.ui.expandedIds` 包含对应 key 时展开。
/// `locale` 支持 `'en'`（默认，对齐官方截图）与 `'zh'`。
/// `activityRunFolding` 默认 `true`（官方默认开启工具调用汇总）。
List<UiTimelineEntry> projectTimeline(
  ConversationState state, {
  String locale = 'en',
  bool activityRunFolding = true,
}) {
  final turns = _sortedTurns(state.turns);
  final l10n = L10n.forCode(locale);
  final turnEntries = <UiTimelineEntry>[];
  var recoveryCounter = 0;

  for (final turn in turns) {
    final pendingTools = <ToolCallItem>[];

    void flushTools() {
      if (pendingTools.isEmpty) return;
      if (activityRunFolding) {
        turnEntries.add(
          _buildActivityGroup(
            state,
            turn,
            List<ToolCallItem>.from(pendingTools),
            l10n: l10n,
          ),
        );
      } else {
        for (final tool in pendingTools) {
          turnEntries.add(_buildToolFold(state, turn, tool, l10n: l10n));
        }
      }
      pendingTools.clear();
    }

    for (final item in turn.items) {
      if (item is ModelContextItem || item is UnknownItem) continue;
      if (item is ToolCallItem) {
        pendingTools.add(item);
        continue;
      }
      flushTools();
      if (item is UserMessageItem) {
        if (item.isRecoveryFeedback) {
          recoveryCounter += 1;
          turnEntries.add(
            _buildRecoveryNotice(state, turn, item, recoveryCounter, l10n),
          );
        } else {
          turnEntries.add(
            TurnMessageEntry(
              key: 'user:${item.itemId}',
              turnId: turn.turnId,
              itemId: item.itemId,
              role: 'user',
              text: item.text,
              isStreaming: false,
              placement: item.placement,
              promptIds: item.promptIds,
              originKind: item.originKind,
              skills: item.skills,
              attachments: item.attachments,
            ),
          );
        }
      } else if (item is AssistantMessageItem) {
        turnEntries.add(
          TurnMessageEntry(
            key: 'assistant:${item.itemId}',
            turnId: turn.turnId,
            itemId: item.itemId,
            role: 'assistant',
            text: item.text,
            isStreaming: item.isRunning,
          ),
        );
      } else if (item is ReasoningItem) {
        turnEntries.add(_buildThinkingFold(state, turn, item, l10n: l10n));
      } else if (item is SystemItem) {
        if (item.isCompaction) {
          turnEntries.add(_buildCompactionDivider(state, turn, item));
        } else {
          turnEntries.add(_buildSystemItemNotice(state, turn, item, l10n));
        }
      } else if (item is NotificationItem) {
        turnEntries.add(_buildNotificationNotice(state, turn, item, l10n));
      }
    }
    flushTools();
  }

  // §20.5「只看模型可见上下文」纯 UI 过滤：隐藏最后一个压缩分割线之前的条目。
  var visibleEntries = turnEntries;
  if (state.ui.showModelContextOnly) {
    var lastCompactionIndex = -1;
    for (var i = 0; i < turnEntries.length; i++) {
      if (turnEntries[i] is CompactionDividerEntry) lastCompactionIndex = i;
    }
    if (lastCompactionIndex > 0) {
      visibleEntries = turnEntries.sublist(lastCompactionIndex);
    }
  }

  final entries = <UiTimelineEntry>[...visibleEntries];

  final settled = state.settledPromptIds;
  final formal = state.formalPromptIds;
  final activeOptimistic = <OptimisticMessage>[];
  for (final message in state.optimistic) {
    if (settled.contains(message.promptId) ||
        formal.contains(message.promptId)) {
      continue;
    }
    activeOptimistic.add(message);
  }
  for (final message in activeOptimistic) {
    entries.add(_buildOptimisticEntry(message));
  }

  final claimedPromptIds = <String>{
    ...formal,
    ...settled,
    ...activeOptimistic.map((message) => message.promptId),
  };
  for (var i = 0; i < state.queue.queued.length; i++) {
    final queued = state.queue.queued[i];
    if (queued.promptId.isEmpty) continue;
    if (claimedPromptIds.contains(queued.promptId)) continue;
    entries.add(
      QueueInlineEntry(
        key: 'queue:${queued.promptId}',
        promptId: queued.promptId,
        textPreview: queued.textPreview,
        queuePosition: i + 1,
        steer: queued.steer,
        skills: queued.skills,
        canSteer: queued.steer != 'checking',
        canWithdraw: true,
      ),
    );
  }

  final notice = state.lastNotice;
  if (notice != null) {
    entries.add(_buildGatewayNoticeEntry(state, notice, l10n));
  }

  return List<UiTimelineEntry>.unmodifiable(entries);
}

List<ChatTurn> _sortedTurns(List<ChatTurn> turns) {
  final indexed = List<MapEntry<int, ChatTurn>>.generate(
    turns.length,
    (index) => MapEntry(index, turns[index]),
  );
  indexed.sort((a, b) {
    final byOrdinal = a.value.ordinal.compareTo(b.value.ordinal);
    return byOrdinal != 0 ? byOrdinal : a.key.compareTo(b.key);
  });
  return indexed.map((entry) => entry.value).toList(growable: false);
}

String _firstLine(String text) {
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return '';
}

ThinkingFoldEntry _buildThinkingFold(
  ConversationState state,
  ChatTurn turn,
  ReasoningItem item, {
  required AppLocalizations l10n,
}) {
  final key = 'thinking:${item.itemId}';
  final isStreaming = item.isRunning;
  final String summaryLine;
  if (isStreaming) {
    summaryLine = l10n.chatThinkingStreaming;
  } else if (item.durationMs != null) {
    final label = formatDurationLabel(item.durationMs) ?? '';
    summaryLine = l10n.chatThinkingDuration(label);
  } else {
    summaryLine = l10n.chatThinkingDone;
  }
  return ThinkingFoldEntry(
    key: key,
    turnId: turn.turnId,
    itemId: item.itemId,
    text: item.text,
    summaryLine: summaryLine,
    isStreaming: isStreaming,
    expanded: state.ui.isExpanded(key),
    durationMs: item.durationMs,
    startedAt: item.startedAt,
  );
}

ToolFoldEntry _buildToolFold(
  ConversationState state,
  ChatTurn turn,
  ToolCallItem item, {
  required AppLocalizations l10n,
}) {
  final key = 'tool:${item.itemId}';
  final durationMs = item.durationMs;
  return ToolFoldEntry(
    key: key,
    turnId: turn.turnId,
    itemId: item.itemId,
    toolName: item.name,
    normalizedToolName: _normalizeToolName(item.name),
    summary: _toolSummary(item, l10n),
    stage: item.stage,
    isRunning: item.isRunning,
    isAwaitingApproval: item.isAwaitingApproval,
    isError: item.isError,
    expanded: state.ui.isExpanded(key),
    durationMs: durationMs,
    durationLabel: formatDurationLabel(durationMs),
    input: item.input,
    inputText: item.inputText,
    display: item.display,
    fields: item.fields,
    output: item.output,
    error: item.error,
    note: item.note,
    taskId: item.effectiveTaskId,
    interactionId: item.interactionId,
    agentRefs: item.agentRefs,
    media: item.media,
    startedAt: item.startedAt,
    endedAt: item.endedAt,
  );
}

ActivityRunGroupEntry _buildActivityGroup(
  ConversationState state,
  ChatTurn turn,
  List<ToolCallItem> tools, {
  required AppLocalizations l10n,
}) {
  final key = 'activity:${tools.first.itemId}';
  final toolEntries = tools
      .map((item) => _buildToolFold(state, turn, item, l10n: l10n))
      .toList(growable: false);
  ToolFoldEntry? runningEntry;
  for (final entry in toolEntries.reversed) {
    if (entry.isRunning) {
      runningEntry = entry;
      break;
    }
  }
  final isRunning = runningEntry != null;
  final durations = <int>[];
  for (final entry in toolEntries) {
    final duration = entry.durationMs;
    if (duration != null) durations.add(duration);
  }
  final durationMs = durations.isEmpty
      ? null
      : durations.reduce((a, b) => a + b);
  final n = toolEntries.length;
  final String title;
  if (isRunning) {
    title = l10n.chatActivityRunning(runningEntry.summary);
  } else if (n == 1) {
    title = l10n.chatActivityRanCommand(n);
  } else {
    title = l10n.chatActivityRanCommands(n);
  }
  return ActivityRunGroupEntry(
    key: key,
    turnId: turn.turnId,
    tools: List<ToolFoldEntry>.unmodifiable(toolEntries),
    title: title,
    isRunning: isRunning,
    expanded: state.ui.isExpanded(key),
    durationMs: durationMs,
    durationLabel: formatDurationLabel(durationMs),
    activeSummary: runningEntry?.summary,
  );
}

CompactionDividerEntry _buildCompactionDivider(
  ConversationState state,
  ChatTurn turn,
  SystemItem item,
) {
  final key = 'compaction:${item.itemId}';
  return CompactionDividerEntry(
    key: key,
    turnId: turn.turnId,
    itemId: item.itemId,
    summary: item.summary ?? '',
    expanded: state.ui.isExpanded(key),
    tokensBefore: item.tokensBefore,
    tokensAfter: item.tokensAfter,
    trigger: item.trigger,
    compactedCount: item.compactedCount,
    instruction: item.instruction,
    error: item.error,
  );
}

SystemNoticeEntry _buildRecoveryNotice(
  ConversationState state,
  ChatTurn turn,
  UserMessageItem item,
  int ordinalCount,
  AppLocalizations l10n,
) {
  final key = 'recovery:${item.itemId}';
  final metadata = item.metadata;
  final explicitAttempt = readInt(
    metadata?['recovery_attempt'] ?? metadata?['attempt'],
  );
  final attempt = explicitAttempt ?? ordinalCount;
  final body = item.text;
  final summaryLine = _firstLine(body);
  return SystemNoticeEntry(
    key: key,
    turnId: turn.turnId,
    sourceItemId: item.itemId,
    kind: 'recovery_feedback',
    title: L10n.current.chatRecoveryFeedbackTitle(attempt),
    summaryLine: summaryLine.isEmpty
        ? L10n.current.chatTimelineRuntimeFeedback
        : summaryLine,
    body: body,
    severity: 'info',
    expanded: state.ui.isExpanded(key),
    recoveryAttempt: attempt,
  );
}

SystemNoticeEntry _buildNotificationNotice(
  ConversationState state,
  ChatTurn turn,
  NotificationItem item,
  AppLocalizations l10n,
) {
  final key = 'notification:${item.itemId}';
  final title = item.title.isNotEmpty ? item.title : item.notificationType;
  final summaryLine = _firstLine(item.body);
  return SystemNoticeEntry(
    key: key,
    turnId: turn.turnId,
    sourceItemId: item.itemId,
    noticeId: item.notificationId,
    kind: 'notification',
    title: title.isEmpty ? l10n.chatTimelineNotification : title,
    summaryLine: summaryLine.isEmpty ? title : summaryLine,
    body: item.body,
    severity: item.severity,
    expanded: state.ui.isExpanded(key),
  );
}

SystemNoticeEntry _buildSystemItemNotice(
  ConversationState state,
  ChatTurn turn,
  SystemItem item,
  AppLocalizations l10n,
) {
  final key = 'system:${item.itemId}';
  final baseTitle = item.isForkBoundary
      ? l10n.chatTimelineForkedConversation
      : l10n.chatTimelineSystemEvent;
  final suffix = item.isForkBoundary ? item.source : item.kind;
  final title =
      '$baseTitle${suffix != null && suffix.isNotEmpty ? ' · $suffix' : ''}';
  final body = item.summary ?? '';
  return SystemNoticeEntry(
    key: key,
    turnId: turn.turnId,
    sourceItemId: item.itemId,
    kind: 'system',
    title: title,
    summaryLine: _firstLine(body).isEmpty ? title : _firstLine(body),
    body: body,
    severity: 'info',
    expanded: state.ui.isExpanded(key),
  );
}

SystemNoticeEntry _buildGatewayNoticeEntry(
  ConversationState state,
  Map<String, dynamic> notice,
  AppLocalizations l10n,
) {
  final noticeId = readString(notice['notice_id']) ?? readString(notice['id']);
  final code = readString(notice['code']);
  final title = readString(notice['title']) ?? code ?? l10n.chatTimelineNotice;
  final body =
      readString(notice['detail']) ??
      readString(notice['msg']) ??
      readString(notice['message']) ??
      '';
  final severity =
      readString(notice['level']) ?? readString(notice['severity']) ?? 'info';
  final key = 'notice:${noticeId ?? code ?? title}';
  final summaryLine = _firstLine(body);
  return SystemNoticeEntry(
    key: key,
    noticeId: noticeId,
    kind: 'gateway_notice',
    title: title,
    summaryLine: summaryLine.isEmpty ? title : summaryLine,
    body: body,
    severity: severity,
    expanded: state.ui.isExpanded(key),
  );
}

OptimisticBubbleEntry _buildOptimisticEntry(OptimisticMessage message) {
  final phase = _optimisticPhaseOf(message);
  final queued = phase == OptimisticBubblePhase.queued;
  return OptimisticBubbleEntry(
    key: 'optimistic:${message.promptId}',
    promptId: message.promptId,
    text: message.text,
    attachmentsPreview: message.attachmentsPreview,
    phase: phase,
    queuePosition: message.queuePosition,
    retryAttempt: message.attempt,
    maxAttempts: message.maxAttempts,
    errorMessage: message.errorMessage,
    errorCode: message.errorCode,
    canSteer: queued,
    canWithdraw: queued,
    canRetry:
        phase == OptimisticBubblePhase.failed ||
        phase == OptimisticBubblePhase.expiredToDraft,
    lateDelivered: message.lateDelivered,
  );
}

OptimisticBubblePhase _optimisticPhaseOf(OptimisticMessage message) {
  switch (message.deliveryState) {
    case OptimisticDeliveryState.queuedLocal:
    case OptimisticDeliveryState.sendingToGateway:
      return OptimisticBubblePhase.sending;
    case OptimisticDeliveryState.dispatching:
      return OptimisticBubblePhase.dispatching;
    case OptimisticDeliveryState.failed:
      return OptimisticBubblePhase.failed;
    case OptimisticDeliveryState.withdrawn:
      return message.stopped
          ? OptimisticBubblePhase.stopped
          : OptimisticBubblePhase.withdrawn;
    case OptimisticDeliveryState.expiredToDraft:
      return OptimisticBubblePhase.expiredToDraft;
    case OptimisticDeliveryState.submitted:
      if (message.lateDelivered) return OptimisticBubblePhase.lateDelivered;
      if (message.acceptedAs == 'steer') return OptimisticBubblePhase.steer;
      if (message.acceptedAs == 'queue') return OptimisticBubblePhase.queued;
      return OptimisticBubblePhase.submitted;
  }
}

// -----------------------------------------------------------------------------
// 工具一行摘要（§7.2(C) 工具卡片渲染映射）
// -----------------------------------------------------------------------------

String _normalizeToolName(String name) {
  return name.toLowerCase().replaceAll(RegExp(r'[_\-\s]'), '');
}

String? _inputString(ToolCallItem item, List<String> keys) {
  final fromFields = _mapString(item.fields, keys);
  if (fromFields != null) return fromFields;
  final input = item.input;
  if (input is Map) {
    final fromInput = _mapString(Map<String, dynamic>.from(input), keys);
    if (fromInput != null) return fromInput;
  }
  final parsed = _tryParseObject(item.inputText);
  if (parsed != null) {
    final fromParsed = _mapString(parsed, keys);
    if (fromParsed != null) return fromParsed;
  }
  for (final key in keys) {
    final partial = _partialJsonString(item.inputText, key);
    if (partial != null) return partial;
  }
  return null;
}

int? _inputInt(ToolCallItem item, List<String> keys) {
  final fromFields = _mapInt(item.fields, keys);
  if (fromFields != null) return fromFields;
  final input = item.input;
  if (input is Map) {
    final fromInput = _mapInt(Map<String, dynamic>.from(input), keys);
    if (fromInput != null) return fromInput;
  }
  final parsed = _tryParseObject(item.inputText);
  if (parsed != null) {
    final fromParsed = _mapInt(parsed, keys);
    if (fromParsed != null) return fromParsed;
  }
  return null;
}

String? _mapString(Map<String, dynamic>? map, List<String> keys) {
  if (map == null) return null;
  for (final key in keys) {
    final value = map[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

int? _mapInt(Map<String, dynamic>? map, List<String> keys) {
  if (map == null) return null;
  for (final key in keys) {
    final value = readInt(map[key]);
    if (value != null) return value;
  }
  return null;
}

Map<String, dynamic>? _tryParseObject(String inputText) {
  final trimmed = inputText.trim();
  if (trimmed.isEmpty) return null;
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
  return null;
}

String? _partialJsonString(String text, String key) {
  if (text.isEmpty) return null;
  final escaped = RegExp.escape(key);
  final closed = RegExp('"$escaped"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)"');
  var match = closed.firstMatch(text);
  if (match == null) {
    // 流式参数尚未闭合（例如 `{"command":"echo hi`）：吞到文本末尾容错提取。
    final open = RegExp('"$escaped"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)');
    match = open.firstMatch(text);
  }
  if (match == null) return null;
  final raw = match.group(1)!;
  try {
    final decoded = jsonDecode('"$raw"');
    if (decoded is String && decoded.trim().isNotEmpty) return decoded.trim();
  } catch (_) {
    if (raw.trim().isNotEmpty) return raw.trim();
  }
  return null;
}

String _toolSummary(ToolCallItem item, AppLocalizations l10n) {
  final normalized = _normalizeToolName(item.name);
  final fallbackName = item.name.isEmpty ? 'tool' : item.name;

  if (normalized.startsWith('mcp')) {
    final parts = item.name.split('__');
    if (parts.length >= 3) {
      return '${parts[1]} · ${parts.sublist(2).join('__')}';
    }
    return item.name;
  }

  if (normalized == 'bash' ||
      normalized == 'shell' ||
      normalized == 'exec' ||
      normalized == 'terminal' ||
      normalized == 'runcommand') {
    final command = _inputString(item, ['command', 'cmd', 'script']);
    if (command != null) return '\$ ${_firstLine(command)}';
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    final inputLine = _firstLine(item.inputText);
    if (inputLine.isNotEmpty) return '\$ $inputLine';
    return fallbackName;
  }

  if (normalized == 'read' || normalized == 'readfile') {
    final path = _inputString(item, ['file_path', 'path', 'filePath', 'file']);
    if (path != null) {
      final range = _readRange(item);
      return range == null ? path : '$path:$range';
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return path ?? fallbackName;
  }

  if (normalized == 'edit' ||
      normalized == 'write' ||
      normalized == 'multiedit' ||
      normalized == 'create' ||
      normalized == 'str_replace') {
    final path = _inputString(item, ['file_path', 'path', 'filePath', 'file']);
    final stats = _diffStats(item);
    if (path != null) {
      return stats == null ? path : '$path $stats';
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return fallbackName;
  }

  if (normalized == 'grep' ||
      normalized == 'search' ||
      normalized == 'glob' ||
      normalized == 'find' ||
      normalized == 'rg') {
    final pattern = _inputString(item, ['pattern', 'query', 'glob', 'regex']);
    final hits = _hitCount(item);
    if (pattern != null) {
      return hits == null ? pattern : l10n.chatToolMatches(hits, pattern);
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return hits == null
        ? fallbackName
        : l10n.chatToolMatches(hits, fallbackName);
  }

  if (normalized == 'agent' ||
      normalized == 'task' ||
      normalized == 'swarm' ||
      normalized == 'subagent') {
    final description = _inputString(item, [
      'description',
      'prompt',
      'task',
      'subagent_type',
      'title',
    ]);
    if (description != null) return description;
    final refs = item.agentRefs.length;
    if (refs > 0) {
      return refs == 1
          ? l10n.chatToolDispatchOne
          : l10n.chatToolDispatchMany(refs);
    }
    return fallbackName;
  }

  if (normalized == 'plan' ||
      normalized == 'plantool' ||
      normalized == 'exitplanmode' ||
      normalized == 'planreview') {
    final display = item.display;
    if (display is Map) {
      final review = display['review'];
      if (review is Map) {
        final state = readString(review['state']);
        if (state != null) return l10n.chatToolPlanReviewWithState(state);
      }
    }
    return l10n.chatToolPlanReview;
  }

  if (normalized == 'todo' ||
      normalized == 'todowrite' ||
      normalized == 'updateplan' ||
      normalized == 'updatetodos') {
    final progress = _todoProgress(item, l10n);
    return progress ?? l10n.chatToolUpdateTodos;
  }

  if (normalized == 'goal' || normalized == 'updategoal') {
    final objective = _inputString(item, ['objective', 'title', 'goal']);
    final label = l10n.chatToolGoal;
    return objective == null ? label : '$label · $objective';
  }

  if (normalized == 'askquestion' ||
      normalized == 'askuserquestion' ||
      normalized == 'question' ||
      normalized == 'ask') {
    final question = _askQuestionSummary(item);
    final label = l10n.chatToolAskQuestion;
    return question == null ? label : '$label · $question';
  }

  if (normalized == 'skill' || normalized == 'skillactivate') {
    final name = _inputString(item, ['name', 'skill', 'skill_name']);
    final label = l10n.chatToolSkill;
    return name == null ? label : '$label · $name';
  }

  if (normalized == 'backgroundtask' ||
      normalized == 'waitfor' ||
      normalized == 'cron') {
    final command = _inputString(item, ['command', 'description', 'title']);
    if (command != null) return _firstLine(command);
    return fallbackName;
  }

  final scalar = _firstScalar(item);
  if (scalar != null) return '$fallbackName · $scalar';
  if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
  return fallbackName;
}

String? _readRange(ToolCallItem item) {
  final explicit = _inputString(item, ['line_range', 'lineRange']);
  if (explicit != null) return explicit;
  final offset = _inputInt(item, ['offset', 'start_line', 'startLine']);
  final limit = _inputInt(item, ['limit', 'line_count', 'lineCount']);
  if (offset == null && limit == null) return null;
  if (offset != null && limit != null && limit > 0) {
    return '$offset-${offset + limit - 1}';
  }
  if (offset != null) return '$offset';
  return limit == null ? null : '$limit';
}

String? _diffStats(ToolCallItem item) {
  final added = _inputInt(item, [
    'lines_added',
    'linesAdded',
    'added_lines',
    'added',
    'insertions',
  ]);
  final removed = _inputInt(item, [
    'lines_removed',
    'linesRemoved',
    'removed_lines',
    'removed',
    'deletions',
  ]);
  if (added == null && removed == null) return null;
  final buffer = StringBuffer();
  if (added != null) buffer.write('+$added');
  if (removed != null) {
    if (buffer.isNotEmpty) buffer.write(' ');
    buffer.write('-$removed');
  }
  return buffer.toString();
}

int? _hitCount(ToolCallItem item) {
  final direct = _inputInt(item, ['count', 'total_matches', 'total', 'hits']);
  if (direct != null) return direct;
  final fields = item.fields;
  final matches = fields?['matches'] ?? fields?['results'];
  if (matches is List) return matches.length;
  final input = item.input;
  if (input is Map) {
    final inputMatches = input['matches'];
    if (inputMatches is List) return inputMatches.length;
  }
  return null;
}

String? _todoProgress(ToolCallItem item, AppLocalizations l10n) {
  final lists = <dynamic>[];
  final fields = item.fields;
  if (fields != null) {
    if (fields['items'] is List) lists.add(fields['items']);
    if (fields['todos'] is List) lists.add(fields['todos']);
  }
  final input = item.input;
  if (input is Map) {
    if (input['items'] is List) lists.add(input['items']);
    if (input['todos'] is List) lists.add(input['todos']);
  }
  final parsed = _tryParseObject(item.inputText);
  if (parsed != null && parsed['items'] is List) lists.add(parsed['items']);
  for (final list in lists) {
    final entries = readMapList(list);
    if (entries.isEmpty) continue;
    var done = 0;
    String? current;
    for (final entry in entries) {
      final status = readString(entry['status']);
      if (status == 'done') done++;
      if (status == 'in_progress' && current == null) {
        current = readString(entry['title']) ?? readString(entry['content']);
      }
    }
    final total = entries.length;
    final base = l10n.chatToolTodoProgress(done, total);
    return current == null ? base : '$base · $current';
  }
  return null;
}

String? _askQuestionSummary(ToolCallItem item) {
  final sources = <Map<String, dynamic>>[];
  final fields = item.fields;
  if (fields != null) sources.add(fields);
  final input = item.input;
  if (input is Map) sources.add(Map<String, dynamic>.from(input));
  final parsed = _tryParseObject(item.inputText);
  if (parsed != null) sources.add(parsed);
  for (final source in sources) {
    final questions = readMapList(source['questions']);
    if (questions.isNotEmpty) {
      final first = questions.first;
      final text =
          readString(first['question']) ??
          readString(first['header']) ??
          readString(first['prompt']);
      if (text != null && text.trim().isNotEmpty) {
        return _firstLine(text);
      }
    }
    final single =
        readString(source['question']) ?? readString(source['prompt']);
    if (single != null && single.trim().isNotEmpty) return _firstLine(single);
  }
  return null;
}

String? _firstScalar(ToolCallItem item) {
  final fromFields = _firstScalarOf(item.fields);
  if (fromFields != null) return fromFields;
  final input = item.input;
  if (input is Map) {
    final fromInput = _firstScalarOf(Map<String, dynamic>.from(input));
    if (fromInput != null) return fromInput;
  }
  final parsed = _tryParseObject(item.inputText);
  if (parsed != null) {
    final fromParsed = _firstScalarOf(parsed);
    if (fromParsed != null) return fromParsed;
  }
  return null;
}

String? _firstScalarOf(Map<String, dynamic>? map) {
  if (map == null) return null;
  for (final entry in map.entries) {
    final value = entry.value;
    if (value is String && value.trim().isNotEmpty) {
      return _clip(value.trim(), 80);
    }
    if (value is num || value is bool) {
      return value.toString();
    }
  }
  return null;
}

String _clip(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  return '${text.substring(0, maxChars)}…';
}
