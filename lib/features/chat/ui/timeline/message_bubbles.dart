import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/fluid_expand.dart';
import '../../../../app/ui/gentle_sheet.dart';
import '../../../../app/ui/kimi_mascot_loader.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import '../chat_bubble_attachments.dart';
import '../chat_markdown.dart';
import 'chat_timeline_actions.dart';

class UserMessageBubble extends StatelessWidget {
  const UserMessageBubble({
    super.key,
    required this.entry,
    required this.actions,
  });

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

class AssistantMessageBubble extends StatelessWidget {
  const AssistantMessageBubble({
    super.key,
    required this.entry,
    required this.actions,
  });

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
    final markdown = ChatMarkdown(
      entry.text,
      key: ValueKey('assistant-md-${entry.itemId}'),
      isStreaming: entry.isStreaming,
      hostId: actions.hostId,
      sessionId: actions.sessionId,
      workspaceId: actions.workspaceId,
      imageBytesLoader: actions.imageBytesLoader,
    );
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
              child: RepaintBoundary(
                child: reduceMotion
                    ? (entry.text.isEmpty && entry.isStreaming
                          ? KimiLogoLoadingIndicator(
                              text: l10n.chatAssistantReplying,
                            )
                          : markdown)
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              alignment: AlignmentDirectional.topStart,
                              children: <Widget>[
                                ...previousChildren,
                                ?currentChild,
                              ],
                            ),
                        child: entry.text.isEmpty && entry.isStreaming
                            ? KimiLogoLoadingIndicator(
                                key: ValueKey(
                                  'assistant-loading-${entry.itemId}',
                                ),
                                text: l10n.chatAssistantReplying,
                              )
                            : markdown,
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
