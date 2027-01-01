import 'package:flutter/foundation.dart';

import '../chat_bubble_attachments.dart';
import '../chat_markdown_image.dart';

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
