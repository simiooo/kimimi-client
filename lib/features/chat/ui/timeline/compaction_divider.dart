import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import '../chat_models.dart';
import 'fold_common.dart';

/// 压缩分隔线 + 默认折叠的摘要卡。
class CompactionDividerWidget extends StatelessWidget {
  const CompactionDividerWidget({
    super.key,
    required this.entry,
    required this.expanded,
    required this.onToggle,
  });

  final CompactionDividerEntry entry;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final summary = entry.summary.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: tokens.borderSubtle)),
            InkWell(
              key: ValueKey('compaction-toggle-${entry.itemId}'),
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.compress, size: 14, color: tokens.textTertiary),
                    const SizedBox(width: 4),
                    Text(
                      l10n.chatCompactionLabel,
                      key: ValueKey('compaction-label-${entry.itemId}'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    foldChevron(expanded, size: 14, color: tokens.textTertiary),
                  ],
                ),
              ),
            ),
            Expanded(child: Divider(color: tokens.borderSubtle)),
          ],
        ),
        FluidExpand(
          expanded: expanded,
          unmountOnCollapse: true,
          duration: kFoldExpandDuration,
          child: Container(
            key: ValueKey('compaction-body-${entry.itemId}'),
            margin: const EdgeInsets.only(top: 6, bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summary.isNotEmpty)
                  Text(
                    summary,
                    key: ValueKey('compaction-summary-${entry.itemId}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.5,
                    ),
                  ),
                if (entry.tokensBefore != null || entry.tokensAfter != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${formatTokenCount(entry.tokensBefore ?? 0)} → '
                      '${formatTokenCount(entry.tokensAfter ?? 0)} tokens',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (entry.trigger != null || entry.compactedCount != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [
                        if (entry.trigger != null)
                          entry.trigger == 'manual'
                              ? l10n.chatCompactionManual
                              : l10n.chatCompactionAuto,
                        if (entry.compactedCount != null)
                          l10n.chatCompactionCount(entry.compactedCount!),
                      ].join(' · '),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (entry.instruction != null &&
                    entry.instruction!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l10n.chatCompactionInstruction(entry.instruction!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                if (entry.error != null && entry.error!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      l10n.chatCompactionFailed('${entry.error}'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
