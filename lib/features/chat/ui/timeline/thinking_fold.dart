import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import 'fold_common.dart';

/// 思考块（默认折叠，折叠态正文不 mount 到 Widget 树）。
class ThinkingFoldWidget extends StatelessWidget {
  const ThinkingFoldWidget({
    super.key,
    required this.entry,
    required this.expanded,
    required this.onToggle,
  });

  final ThinkingFoldEntry entry;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final title = entry.summaryLine.isNotEmpty
        ? entry.summaryLine
        : (entry.isStreaming
              ? l10n.chatThinkingStreaming
              : l10n.chatThinkingDone);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          key: ValueKey('thinking-toggle-${entry.itemId}'),
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  Icons.psychology_outlined,
                  size: 16,
                  color: tokens.thinking.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    key: ValueKey('thinking-title-${entry.itemId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                      fontSize: tokens.fontSm,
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
            key: ValueKey('thinking-body-${entry.itemId}'),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                child: Text(
                  entry.text.isEmpty ? l10n.chatThinkingEmpty : entry.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
