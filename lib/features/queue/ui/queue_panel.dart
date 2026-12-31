import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../chat/domain/queue_model.dart';
import '../application/queue_panel_controller.dart';
import '../domain/queue_order_utils.dart';
import '../../../l10n/l10n.dart';

/// 队列面板（可嵌入页面，也可配合 [showQueueSheet] 作为 BottomSheet）。
class QueuePanel extends StatefulWidget {
  const QueuePanel({
    super.key,
    this.controller,
    this.queueSnapshot,
    this.queueStream,
    this.commandPort,
    this.sessionId = '',
    this.agentId = 'main',
    this.baseQueueRevProvider,
    this.onReloadQueue,
    this.clock,
    this.staleAfter = const Duration(minutes: 60),
    this.steerCooldown = const Duration(seconds: 3),
    this.onClose,
  });

  final QueuePanelController? controller;
  final QueueSnapshot? queueSnapshot;
  final Stream<QueueSnapshot>? queueStream;
  final SessionCommandPort? commandPort;
  final String sessionId;
  final String agentId;
  final QueueRevProvider? baseQueueRevProvider;
  final QueueReloadCallback? onReloadQueue;
  final DateTime Function()? clock;
  final Duration staleAfter;
  final Duration steerCooldown;
  final VoidCallback? onClose;

  @override
  State<QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends State<QueuePanel> {
  late final QueuePanelController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
    } else {
      _controller = QueuePanelController(
        initialSnapshot: widget.queueSnapshot ?? QueueSnapshot.empty,
        queueStream: widget.queueStream,
        commandPort: widget.commandPort,
        sessionId: widget.sessionId,
        agentId: widget.agentId,
        baseQueueRevProvider: widget.baseQueueRevProvider,
        onReloadQueue: widget.onReloadQueue,
        clock: widget.clock,
        staleAfter: widget.staleAfter,
        steerCooldown: widget.steerCooldown,
      );
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(covariant QueuePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ownsController &&
        widget.queueSnapshot != null &&
        widget.queueSnapshot != oldWidget.queueSnapshot) {
      _controller.applySnapshot(widget.queueSnapshot!);
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _confirmAbortAll() async {
    final count = _controller.items.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = L10n.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.queueWithdrawAllTitle),
          content: Text(l10n.queueWithdrawAllBody(count)),
          actions: [
            TextButton(
              key: const Key('queue-abort-all-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('queue-abort-all-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.queueWithdrawAllConfirm),
            ),
          ],
        );
      },
      useRootNavigator: true,
    );
    if (confirmed == true && mounted) {
      await _controller.abortAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final items = _controller.items;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _QueueToolbar(
              count: items.length,
              isReordering: _controller.isReordering,
              onReload: _controller.reload,
              onAbortAll: items.isEmpty || _controller.isReordering
                  ? null
                  : _confirmAbortAll,
              onClose: widget.onClose,
            ),
            if (_controller.errorMessage != null)
              _QueueBanner(
                key: const Key('queue-error-banner'),
                background: tokens.danger.withValues(alpha: 0.08),
                foreground: tokens.danger,
                icon: Icons.error_outline,
                message: _controller.errorMessage!,
                actions: [
                  if (_controller.hasRetryableReorder)
                    TextButton(
                      key: const Key('queue-retry-reorder-button'),
                      onPressed: _controller.retryLastReorder,
                      child: Text(l10n.commonRetry),
                    ),
                  TextButton(
                    key: const Key('queue-refresh-error-button'),
                    onPressed: _controller.reload,
                    child: Text(l10n.queueRefresh),
                  ),
                ],
              ),
            if (_controller.noticeMessage != null)
              _QueueBanner(
                key: const Key('queue-notice-banner'),
                background: tokens.warning.withValues(alpha: 0.12),
                foreground: tokens.warning,
                icon: Icons.info_outline,
                message: _controller.noticeMessage!,
                actions: [
                  TextButton(
                    key: const Key('queue-refresh-notice-button'),
                    onPressed: _controller.reload,
                    child: Text(l10n.queueRefresh),
                  ),
                  IconButton(
                    tooltip: l10n.queueDismissTooltip,
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: _controller.clearMessages,
                  ),
                ],
              ),
            if (items.isEmpty)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_outlined,
                          size: 36,
                          color: tokens.textTertiary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.queueEmptyTitle,
                          key: const Key('queue-empty-title'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.queueEmptySubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ReorderableListView.builder(
                  key: const Key('queue-reorder-list'),
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: items.length,
                  proxyDecorator: (child, index, animation) {
                    return AnimatedBuilder(
                      animation: animation,
                      builder: (context, child) {
                        final t = Curves.easeOut.transform(animation.value);
                        return Transform.scale(
                          scale: 1 + 0.015 * t,
                          child: Container(
                            decoration: ShapeDecoration(
                              color: Colors.transparent,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              shadows: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x1F000000),
                                  blurRadius: 22,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: child,
                          ),
                        );
                      },
                      child: child,
                    );
                  },
                  onReorderItem: (oldIndex, newIndex) {
                    _controller.reorder(
                      oldIndex,
                      newIndex,
                      alreadyAdjusted: true,
                    );
                  },
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _QueueItemRow(
                      key: ValueKey<String>('queue-item-${item.promptId}'),
                      item: item,
                      index: index,
                      total: items.length,
                      controller: _controller,
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QueueToolbar extends StatelessWidget {
  const _QueueToolbar({
    required this.count,
    required this.isReordering,
    required this.onReload,
    required this.onAbortAll,
    required this.onClose,
  });

  final int count;
  final bool isReordering;
  final VoidCallback onReload;
  final VoidCallback? onAbortAll;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    l10n.queueTitle(count),
                    key: const Key('queue-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isReordering) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tokens.brand,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            key: const Key('queue-reload-button'),
            tooltip: l10n.queueRefresh,
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: onReload,
          ),
          if (onAbortAll != null)
            TextButton(
              key: const Key('queue-abort-all-button'),
              onPressed: onAbortAll,
              child: Text(l10n.queueWithdrawAll),
            ),
          if (onClose != null)
            IconButton(
              key: const Key('queue-close-button'),
              tooltip: l10n.commonClose,
              icon: const Icon(Icons.close, size: 20),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

class _QueueBanner extends StatelessWidget {
  const _QueueBanner({
    super.key,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.message,
    required this.actions,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(color: foreground),
            ),
          ),
          Wrap(spacing: 0, children: actions),
        ],
      ),
    );
  }
}

class _QueueItemRow extends StatelessWidget {
  const _QueueItemRow({
    super.key,
    required this.item,
    required this.index,
    required this.total,
    required this.controller,
  });

  final QueuedPromptItem item;
  final int index;
  final int total;
  final QueuePanelController controller;

  Future<void> _confirmAbort(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = L10n.of(dialogContext);
        final tokens = KimiTokens.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.queueWithdrawTitle),
          content: Text(l10n.queueWithdrawBody),
          actions: [
            TextButton(
              key: const Key('queue-abort-one-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('queue-abort-one-confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.queueWithdrawAllConfirm),
            ),
          ],
        );
      },
      useRootNavigator: true,
    );
    if (confirmed == true) {
      await controller.abortPrompt(item.promptId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final id = item.promptId;
    final steerChecking = item.steer == 'checking';
    final steerRefused = item.steer == 'refused';
    final stale = controller.isStale(item);
    final wait = queueWaitDuration(item, controller.now());
    final dragEnabled =
        !steerChecking && !controller.isBusy(id) && !controller.isReordering;
    final busy = controller.isBusy(id);
    final steering = controller.isSteering(id);
    final canSteer = controller.canSteer(id);
    final skillLabels = <String>[
      for (final skill in item.skills)
        if (queueSkillLabel(skill).isNotEmpty) queueSkillLabel(skill),
    ];
    final preview = item.textPreview.isEmpty
        ? l10n.queueEmptyText
        : item.textPreview;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: ShapeDecoration(
          color: tokens.bgElevated,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IndexBadge(position: index + 1),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (wait != null)
                            Text(
                              l10n.queueWaiting(
                                formatQueueWait(wait, l10n: l10n),
                              ),
                              key: Key('queue-wait-$id'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: stale
                                    ? tokens.warning
                                    : tokens.textTertiary,
                              ),
                            ),
                          if (stale)
                            Tooltip(
                              message: l10n.queueStaleTooltip(
                                controller.staleAfter.inMinutes,
                              ),
                              child: Icon(
                                Icons.alarm,
                                key: Key('queue-stale-$id'),
                                size: 14,
                                color: tokens.warning,
                              ),
                            ),
                          for (final label in skillLabels)
                            _QueueChip(
                              key: Key('queue-skill-$id-$label'),
                              label: label,
                              background: tokens.mentionSkillBg,
                              foreground: tokens.thinking,
                            ),
                          if (steerChecking) ...[
                            _QueueChip(
                              key: Key('queue-steer-checking-$id'),
                              label: l10n.queueSteerChecking,
                              background: tokens.brandSoft,
                              foreground: tokens.brand,
                              leading: SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.6,
                                  color: tokens.brand,
                                ),
                              ),
                            ),
                          ],
                          if (steerRefused)
                            _QueueChip(
                              key: Key('queue-steer-refused-$id'),
                              label: l10n.queueSteerRefused,
                              background: tokens.warning.withValues(
                                alpha: 0.14,
                              ),
                              foreground: tokens.warning,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                ReorderableDragStartListener(
                  index: index,
                  enabled: dragEnabled,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.drag_handle,
                      key: Key('queue-drag-$id'),
                      size: 20,
                      color: dragEnabled
                          ? tokens.textTertiary
                          : tokens.borderSubtle,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  key: Key('queue-steer-$id'),
                  tooltip: steering ? l10n.queueSteering : l10n.queueSteer,
                  onPressed: canSteer ? () => controller.steer(id) : null,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 34,
                  ),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.bolt_rounded,
                    size: 20,
                    color: canSteer ? tokens.brand : null,
                  ),
                  color: tokens.brand,
                  disabledColor: tokens.textTertiary.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: Key('queue-abort-$id'),
                  tooltip: l10n.queueWithdraw,
                  onPressed: busy || !controller.canAbort(id)
                      ? null
                      : () => _confirmAbort(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 34,
                  ),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.undo_rounded, size: 19),
                  color: tokens.danger,
                  disabledColor: tokens.danger.withValues(alpha: 0.3),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IndexBadge extends StatelessWidget {
  const _IndexBadge({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tokens.brandSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$position',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: tokens.brand,
        ),
      ),
    );
  }
}

class _QueueChip extends StatelessWidget {
  const _QueueChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.leading,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 队列 BottomSheet 形态。
class QueueSheet extends StatelessWidget {
  const QueueSheet({
    super.key,
    this.controller,
    this.queueSnapshot,
    this.queueStream,
    this.commandPort,
    this.sessionId = '',
    this.agentId = 'main',
    this.baseQueueRevProvider,
    this.onReloadQueue,
    this.clock,
    this.staleAfter = const Duration(minutes: 60),
    this.steerCooldown = const Duration(seconds: 3),
    this.onClose,
  });

  final QueuePanelController? controller;
  final QueueSnapshot? queueSnapshot;
  final Stream<QueueSnapshot>? queueStream;
  final SessionCommandPort? commandPort;
  final String sessionId;
  final String agentId;
  final QueueRevProvider? baseQueueRevProvider;
  final QueueReloadCallback? onReloadQueue;
  final DateTime Function()? clock;
  final Duration staleAfter;
  final Duration steerCooldown;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final mediaQuery = MediaQuery.of(context);
    final height = (mediaQuery.size.height * 0.72).clamp(280.0, 720.0);
    return SafeArea(
      top: false,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: tokens.bgCanvas,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: QueuePanel(
          controller: controller,
          queueSnapshot: queueSnapshot,
          queueStream: queueStream,
          commandPort: commandPort,
          sessionId: sessionId,
          agentId: agentId,
          baseQueueRevProvider: baseQueueRevProvider,
          onReloadQueue: onReloadQueue,
          clock: clock,
          staleAfter: staleAfter,
          steerCooldown: steerCooldown,
          onClose: onClose ?? () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }
}

/// 弹出队列管理 BottomSheet。
Future<void> showQueueSheet(
  BuildContext context, {
  QueuePanelController? controller,
  QueueSnapshot? queueSnapshot,
  Stream<QueueSnapshot>? queueStream,
  SessionCommandPort? commandPort,
  String sessionId = '',
  String agentId = 'main',
  QueueRevProvider? baseQueueRevProvider,
  QueueReloadCallback? onReloadQueue,
  DateTime Function()? clock,
  Duration staleAfter = const Duration(minutes: 60),
  Duration steerCooldown = const Duration(seconds: 3),
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => QueueSheet(
      controller: controller,
      queueSnapshot: queueSnapshot,
      queueStream: queueStream,
      commandPort: commandPort,
      sessionId: sessionId,
      agentId: agentId,
      baseQueueRevProvider: baseQueueRevProvider,
      onReloadQueue: onReloadQueue,
      clock: clock,
      staleAfter: staleAfter,
      steerCooldown: steerCooldown,
      onClose: () => Navigator.of(sheetContext).maybePop(),
    ),
  );
}
