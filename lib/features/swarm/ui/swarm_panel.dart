import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../application/swarm_controller.dart';
import '../domain/swarm_output_utils.dart';
import '../domain/swarm_task_item.dart';
import 'swarm_card.dart';

/// 纯组件形态的 Swarm 子 agent 列表（单列/双列响应式布局）。
class SwarmListView extends StatelessWidget {
  const SwarmListView({
    super.key,
    required this.tasks,
    this.outputs = const <String, String>{},
    this.stoppingIds = const <String>{},
    this.onOpenTaskDetail,
    this.onStopTask,
    this.now,
  });

  final List<SwarmTaskItem> tasks;
  final Map<String, String> outputs;
  final Set<String> stoppingIds;
  final ValueChanged<SwarmTaskItem>? onOpenTaskDetail;
  final ValueChanged<SwarmTaskItem>? onStopTask;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final running = tasks.where((task) => task.status == 'running').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              Icon(Icons.hub_outlined, size: 16, color: tokens.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.swarmSummary(running, tasks.length),
                  key: const Key('swarm-summary-bar'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (tasks.isEmpty)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.hub_outlined,
                      size: 36,
                      color: tokens.textTertiary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.swarmEmptyTitle,
                      key: const Key('swarm-empty-title'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.swarmEmptySubtitle,
                      key: const Key('swarm-empty-subtitle'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final twoColumns = constraints.maxWidth >= 700;
                if (!twoColumns) {
                  return ListView.separated(
                    key: const Key('swarm-list-single'),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _buildCard(tasks[index]),
                  );
                }
                final rowCount = (tasks.length / 2).ceil();
                return ListView.separated(
                  key: const Key('swarm-list-grid'),
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: rowCount,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, rowIndex) {
                    final leftIndex = rowIndex * 2;
                    final rightIndex = leftIndex + 1;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildCard(tasks[leftIndex])),
                        const SizedBox(width: 10),
                        Expanded(
                          child: rightIndex < tasks.length
                              ? _buildCard(tasks[rightIndex])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildCard(SwarmTaskItem task) {
    return SwarmCard(
      key: Key('swarm-card-slot-${task.taskId}'),
      task: task,
      outputPreview: latestOutputPreview(outputs[task.taskId] ?? ''),
      isStopping: stoppingIds.contains(task.taskId),
      now: now,
      onTap: onOpenTaskDetail == null ? null : () => onOpenTaskDetail!(task),
      onStop: onStopTask == null ? null : () => onStopTask!(task),
    );
  }
}

/// 绑定 [SwarmController] 的 Swarm 面板（手机全屏页 / 平板侧栏复用）。
class SwarmPanel extends StatelessWidget {
  const SwarmPanel({
    super.key,
    this.controller,
    this.tasks,
    this.outputs = const <String, String>{},
    this.stoppingIds = const <String>{},
    this.onOpenTaskDetail,
    this.onStopTask,
    this.now,
  });

  final SwarmController? controller;
  final List<SwarmTaskItem>? tasks;
  final Map<String, String> outputs;
  final Set<String> stoppingIds;
  final ValueChanged<SwarmTaskItem>? onOpenTaskDetail;
  final ValueChanged<SwarmTaskItem>? onStopTask;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null) {
      return SwarmListView(
        tasks: tasks ?? const <SwarmTaskItem>[],
        outputs: outputs,
        stoppingIds: stoppingIds,
        onOpenTaskDetail: onOpenTaskDetail,
        onStopTask: onStopTask,
        now: now,
      );
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        return SwarmListView(
          tasks: ctrl.swarmTasks,
          outputs: ctrl.outputs,
          stoppingIds: ctrl.stoppingIds,
          now: now ?? ctrl.clock(),
          onOpenTaskDetail: onOpenTaskDetail,
          onStopTask: onStopTask ?? (task) => ctrl.stopTask(task.taskId),
        );
      },
    );
  }
}
