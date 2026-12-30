import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../domain/swarm_output_utils.dart';
import '../domain/swarm_task_item.dart';
import 'swarm_dialogs.dart';

/// 子 agent 状态徽标（卡片与详情页共用）。
class SwarmStatusBadge extends StatelessWidget {
  const SwarmStatusBadge({super.key, required this.task, this.compact = false});

  final SwarmTaskItem task;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final style = swarmStatusStyle(task, tokens);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: 3),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (style.showSpinner)
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: style.color,
              ),
            )
          else
            Icon(style.icon, size: 12, color: style.color),
          const SizedBox(width: 4),
          Text(
            task.statusLabelFor(l10n),
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: style.color,
            ),
          ),
        ],
      ),
    );
  }
}

class SwarmStatusStyle {
  const SwarmStatusStyle({
    required this.color,
    required this.icon,
    this.showSpinner = false,
  });

  final Color color;
  final IconData icon;
  final bool showSpinner;
}

SwarmStatusStyle swarmStatusStyle(SwarmTaskItem task, KimiTokens tokens) {
  if (task.isEnded) {
    switch (task.outcome) {
      case 'completed':
        return SwarmStatusStyle(
          color: tokens.success,
          icon: Icons.check_circle,
        );
      case 'failed':
        return SwarmStatusStyle(color: tokens.danger, icon: Icons.error);
      case 'timed_out':
        return SwarmStatusStyle(color: tokens.warning, icon: Icons.timer_off);
      case 'killed':
        return SwarmStatusStyle(color: tokens.textTertiary, icon: Icons.block);
      case 'lost':
      default:
        return SwarmStatusStyle(
          color: tokens.textTertiary,
          icon: Icons.help_outline,
        );
    }
  }
  if (task.isSuspended) {
    return SwarmStatusStyle(
      color: tokens.warning,
      icon: Icons.pause_circle_outline,
    );
  }
  return SwarmStatusStyle(
    color: tokens.brand,
    icon: Icons.autorenew,
    showSpinner: true,
  );
}

/// 单个子 agent 卡片（列表流式卡片）。
class SwarmCard extends StatelessWidget {
  const SwarmCard({
    super.key,
    required this.task,
    this.outputPreview = '',
    this.isStopping = false,
    this.now,
    this.onTap,
    this.onStop,
  });

  final SwarmTaskItem task;
  final String outputPreview;
  final bool isStopping;
  final DateTime? now;
  final VoidCallback? onTap;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final colorScheme = tokens.collaboratorColors;
    final colorSeed = (task.swarmIndex ?? task.taskId.hashCode).abs();
    final accent = colorScheme.isEmpty
        ? tokens.brand
        : colorScheme[colorSeed % colorScheme.length];
    final duration = formatSwarmDuration(
      task.startedAtMs,
      task.endedAtMs,
      now ?? DateTime.now(),
    );
    final preview = task.isEnded
        ? (task.resultSummary?.trim() ?? '')
        : (outputPreview.isNotEmpty
              ? outputPreview
              : latestOutputPreview(task.resultSummary ?? ''));

    return Container(
      key: Key('swarm-card-${task.taskId}'),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('swarm-card-tap-${task.taskId}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        task.kind == 'subagent'
                            ? Icons.smart_toy_outlined
                            : Icons.terminal,
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            task.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _MetaChip(
                                key: Key('swarm-kind-${task.taskId}'),
                                label: task.kindLabelFor(l10n),
                                color: accent,
                              ),
                              if (task.model != null)
                                _MetaChip(
                                  key: Key('swarm-model-${task.taskId}'),
                                  label: task.thinking != null
                                      ? '${task.model} · ${task.thinking}'
                                      : task.model!,
                                  color: tokens.textSecondary,
                                ),
                              if (duration.isNotEmpty)
                                _MetaChip(
                                  key: Key('swarm-duration-${task.taskId}'),
                                  label: duration,
                                  color: tokens.textSecondary,
                                ),
                              if (task.isSuspended)
                                _MetaChip(
                                  key: Key('swarm-phase-${task.taskId}'),
                                  label: task.phaseLabelFor(l10n).isEmpty
                                      ? l10n.swarmPhaseSuspended
                                      : task.phaseLabelFor(l10n),
                                  color: tokens.warning,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SwarmStatusBadge(
                          key: Key('swarm-status-${task.taskId}'),
                          task: task,
                          compact: true,
                        ),
                        if (isStopping && !task.isEnded) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.swarmStoppingShort,
                            key: Key('swarm-stopping-${task.taskId}'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tokens.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.bgMuted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      preview,
                      key: Key('swarm-preview-${task.taskId}'),
                      maxLines: task.isEnded ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (!task.isEnded)
                      TextButton.icon(
                        key: Key('swarm-stop-${task.taskId}'),
                        style: TextButton.styleFrom(
                          foregroundColor: tokens.danger,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.stop_circle_outlined, size: 16),
                        label: Text(
                          isStopping ? l10n.swarmStopping : l10n.swarmStop,
                        ),
                        onPressed: isStopping || onStop == null
                            ? null
                            : () async {
                                final confirmed =
                                    await showSwarmStopConfirmDialog(
                                      context,
                                      taskTitle: task.displayTitle,
                                    );
                                if (confirmed) onStop?.call();
                              },
                      ),
                    const Spacer(),
                    TextButton(
                      key: Key('swarm-detail-${task.taskId}'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onTap,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.swarmDetails,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                          ),
                          const Icon(Icons.chevron_right, size: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}
