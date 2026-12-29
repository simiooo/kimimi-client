import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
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
    final String text;
    var showSpinner = false;
    switch (data.kind) {
      case ConnectionBannerKind.reconnecting:
        text = data.message ?? '连接中断，正在重连…';
        showSpinner = true;
        break;
      case ConnectionBannerKind.offline:
        if (data.outboxPendingCount > 0) {
          text = '离线中，消息将保存在本机并在恢复后自动发送';
        } else {
          text = data.message ?? '当前离线，请检查网络连接';
        }
        break;
      case ConnectionBannerKind.stale:
        text = data.message ?? '连接不稳定，正在同步状态…';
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
            child: const Text('立即重连'),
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

  String? _phaseLabel() {
    final retry = state.retryInfo;
    switch (status.phase) {
      case ConversationPhase.idle:
        return null;
      case ConversationPhase.thinking:
        return '思考中…';
      case ConversationPhase.generating:
        return '正在生成回复';
      case ConversationPhase.toolRunning:
        final tool = status.activeToolName;
        return tool != null && tool.isNotEmpty ? '正在运行工具 · $tool' : '正在运行工具';
      case ConversationPhase.awaitingApproval:
        return status.pendingInteractionKind == 'question'
            ? '等待你的回答'
            : '等待你的确认';
      case ConversationPhase.retrying:
        final attempt = status.retryAttempt ?? retry?.attempt ?? 1;
        return '连接中断，第 $attempt 次重试…';
      case ConversationPhase.compacting:
        return '压缩上下文中';
      case ConversationPhase.scheduledCompaction:
        return '已安排压缩，将在本轮结束后执行';
      case ConversationPhase.stopping:
        return '正在停止…';
      case ConversationPhase.interrupted:
        return '已停止';
      case ConversationPhase.failed:
        return '回复失败';
      case ConversationPhase.failedRecoverable:
        return '回复失败，可重试';
      case ConversationPhase.backgroundRunning:
        final count = status.backgroundTaskCount;
        return count > 0 ? '后台任务运行中 · $count 个' : '后台任务运行中';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final retry = state.retryInfo;
    final queuedCount = state.queue.queued.length;
    final label = _phaseLabel();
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
                    '连接中断，第 ${retry.attempt} 次重试…',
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
                    '$remainingSeconds 秒后重试',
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
                        '排队等待 $queuedCount 条',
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
              child: const Text('立即重试'),
            ),
          if (showStopButton)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: IconButton(
                key: const Key('chat-stop-button'),
                tooltip: '停止',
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

  String _statusLabel(String status) {
    switch (status) {
      case 'active':
      case 'running':
        return '进行中';
      case 'paused':
        return '已暂停';
      case 'completed':
      case 'done':
        return '已完成';
      case 'cancelled':
      case 'canceled':
        return '已取消';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final objective =
        readString(goal['objective']) ?? readString(goal['title']) ?? '未命名目标';
    final status = readString(goal['status']) ?? 'active';
    final criterion = readString(goal['completion_criterion']);
    final turnsUsed = readInt(goal['turns_used']);
    final tokensUsed = readInt(goal['tokens_used']);
    final wallClockMs = readInt(goal['wall_clock_ms']);
    final stats = <String>[
      if (turnsUsed != null) '轮次 $turnsUsed',
      if (tokensUsed != null) 'tokens ${formatTokenCount(tokensUsed)}',
      if (wallClockMs != null)
        '用时 ${formatDurationLabel(wallClockMs) ?? '${wallClockMs}ms'}',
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
                '目标',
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
                  _statusLabel(status),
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
                child: const Text('暂停'),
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
                child: const Text('恢复'),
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
                child: const Text('取消'),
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
                  '任务清单',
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
                  _expanded ? '收起' : '查看全部 ${todos.length} 项',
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
    final title =
        readString(todo['title']) ??
        readString(todo['content']) ??
        readString(todo['text']) ??
        '未命名任务';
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
