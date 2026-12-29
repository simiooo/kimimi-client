import 'conversation_state.dart';
import 'item_model.dart';
import 'json_read.dart';
import 'turn_model.dart';

/// 对话运行时阶段（§7.2(B) 全场景状态机）。
enum ConversationPhase {
  idle,
  thinking,
  generating,
  toolRunning,
  awaitingApproval,
  retrying,
  compacting,
  scheduledCompaction,
  stopping,
  interrupted,
  failed,
  failedRecoverable,
  backgroundRunning,
}

/// 派生结果：阶段 + UI 所需细节（工具名、待审批类型、重试倒计时等）。
class ConversationStatus {
  const ConversationStatus({
    required this.phase,
    this.turnId,
    this.activeToolName,
    this.pendingInteractionKind,
    this.pendingInteractionCount = 0,
    this.retryAttempt,
    this.retryMaxAttempts,
    this.retryAtMs,
    this.retryRemainingMs,
    this.backgroundTaskCount = 0,
    this.isUserHalting = false,
  });

  final ConversationPhase phase;

  /// 当前活跃 turn id（如有）。
  final String? turnId;

  /// 正在执行/待审批的工具名（`toolRunning` / `awaitingApproval` 时非空）。
  final String? activeToolName;

  /// 待处理 interaction 类型：`approval` | `question` | null。
  final String? pendingInteractionKind;
  final int pendingInteractionCount;

  final int? retryAttempt;
  final int? retryMaxAttempts;

  /// 下一次重试的绝对 Unix 毫秒时间戳。
  final int? retryAtMs;

  /// `retryAtMs - nowMs` clamp 到 >= 0（未传 `nowMs` 时为 null）。
  final int? retryRemainingMs;

  final int backgroundTaskCount;
  final bool isUserHalting;

  /// 剩余秒数（向上取整，clamp 到 >= 0）；无倒计时返回 0。
  int get retryRemainingSeconds {
    final ms = retryRemainingMs;
    if (ms == null || ms <= 0) return 0;
    return (ms + 999) ~/ 1000;
  }

  /// 任意时刻计算剩余秒数（UI 每 tick 重算也不需改 state）。
  int retryRemainingSecondsAt(int nowMs) {
    final at = retryAtMs;
    if (at == null) return 0;
    final remainingMs = at - nowMs;
    if (remainingMs <= 0) return 0;
    return (remainingMs + 999) ~/ 1000;
  }

  @override
  String toString() =>
      'ConversationStatus(phase: ${phase.name}, tool: $activeToolName, retryAtMs: $retryAtMs)';
}

/// 派生活跃对话状态（纯函数）。
///
/// 优先级（由高到低）：
/// 1. `userHalting` → `stopping`（用户已点停止、等待 `:stop`/`:cancel` 收敛）；
/// 2. 存在 pending interaction → `awaitingApproval`（审批等待优先于普通 running）；
///    `pendingInteractionKind` 区分 approval / question；
/// 3. `agent.compacting` → `compacting`（压缩优先于 generating）；
/// 4. 运行中工具的 `stage == 'awaiting_approval'` → `awaitingApproval`；
/// 5. 运行中：
///    - 有 running 工具 → `toolRunning`（`activeToolName` 取最后一个 running 工具）；
///    - `retryInfo != null` → `retrying`（带 `retryAtMs` / `attempt` / `maxAttempts`）；
///    - 有 running reasoning → `thinking`；
///    - 有 running assistant_message → `generating`；
///    - 其他（agent running 但尚无 item）→ `thinking`；
/// 6. 非运行态：
///    - `pendingCompaction != null` → `scheduledCompaction`；
///    - 最新 turn `outcome == 'failed'` → `failedRecoverable`（error 缺省或
///      `retryable != false` 且 `end_reason` 非 blocked/filtered）或 `failed`；
///    - 最新 turn `outcome == 'interrupted'` → `interrupted`；
///    - `activeBackgroundTasks > 0` 且主 agent 非 running → `backgroundRunning`；
///    - 否则 `idle`。
ConversationStatus deriveConversationStatus(
  ConversationState state, {
  bool userHalting = false,
  int activeBackgroundTasks = 0,
  int? nowMs,
}) {
  final activeTurn = state.activeRunningTurn;
  final isRunning = state.agentStatus == 'running' || activeTurn != null;

  ConversationStatus build(
    ConversationPhase phase, {
    String? activeToolName,
    String? pendingInteractionKind,
    int pendingInteractionCount = 0,
    int? retryAttempt,
    int? retryMaxAttempts,
    int? retryAtMs,
  }) {
    int? remaining;
    if (retryAtMs != null && nowMs != null) {
      final diff = retryAtMs - nowMs;
      remaining = diff > 0 ? diff : 0;
    }
    return ConversationStatus(
      phase: phase,
      turnId: activeTurn?.turnId ?? state.latestTurn?.turnId,
      activeToolName: activeToolName,
      pendingInteractionKind: pendingInteractionKind,
      pendingInteractionCount: pendingInteractionCount,
      retryAttempt: retryAttempt,
      retryMaxAttempts: retryMaxAttempts,
      retryAtMs: retryAtMs,
      retryRemainingMs: remaining,
      backgroundTaskCount: activeBackgroundTasks,
      isUserHalting: userHalting,
    );
  }

  if (userHalting) {
    return build(ConversationPhase.stopping);
  }

  final interactions = state.interactions.values
      .where((interaction) => readString(interaction['status']) != 'ended')
      .toList(growable: false);
  if (interactions.isNotEmpty) {
    final kind = readString(interactions.first['kind']);
    return build(
      ConversationPhase.awaitingApproval,
      pendingInteractionKind: kind,
      pendingInteractionCount: interactions.length,
    );
  }

  if (state.compacting) {
    return build(ConversationPhase.compacting);
  }

  ToolCallItem? runningTool;
  if (activeTurn != null) {
    for (var i = activeTurn.items.length - 1; i >= 0; i--) {
      final item = activeTurn.items[i];
      if (item is ToolCallItem && item.isRunning) {
        if (item.isAwaitingApproval) {
          return build(
            ConversationPhase.awaitingApproval,
            activeToolName: item.name,
            pendingInteractionKind: 'approval',
          );
        }
        runningTool ??= item;
      }
    }
  }
  if (runningTool != null) {
    return build(
      ConversationPhase.toolRunning,
      activeToolName: runningTool.name,
    );
  }

  if (isRunning) {
    final retry = state.retryInfo ?? activeTurn?.retry;
    if (retry != null) {
      return build(
        ConversationPhase.retrying,
        retryAttempt: retry.attempt,
        retryMaxAttempts: retry.maxAttempts,
        retryAtMs: retry.retryAtMs,
      );
    }
    if (activeTurn != null) {
      final activity = _activeActivity(activeTurn);
      if (activity != null) return build(activity);
    }
    return build(ConversationPhase.thinking);
  }

  if (state.pendingCompaction != null) {
    return build(ConversationPhase.scheduledCompaction);
  }

  final latest = state.latestTurn;
  if (latest != null && latest.isEnded) {
    if (latest.isFailed) {
      final error = latest.error;
      final nonRecoverable =
          (error != null && readBool(error['retryable']) == false) ||
          latest.endReason == 'blocked' ||
          latest.endReason == 'filtered';
      return build(
        nonRecoverable
            ? ConversationPhase.failed
            : ConversationPhase.failedRecoverable,
      );
    }
    if (latest.isInterrupted) {
      return build(ConversationPhase.interrupted);
    }
  }

  if (activeBackgroundTasks > 0 && state.agentStatus != 'running') {
    return build(ConversationPhase.backgroundRunning);
  }

  return build(ConversationPhase.idle);
}

ConversationPhase? _activeActivity(ChatTurn turn) {
  for (var i = turn.items.length - 1; i >= 0; i--) {
    final item = turn.items[i];
    if (item is ReasoningItem && item.isRunning) {
      return ConversationPhase.thinking;
    }
    if (item is AssistantMessageItem && item.isRunning) {
      return ConversationPhase.generating;
    }
  }
  return null;
}
