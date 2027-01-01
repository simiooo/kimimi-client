import '../../../l10n/l10n.dart';

import 'conversation_state.dart';
import 'item_model.dart';
import 'json_read.dart';
import 'optimistic_model.dart';
import 'timeline_entries.dart';
import 'tool_summary.dart';
import 'turn_model.dart';

export 'timeline_entries.dart';
export 'tool_summary.dart';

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
  var inOrder = true;
  for (var i = 1; i < turns.length; i++) {
    if (turns[i - 1].ordinal > turns[i].ordinal) {
      inOrder = false;
      break;
    }
  }
  if (inOrder) return turns;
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
    normalizedToolName: normalizeToolName(item.name),
    summary: toolSummaryOf(item, l10n),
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
  final summaryLine = firstLineOf(body);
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
  final summaryLine = firstLineOf(item.body);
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
  final summaryLine = firstLineOf(body);
  return SystemNoticeEntry(
    key: key,
    turnId: turn.turnId,
    sourceItemId: item.itemId,
    kind: 'system',
    title: title,
    summaryLine: summaryLine.isEmpty ? title : summaryLine,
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
  final summaryLine = firstLineOf(body);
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
