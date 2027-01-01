import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import 'fold_common.dart';

/// 系统提示卡：`recovery_feedback` 默认折叠为一行「自动恢复记录 · 原因」。
class SystemNoticeWidget extends StatelessWidget {
  const SystemNoticeWidget({
    super.key,
    required this.entry,
    required this.expanded,
    required this.onToggle,
    this.onRetryNotice,
  });

  final SystemNoticeEntry entry;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String>? onRetryNotice;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    if (entry.kind == 'recovery_feedback') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: ValueKey('notice-toggle-${entry.key}'),
            borderRadius: BorderRadius.circular(tokens.radiusSm),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.restore, size: 16, color: tokens.textTertiary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.chatRecoveryRecord(entry.summaryLine),
                      key: ValueKey('notice-title-${entry.key}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                  foldChevron(expanded, color: tokens.textTertiary),
                ],
              ),
            ),
          ),
          FluidExpand(
            expanded: expanded,
            unmountOnCollapse: true,
            duration: kFoldExpandDuration,
            child: Container(
              key: ValueKey('notice-body-${entry.key}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: ShapeDecoration(
                color: kimiChatCardSurfaceColor(context),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.body.isEmpty ? entry.summaryLine : entry.body,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final isError = entry.severity == 'error';
    final isWarning = entry.severity == 'warning';
    final background = isError
        ? tokens.danger.withValues(alpha: 0.08)
        : isWarning
        ? tokens.warning.withValues(alpha: 0.10)
        : kimiChatCardSurfaceColor(context);
    final foreground = isError
        ? tokens.danger
        : isWarning
        ? tokens.warning
        : tokens.textSecondary;
    final titleColor = isError || isWarning ? foreground : tokens.textPrimary;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(20),
    );
    final retryTarget = entry.noticeId ?? entry.key;
    return Material(
      key: ValueKey('notice-card-${entry.key}'),
      color: background,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('notice-toggle-${entry.key}'),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isError
                        ? Icons.error_outline
                        : isWarning
                        ? Icons.warning_amber_rounded
                        : Icons.info_outline,
                    size: 16,
                    color: foreground,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      entry.title,
                      key: ValueKey('notice-title-${entry.key}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: titleColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isError)
                    IconButton(
                      key: ValueKey('notice-retry-${entry.key}'),
                      tooltip: l10n.commonRetry,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      icon: Icon(Icons.refresh, size: 16, color: foreground),
                      onPressed: onRetryNotice == null
                          ? null
                          : () => onRetryNotice!(retryTarget),
                    ),
                  foldChevron(expanded, color: tokens.textTertiary),
                ],
              ),
              if (entry.summaryLine.isNotEmpty &&
                  entry.summaryLine != entry.title)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    entry.summaryLine,
                    maxLines: expanded ? null : 2,
                    overflow: expanded ? null : TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              FluidExpand(
                expanded: expanded && entry.body.isNotEmpty,
                unmountOnCollapse: true,
                duration: kFoldExpandDuration,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    entry.body,
                    key: ValueKey('notice-body-${entry.key}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
