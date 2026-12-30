import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../application/focused_session_provider.dart';
import '../application/notifications_controller.dart';
import '../application/notifications_live_bridge.dart';
import '../domain/app_notification.dart';

/// 前台浮动提醒卡宿主：包住应用主体，收到实时前台提醒时在顶部浮出卡片。
///
/// 无提醒时只透传 [child]，不遮挡底层手势。
class NotificationsAlertHost extends ConsumerStatefulWidget {
  const NotificationsAlertHost({
    super.key,
    required this.child,
    this.onOpenNotification,
  });

  final Widget child;

  /// 点击提醒卡时由装配层接管跳转到对应会话。
  final void Function(AppNotificationItem item)? onOpenNotification;

  @override
  ConsumerState<NotificationsAlertHost> createState() =>
      _NotificationsAlertHostState();
}

class _NotificationsAlertHostState
    extends ConsumerState<NotificationsAlertHost> {
  static const Duration _autoDismissAfter = Duration(seconds: 4);

  StreamSubscription<AppNotificationItem>? _subscription;
  Timer? _dismissTimer;
  AppNotificationItem? _current;

  @override
  void initState() {
    super.initState();
    final bridge = ref.read(notificationsLiveBridgeProvider);
    _subscription = bridge.foregroundAlerts.listen(_onAlert);
  }

  void _onAlert(AppNotificationItem item) {
    if (!mounted) return;
    if (_isViewing(item)) {
      try {
        ref
            .read(notificationsControllerProvider.notifier)
            .markSessionRead(item.hostId, item.sessionId);
      } catch (_) {}
      return;
    }
    setState(() => _current = item);
    _dismissTimer?.cancel();
    _dismissTimer = Timer(_autoDismissAfter, () {
      _dismissTimer = null;
      if (!mounted) return;
      setState(() => _current = null);
    });
  }

  bool _isViewing(AppNotificationItem item) {
    try {
      return ref
          .read(focusedSessionProvider)
          .isViewing(item.hostId, item.sessionId);
    } catch (_) {
      return false;
    }
  }

  void _dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!mounted) return;
    if (_current != null) {
      setState(() => _current = null);
    }
  }

  void _open(AppNotificationItem item) {
    final pending = ref
        .read(notificationsControllerProvider.notifier)
        .markRead(item.id);
    unawaited(pending.catchError((Object _) {}));
    _dismiss();
    widget.onOpenNotification?.call(item);
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel().catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final viewing = ref.watch(focusedSessionProvider);
    if (current != null &&
        viewing.isViewing(current.hostId, current.sessionId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final active = _current;
        if (active == null) return;
        if (_isViewing(active)) {
          _dismiss();
        }
      });
    }
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (current != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 16,
            right: 16,
            child: _AlertCard(
              item: current,
              onTap: () => _open(current),
              onClose: _dismiss,
            ),
          ),
      ],
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.item,
    required this.onTap,
    required this.onClose,
  });

  final AppNotificationItem item;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final (IconData icon, Color iconColor) = switch (item.kind) {
      AppNotificationKinds.approval => (
        Icons.notifications_active_outlined,
        tokens.brand,
      ),
      AppNotificationKinds.question => (
        Icons.help_outline_rounded,
        tokens.brand,
      ),
      AppNotificationKinds.completed => (
        Icons.check_circle_outline_rounded,
        tokens.success,
      ),
      AppNotificationKinds.error => (
        Icons.error_outline_rounded,
        tokens.danger,
      ),
      _ => (Icons.notifications_none_rounded, tokens.brand),
    };
    return Container(
      key: const ValueKey('foreground-alert-card'),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(26),
        boxShadow: kFloatingSoftShadow,
      ),
      child: MuseGroupCard(
        radius: 26,
        color: tokens.bgElevated,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 24, color: iconColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          textAlign: TextAlign.left,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.body,
                          textAlign: TextAlign.left,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const ValueKey('foreground-alert-close'),
                    onPressed: onClose,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: tokens.textTertiary,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
