import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../domain/conversation_domain.dart';
import 'chat_markdown.dart';
import 'chat_models.dart';
import 'chat_view_controller.dart';

/// 时间线条目交互回调集合。
class ChatTimelineActions {
  const ChatTimelineActions({
    this.onForkFromTurn,
    this.onUndoFromTurn,
    this.onRetryPrompt,
    this.onWithdrawPrompt,
    this.onSteerPrompt,
    this.onOpenQueue,
    this.onRetryNotice,
    this.onRefreshHistory,
  });

  final ValueChanged<String>? onForkFromTurn;
  final ValueChanged<String>? onUndoFromTurn;
  final ValueChanged<String>? onRetryPrompt;
  final ValueChanged<String>? onWithdrawPrompt;
  final ValueChanged<String>? onSteerPrompt;
  final VoidCallback? onOpenQueue;
  final ValueChanged<String>? onRetryNotice;
  final VoidCallback? onRefreshHistory;
}

/// 依据 [UiTimelineEntry] 类型分派构建单个条目的 Widget。
Widget buildTimelineEntryWidget(
  BuildContext context,
  UiTimelineEntry entry, {
  required ChatViewController controller,
  ChatTimelineActions actions = const ChatTimelineActions(),
  String locale = 'zh',
}) {
  if (entry is TurnMessageEntry) {
    if (entry.isUser) {
      return _UserMessageWidget(entry: entry, actions: actions);
    }
    return _AssistantMessageWidget(entry: entry);
  }
  if (entry is ThinkingFoldEntry) {
    return ThinkingFoldWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    );
  }
  if (entry is ToolFoldEntry) {
    return ToolFoldWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    );
  }
  if (entry is ActivityRunGroupEntry) {
    return ActivityRunGroupWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      isToolExpanded: controller.isExpanded,
      onToggle: () => controller.toggleExpanded(entry.key),
      onToggleTool: controller.toggleExpanded,
    );
  }
  if (entry is CompactionDividerEntry) {
    return CompactionDividerWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    );
  }
  if (entry is SystemNoticeEntry) {
    return SystemNoticeWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
      onRetryNotice: actions.onRetryNotice,
    );
  }
  if (entry is OptimisticBubbleEntry) {
    return OptimisticBubbleWidget(entry: entry, actions: actions);
  }
  if (entry is QueueInlineEntry) {
    return QueueInlineWidget(entry: entry, onOpenQueue: actions.onOpenQueue);
  }
  return const SizedBox.shrink();
}

/// 独立时间线视图（内部自行投影并展示，供测试与装配层直接使用）。
class ChatTimeline extends StatelessWidget {
  const ChatTimeline({
    super.key,
    required this.controller,
    this.locale = 'zh',
    this.activityRunFolding = true,
    this.actions = const ChatTimelineActions(),
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 16),
    this.header = const <Widget>[],
    this.footer = const <Widget>[],
  });

  final ChatViewController controller;
  final String locale;
  final bool activityRunFolding;
  final ChatTimelineActions actions;
  final EdgeInsetsGeometry padding;
  final List<Widget> header;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final entries = projectTimeline(
          controller.state,
          locale: locale,
          activityRunFolding: activityRunFolding,
        );
        final itemCount = header.length + entries.length + footer.length;
        return ListView.builder(
          padding: padding,
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (index < header.length) return header[index];
            final entryIndex = index - header.length;
            if (entryIndex < entries.length) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: KeyedSubtree(
                  key: ValueKey(entries[entryIndex].key),
                  child: buildTimelineEntryWidget(
                    context,
                    entries[entryIndex],
                    controller: controller,
                    actions: actions,
                    locale: locale,
                  ),
                ),
              );
            }
            return footer[index - header.length - entries.length];
          },
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// 用户 / 助手消息
// -----------------------------------------------------------------------------

class _UserMessageWidget extends StatelessWidget {
  const _UserMessageWidget({required this.entry, required this.actions});

  final TurnMessageEntry entry;
  final ChatTimelineActions actions;

  Future<void> _showMenu(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ListTile(
                key: const Key('user-message-menu-copy'),
                leading: const Icon(Icons.copy, size: 20),
                title: const Text('复制'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: entry.text));
                  Navigator.of(sheetContext).pop();
                },
              ),
              ListTile(
                key: const Key('user-message-menu-fork'),
                leading: const Icon(Icons.call_split, size: 20),
                title: const Text('Fork 从此处分叉'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  actions.onForkFromTurn?.call(entry.turnId);
                },
              ),
              ListTile(
                key: const Key('user-message-menu-undo'),
                leading: const Icon(Icons.undo, size: 20),
                title: const Text('Undo'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  actions.onUndoFromTurn?.call(entry.turnId);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 600
            ? 520.0
            : constraints.maxWidth * 0.86;
        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: GestureDetector(
              key: ValueKey('user-bubble-${entry.itemId}'),
              behavior: HitTestBehavior.opaque,
              onLongPress: () => _showMenu(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: tokens.bgSurface,
                  borderRadius: BorderRadius.circular(tokens.radiusXl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (entry.isSteer)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '插队引导',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: tokens.brand,
                          ),
                        ),
                      ),
                    if (entry.skills.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final skill in entry.skills)
                              _ChipLabel(
                                label: _skillLabel(skill),
                                background: tokens.mentionSkillBg,
                                foreground: tokens.textPrimary,
                              ),
                          ],
                        ),
                      ),
                    if (entry.attachments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final attachment in entry.attachments)
                              _AttachmentChip(attachment: attachment),
                          ],
                        ),
                      ),
                    if (entry.text.isNotEmpty)
                      Text(
                        entry.text,
                        key: ValueKey('user-message-text-${entry.itemId}'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tokens.textPrimary,
                          height: 1.45,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AssistantMessageWidget extends StatelessWidget {
  const _AssistantMessageWidget({required this.entry});

  final TurnMessageEntry entry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: KeyedSubtree(
        key: ValueKey('assistant-message-${entry.itemId}'),
        child: entry.text.isEmpty && entry.isStreaming
            ? Text(
                '正在回复…',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              )
            : ChatMarkdown(entry.text, isStreaming: entry.isStreaming),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.attachment});

  final Map<String, dynamic> attachment;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final label = _attachmentLabel(attachment);
    final isImage = _attachmentIsImage(attachment);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.mentionFileBg,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isImage ? Icons.image_outlined : Icons.attach_file,
            size: 14,
            color: tokens.brand,
          ),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipLabel extends StatelessWidget {
  const _ChipLabel({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}

String _attachmentLabel(Map<String, dynamic> attachment) {
  for (final key in const <String>[
    'name',
    'file_name',
    'filename',
    'title',
    'path',
    'url',
    'mime_type',
    'type',
  ]) {
    final value = attachment[key];
    if (value is String && value.trim().isNotEmpty) {
      final text = value.trim();
      if (key == 'path' || key == 'url') {
        final segments = text.split('/');
        final last = segments.isEmpty ? text : segments.last;
        return last.isEmpty ? text : last;
      }
      return text;
    }
  }
  return '附件';
}

bool _attachmentIsImage(Map<String, dynamic> attachment) {
  final type = (attachment['type'] ?? attachment['mime_type'] ?? '').toString();
  return type.contains('image');
}

String _skillLabel(Map<String, dynamic> skill) {
  final name = skill['name'];
  if (name is String && name.trim().isNotEmpty) return name.trim();
  final skillName = skill['skill'];
  if (skillName is String && skillName.trim().isNotEmpty) {
    return skillName.trim();
  }
  return '技能';
}

// -----------------------------------------------------------------------------
// 思考折叠块
// -----------------------------------------------------------------------------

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
    final title = entry.summaryLine.isNotEmpty
        ? entry.summaryLine
        : (entry.isStreaming ? '正在思考…' : '思考过程');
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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Container(
            key: ValueKey('thinking-body-${entry.itemId}'),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              border: Border(
                left: BorderSide(
                  color: tokens.thinking.withValues(alpha: 0.4),
                  width: 2,
                ),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                child: Text(
                  entry.text.isEmpty ? '（暂无思考内容）' : entry.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 工具折叠块
// -----------------------------------------------------------------------------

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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Container(
            key: ValueKey('tool-body-${entry.itemId}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tokens.toolCardBg,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              border: Border.all(color: tokens.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (paramText.isNotEmpty) ...[
                  _SectionLabel(label: '参数'),
                  _ExpandableText(
                    text: paramText,
                    maxChars: 600,
                    expandKey: ValueKey('tool-input-expand-${entry.itemId}'),
                    mono: true,
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.output.isNotEmpty) ...[
                  _SectionLabel(label: '输出'),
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
                  _SectionLabel(label: '错误', color: tokens.danger),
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
                      '媒体 ${entry.media.length} 项',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (entry.taskId != null && entry.taskId!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '任务 ${entry.taskId}',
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
                    '暂无更多详情',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
              ],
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
          '待审批',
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

IconData _toolIcon(String normalized) {
  if (normalized == 'bash' ||
      normalized == 'shell' ||
      normalized == 'exec' ||
      normalized == 'terminal' ||
      normalized == 'runcommand') {
    return Icons.terminal;
  }
  if (normalized == 'read' || normalized == 'readfile') {
    return Icons.description_outlined;
  }
  if (normalized == 'edit' ||
      normalized == 'write' ||
      normalized == 'multiedit' ||
      normalized == 'create' ||
      normalized == 'strreplace') {
    return Icons.edit_outlined;
  }
  if (normalized == 'grep' ||
      normalized == 'search' ||
      normalized == 'glob' ||
      normalized == 'find' ||
      normalized == 'rg') {
    return Icons.search;
  }
  if (normalized == 'agent' ||
      normalized == 'task' ||
      normalized == 'swarm' ||
      normalized == 'subagent') {
    return Icons.hub_outlined;
  }
  if (normalized == 'plan' ||
      normalized == 'plantool' ||
      normalized == 'exitplanmode' ||
      normalized == 'planreview') {
    return Icons.checklist;
  }
  if (normalized == 'todo' ||
      normalized == 'todowrite' ||
      normalized == 'updateplan' ||
      normalized == 'updatetodos') {
    return Icons.checklist_rtl;
  }
  if (normalized == 'goal' || normalized == 'updategoal') {
    return Icons.flag_outlined;
  }
  if (normalized == 'askquestion' ||
      normalized == 'askuserquestion' ||
      normalized == 'question' ||
      normalized == 'ask') {
    return Icons.help_outline;
  }
  if (normalized == 'skill' || normalized == 'skillactivate') {
    return Icons.auto_awesome_outlined;
  }
  if (normalized.startsWith('mcp')) {
    return Icons.extension_outlined;
  }
  return Icons.build_outlined;
}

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
                _expanded ? '收起' : '展开全部',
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

// -----------------------------------------------------------------------------
// 连续活动分组
// -----------------------------------------------------------------------------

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
                if (entry.isRunning)
                  Padding(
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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Container(
            key: ValueKey('activity-body-${entry.key}'),
            margin: const EdgeInsets.only(bottom: 6, left: 4),
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: tokens.borderSubtle, width: 2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tool in entry.tools)
                  ToolFoldWidget(
                    entry: tool,
                    expanded: isToolExpanded(tool.key),
                    onToggle: () => onToggleTool(tool.key),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 压缩分隔线
// -----------------------------------------------------------------------------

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
                      '已压缩上下文',
                      key: ValueKey('compaction-label-${entry.itemId}'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 14,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: Divider(color: tokens.borderSubtle)),
          ],
        ),
        if (expanded)
          Container(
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
                          entry.trigger == 'manual' ? '手动压缩' : '自动压缩',
                        if (entry.compactedCount != null)
                          '压缩 ${entry.compactedCount} 条',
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
                      '指令：${entry.instruction}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                if (entry.error != null && entry.error!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '压缩失败：${entry.error}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 系统 / 恢复 / 治理提示
// -----------------------------------------------------------------------------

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
                      '自动恢复记录 · ${entry.summaryLine}',
                      key: ValueKey('notice-title-${entry.key}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: tokens.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Container(
              key: ValueKey('notice-body-${entry.key}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusMd),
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
        ],
      );
    }

    final isError = entry.severity == 'error';
    final isWarning = entry.severity == 'warning';
    final background = isError
        ? tokens.danger.withValues(alpha: 0.08)
        : isWarning
        ? tokens.warning.withValues(alpha: 0.10)
        : tokens.bgSurface;
    final foreground = isError
        ? tokens.danger
        : isWarning
        ? tokens.warning
        : tokens.textSecondary;
    final retryTarget = entry.noticeId ?? entry.key;
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: InkWell(
        key: ValueKey('notice-toggle-${entry.key}'),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isError)
                    IconButton(
                      key: ValueKey('notice-retry-${entry.key}'),
                      tooltip: '重试',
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
                  Icon(
                    expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: tokens.textTertiary,
                  ),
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
              if (expanded && entry.body.isNotEmpty)
                Padding(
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
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 乐观气泡 / 内联队列
// -----------------------------------------------------------------------------

/// 乐观发送/排队气泡（带阶段标签与失败/过期操作）。
class OptimisticBubbleWidget extends StatelessWidget {
  const OptimisticBubbleWidget({
    super.key,
    required this.entry,
    this.actions = const ChatTimelineActions(),
  });

  final OptimisticBubbleEntry entry;
  final ChatTimelineActions actions;

  String get _statusLabel {
    if (entry.lateDelivered ||
        entry.phase == OptimisticBubblePhase.lateDelivered) {
      return '已送达（迟到）';
    }
    switch (entry.phase) {
      case OptimisticBubblePhase.sending:
        return '发送中…';
      case OptimisticBubblePhase.queued:
        final pos = entry.queuePosition;
        return pos != null ? '排队中（第 $pos 位）' : '排队中';
      case OptimisticBubblePhase.dispatching:
        return '投递中…';
      case OptimisticBubblePhase.submitted:
        return '已送达';
      case OptimisticBubblePhase.steer:
        return '已插队引导';
      case OptimisticBubblePhase.failed:
        return '发送失败 · 点击重试';
      case OptimisticBubblePhase.withdrawn:
        return '已撤回';
      case OptimisticBubblePhase.stopped:
        return '已停止';
      case OptimisticBubblePhase.expiredToDraft:
        return '已过期，已退回草稿';
      case OptimisticBubblePhase.lateDelivered:
        return '已送达（迟到）';
    }
  }

  Color _statusColor(KimiTokens tokens) {
    switch (entry.phase) {
      case OptimisticBubblePhase.failed:
      case OptimisticBubblePhase.expiredToDraft:
        return tokens.danger;
      case OptimisticBubblePhase.lateDelivered:
      case OptimisticBubblePhase.queued:
      case OptimisticBubblePhase.withdrawn:
      case OptimisticBubblePhase.stopped:
        return tokens.warning;
      default:
        return tokens.textTertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final showRetry =
        entry.canRetry ||
        entry.phase == OptimisticBubblePhase.failed ||
        entry.phase == OptimisticBubblePhase.expiredToDraft;
    final showWithdraw =
        entry.canWithdraw ||
        entry.phase == OptimisticBubblePhase.failed ||
        entry.phase == OptimisticBubblePhase.expiredToDraft;
    final statusColor = _statusColor(tokens);
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              key: ValueKey('optimistic-bubble-${entry.promptId}'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusXl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry.attachmentsPreview.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final attachment in entry.attachmentsPreview)
                            _AttachmentChip(attachment: attachment),
                        ],
                      ),
                    ),
                  if (entry.text.isNotEmpty)
                    Text(
                      entry.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tokens.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 2),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 2,
              children: [
                if (entry.phase == OptimisticBubblePhase.sending ||
                    entry.phase == OptimisticBubblePhase.dispatching)
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.4,
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                Text(
                  _statusLabel +
                      (entry.retryProgressLabel == null
                          ? ''
                          : ' · ${entry.retryProgressLabel}'),
                  key: ValueKey('optimistic-status-${entry.promptId}'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                  ),
                ),
                if (entry.errorMessage != null &&
                    entry.errorMessage!.isNotEmpty &&
                    (entry.phase == OptimisticBubblePhase.failed))
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                      '（${entry.errorMessage}）',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                if (entry.canSteer && actions.onSteerPrompt != null)
                  TextButton(
                    key: ValueKey('optimistic-steer-${entry.promptId}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(36, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => actions.onSteerPrompt!(entry.promptId),
                    child: const Text('插队'),
                  ),
                if (showRetry)
                  TextButton(
                    key: ValueKey('optimistic-retry-${entry.promptId}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(36, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: actions.onRetryPrompt == null
                        ? null
                        : () => actions.onRetryPrompt!(entry.promptId),
                    child: const Text('重试'),
                  ),
                if (showWithdraw)
                  TextButton(
                    key: ValueKey('optimistic-withdraw-${entry.promptId}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(36, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: actions.onWithdrawPrompt == null
                        ? null
                        : () => actions.onWithdrawPrompt!(entry.promptId),
                    child: const Text('撤回'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 未被乐观气泡跟踪的队列项轻量卡。
class QueueInlineWidget extends StatelessWidget {
  const QueueInlineWidget({super.key, required this.entry, this.onOpenQueue});

  final QueueInlineEntry entry;
  final VoidCallback? onOpenQueue;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: InkWell(
        key: ValueKey('queue-inline-${entry.promptId}'),
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        onTap: onOpenQueue,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            border: Border.all(color: tokens.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.queue, size: 14, color: tokens.textTertiary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '前方还有 ${entry.queuePosition} 条排队消息 · 查看队列',
                      key: ValueKey('queue-inline-text-${entry.promptId}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (entry.textPreview.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      entry.textPreview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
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
