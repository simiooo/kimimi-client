import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../composer/domain/composer_models.dart' show EditorPresence;
import '../domain/collab_models.dart';

/// 轻量协同状态徽章：显示同步状态、在线人数与「正在输入」提示。
class CollabStatusChip extends StatelessWidget {
  const CollabStatusChip({
    super.key,
    required this.syncStatus,
    this.editors = const <EditorPresence>[],
    this.onTap,
  });

  final CollabSyncStatus syncStatus;
  final List<EditorPresence> editors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = L10n.of(context);
    final separator = l10n.localeName.startsWith('zh') ? '、' : ', ';
    final statusColor = _statusColor(colorScheme);
    final typingNames = <String>[
      for (final editor in editors)
        if (editor.isTyping && editor.name.trim().isNotEmpty)
          editor.name.trim(),
    ];
    final presenceLabel = typingNames.isNotEmpty
        ? l10n.collabTypingSummary(typingNames.join(separator))
        : (editors.isNotEmpty ? l10n.collabOnlineCount(editors.length) : '');

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_statusIcon, size: 14, color: statusColor),
          const SizedBox(width: 4),
          Text(
            syncStatus.localizedLabel(l10n),
            key: const Key('collab-status-label'),
            style: theme.textTheme.labelSmall?.copyWith(color: statusColor),
          ),
          if (editors.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            Icon(
              Icons.people_outline,
              size: 14,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 3),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                presenceLabel,
                key: const Key('collab-presence-label'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: typingNames.isNotEmpty
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final child = DecoratedBox(
      key: const Key('collab-status-chip'),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: content,
    );

    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: child,
    );
  }

  IconData get _statusIcon {
    switch (syncStatus) {
      case CollabSyncStatus.idle:
        return Icons.cloud_off_outlined;
      case CollabSyncStatus.syncing:
        return Icons.sync;
      case CollabSyncStatus.synced:
        return Icons.cloud_done_outlined;
      case CollabSyncStatus.offline:
        return Icons.cloud_off_outlined;
      case CollabSyncStatus.readOnly:
        return Icons.visibility_outlined;
      case CollabSyncStatus.error:
        return Icons.error_outline;
    }
  }

  Color _statusColor(ColorScheme colorScheme) {
    switch (syncStatus) {
      case CollabSyncStatus.idle:
      case CollabSyncStatus.offline:
        return colorScheme.outline;
      case CollabSyncStatus.syncing:
        return colorScheme.primary;
      case CollabSyncStatus.synced:
        return Colors.green.shade700;
      case CollabSyncStatus.readOnly:
        return colorScheme.secondary;
      case CollabSyncStatus.error:
        return colorScheme.error;
    }
  }
}
