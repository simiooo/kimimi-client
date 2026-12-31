import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../domain/swarm_task_item.dart';

/// 停止子 agent 二次确认对话框。
Future<bool> showSwarmStopConfirmDialog(
  BuildContext context, {
  String? taskTitle,
}) async {
  final title = taskTitle?.trim();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final l10n = L10n.of(dialogContext);
      return AlertDialog(
        title: Text(
          title != null && title.isNotEmpty
              ? l10n.swarmStopDialogTitleWithName(title)
              : l10n.swarmStopDialogTitle,
        ),
        content: Text(
          l10n.swarmStopDialogBody,
          key: const Key('swarm-stop-confirm-message'),
        ),
        actions: [
          TextButton(
            key: const Key('swarm-stop-cancel-button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('swarm-stop-confirm-button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.swarmStopDialogConfirm),
          ),
        ],
      );
    },
    useRootNavigator: true,
  );
  return confirmed == true;
}

String swarmOutcomeSummary(SwarmTaskItem task) => task.statusLabel;
