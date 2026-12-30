import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';

import '../../app/assembly/support/assembly_support.dart';

class _FakeSystemNotificationGateway implements SystemNotificationGateway {
  int initializeCalls = 0;
  int permissionCalls = 0;
  bool permissionResult = true;
  Future<void> Function(String payload)? onOpenPayload;
  final List<Map<String, String>> alerts = <Map<String, String>>[];
  String? initialLaunchPayload;
  int consumeCalls = 0;

  @override
  Future<void> initialize({
    required Future<void> Function(String payload) onOpenPayload,
  }) async {
    initializeCalls++;
    this.onOpenPayload = onOpenPayload;
  }

  @override
  Future<bool> ensurePermission() async {
    permissionCalls++;
    return permissionResult;
  }

  @override
  Future<void> showAlert({
    required String id,
    required String title,
    required String body,
    required String payload,
  }) async {
    alerts.add(<String, String>{
      'id': id,
      'title': title,
      'body': body,
      'payload': payload,
    });
  }

  @override
  Future<String?> consumeInitialLaunchPayload() async {
    consumeCalls++;
    final payload = initialLaunchPayload;
    initialLaunchPayload = null;
    return payload;
  }
}

AppNotificationItem _item(
  String id, {
  String kind = AppNotificationKinds.approval,
  String hostId = 'h1',
  String sessionId = 's1',
  String workspaceId = 'ws1',
  String title = '检查发布改动',
  String body = '有个权限请求在等你确认',
  int updatedAtMs = 1000,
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

Map<String, dynamic> _summaryPayload({
  String sessionId = 's1',
  String pending = 'none',
  int approvalCount = 0,
  String activity = 'turn',
  bool busy = false,
  String? outcome,
  int updatedAtMs = 1000,
}) {
  return <String, dynamic>{
    'session_id': sessionId,
    'summary': <String, dynamic>{
      'title': '检查发布改动',
      'workspace_id': 'ws1',
      'activity': activity,
      'busy': busy,
      'pending_interaction': pending,
      'pending_approval_count': approvalCount,
      'pending_question_count': 0,
      'last_turn_outcome': ?outcome,
      'updated_at_ms': updatedAtMs,
    },
  };
}

void main() {
  group('NotificationsLiveBridge', () {
    testWidgets('前台投递进入 foregroundAlerts、写入通知中心且不调 showAlert', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final upserted = <AppNotificationItem>[];
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async => upserted.add(item),
      );
      addTearDown(bridge.dispose);
      bridge.foregroundOverride = () => true;

      await bridge.start();
      expect(fake.initializeCalls, 1);

      final alerts = <AppNotificationItem>[];
      final subscription = bridge.foregroundAlerts.listen(alerts.add);
      addTearDown(subscription.cancel);

      final item = _item('live-appr:h1:s1:1:1000');
      bridge.deliverNotificationItem(item);
      await tester.pump();

      expect(alerts, hasLength(1));
      expect(alerts.single.id, item.id);
      expect(upserted, hasLength(1));
      expect(upserted.single.id, item.id);
      expect(fake.alerts, isEmpty);
      expect(fake.permissionCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('后台投递调用 ensurePermission 与 showAlert，payload 为正确深链', (
      tester,
    ) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final upserted = <AppNotificationItem>[];
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async => upserted.add(item),
      );
      addTearDown(bridge.dispose);
      bridge.foregroundOverride = () => false;

      final alerts = <AppNotificationItem>[];
      final subscription = bridge.foregroundAlerts.listen(alerts.add);
      addTearDown(subscription.cancel);

      await bridge.start();
      bridge.deliverNotificationItem(
        _item(
          'live-ask:h1:s1:1:1000',
          kind: AppNotificationKinds.question,
          workspaceId: 'ws9',
        ),
      );
      // 等待 ensurePermission 与 showAlert 的异步链完成。
      await tester.pump();
      await tester.pump();

      expect(alerts, isEmpty);
      expect(upserted, hasLength(1));
      expect(fake.permissionCalls, 1);
      expect(fake.alerts, hasLength(1));
      final alert = fake.alerts.single;
      expect(alert['id'], 'live-ask:h1:s1:1:1000');
      expect(alert['title'], '检查发布改动');
      expect(alert['body'], '有个权限请求在等你确认');
      final payload = alert['payload']!;
      expect(payload, startsWith('kimiapp://session/'));
      expect(payload, contains('host_id=h1'));
      expect(payload, contains('workspace_id=ws9'));
      expect(payload, contains('focus=interaction'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dispose 幂等清理订阅与定时器，之后调用安全且无异常', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async {},
      );
      bridge.foregroundOverride = () => true;
      await bridge.start();

      await bridge.dispose();
      await bridge.dispose();
      await bridge.start();

      expect(
        () => bridge.deliverNotificationItem(
          _item('live-done:h1:s1:1000', kind: AppNotificationKinds.completed),
        ),
        returnsNormally,
      );
      expect(
        () => bridge.handleSummaryEvent('h1', <String, dynamic>{
          'session_id': 's1',
          'pending_interaction': 'approval',
        }),
        returnsNormally,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('socket 帧解析：仅处理 session_summary.updated 且提取 summary', (
      tester,
    ) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final upserted = <AppNotificationItem>[];
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async => upserted.add(item),
      );
      addTearDown(bridge.dispose);
      bridge.foregroundOverride = () => true;
      await bridge.start();

      // 非 session_summary.updated 帧忽略。
      bridge.handleSocketFrame('h1', <String, dynamic>{
        'type': 'sync.digest_ack',
        'payload': <String, dynamic>{},
      });
      // 首次 summary 只建立基线。
      bridge.handleSocketFrame('h1', <String, dynamic>{
        'type': 'session_summary.updated',
        'channel': 'sync',
        'payload': _summaryPayload(),
      });
      await tester.pump();
      expect(upserted, isEmpty);

      // 基线之后出现审批请求 → 产出 1 条通知。
      bridge.handleSocketFrame('h1', <String, dynamic>{
        'type': 'session_summary.updated',
        'channel': 'sync',
        'payload': _summaryPayload(
          pending: 'approval',
          approvalCount: 1,
          updatedAtMs: 2000,
        ),
      });
      await tester.pump();
      expect(upserted, hasLength(1));
      expect(upserted.single.id, 'live-appr:h1:s1:1:2000');
      expect(upserted.single.title, '检查发布改动');

      // 内嵌 payload 无 summary 字段时直接使用 payload 本体。
      bridge.handleSocketFrame('h2', <String, dynamic>{
        'type': 'session_summary.updated',
        'payload': <String, dynamic>{
          'session_id': 's2',
          'title': '第二台电脑',
          'pending_interaction': 'none',
          'updated_at_ms': 3000,
        },
      });
      bridge.handleSocketFrame('h2', <String, dynamic>{
        'type': 'session_summary.updated',
        'payload': <String, dynamic>{
          'session_id': 's2',
          'title': '第二台电脑',
          'pending_interaction': 'none',
          'activity': 'idle',
          'busy': false,
          'last_turn_outcome': 'failed',
          'updated_at_ms': 4000,
        },
      });
      await tester.pump();
      expect(upserted, hasLength(2));
      expect(upserted.last.hostId, 'h2');
      expect(upserted.last.kind, AppNotificationKinds.error);
      expect(tester.takeException(), isNull);
    });

    testWidgets('系统通知回调与冷启动 payload 交给 openDeepLink 跳转', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway()
        ..initialLaunchPayload = 'kimiapp://session/s9?host_id=h1';
      final opened = <String>[];
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async {},
        openDeepLink: (payload) async => opened.add(payload),
      );
      addTearDown(bridge.dispose);
      await bridge.start();
      expect(fake.initializeCalls, 1);

      // 点击系统通知回调。
      await fake.onOpenPayload!('kimiapp://session/s1?host_id=h1');
      expect(opened, ['kimiapp://session/s1?host_id=h1']);

      // 冷启动 payload 只消费一次。
      await bridge.deliverInitialLaunchPayload();
      await bridge.deliverInitialLaunchPayload();
      expect(opened, [
        'kimiapp://session/s1?host_id=h1',
        'kimiapp://session/s9?host_id=h1',
      ]);
      expect(fake.consumeCalls, 2);
      expect(tester.takeException(), isNull);
    });
  });
}
