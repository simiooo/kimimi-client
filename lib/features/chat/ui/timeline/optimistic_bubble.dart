import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/conversation_domain.dart';
import '../chat_bubble_attachments.dart';
import 'chat_timeline_actions.dart';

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
    if (entry.lateDelivered) return l10n.chatOptimisticLateDelivered;
    return switch (entry.phase) {
      OptimisticBubblePhase.sending => l10n.chatOptimisticSending,
      OptimisticBubblePhase.queued =>
        entry.queuePosition != null
            ? l10n.chatOptimisticQueuedAt(entry.queuePosition!)
            : l10n.chatOptimisticQueued,
      OptimisticBubblePhase.dispatching => l10n.chatOptimisticDispatching,
      OptimisticBubblePhase.submitted => l10n.chatOptimisticSubmitted,
      OptimisticBubblePhase.steer => l10n.chatOptimisticSteer,
      OptimisticBubblePhase.failed => l10n.chatOptimisticFailed,
      OptimisticBubblePhase.withdrawn => l10n.chatOptimisticWithdrawn,
      OptimisticBubblePhase.stopped => l10n.chatOptimisticStopped,
      OptimisticBubblePhase.expiredToDraft => l10n.chatOptimisticExpired,
      OptimisticBubblePhase.lateDelivered => l10n.chatOptimisticLateDelivered,
    };
  }

  Color _statusColor(KimiTokens tokens) => switch (entry.phase) {
    OptimisticBubblePhase.failed ||
    OptimisticBubblePhase.expiredToDraft => tokens.danger,
    OptimisticBubblePhase.lateDelivered ||
    OptimisticBubblePhase.queued ||
    OptimisticBubblePhase.withdrawn ||
    OptimisticBubblePhase.stopped => tokens.warning,
    _ => tokens.textTertiary,
  };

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
