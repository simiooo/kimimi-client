import 'package:material_ui/material_ui.dart';

import '../domain/swarm_task_item.dart';

/// 停止子 agent 二次确认对话框。
Future<bool> showSwarmStopConfirmDialog(
  BuildContext context, {
  String? taskTitle,
}) async {
  final title = taskTitle?.trim();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        title != null && title.isNotEmpty ? '停止子 agent「$title」？' : '停止子 agent？',
      ),
      content: const Text(
        '确认停止该子 agent？将尝试优雅停止，若 3 秒内未响应将取消该子 agent 的后续任务。',
        key: Key('swarm-stop-confirm-message'),
      ),
      actions: [
        TextButton(
          key: const Key('swarm-stop-cancel-button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('swarm-stop-confirm-button'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(dialogContext).colorScheme.error,
            foregroundColor: Theme.of(dialogContext).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('确认停止'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

String swarmOutcomeSummary(SwarmTaskItem task) => task.statusLabel;
