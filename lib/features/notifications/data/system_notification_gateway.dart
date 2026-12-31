import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/l10n.dart';

/// 系统通知栏网关：隔离原生通知插件调用，测试可注入 fake。
abstract class SystemNotificationGateway {
  Future<void> initialize({
    required Future<void> Function(String payload) onOpenPayload,
  });

  Future<bool> ensurePermission();

  Future<void> showAlert({
    required String id,
    required String title,
    required String body,
    required String payload,
  });

  Future<String?> consumeInitialLaunchPayload();
}

/// 非移动端平台与测试环境使用的空实现。
class NullSystemNotificationGateway implements SystemNotificationGateway {
  const NullSystemNotificationGateway();

  @override
  Future<void> initialize({
    required Future<void> Function(String payload) onOpenPayload,
  }) async {}

  @override
  Future<bool> ensurePermission() async => false;

  @override
  Future<void> showAlert({
    required String id,
    required String title,
    required String body,
    required String payload,
  }) async {}

  @override
  Future<String?> consumeInitialLaunchPayload() async => null;
}

/// 基于 `flutter_local_notifications` 的生产实现；所有插件调用均吞掉异常。
class FlutterLocalNotificationGateway implements SystemNotificationGateway {
  FlutterLocalNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'kimimi_session_alerts';
  static const String _androidIcon = 'ic_notification';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initFuture;
  Future<void> Function(String payload)? _onOpenPayload;
  String? _initialPayload;
  bool _initialConsumed = false;

  @override
  Future<void> initialize({
    required Future<void> Function(String payload) onOpenPayload,
  }) {
    _onOpenPayload = onOpenPayload;
    return _initFuture ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleResponse,
      );
    } catch (_) {}
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp) {
        final payload = details.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          _initialPayload = payload;
        }
      }
    } catch (_) {}
  }

  void _handleResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    final callback = _onOpenPayload;
    if (callback == null) return;
    try {
      unawaited(callback(payload).catchError((Object _) {}));
    } catch (_) {}
  }

  @override
  Future<bool> ensurePermission() async {
    try {
      await _initFuture;
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        return granted ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final granted = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showAlert({
    required String id,
    required String title,
    required String body,
    required String payload,
  }) async {
    try {
      await _initFuture;
      final channelName = L10n.current.notifLiveChannelName;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channelName,
          channelDescription: channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _androidIcon,
        ),
        iOS: const DarwinNotificationDetails(),
      );
      await _plugin.show(
        id: id.hashCode & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (_) {}
  }

  @override
  Future<String?> consumeInitialLaunchPayload() async {
    try {
      await _initFuture;
    } catch (_) {}
    if (_initialConsumed) return null;
    final payload = _initialPayload;
    if (payload == null || payload.isEmpty) return null;
    _initialConsumed = true;
    _initialPayload = null;
    return payload;
  }
}

/// 系统通知网关 provider：仅移动端启用真实插件，其余平台走空实现。
final systemNotificationGatewayProvider = Provider<SystemNotificationGateway>((
  ref,
) {
  if (kIsWeb) return const NullSystemNotificationGateway();
  if (Platform.isAndroid || Platform.isIOS) {
    return FlutterLocalNotificationGateway();
  }
  return const NullSystemNotificationGateway();
});

/// 系统通知栏撤回扩展（不修改接口签名，既有 fake 实现无需改动）。
extension SystemNotificationCancellation on SystemNotificationGateway {
  Future<void> cancelNotification(String id) async {
    if (id.isEmpty || this is! FlutterLocalNotificationGateway) return;
    final gw = this as FlutterLocalNotificationGateway;
    try {
      await gw._initFuture;
      await gw._plugin.cancel(id: id.hashCode & 0x7fffffff);
    } catch (_) {}
  }

  Future<void> cancelAllNotifications() async {
    if (this is! FlutterLocalNotificationGateway) return;
    final gw = this as FlutterLocalNotificationGateway;
    try {
      await gw._initFuture;
      await gw._plugin.cancelAll();
    } catch (_) {}
  }
}
