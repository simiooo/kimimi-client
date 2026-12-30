import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../application/notifications_controller.dart';

/// 底部悬浮栏通知铃铛按钮（由 Shell 接入 `M3FloatingToolbar`）。
///
/// 有未读时叠 `Badge.count` 数字角标（超过 99 显示 `99+`），零未读不显示角标。
FloatingActionButton buildNotificationsBellFab(
  BuildContext context, {
  required int unreadCount,
  required VoidCallback onPressed,
}) {
  final tokens = KimiTokens.of(context);
  final l10n = L10n.of(context);
  final icon = Icon(
    Icons.notifications_none_rounded,
    size: 26,
    color: tokens.textPrimary,
  );
  return FloatingActionButton(
    key: const ValueKey('shell-notifications-fab'),
    tooltip: l10n.navNotifications,
    heroTag: null,
    backgroundColor: tokens.bgElevated,
    foregroundColor: tokens.textPrimary,
    shape: const CircleBorder(),
    elevation: 2,
    onPressed: onPressed,
    child: unreadCount > 0
        ? Badge.count(
            count: unreadCount,
            maxCount: 99,
            backgroundColor: tokens.brand,
            textColor: Colors.white,
            child: icon,
          )
        : icon,
  );
}

/// 平板 NavigationRail 的铃铛入口（带同步未读角标），点击进入通知中心。
class NotificationsRailButton extends ConsumerWidget {
  const NotificationsRailButton({super.key, this.onPressed});

  /// 可选：由路由层接管跳转；为空时默认 `context.push('/notifications')`。
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(notificationsUnreadCountProvider);
    final l10n = L10n.of(context);
    const icon = Icon(Icons.notifications_none_rounded, size: 24);
    return IconButton(
      key: const ValueKey('shell-notifications-rail-button'),
      tooltip: l10n.navNotifications,
      onPressed: onPressed ?? () => context.push('/notifications'),
      icon: unreadCount > 0
          ? Badge.count(count: unreadCount, maxCount: 99, child: icon)
          : icon,
    );
  }
}
