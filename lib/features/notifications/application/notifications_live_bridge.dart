// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/di/host_runtime.dart';
import '../../../app/services/app_services.dart';
import '../../../core/connection/gateway_socket.dart';
import '../../../core/db/daos.dart';
import '../../../core/deep_link/session_deep_link.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/hosts_feature.dart';
import '../data/system_notification_gateway.dart';
import '../domain/app_notification.dart';
import 'focused_session_provider.dart';
import 'notifications_controller.dart';

/// 单会话的 summary 状态快照。
class _SummaryState {
  const _SummaryState({
    required this.pending,
    required this.approvalCount,
    required this.questionCount,
    required this.activity,
    required this.busy,
    required this.outcome,
  });

  factory _SummaryState.fromSummary(Map<String, dynamic> summary) {
    final pendingRaw = _asString(summary['pending_interaction']).trim();
    final pending = pendingRaw == 'none' ? '' : pendingRaw;
    final outcomeRaw = _asString(summary['last_turn_outcome']).trim();
    final outcome = switch (outcomeRaw) {
      'completed' || 'failed' || 'interrupted' => outcomeRaw,
      _ => '',
    };
    return _SummaryState(
      pending: pending,
      approvalCount: _asInt(summary['pending_approval_count']),
      questionCount: _asInt(summary['pending_question_count']),
      activity: _asString(summary['activity']).trim(),
      busy: summary['busy'] == true,
      outcome: outcome,
    );
  }

  final String pending;
  final int approvalCount;
  final int questionCount;
  final String activity;
  final bool busy;
  final String outcome;
}

/// 纯逻辑检测器：对比相邻两次会话 summary，产出需要提醒的通知条目。
///
/// 首次见到某个 `(hostId, sessionId)` 只建立基线，不触发通知；之后每次 summary
/// 更新最多产生 1 条通知，优先级 `permission > error > completed`。
class NotificationTransitionDetector {
  NotificationTransitionDetector({
    required this.onNotification,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final void Function(AppNotificationItem item) onNotification;
  final DateTime Function() _now;

  final Set<String> _baselineDone = <String>{};
  final Map<String, _SummaryState> _prev = <String, _SummaryState>{};
  final Set<String> _emittedIds = <String>{};
  static const int _maxEmittedIds = 500;

  /// 清空全部基线，下一次 summary 重新只建立基线。
  void reset() {
    _baselineDone.clear();
    _prev.clear();
    _emittedIds.clear();
  }

  void handleSummary(String hostId, Map<String, dynamic> summary) {
    if (hostId.isEmpty) return;
    final sessionId = _asString(summary['session_id'] ?? summary['id']).trim();
    if (sessionId.isEmpty) return;

    final key = '$hostId:$sessionId';
    final next = _SummaryState.fromSummary(summary);
    final prev = _prev[key];
    _prev[key] = next;
    _baselineDone.add(key);
    if (prev == null) return;

    final updatedAtRaw = _asInt(summary['updated_at_ms']);
    final updatedAtMs = updatedAtRaw > 0
        ? updatedAtRaw
        : _now().millisecondsSinceEpoch;
    final titleRaw = _asString(summary['title']).trim();
    final title = titleRaw.isNotEmpty
        ? titleRaw
        : L10n.current.sessUntitledSession;
    final workspaceId = _asString(summary['workspace_id']).trim();
    final l10n = L10n.current;

    AppNotificationItem build({
      required String id,
      required String kind,
      required String body,
    }) {
      return AppNotificationItem(
        id: id,
        hostId: hostId,
        sessionId: sessionId,
        workspaceId: workspaceId,
        title: title,
        body: body,
        kind: kind,
        updatedAtMs: updatedAtMs,
      );
    }

    final busyDropped = prev.busy && !next.busy;

    if (next.pending == 'approval' &&
        (prev.pending != 'approval' ||
            next.approvalCount > prev.approvalCount)) {
      _emit(
        build(
          id: 'live-appr:$hostId:$sessionId:${next.approvalCount}:$updatedAtMs',
          kind: AppNotificationKinds.approval,
          body: l10n.notifLiveApprovalBody,
        ),
      );
      return;
    }
    if (next.pending == 'question' &&
        (prev.pending != 'question' ||
            next.questionCount > prev.questionCount)) {
      _emit(
        build(
          id: 'live-ask:$hostId:$sessionId:${next.questionCount}:$updatedAtMs',
          kind: AppNotificationKinds.question,
          body: l10n.notifLiveQuestionBody,
        ),
      );
      return;
    }
    if (next.outcome == 'failed' && (prev.outcome != 'failed' || busyDropped)) {
      _emit(
        build(
          id: 'live-err:$hostId:$sessionId:$updatedAtMs',
          kind: AppNotificationKinds.error,
          body: l10n.notifLiveErrorBody,
        ),
      );
      return;
    }
    if (next.outcome == 'interrupted' &&
        (prev.outcome != 'interrupted' || busyDropped)) {
      _emit(
        build(
          id: 'live-err:$hostId:$sessionId:$updatedAtMs',
          kind: AppNotificationKinds.error,
          body: l10n.notifLiveInterruptedBody,
        ),
      );
      return;
    }
    final completedByOutcome =
        next.outcome == 'completed' &&
        (prev.outcome != 'completed' || busyDropped);
    final completedByBackground =
        prev.activity == 'background' && next.activity == 'idle';
    if (completedByOutcome || completedByBackground) {
      final background = prev.activity == 'background';
      _emit(
        build(
          id: 'live-done:$hostId:$sessionId:$updatedAtMs',
          kind: AppNotificationKinds.completed,
          body: background
              ? l10n.notifLiveBgDoneBody
              : l10n.notifLiveTurnDoneBody,
        ),
      );
    }
  }

  void _emit(AppNotificationItem item) {
    if (!_emittedIds.add(item.id)) return;
    if (_emittedIds.length > _maxEmittedIds) {
      final keep = _emittedIds.toList(growable: false);
      _emittedIds
        ..clear()
        ..addAll(keep.sublist(keep.length ~/ 2));
    }
    onNotification(item);
  }
}

class _HostLiveConnection {
  _HostLiveConnection({
    required this.baseUrl,
    required this.socket,
    required this.subscription,
  });

  final String baseUrl;
  final GatewaySocket socket;
  final StreamSubscription<Map<String, dynamic>> subscription;

  Future<void> dispose() async {
    try {
      await subscription.cancel();
    } catch (_) {}
    try {
      socket.dispose();
    } catch (_) {}
  }
}

/// 实时通知桥：为每台已配置的 Gateway 电脑自建轻量 WS 连接接收
/// `session_summary.updated`，驱动前台提醒与系统通知栏，并写入通知中心。
class NotificationsLiveBridge {
  NotificationsLiveBridge({
    required AppServices services,
    required SystemNotificationGateway systemNotifications,
    required Future<void> Function(AppNotificationItem item) onUpsertItem,
    Future<void> Function()? onRefresh,
    NotificationTransitionDetector? detector,
    Future<void> Function(String payload)? openDeepLink,
    this.foregroundOverride,
    this.isSessionBeingViewed,
    this.hostScanInterval = const Duration(seconds: 10),
    this.refreshInterval = const Duration(seconds: 45),
  }) : _services = services,
       _systemNotifications = systemNotifications,
       _onUpsertItem = onUpsertItem,
       _onRefresh = onRefresh,
       _openDeepLink = openDeepLink,
       _injectedDetector = detector;

  final AppServices _services;
  final SystemNotificationGateway _systemNotifications;
  final Future<void> Function(AppNotificationItem item) _onUpsertItem;
  final Future<void> Function()? _onRefresh;
  final NotificationTransitionDetector? _injectedDetector;

  /// 可选：测试或上层显式覆盖前后台判定。
  bool Function()? foregroundOverride;

  /// 可选：判断某会话此刻是否正被用户前台查看；为 true 时抑制提醒。
  bool Function(String hostId, String sessionId)? isSessionBeingViewed;

  final Duration hostScanInterval;
  final Duration refreshInterval;

  late final NotificationTransitionDetector _detector =
      _injectedDetector ??
      NotificationTransitionDetector(onNotification: deliverNotificationItem);

  final StreamController<AppNotificationItem> _foregroundAlerts =
      StreamController<AppNotificationItem>.broadcast();
  final Map<String, _HostLiveConnection> _connections =
      <String, _HostLiveConnection>{};

  Future<void> Function(String payload)? _openDeepLink;
  Timer? _hostScanTimer;
  Timer? _refreshTimer;
  Timer? _launchPayloadTimer;
  Future<void>? _permissionFuture;
  Future<void>? _disposeFuture;
  bool _started = false;
  bool _disposed = false;

  /// 前台浮动提醒流：仅在前台时推送进入。
  Stream<AppNotificationItem> get foregroundAlerts => _foregroundAlerts.stream;

  /// 底层检测器（便于测试断言基线状态）。
  NotificationTransitionDetector get detector => _detector;

  /// 系统通知被点击时的深链回调；未设置时回落到 [AppServices.handleDeepLink]。
  void setOpenDeepLink(Future<void> Function(String payload)? callback) {
    _openDeepLink = callback;
  }

  /// 初始化系统通知并（生产环境）建立 WS 连接与兜底定时器；幂等。
  Future<void> start() async {
    if (_disposed || _started) return;
    _started = true;
    try {
      await _systemNotifications.initialize(
        onOpenPayload: (payload) async {
          await _dispatchOpenPayload(payload);
        },
      );
    } catch (_) {}
    if (_disposed) return;
    if (!_services.enableNetworkIO) return;
    await _syncHostsFromDb();
    if (_disposed) return;
    _hostScanTimer = Timer.periodic(hostScanInterval, (_) {
      if (_disposed) return;
      unawaited(_syncHostsFromDb());
    });
    _refreshTimer = Timer.periodic(refreshInterval, (_) {
      if (_disposed) return;
      final refresh = _onRefresh;
      if (refresh == null) return;
      unawaited(refresh().catchError((Object _) {}));
    });
    _launchPayloadTimer = Timer(const Duration(milliseconds: 300), () {
      _launchPayloadTimer = null;
      if (_disposed) return;
      unawaited(deliverInitialLaunchPayload());
    });
  }

  /// 取出冷启动时点击系统通知带来的 payload 并跳转；幂等。
  Future<void> deliverInitialLaunchPayload() async {
    if (_disposed) return;
    String? payload;
    try {
      payload = await _systemNotifications.consumeInitialLaunchPayload();
    } catch (_) {
      payload = null;
    }
    if (_disposed) return;
    if (payload == null || payload.isEmpty) return;
    await _dispatchOpenPayload(payload);
  }

  Future<void> _dispatchOpenPayload(String payload) async {
    if (_disposed) return;
    try {
      final handler = _openDeepLink;
      if (handler != null) {
        await handler(payload);
      } else {
        await _services.handleDeepLink(payload);
      }
    } catch (_) {}
  }

  /// 公开的 summary 入口（供 socket 监听与测试直接调用）。
  void handleSummaryEvent(String hostId, Map<String, dynamic> summary) {
    if (_disposed) return;
    _detector.handleSummary(hostId, summary);
  }

  /// `handleSummaryEvent` 的别名。
  void handleSessionSummary(String hostId, Map<String, dynamic> summary) {
    handleSummaryEvent(hostId, summary);
  }

  /// 处理一帧原始 WS JSON；仅关心 `session_summary.updated`。
  void handleSocketFrame(String hostId, Map<String, dynamic> frame) {
    if (_disposed) return;
    if (frame['type'] != 'session_summary.updated') return;
    final payloadRaw = frame['payload'];
    if (payloadRaw is! Map) return;
    final payload = Map<String, dynamic>.from(payloadRaw);
    final summaryRaw = payload['summary'];
    final Map<String, dynamic> summary;
    if (summaryRaw is Map) {
      summary = Map<String, dynamic>.from(summaryRaw);
    } else {
      summary = Map<String, dynamic>.from(payload)..remove('summary');
    }
    final sessionId =
        _nonEmpty(payload['session_id']) ??
        _nonEmpty(summary['session_id']) ??
        _nonEmpty(summary['id']);
    if (sessionId == null) return;
    summary['session_id'] = sessionId;
    _detector.handleSummary(hostId, summary);
  }

  /// 投递一条实时通知：写入通知中心，并按前/后台分流提醒方式。
  ///
  /// 前台且用户正在查看同电脑同会话时只写入通知中心（由控制器立即标已读），
  /// 不弹顶部提醒横幅也不发系统通知。
  void deliverNotificationItem(AppNotificationItem item) {
    if (_disposed) return;
    final foreground = _isForeground;
    final suppress = foreground && _isItemForViewedSession(item);
    unawaited(
      Future<void>.sync(() => _onUpsertItem(item)).catchError((Object _) {}),
    );
    if (suppress) return;
    if (foreground) {
      if (!_foregroundAlerts.isClosed) {
        _foregroundAlerts.add(item);
      }
      return;
    }
    unawaited(_deliverSystemAlert(item));
  }

  bool _isItemForViewedSession(AppNotificationItem item) {
    final callback = isSessionBeingViewed;
    if (callback == null) return false;
    final hostId = item.hostId.trim();
    final sessionId = item.sessionId.trim();
    if (hostId.isEmpty || sessionId.isEmpty) return false;
    try {
      return callback(hostId, sessionId);
    } catch (_) {
      return false;
    }
  }

  bool get _isForeground {
    final override = foregroundOverride;
    if (override != null) return override();
    try {
      final state = WidgetsBinding.instance.lifecycleState;
      return state == null || state == AppLifecycleState.resumed;
    } catch (_) {
      return true;
    }
  }

  Future<void> _deliverSystemAlert(AppNotificationItem item) async {
    await (_permissionFuture ??= _ensurePermissionOnce());
    if (_disposed) return;
    try {
      final payload = buildSessionDeepLink(
        hostId: item.hostId,
        sessionId: item.sessionId,
        workspaceId: item.workspaceId.trim().isNotEmpty
            ? item.workspaceId
            : null,
        focusInteraction:
            item.kind == AppNotificationKinds.approval ||
            item.kind == AppNotificationKinds.question,
      );
      await _systemNotifications.showAlert(
        id: item.id,
        title: item.title,
        body: item.body,
        payload: payload,
      );
    } catch (_) {}
  }

  Future<void> _ensurePermissionOnce() async {
    try {
      await _systemNotifications.ensurePermission();
    } catch (_) {}
  }

  Future<void> _syncHostsFromDb() async {
    if (_disposed || !_services.enableNetworkIO) return;
    final List<AppHostProfile> hosts;
    try {
      final rows = await HostProfileRepository(_services.db).listHosts();
      hosts = <AppHostProfile>[
        for (final row in rows) AppHostProfile.fromRow(row),
      ];
    } catch (_) {
      return;
    }
    if (_disposed) return;

    final desired = <String, AppHostProfile>{};
    for (final host in hosts) {
      if (!host.enabled) continue;
      if (host.mode != HostMode.gateway) continue;
      final baseUrl = host.preferredBaseUrl?.trim() ?? '';
      if (baseUrl.isEmpty) continue;
      desired[host.hostId] = host;
    }

    for (final hostId in _connections.keys.toList(growable: false)) {
      final existing = _connections[hostId];
      if (existing == null) continue;
      final target = desired[hostId];
      final targetBaseUrl = target?.preferredBaseUrl?.trim() ?? '';
      if (target == null || targetBaseUrl != existing.baseUrl) {
        _connections.remove(hostId);
        unawaited(existing.dispose());
      }
    }

    for (final entry in desired.entries) {
      if (_connections.containsKey(entry.key)) continue;
      final connection = _createConnection(entry.value);
      _connections[entry.key] = connection;
      unawaited(connection.socket.connect().catchError((Object _) {}));
    }
  }

  _HostLiveConnection _createConnection(AppHostProfile host) {
    final hostId = host.hostId;
    final baseUrl = host.preferredBaseUrl!.trim();
    final socket = GatewaySocket(
      urlBuilder: () => buildGatewayWsUri(baseUrl),
      tokenProvider: () => _services.readAccessToken(hostId),
      authMode: WsAuthMode.header,
      onAuthRequired: () => _services.refreshHostToken(hostId),
    );
    final subscription = socket.frames.listen(
      (frame) => handleSocketFrame(hostId, frame),
      onError: (Object _, StackTrace _) {},
    );
    return _HostLiveConnection(
      baseUrl: baseUrl,
      socket: socket,
      subscription: subscription,
    );
  }

  /// 释放所有 socket、订阅、Timer 与流控制器；幂等，之后调用安全。
  Future<void> dispose() {
    final existing = _disposeFuture;
    if (existing != null) return existing;
    final future = _dispose();
    _disposeFuture = future;
    return future;
  }

  Future<void> _dispose() async {
    _disposed = true;
    _hostScanTimer?.cancel();
    _hostScanTimer = null;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _launchPayloadTimer?.cancel();
    _launchPayloadTimer = null;
    final connections = _connections.values.toList(growable: false);
    _connections.clear();
    for (final connection in connections) {
      try {
        await connection.dispose();
      } catch (_) {}
    }
    _detector.reset();
    if (!_foregroundAlerts.isClosed) {
      try {
        await _foregroundAlerts.close();
      } catch (_) {}
    }
  }
}

/// 实时通知桥 provider。由 CTO 在应用启动装配处显式调用 `start()`。
final notificationsLiveBridgeProvider = Provider<NotificationsLiveBridge>((
  ref,
) {
  final bridge = NotificationsLiveBridge(
    services: ref.watch(appServicesProvider),
    systemNotifications: ref.watch(systemNotificationGatewayProvider),
    isSessionBeingViewed: (hostId, sessionId) {
      if (!ref.mounted) return false;
      try {
        return ref.read(focusedSessionProvider).isViewing(hostId, sessionId);
      } catch (_) {
        return false;
      }
    },
    onUpsertItem: (item) async {
      if (!ref.mounted) return;
      await ref
          .read(notificationsControllerProvider.notifier)
          .upsertLiveNotification(item);
    },
    onRefresh: () async {
      if (!ref.mounted) return;
      await ref.read(notificationsControllerProvider.notifier).refresh();
    },
  );
  bridge.setOpenDeepLink((payload) async {
    if (!ref.mounted) return;
    await ref.read(appServicesProvider).handleDeepLink(payload);
  });
  ref.onDispose(() => unawaited(bridge.dispose()));
  return bridge;
});

String _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

String? _nonEmpty(Object? raw) {
  final value = _asString(raw).trim();
  return value.isEmpty ? null : value;
}

int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}
