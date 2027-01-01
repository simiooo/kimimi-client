import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import 'fold_common.dart';

/// 单个工具调用折叠行（折叠态只渲染一行，展开后显示参数与输出）。
class ToolFoldWidget extends StatelessWidget {
  const ToolFoldWidget({
    super.key,
    required this.entry,
    required this.expanded,
    required this.onToggle,
  });

  final ToolFoldEntry entry;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final status = _ToolStatusIcon(entry: entry);
    final duration = entry.durationLabel;
    final paramText = _toolParamText(entry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          key: ValueKey('tool-toggle-${entry.itemId}'),
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  _toolIcon(entry.normalizedToolName),
                  size: 16,
                  color: entry.isError ? tokens.danger : tokens.textSecondary,
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    entry.toolName.isEmpty ? 'tool' : entry.toolName,
                    key: ValueKey('tool-name-${entry.itemId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: entry.isError
                          ? tokens.danger
                          : tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    entry.summary,
                    key: ValueKey('tool-summary-${entry.itemId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: entry.isError
                          ? tokens.danger
                          : tokens.textTertiary,
                    ),
                  ),
                ),
                if (duration != null && duration.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      duration,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                status,
                const SizedBox(width: 2),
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
            key: ValueKey('tool-body-${entry.itemId}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tokens.toolCardBg,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (paramText.isNotEmpty) ...[
                  _SectionLabel(label: l10n.chatToolParams),
                  _ExpandableText(
                    text: paramText,
                    maxChars: 600,
                    expandKey: ValueKey('tool-input-expand-${entry.itemId}'),
                    mono: true,
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.output.isNotEmpty) ...[
                  _SectionLabel(label: l10n.chatToolOutput),
                  _ExpandableText(
                    text: entry.output,
                    maxChars: 1500,
                    expandKey: ValueKey('tool-output-expand-${entry.itemId}'),
                    mono: true,
                    textKey: ValueKey('tool-output-${entry.itemId}'),
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.error != null && entry.error!.isNotEmpty) ...[
                  _SectionLabel(
                    label: l10n.chatToolError,
                    color: tokens.danger,
                  ),
                  Text(
                    entry.error!,
                    key: ValueKey('tool-error-${entry.itemId}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.danger,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.note != null && entry.note!.isNotEmpty) ...[
                  Text(
                    entry.note!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.media.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      l10n.chatToolMediaCount(entry.media.length),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (entry.taskId != null && entry.taskId!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      l10n.chatToolTaskId(entry.taskId!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (paramText.isEmpty &&
                    entry.output.isEmpty &&
                    (entry.error == null || entry.error!.isEmpty) &&
                    (entry.note == null || entry.note!.isEmpty) &&
                    entry.media.isEmpty)
                  Text(
                    l10n.chatToolNoDetails,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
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

class _ToolStatusIcon extends StatelessWidget {
  const _ToolStatusIcon({required this.entry});

  final ToolFoldEntry entry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    if (entry.isError) {
      return Icon(
        Icons.cancel,
        key: ValueKey('tool-status-error-${entry.itemId}'),
        size: 15,
        color: tokens.danger,
      );
    }
    if (entry.isAwaitingApproval) {
      return Container(
        key: ValueKey('tool-status-awaiting-${entry.itemId}'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: tokens.warning.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          l10n.chatToolAwaitingApproval,
          style: TextStyle(
            fontSize: tokens.fontXs - 1,
            color: tokens.warning,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    if (entry.isRunning) {
      return SizedBox(
        key: ValueKey('tool-status-running-${entry.itemId}'),
        width: 13,
        height: 13,
        child: CircularProgressIndicator(strokeWidth: 1.8, color: tokens.brand),
      );
    }
    return Icon(
      Icons.check,
      key: ValueKey('tool-status-ok-${entry.itemId}'),
      size: 15,
      color: tokens.success,
    );
  }
}

String _toolParamText(ToolFoldEntry entry) {
  if (entry.inputText.trim().isNotEmpty) return entry.inputText.trim();
  final input = entry.input;
  if (input != null) {
    if (input is String) return input.trim();
    try {
      return const JsonEncoder.withIndent('  ').convert(input);
    } catch (_) {
      return input.toString();
    }
  }
  final fields = entry.fields;
  if (fields != null && fields.isNotEmpty) {
    try {
      return const JsonEncoder.withIndent('  ').convert(fields);
    } catch (_) {
      return fields.toString();
    }
  }
  return '';
}

IconData _toolIcon(String normalized) => switch (normalized) {
  'bash' || 'shell' || 'exec' || 'terminal' || 'runcommand' => Icons.terminal,
  'read' || 'readfile' => Icons.description_outlined,
  'edit' ||
  'write' ||
  'multiedit' ||
  'create' ||
  'strreplace' => Icons.edit_outlined,
  'grep' || 'search' || 'glob' || 'find' || 'rg' => Icons.search,
  'agent' || 'task' || 'swarm' || 'subagent' => Icons.hub_outlined,
  'plan' || 'plantool' || 'exitplanmode' || 'planreview' => Icons.checklist,
  'todo' || 'todowrite' || 'updateplan' || 'updatetodos' => Icons.checklist_rtl,
  'goal' || 'updategoal' => Icons.flag_outlined,
  'askquestion' ||
  'askuserquestion' ||
  'question' ||
  'ask' => Icons.help_outline,
  'skill' || 'skillactivate' => Icons.auto_awesome_outlined,
  _ when normalized.startsWith('mcp') => Icons.extension_outlined,
  _ => Icons.build_outlined,
};

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color ?? tokens.textTertiary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText({
    required this.text,
    required this.maxChars,
    this.expandKey,
    this.textKey,
    this.mono = false,
  });

  final String text;
  final int maxChars;
  final Key? expandKey;
  final Key? textKey;
  final bool mono;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final truncated = widget.text.length > widget.maxChars;
    final display = truncated && !_expanded
        ? '${widget.text.substring(0, widget.maxChars)}…'
        : widget.text;
    final style = theme.textTheme.bodySmall?.copyWith(
      color: tokens.textSecondary,
      height: 1.45,
      fontFamily: widget.mono ? 'monospace' : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(display, key: widget.textKey, style: style),
        if (truncated)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: InkWell(
              key: widget.expandKey,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded ? l10n.chatShowLess : l10n.chatShowAll,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
