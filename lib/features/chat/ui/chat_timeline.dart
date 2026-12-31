import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/fluid_expand.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../app/ui/kimi_mascot_loader.dart';
import '../../../l10n/l10n.dart';
import '../domain/conversation_domain.dart';
import 'chat_markdown.dart';
import 'chat_bubble_attachments.dart';
import 'chat_markdown_image.dart';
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
    this.hostId,
    this.sessionId,
    this.workspaceId,
    this.imageBytesLoader,
    this.bubbleAttachmentMetaLoader,
  });

  final ValueChanged<String>? onForkFromTurn;
  final ValueChanged<String>? onUndoFromTurn;
  final ValueChanged<String>? onRetryPrompt;
  final ValueChanged<String>? onWithdrawPrompt;
  final ValueChanged<String>? onSteerPrompt;
  final VoidCallback? onOpenQueue;
  final ValueChanged<String>? onRetryNotice;
  final VoidCallback? onRefreshHistory;
  final String? hostId;
  final String? sessionId;
  final String? workspaceId;
  final ChatImageBytesLoader? imageBytesLoader;
  final BubbleAttachmentMetaLoader? bubbleAttachmentMetaLoader;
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
    return _AssistantMessageWidget(entry: entry, actions: actions);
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
        final effectiveLocale = resolveChatLocale(context, locale);
        final entries = projectTimeline(
          controller.state,
          locale: effectiveLocale,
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
                    locale: effectiveLocale,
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
      useRootNavigator: true,
      builder: (sheetContext) {
        final l10n = L10n.of(sheetContext);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ListTile(
                key: const Key('user-message-menu-copy'),
                leading: const Icon(Icons.copy, size: 20),
                title: Text(l10n.chatCopy),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: entry.text));
                  Navigator.of(sheetContext).pop();
                },
              ),
              ListTile(
                key: const Key('user-message-menu-fork'),
                leading: const Icon(Icons.call_split, size: 20),
                title: Text(l10n.chatForkFromHere),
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
    final l10n = L10n.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 600
            ? 520.0
            : constraints.maxWidth * 0.86;
        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  key: ValueKey('user-bubble-${entry.itemId}'),
                  behavior: HitTestBehavior.opaque,
                  onSecondaryTap: () => _showMenu(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: ShapeDecoration(
                      color: tokens.bgElevated,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusLg),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (entry.isSteer)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              l10n.chatSteerBadge,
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
                                    label: _skillLabel(skill, l10n),
                                    background: tokens.mentionSkillBg,
                                    foreground: tokens.textPrimary,
                                  ),
                              ],
                            ),
                          ),
                        if (entry.attachments.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: BubbleAttachmentGallery(
                              attachments: entry.attachments,
                              hostId: actions.hostId,
                              sessionId: actions.sessionId,
                              workspaceId: actions.workspaceId,
                              loadBytes: actions.imageBytesLoader,
                              metaLoader: actions.bubbleAttachmentMetaLoader,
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
                if (entry.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        InkWell(
                          key: ValueKey('user-message-copy-${entry.itemId}'),
                          onTap: () => Clipboard.setData(
                            ClipboardData(text: entry.text),
                          ),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              Icons.copy_rounded,
                              size: 15,
                              color: tokens.textTertiary,
                            ),
                          ),
                        ),
                        InkWell(
                          key: ValueKey('user-message-more-${entry.itemId}'),
                          onTap: () => _showMenu(context),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              Icons.more_horiz_rounded,
                              size: 17,
                              color: tokens.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AssistantMessageWidget extends StatelessWidget {
  const _AssistantMessageWidget({required this.entry, required this.actions});

  final TurnMessageEntry entry;
  final ChatTimelineActions actions;

  Future<void> _showCopyMenu(BuildContext context) async {
    final text = entry.text;
    if (text.isEmpty) return;
    final l10n = L10n.of(context);
    await showGentleSheet<void>(
      context,
      child: Builder(
        builder: (menuContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: ValueKey('assistant-menu-copy-${entry.itemId}'),
              leading: const Icon(Icons.copy_rounded, size: 20),
              title: Text(l10n.chatCopy),
              onTap: () {
                Clipboard.setData(ClipboardData(text: text));
                Navigator.of(menuContext).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final showActions = !entry.isStreaming && entry.text.isNotEmpty;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Align(
      alignment: Alignment.centerLeft,
      child: KeyedSubtree(
        key: ValueKey('assistant-message-${entry.itemId}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            GestureDetector(
              onSecondaryTap: entry.text.isEmpty
                  ? null
                  : () => _showCopyMenu(context),
              child: reduceMotion
                  ? (entry.text.isEmpty && entry.isStreaming
                        ? KimiLogoLoadingIndicator(
                            text: l10n.chatAssistantReplying,
                          )
                        : ChatMarkdown(
                            entry.text,
                            isStreaming: entry.isStreaming,
                            hostId: actions.hostId,
                            sessionId: actions.sessionId,
                            workspaceId: actions.workspaceId,
                            imageBytesLoader: actions.imageBytesLoader,
                          ))
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: AlignmentDirectional.topStart,
                        children: <Widget>[...previousChildren, ?currentChild],
                      ),
                      child: entry.text.isEmpty && entry.isStreaming
                          ? KimiLogoLoadingIndicator(
                              key: ValueKey(
                                'assistant-loading-${entry.itemId}',
                              ),
                              text: l10n.chatAssistantReplying,
                            )
                          : ChatMarkdown(
                              key: ValueKey('assistant-md-${entry.itemId}'),
                              entry.text,
                              isStreaming: entry.isStreaming,
                              hostId: actions.hostId,
                              sessionId: actions.sessionId,
                              workspaceId: actions.workspaceId,
                              imageBytesLoader: actions.imageBytesLoader,
                            ),
                    ),
            ),
            if (entry.text.isNotEmpty)
              FluidExpand(
                expanded: showActions,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _AssistantActionFooter(
                    key: ValueKey('assistant-actions-${entry.itemId}'),
                    itemId: entry.itemId,
                    text: entry.text,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AssistantActionFooter extends StatefulWidget {
  const _AssistantActionFooter({
    super.key,
    required this.itemId,
    required this.text,
  });

  final String itemId;
  final String text;

  @override
  State<_AssistantActionFooter> createState() => _AssistantActionFooterState();
}

class _AssistantActionFooterState extends State<_AssistantActionFooter> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    _timer?.cancel();
    setState(() => _copied = true);
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return InkWell(
      key: ValueKey('assistant-copy-${widget.itemId}'),
      onTap: _copy,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: Tooltip(
          message: l10n.chatCopy,
          child: Icon(
            _copied ? Icons.check_rounded : Icons.copy_rounded,
            size: 15,
            color: _copied ? tokens.success : tokens.textTertiary,
          ),
        ),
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

String _skillLabel(Map<String, dynamic> skill, AppLocalizations l10n) {
  final name = skill['name'];
  if (name is String && name.trim().isNotEmpty) return name.trim();
  final skillName = skill['skill'];
  if (skillName is String && skillName.trim().isNotEmpty) {
    return skillName.trim();
  }
  return l10n.chatSkillFallback;
}

// -----------------------------------------------------------------------------
// 折叠块通用展开过渡
// -----------------------------------------------------------------------------

/// 折叠块展开过渡：收起时立即从 Widget 树移除正文；展开时正文立即挂载并从顶部
/// 以 200ms easeOutCubic 展开高度与淡入，动画期间保持固定包裹结构避免重挂载。
/// 展开完成后 `heightFactor` 保持 1，正文内部后续流式增长不会重启入场动画。
class _FoldTransition extends StatefulWidget {
  const _FoldTransition({required this.expanded, required this.child});

  final bool expanded;
  final Widget child;

  @override
  State<_FoldTransition> createState() => _FoldTransitionState();
}

class _FoldTransitionState extends State<_FoldTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: widget.expanded ? 1.0 : 0.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant _FoldTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.expanded) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!oldWidget.expanded) {
      if (_reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.expanded) return const SizedBox.shrink();
    return ClipRect(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = Curves.easeOutCubic
              .transform(_controller.value)
              .clamp(0.0, 1.0);
          return Align(
            alignment: Alignment.topLeft,
            widthFactor: 1.0,
            heightFactor: progress,
            child: Opacity(opacity: progress, child: child),
          );
        },
        child: widget.child,
      ),
    );
  }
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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        _FoldTransition(
          expanded: expanded,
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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        _FoldTransition(
          expanded: expanded,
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
                Icon(
                  expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        _FoldTransition(
          expanded: expanded,
          child: Container(
            key: ValueKey('activity-body-${entry.key}'),
            margin: const EdgeInsets.only(bottom: 6, left: 4),
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(),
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
        _FoldTransition(
          expanded: expanded,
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
                  Icon(
                    expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: tokens.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          _FoldTransition(
            expanded: expanded,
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
              _FoldTransition(
                expanded: expanded && entry.body.isNotEmpty,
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

  String _statusLabel(AppLocalizations l10n) {
    if (entry.lateDelivered ||
        entry.phase == OptimisticBubblePhase.lateDelivered) {
      return l10n.chatOptimisticLateDelivered;
    }
    switch (entry.phase) {
      case OptimisticBubblePhase.sending:
        return l10n.chatOptimisticSending;
      case OptimisticBubblePhase.queued:
        final pos = entry.queuePosition;
        return pos != null
            ? l10n.chatOptimisticQueuedAt(pos)
            : l10n.chatOptimisticQueued;
      case OptimisticBubblePhase.dispatching:
        return l10n.chatOptimisticDispatching;
      case OptimisticBubblePhase.submitted:
        return l10n.chatOptimisticSubmitted;
      case OptimisticBubblePhase.steer:
        return l10n.chatOptimisticSteer;
      case OptimisticBubblePhase.failed:
        return l10n.chatOptimisticFailed;
      case OptimisticBubblePhase.withdrawn:
        return l10n.chatOptimisticWithdrawn;
      case OptimisticBubblePhase.stopped:
        return l10n.chatOptimisticStopped;
      case OptimisticBubblePhase.expiredToDraft:
        return l10n.chatOptimisticExpired;
      case OptimisticBubblePhase.lateDelivered:
        return l10n.chatOptimisticLateDelivered;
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
    final l10n = L10n.of(context);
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: ShapeDecoration(
                color: tokens.bgElevated,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry.attachmentsPreview.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: BubbleAttachmentGallery(
                        attachments: entry.attachmentsPreview,
                        hostId: actions.hostId,
                        sessionId: actions.sessionId,
                        workspaceId: actions.workspaceId,
                        loadBytes: actions.imageBytesLoader,
                        metaLoader: actions.bubbleAttachmentMetaLoader,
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
                  _statusLabel(l10n) +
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
                      l10n.chatErrorInParens(entry.errorMessage!),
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
                    child: Text(l10n.chatSteerAction),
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
                    child: Text(l10n.commonRetry),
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
                    child: Text(l10n.chatWithdraw),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
