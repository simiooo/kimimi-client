import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../application/notifications_controller.dart';
import '../domain/app_notification.dart';

/// 通知中心页面：灰底白卡 Muse 排版，大标题在正文流顶部，无顶栏标题。
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, this.onOpenNotification});

  /// 点击通知行时由路由层接管跳转到对应会话。
  final void Function(AppNotificationItem item)? onOpenNotification;

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(notificationsControllerProvider.notifier).ensureLoaded(),
      );
    });
  }

  Future<void> _refresh() {
    return ref.read(notificationsControllerProvider.notifier).refresh();
  }

  void _onTapItem(AppNotificationItem item) {
    unawaited(
      ref.read(notificationsControllerProvider.notifier).markRead(item.id),
    );
    widget.onOpenNotification?.call(item);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return MuseScaffold(
      showBackWhenCanPop: true,
      headerActions: [
        MuseCircleButton(
          key: const ValueKey('notifications-mark-all-read'),
          icon: Icons.done_all_rounded,
          tooltip: l10n.notifMarkAllRead,
          onPressed:
              (state.unreadCount > 0 ||
                  state.visibleItems.any(
                    (item) => item.kind != AppNotificationKinds.running,
                  ))
              ? () => unawaited(
                  ref
                      .read(notificationsControllerProvider.notifier)
                      .markAllRead(),
                )
              : null,
        ),
      ],
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const ValueKey('notifications-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            kMusePagePaddingH,
            0,
            kMusePagePaddingH,
            96,
          ),
          children: [
            Text(
              l10n.navNotifications,
              key: const ValueKey('notifications-heading'),
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            if (state.isOfflineLikeStale)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildStaleBanner(state, l10n),
              ),
            _buildContent(state, l10n, tokens),
          ],
        ),
      ),
    );
  }

  Widget _buildStaleBanner(NotificationsState state, AppLocalizations l10n) {
    return Container(
      key: const ValueKey('notifications-stale-banner'),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              state.errorMessage ?? l10n.notifLoadFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Color(0xFF96590A)),
            ),
          ),
          TextButton(
            key: const ValueKey('notifications-stale-retry'),
            onPressed: () => unawaited(_refresh()),
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    NotificationsState state,
    AppLocalizations l10n,
    KimiTokens tokens,
  ) {
    final visibleItems = state.visibleItems;
    if (visibleItems.isEmpty) {
      if (state.errorMessage != null &&
          state.hasLoaded &&
          state.items.isEmpty) {
        return _buildErrorCard(state, l10n, tokens);
      }
      if (state.isLoading || !state.hasLoaded) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 120),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return _buildEmptyCard(l10n, tokens);
    }
    return MuseGroupCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < visibleItems.length; i++) ...[
            if (i > 0) const MuseRowDivider(indent: 76),
            _buildRow(visibleItems[i], tokens),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorCard(
    NotificationsState state,
    AppLocalizations l10n,
    KimiTokens tokens,
  ) {
    return MuseGroupCard(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 36, color: tokens.textTertiary),
          const SizedBox(height: 12),
          Text(
            state.errorMessage ?? l10n.notifLoadFailed,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: tokens.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const ValueKey('notifications-retry'),
            onPressed: () => unawaited(_refresh()),
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard(AppLocalizations l10n, KimiTokens tokens) {
    return MuseGroupCard(
      padding: const EdgeInsets.all(32),
      child: Column(
        key: const ValueKey('notifications-empty'),
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: tokens.bgMuted,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.notifications_none_rounded,
              size: 40,
              color: tokens.textTertiary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.notifEmptyTitle,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.notifEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(AppNotificationItem item, KimiTokens tokens) {
    final l10n = L10n.of(context);
    return Dismissible(
      key: ValueKey('notification-dismiss-${item.id}'),
      direction: DismissDirection.horizontal,
      resizeDuration: const Duration(milliseconds: 220),
      dismissThresholds: const <DismissDirection, double>{
        DismissDirection.horizontal: 0.35,
      },
      onDismissed: (_) {
        unawaited(
          ref.read(notificationsControllerProvider.notifier).dismiss(item),
        );
      },
      background: _swipeDismissBackground(tokens, l10n),
      secondaryBackground: _swipeDismissBackground(tokens, l10n),
      child: Material(
        color: tokens.bgElevated,
        child: _buildRowBody(item, tokens),
      ),
    );
  }

  Widget _swipeDismissBackground(KimiTokens tokens, AppLocalizations l10n) {
    return Container(
      color: tokens.danger.withValues(alpha: 0.10),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(Icons.delete_outline_rounded, size: 22, color: tokens.danger),
          Text(
            l10n.notifSwipeDismissLabel,
            style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
          ),
          Icon(Icons.delete_outline_rounded, size: 22, color: tokens.danger),
        ],
      ),
    );
  }

  Widget _buildRowBody(AppNotificationItem item, KimiTokens tokens) {
    return InkWell(
      key: ValueKey('notification-item-${item.id}'),
      onTap: () => _onTapItem(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIconBlock(item, tokens),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    textAlign: TextAlign.left,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: item.isUnread
                          ? FontWeight.w600
                          : FontWeight.w500,
                      height: 1.32,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.body,
                    textAlign: TextAlign.left,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.4,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconBlock(AppNotificationItem item, KimiTokens tokens) {
    final Color background;
    final Color foreground;
    final IconData icon;
    switch (item.kind) {
      case AppNotificationKinds.approval:
        background = tokens.brandSoft;
        foreground = tokens.brand;
        icon = Icons.notifications_active_outlined;
      case AppNotificationKinds.question:
        background = tokens.warning.withValues(alpha: 0.14);
        foreground = tokens.warning;
        icon = Icons.help_outline_rounded;
      case AppNotificationKinds.running:
        background = tokens.brandSoft;
        foreground = tokens.brand;
        icon = Icons.bolt_outlined;
      case AppNotificationKinds.completed:
        background = tokens.success.withValues(alpha: 0.14);
        foreground = tokens.success;
        icon = Icons.check_circle_outline_rounded;
      case AppNotificationKinds.error:
        background = tokens.danger.withValues(alpha: 0.14);
        foreground = tokens.danger;
        icon = Icons.error_outline_rounded;
      default:
        background = tokens.brandSoft;
        foreground = tokens.brand;
        icon = Icons.notifications_none_rounded;
    }
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 22, color: foreground),
          ),
          if (item.isUnread)
            Positioned(
              top: -1,
              right: -1,
              child: Container(
                key: ValueKey('notification-unread-dot-${item.id}'),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: tokens.brand,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
