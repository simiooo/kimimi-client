import 'package:material_ui/material_ui.dart';

import '../../domain/conversation_domain.dart';
import '../chat_view_controller.dart';
import 'activity_group.dart';
import 'chat_timeline_actions.dart';
import 'compaction_divider.dart';
import 'message_bubbles.dart';
import 'optimistic_bubble.dart';
import 'system_notice.dart';
import 'thinking_fold.dart';
import 'tool_fold.dart';

/// 依据 [UiTimelineEntry] 类型分派构建单个条目的 Widget。
Widget buildTimelineEntryWidget(
  BuildContext context,
  UiTimelineEntry entry, {
  required ChatViewController controller,
  ChatTimelineActions actions = const ChatTimelineActions(),
  String locale = 'zh',
}) {
  return switch (entry) {
    TurnMessageEntry() =>
      entry.isUser
          ? UserMessageBubble(entry: entry, actions: actions)
          : AssistantMessageBubble(entry: entry, actions: actions),
    ThinkingFoldEntry() => ThinkingFoldWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    ),
    ToolFoldEntry() => ToolFoldWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    ),
    ActivityRunGroupEntry() => ActivityRunGroupWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      isToolExpanded: controller.isExpanded,
      onToggle: () => controller.toggleExpanded(entry.key),
      onToggleTool: controller.toggleExpanded,
    ),
    CompactionDividerEntry() => CompactionDividerWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
    ),
    SystemNoticeEntry() => SystemNoticeWidget(
      entry: entry,
      expanded: controller.isExpanded(entry.key),
      onToggle: () => controller.toggleExpanded(entry.key),
      onRetryNotice: actions.onRetryNotice,
    ),
    OptimisticBubbleEntry() => OptimisticBubbleWidget(
      entry: entry,
      actions: actions,
    ),
    QueueInlineEntry() => const SizedBox.shrink(),
  };
}
