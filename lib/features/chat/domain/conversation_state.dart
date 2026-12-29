import 'item_model.dart';
import 'json_read.dart';
import 'optimistic_model.dart';
import 'queue_model.dart';
import 'turn_model.dart';

const Object _unset = Object();

/// 纯 UI 视图偏好（Layer 3，不入模型上下文）。
class ConversationUiPrefs {
  const ConversationUiPrefs({
    this.expandedIds = const <String>{},
    this.showModelContextOnly = false,
    this.stickyScrollBottom = true,
  });

  /// 已展开的折叠块 key 集合；**默认空集合 = 全部不展开模式**（§7.2(C)）。
  ///
  /// key 规则：`thinking:<item_id>`、`tool:<item_id>`、
  /// `activity:<first_item_id>`、`compaction:<item_id>`、
  /// `recovery:<item_id>`、`notice:<id_or_code>` 等。
  final Set<String> expandedIds;

  /// §20.5「只看模型可见上下文」纯 UI 过滤开关。
  final bool showModelContextOnly;

  /// 是否贴底自动跟随（UI 层 PinScroll 状态）。
  final bool stickyScrollBottom;

  bool isExpanded(String key) => expandedIds.contains(key);

  ConversationUiPrefs copyWith({
    Set<String>? expandedIds,
    bool? showModelContextOnly,
    bool? stickyScrollBottom,
  }) {
    return ConversationUiPrefs(
      expandedIds: expandedIds == null
          ? this.expandedIds
          : Set<String>.unmodifiable(expandedIds),
      showModelContextOnly: showModelContextOnly ?? this.showModelContextOnly,
      stickyScrollBottom: stickyScrollBottom ?? this.stickyScrollBottom,
    );
  }
}

/// 单个订阅 agent 的完整对话运行时状态（Layer 1 + Gateway 协同状态 + Layer 3 乐观态）。
class ConversationState {
  const ConversationState({
    this.turns = const <ChatTurn>[],
    this.hasMoreHistory = false,
    this.isLoadingOlder = false,
    this.historyError,
    this.historyErrorCode,
    this.queue = QueueSnapshot.empty,
    this.agentStatus = 'idle',
    this.compacting = false,
    this.pendingCompaction,
    this.model,
    this.thinking,
    this.permissionMode,
    this.planMode = false,
    this.swarmMode = false,
    this.towerMode = false,
    this.profileRevision,
    this.goal,
    this.todos = const <Map<String, dynamic>>[],
    this.contextTokens,
    this.maxContextTokens,
    this.interactions = const <String, Map<String, dynamic>>{},
    this.optimistic = const <OptimisticMessage>[],
    this.settledPromptIds = const <String>{},
    this.ui = const ConversationUiPrefs(),
    this.lastNotice,
    this.retryInfo,
    this.modelContextSnapshot,
  });

  /// 按 `ordinal` 稳定排序的 turns；items 为不可变列表。
  final List<ChatTurn> turns;
  final bool hasMoreHistory;
  final bool isLoadingOlder;

  /// `turns.failed` 或加载失败信息。
  final String? historyError;
  final int? historyErrorCode;

  final QueueSnapshot queue;

  /// 上游 `agent.status`：`idle` | `running` | `ended`。
  final String agentStatus;
  final bool compacting;

  /// `agent.pending_compaction`：`{prompt_id, instruction?}`。
  final Map<String, dynamic>? pendingCompaction;

  final String? model;
  final String? thinking;

  /// `manual` | `yolo` | `auto`。
  final String? permissionMode;
  final bool planMode;
  final bool swarmMode;
  final bool towerMode;
  final int? profileRevision;

  /// `goal` 帧最新目标：`{objective, status, completion_criterion?, turns_used, tokens_used, wall_clock_ms}`。
  final Map<String, dynamic>? goal;

  /// `todo` 帧列表：`[{title, status}]`。
  final List<Map<String, dynamic>> todos;

  /// WS `context` 帧实时上下文占用指标。
  final int? contextTokens;
  final int? maxContextTokens;

  /// 当前 pending 的审批/问题 interaction，key 为 `interaction_id`。
  final Map<String, Map<String, dynamic>> interactions;

  /// 本地乐观消息（发送中/排队/投递中/失败等）。
  final List<OptimisticMessage> optimistic;

  /// 已被正式 turn/user_message 匹配的 prompt id，防止迟到 HTTP ack 复活乐观气泡。
  final Set<String> settledPromptIds;

  final ConversationUiPrefs ui;

  /// 最近一条 WS `notice` 帧（含可能的重试信息与过期时间）。
  final Map<String, dynamic>? lastNotice;

  /// 当前运行轮的重试倒计时信息。
  final RetryInfo? retryInfo;

  /// `model_context.snapshot` 帧缓存（Layer 2 调试信息）。
  final Map<String, dynamic>? modelContextSnapshot;

  bool get isAgentRunning => agentStatus == 'running';

  /// 当前 pending 审批/问题数量。
  int get pendingInteractionCount {
    var count = 0;
    for (final interaction in interactions.values) {
      if (readString(interaction['status']) != 'ended') count++;
    }
    return count;
  }

  /// 正在运行的 turn（按 ordinal 最后一个 running）。
  ChatTurn? get activeRunningTurn {
    for (var i = turns.length - 1; i >= 0; i--) {
      if (turns[i].isRunning) return turns[i];
    }
    return null;
  }

  ChatTurn? get latestTurn => turns.isEmpty ? null : turns.last;

  OptimisticMessage? optimisticOf(String promptId) {
    for (final message in optimistic) {
      if (message.promptId == promptId) return message;
    }
    return null;
  }

  /// 所有正式 turn 已承载的 prompt id（`turn.prompt_ids` 与 `user_message.prompt_ids`）。
  Set<String> get formalPromptIds {
    final ids = <String>{};
    for (final turn in turns) {
      ids.addAll(turn.promptIds);
      for (final item in turn.items) {
        if (item is UserMessageItem) ids.addAll(item.promptIds);
      }
    }
    return ids;
  }

  ConversationState copyWith({
    List<ChatTurn>? turns,
    bool? hasMoreHistory,
    bool? isLoadingOlder,
    Object? historyError = _unset,
    Object? historyErrorCode = _unset,
    QueueSnapshot? queue,
    String? agentStatus,
    bool? compacting,
    Object? pendingCompaction = _unset,
    Object? model = _unset,
    Object? thinking = _unset,
    Object? permissionMode = _unset,
    bool? planMode,
    bool? swarmMode,
    bool? towerMode,
    Object? profileRevision = _unset,
    Object? goal = _unset,
    List<Map<String, dynamic>>? todos,
    Object? contextTokens = _unset,
    Object? maxContextTokens = _unset,
    Map<String, Map<String, dynamic>>? interactions,
    List<OptimisticMessage>? optimistic,
    Set<String>? settledPromptIds,
    ConversationUiPrefs? ui,
    Object? lastNotice = _unset,
    Object? retryInfo = _unset,
    Object? modelContextSnapshot = _unset,
  }) {
    return ConversationState(
      turns: turns == null ? this.turns : List<ChatTurn>.unmodifiable(turns),
      hasMoreHistory: hasMoreHistory ?? this.hasMoreHistory,
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      historyError: identical(historyError, _unset)
          ? this.historyError
          : historyError as String?,
      historyErrorCode: identical(historyErrorCode, _unset)
          ? this.historyErrorCode
          : historyErrorCode as int?,
      queue: queue ?? this.queue,
      agentStatus: agentStatus ?? this.agentStatus,
      compacting: compacting ?? this.compacting,
      pendingCompaction: identical(pendingCompaction, _unset)
          ? this.pendingCompaction
          : pendingCompaction as Map<String, dynamic>?,
      model: identical(model, _unset) ? this.model : model as String?,
      thinking: identical(thinking, _unset)
          ? this.thinking
          : thinking as String?,
      permissionMode: identical(permissionMode, _unset)
          ? this.permissionMode
          : permissionMode as String?,
      planMode: planMode ?? this.planMode,
      swarmMode: swarmMode ?? this.swarmMode,
      towerMode: towerMode ?? this.towerMode,
      profileRevision: identical(profileRevision, _unset)
          ? this.profileRevision
          : profileRevision as int?,
      goal: identical(goal, _unset) ? this.goal : goal as Map<String, dynamic>?,
      todos: todos == null
          ? this.todos
          : List<Map<String, dynamic>>.unmodifiable(todos),
      contextTokens: identical(contextTokens, _unset)
          ? this.contextTokens
          : contextTokens as int?,
      maxContextTokens: identical(maxContextTokens, _unset)
          ? this.maxContextTokens
          : maxContextTokens as int?,
      interactions: interactions == null
          ? this.interactions
          : Map<String, Map<String, dynamic>>.unmodifiable(interactions),
      optimistic: optimistic == null
          ? this.optimistic
          : List<OptimisticMessage>.unmodifiable(optimistic),
      settledPromptIds: settledPromptIds == null
          ? this.settledPromptIds
          : Set<String>.unmodifiable(settledPromptIds),
      ui: ui ?? this.ui,
      lastNotice: identical(lastNotice, _unset)
          ? this.lastNotice
          : lastNotice as Map<String, dynamic>?,
      retryInfo: identical(retryInfo, _unset)
          ? this.retryInfo
          : retryInfo as RetryInfo?,
      modelContextSnapshot: identical(modelContextSnapshot, _unset)
          ? this.modelContextSnapshot
          : modelContextSnapshot as Map<String, dynamic>?,
    );
  }
}
