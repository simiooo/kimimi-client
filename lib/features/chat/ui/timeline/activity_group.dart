import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../domain/conversation_domain.dart';
import 'fold_common.dart';
import 'tool_fold.dart';

/// 连续工具调用汇总行（默认折叠；展开后显示子工具条目与左竖线缩进）。
class ActivityRunGroupWidget extends StatelessWidget {
  const ActivityRunGroupWidget({
    super.key,
    required this.entry,
    required this.expanded,
    required this.isToolExpanded,
    required this.onToggle,
    required this.onToggleTool,
  });

  final ActivityRunGroupEntry entry;
  final bool expanded;
  final bool Function(String key) isToolExpanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onToggleTool;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final duration = entry.durationLabel;
    final title = duration == null || duration.isEmpty
        ? entry.title
        : '${entry.title} · $duration';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          key: ValueKey('activity-toggle-${entry.key}'),
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                AnimatedSize(
                  duration:
                      MediaQuery.maybeOf(context)?.disableAnimations ?? false
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: entry.isRunning
                      ? Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: SizedBox(
                            key: ValueKey('activity-running-${entry.key}'),
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.6,
                              color: tokens.brand,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Expanded(
                  child: Text(
                    title,
                    key: ValueKey('activity-title-${entry.key}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                      fontSize: tokens.fontSm,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                foldChevron(expanded, color: tokens.textTertiary),
              ],
            ),
          ),
        ),
        FluidExpand(
          expanded: expanded,
          unmountOnCollapse: true,
          duration: kFoldExpandDuration,
          child: Padding(
            key: ValueKey('activity-body-${entry.key}'),
            padding: const EdgeInsets.only(bottom: 6, left: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tool in entry.tools)
                  ToolFoldWidget(
                    key: ValueKey('activity-tool-${tool.key}'),
                    entry: tool,
                    expanded: isToolExpanded(tool.key),
                    onToggle: () => onToggleTool(tool.key),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
