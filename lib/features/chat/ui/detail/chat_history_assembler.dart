import '../../../swarm/domain/swarm_task_item.dart';
import '../../domain/conversation_domain.dart';
import '../../domain/json_read.dart';
import '../chat_work_activity.dart';

/// 时间线条目所属的 turn id；乐观气泡与内联排队项不属于正式轮次。
String? chatTimelineEntryTurnId(UiTimelineEntry entry) {
  return switch (entry) {
    TurnMessageEntry e => e.turnId,
    ThinkingFoldEntry e => e.turnId,
    ToolFoldEntry e => e.turnId,
    ActivityRunGroupEntry e => e.turnId,
    CompactionDividerEntry e => e.turnId,
    SystemNoticeEntry e => e.turnId,
    OptimisticBubbleEntry _ => null,
    QueueInlineEntry _ => null,
  };
}

/// 会话历史列表的轻量条目描述（不含 Widget，条目 Widget 在 `itemBuilder` 中懒构建）。
sealed class ChatHistoryItemSpec {
  const ChatHistoryItemSpec(this.key);

  /// 列表项稳定 key（同时用于 `_itemGlobalKeys` 锚点捕获与 `findChildIndexCallback`）。
  final String key;
}

class ChatHistoryErrorItemSpec extends ChatHistoryItemSpec {
  const ChatHistoryErrorItemSpec() : super('history-error');
}

class ChatHistoryLoadingOlderItemSpec extends ChatHistoryItemSpec {
  const ChatHistoryLoadingOlderItemSpec() : super('loading-older');
}

class ChatHistoryLoadOlderActionItemSpec extends ChatHistoryItemSpec {
  const ChatHistoryLoadOlderActionItemSpec() : super('load-older-action');
}

class ChatHistoryEntryItemSpec extends ChatHistoryItemSpec {
  ChatHistoryEntryItemSpec(this.entry) : super('entry:${entry.key}');

  final UiTimelineEntry entry;
}

class ChatHistoryFileChangesItemSpec extends ChatHistoryItemSpec {
  ChatHistoryFileChangesItemSpec({
    required this.turnId,
    required this.turnNumber,
  }) : super('file-changes-$turnId');

  final String turnId;
  final int turnNumber;
}

class ChatHistoryInteractionItemSpec extends ChatHistoryItemSpec {
  ChatHistoryInteractionItemSpec(this.interactionId, this.interaction)
    : super('interaction:$interactionId');

  final String interactionId;
  final Map<String, dynamic> interaction;
}

class ChatHistoryEmptyItemSpec extends ChatHistoryItemSpec {
  const ChatHistoryEmptyItemSpec() : super('empty');
}

/// 历史列表装配结果：条目描述 + 互斥的加载骨架/加载失败态标记。
class ChatHistoryAssembly {
  const ChatHistoryAssembly({
    required this.items,
    required this.showSkeleton,
    required this.showHistoryError,
  });

  final List<ChatHistoryItemSpec> items;
  final bool showSkeleton;
  final bool showHistoryError;
}

/// 纯函数装配会话历史列表条目（顺序与历史实现保持一致）：
/// 历史错误卡 → 更早历史加载行 → 时间线条目（含轮次末尾文件变动卡）→
/// 待处理审批/问答 → 空态。
ChatHistoryAssembly assembleChatHistory({
  required ConversationState state,
  required List<UiTimelineEntry> entries,
  required String hostId,
  required bool isHistoryLoading,
  required String? historyLoadError,
  required bool canLoadOlderHistory,
}) {
  final items = <ChatHistoryItemSpec>[];
  if (state.historyError != null) {
    items.add(const ChatHistoryErrorItemSpec());
  }
  if (state.isLoadingOlder) {
    items.add(const ChatHistoryLoadingOlderItemSpec());
  } else if (state.hasMoreHistory && canLoadOlderHistory) {
    items.add(const ChatHistoryLoadOlderActionItemSpec());
  }
  final canShowFileChanges = hostId.trim().isNotEmpty;
  final turnById = <String, ChatTurn>{
    for (final turn in state.turns) turn.turnId: turn,
  };
  final lastEntryIndexByTurnId = <String, int>{};
  for (var i = 0; i < entries.length; i++) {
    final turnId = chatTimelineEntryTurnId(entries[i]);
    if (turnId != null && turnId.isNotEmpty) {
      lastEntryIndexByTurnId[turnId] = i;
    }
  }
  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    if (entry is QueueInlineEntry) continue;
    items.add(ChatHistoryEntryItemSpec(entry));
    if (!canShowFileChanges) continue;
    final turnId = chatTimelineEntryTurnId(entry);
    if (turnId == null || turnId.isEmpty) continue;
    if (lastEntryIndexByTurnId[turnId] != i) continue;
    final turn = turnById[turnId];
    if (turn == null || !turn.isEnded) continue;
    items.add(
      ChatHistoryFileChangesItemSpec(
        turnId: turn.turnId,
        turnNumber: turn.turnNumber ?? turn.ordinal,
      ),
    );
  }
  for (final entry in state.interactions.entries) {
    if (readString(entry.value['status']) == 'ended') continue;
    items.add(ChatHistoryInteractionItemSpec(entry.key, entry.value));
  }
  final historyErrorText = historyLoadError?.trim() ?? '';
  final hasVisibleContent =
      items.isNotEmpty || state.turns.isNotEmpty || state.optimistic.isNotEmpty;
  final showSkeleton = isHistoryLoading && !hasVisibleContent;
  final showHistoryError =
      !isHistoryLoading && historyErrorText.isNotEmpty && !hasVisibleContent;
  if (items.isEmpty && !showSkeleton && !showHistoryError) {
    items.add(const ChatHistoryEmptyItemSpec());
  }
  return ChatHistoryAssembly(
    items: List<ChatHistoryItemSpec>.unmodifiable(items),
    showSkeleton: showSkeleton,
    showHistoryError: showHistoryError,
  );
}

/// 后台 Bash 任务解析：显式传入优先，否则由 swarm 任务事件/时间线推导。
List<BackgroundBashTaskInfo> resolveChatBackgroundTasks({
  required ConversationState state,
  required List<BackgroundBashTaskInfo> explicitTasks,
  required List<SwarmTaskItem> swarmTasks,
}) {
  if (explicitTasks.isNotEmpty) return explicitTasks;
  return deriveBackgroundBashTasks(state: state, taskStates: swarmTasks);
}
