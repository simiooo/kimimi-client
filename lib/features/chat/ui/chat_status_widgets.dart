import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/conversation_domain.dart';
import '../domain/json_read.dart';
import 'chat_context_usage_sheet.dart';
import 'chat_models.dart';

/// 底部弱网/离线提示黄条（`online` 不显示）。
class ConnectionBannerWidget extends StatelessWidget {
  const ConnectionBannerWidget({
    super.key,
    required this.data,
    this.onReconnect,
  });

  final ConnectionBannerData data;
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context) {
    if (data.kind == ConnectionBannerKind.online) {
      return const SizedBox.shrink();
    }
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final String text;
    var showSpinner = false;
    switch (data.kind) {
      case ConnectionBannerKind.reconnecting:
        text = data.message ?? l10n.chatReconnecting;
        showSpinner = true;
        break;
      case ConnectionBannerKind.offline:
        if (data.outboxPendingCount > 0) {
          text = l10n.chatOfflineQueued;
        } else {
          text = data.message ?? l10n.chatOffline;
        }
        break;
      case ConnectionBannerKind.stale:
        text = data.message ?? l10n.chatSyncing;
        break;
      case ConnectionBannerKind.online:
        return const SizedBox.shrink();
    }
    return Container(
      key: const Key('connection-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: tokens.warning.withValues(alpha: 0.14),
      child: Row(
        children: [
          if (showSpinner)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                key: const Key('connection-reconnecting-spinner'),
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: tokens.warning,
                ),
              ),
            )
          else
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: tokens.warning,
                shape: BoxShape.circle,
              ),
            ),
          Expanded(
            child: Text(
              text,
              key: const Key('connection-banner-text'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: tokens.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            key: const Key('connection-reconnect-button'),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              foregroundColor: tokens.warning,
            ),
            onPressed: onReconnect,
            child: Text(l10n.chatReconnectNow),
          ),
        ],
      ),
    );
  }
}

/// 对话运行状态条 + 重试行 + 排队提示 + 停止按钮。
class ConversationStatusBar extends StatelessWidget {
  const ConversationStatusBar({
    super.key,
    required this.status,
    required this.state,
    required this.nowMs,
    this.showStopButton = false,
    this.onStop,
    this.onRetryNow,
  });

  final ConversationStatus status;
  final ConversationState state;
  final int nowMs;
  final bool showStopButton;
  final VoidCallback? onStop;
  final VoidCallback? onRetryNow;

  static const Set<ConversationPhase> _animatedPhases = <ConversationPhase>{
    ConversationPhase.thinking,
    ConversationPhase.generating,
    ConversationPhase.toolRunning,
    ConversationPhase.compacting,
    ConversationPhase.stopping,
  };

  String? _phaseLabel(AppLocalizations l10n) {
    final retry = state.retryInfo;
    switch (status.phase) {
      case ConversationPhase.idle:
        return null;
      case ConversationPhase.thinking:
        return l10n.chatPhaseThinking;
      case ConversationPhase.generating:
        return l10n.chatPhaseGenerating;
      case ConversationPhase.toolRunning:
        final tool = status.activeToolName;
        return tool != null && tool.isNotEmpty
            ? l10n.chatPhaseToolRunningWithName(tool)
            : l10n.chatPhaseToolRunning;
      case ConversationPhase.awaitingApproval:
        return status.pendingInteractionKind == 'question'
            ? l10n.chatPhaseAwaitingQuestion
            : l10n.chatPhaseAwaitingApproval;
      case ConversationPhase.retrying:
        final attempt = status.retryAttempt ?? retry?.attempt ?? 1;
        return l10n.chatPhaseRetrying(attempt);
      case ConversationPhase.compacting:
        return l10n.chatPhaseCompacting;
      case ConversationPhase.scheduledCompaction:
        return l10n.chatPhaseScheduledCompaction;
      case ConversationPhase.stopping:
        return l10n.chatPhaseStopping;
      case ConversationPhase.interrupted:
        return l10n.chatPhaseInterrupted;
      case ConversationPhase.failed:
        return l10n.chatPhaseFailed;
      case ConversationPhase.failedRecoverable:
        return l10n.chatPhaseFailedRecoverable;
      case ConversationPhase.backgroundRunning:
        final count = status.backgroundTaskCount;
        return count > 0
            ? l10n.chatPhaseBackgroundRunningCount(count)
            : l10n.chatPhaseBackgroundRunning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final retry = state.retryInfo;
    final queuedCount = state.queue.queued.length;
    final label = _phaseLabel(l10n);
    final retryExtra =
        retry != null && status.phase != ConversationPhase.retrying;
    final hasAnything =
        label != null || retryExtra || retry != null || queuedCount > 0;
    if (!hasAnything) return const SizedBox.shrink();

    final isAnimated = _animatedPhases.contains(status.phase);
    final isAwaiting = status.phase == ConversationPhase.awaitingApproval;
    final isRetrying = status.phase == ConversationPhase.retrying;
    final isStaticError =
        status.phase == ConversationPhase.failed ||
        status.phase == ConversationPhase.failedRecoverable;
    final Color accent = isAwaiting || isRetrying || retryExtra
        ? tokens.warning
        : isStaticError
        ? tokens.danger
        : tokens.brand;

    int? remainingSeconds;
    final retryAtMs = status.retryAtMs ?? retry?.retryAtMs;
    if (retryAtMs != null) {
      final diff = retryAtMs - nowMs;
      remainingSeconds = diff > 0 ? (diff + 999) ~/ 1000 : 0;
    }

    return Container(
      key: const Key('conversation-status-bar'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: tokens.bgCanvas,
        border: Border(top: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Row(
        children: [
          if (isAnimated)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                key: const Key('conversation-status-spinner'),
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: accent,
                ),
              ),
            )
          else if (isAwaiting || isRetrying || isStaticError || retryExtra)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (label != null)
                  Text(
                    label,
                    key: const Key('status-label'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isAwaiting || isRetrying || isStaticError
                          ? accent
                          : tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (retryExtra)
                  Text(
                    l10n.chatPhaseRetrying(retry.attempt),
                    key: const Key('status-retry-text'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (remainingSeconds != null)
                  Text(
                    l10n.chatRetryCountdown(remainingSeconds),
                    key: const Key('status-retry-countdown'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                if (queuedCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Container(
                      key: const Key('status-queue-chip'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.brandSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.chatQueueWaitingCount(queuedCount),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (retry != null || status.retryAtMs != null)
            TextButton(
              key: const Key('status-retry-now-button'),
              style: TextButton.styleFrom(
                minimumSize: const Size(52, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: onRetryNow,
              child: Text(l10n.chatRetryNow),
            ),
          if (showStopButton)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: IconButton(
                key: const Key('chat-stop-button'),
                tooltip: l10n.chatStopTooltip,
                style: IconButton.styleFrom(
                  backgroundColor: tokens.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.stop, size: 18),
                onPressed: onStop,
              ),
            ),
        ],
      ),
    );
  }
}

/// Goal 状态卡（objective 截断 + 状态 badge + 暂停/恢复/取消）。
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, this.onGoalControl});

  final Map<String, dynamic> goal;
  final ValueChanged<String>? onGoalControl;

  String _statusLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'active':
      case 'running':
        return l10n.chatGoalStatusActive;
      case 'paused':
        return l10n.chatGoalStatusPaused;
      case 'completed':
      case 'done':
        return l10n.chatGoalStatusCompleted;
      case 'cancelled':
      case 'canceled':
        return l10n.chatGoalStatusCancelled;
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final objective =
        readString(goal['objective']) ??
        readString(goal['title']) ??
        l10n.chatGoalUntitled;
    final status = readString(goal['status']) ?? 'active';
    final criterion = readString(goal['completion_criterion']);
    final turnsUsed = readInt(goal['turns_used']);
    final tokensUsed = readInt(goal['tokens_used']);
    final wallClockMs = readInt(goal['wall_clock_ms']);
    final stats = <String>[
      if (turnsUsed != null) l10n.chatGoalTurns(turnsUsed),
      if (tokensUsed != null) l10n.chatGoalTokens(formatTokenCount(tokensUsed)),
      if (wallClockMs != null)
        l10n.chatGoalTime(
          formatDurationLabel(wallClockMs) ?? '${wallClockMs}ms',
        ),
    ];
    final badgeColor = switch (status) {
      'paused' => tokens.warning,
      'completed' || 'done' => tokens.success,
      'cancelled' || 'canceled' => tokens.danger,
      _ => tokens.brand,
    };
    return Container(
      key: const Key('goal-card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined, size: 16, color: tokens.brand),
              const SizedBox(width: 6),
              Text(
                l10n.chatGoalTitle,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                key: const Key('goal-status-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusLabel(status, l10n),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: badgeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            objective,
            key: const Key('goal-objective'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (criterion != null && criterion.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                criterion,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ),
          if (stats.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                stats.join(' · '),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            children: [
              TextButton(
                key: const Key('goal-pause-button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onGoalControl == null
                    ? null
                    : () => onGoalControl!('pause'),
                child: Text(l10n.chatGoalPause),
              ),
              TextButton(
                key: const Key('goal-resume-button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onGoalControl == null
                    ? null
                    : () => onGoalControl!('resume'),
                child: Text(l10n.chatGoalResume),
              ),
              TextButton(
                key: const Key('goal-cancel-button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onGoalControl == null
                    ? null
                    : () => onGoalControl!('cancel'),
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 可折叠 Todo/Plan 卡（折叠时显示前 3 条 + 「查看全部 N 项」）。
class TodoCard extends StatefulWidget {
  const TodoCard({super.key, required this.todos});

  final List<Map<String, dynamic>> todos;

  @override
  State<TodoCard> createState() => _TodoCardState();
}

class _TodoCardState extends State<TodoCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final todos = widget.todos;
    if (todos.isEmpty) return const SizedBox.shrink();
    var done = 0;
    for (final todo in todos) {
      final status = readString(todo['status']) ?? '';
      if (status == 'done' || status == 'completed') done++;
    }
    final visible = _expanded ? todos : todos.take(3).toList(growable: false);
    return Container(
      key: const Key('todo-card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.checklist_rtl, size: 16, color: tokens.brand),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.chatTodoTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$done/${todos.length}',
                key: const Key('todo-progress'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < visible.length; i++)
            _TodoRow(key: ValueKey('todo-item-$i'), todo: visible[i], index: i),
          if (todos.length > 3)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: Key(
                  _expanded ? 'todo-show-less-button' : 'todo-show-all-button',
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? l10n.chatShowLess
                      : l10n.chatTodoShowAll(todos.length),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({super.key, required this.todo, required this.index});

  final Map<String, dynamic> todo;
  final int index;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final title =
        readString(todo['title']) ??
        readString(todo['content']) ??
        readString(todo['text']) ??
        l10n.chatTodoUntitled;
    final status = readString(todo['status']) ?? 'pending';
    final done = status == 'done' || status == 'completed';
    final inProgress = status == 'in_progress' || status == 'inProgress';
    final icon = done
        ? Icons.check_circle
        : inProgress
        ? Icons.timelapse
        : Icons.radio_button_unchecked;
    final color = done
        ? tokens.success
        : inProgress
        ? tokens.brand
        : tokens.textTertiary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: done ? tokens.textTertiary : tokens.textPrimary,
                decoration: done ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 输入区上方 meta 条：模型/thinking pill + 上下文占用圆环。
class ChatMetaBar extends StatelessWidget {
  const ChatMetaBar({
    super.key,
    required this.usage,
    this.modelPillLabel,
    this.onTapModel,
    this.onTapContext,
  });

  final ContextUsage usage;
  final String? modelPillLabel;
  final VoidCallback? onTapModel;
  final VoidCallback? onTapContext;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final label = modelPillLabel?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      color: tokens.bgCanvas,
      child: Row(
        children: [
          Expanded(
            child: label.isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      key: const Key('chat-model-pill'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: onTapModel,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.bgSurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.memory,
                              size: 14,
                              color: tokens.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 14,
                              color: tokens.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          ContextUsageRing(usage: usage, onTap: onTapContext),
        ],
      ),
    );
  }
}
