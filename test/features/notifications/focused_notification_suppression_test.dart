import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/application/focused_session_provider.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';

import '../../app/assembly/support/assembly_support.dart';

class _FakeSystemNotificationGateway implements SystemNotificationGateway {
  int initializeCalls = 0;
  int permissionCalls = 0;
  final List<Map<String, String>> alerts = <Map<String, String>>[];

  @override
  Future<void> initialize({
    required Future<void> Function(String payload) onOpenPayload,
  }) async {
    initializeCalls++;
  }

  @override
  Future<bool> ensurePermission() async {
    permissionCalls++;
    return true;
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
  Future<String?> consumeInitialLaunchPayload() async => null;
}

class _FakeNotificationsDataSource implements NotificationsDataSource {
  List<AppNotificationItem> items = <AppNotificationItem>[];

  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    return List<AppNotificationItem>.of(items);
  }
}

AppNotificationItem _item(
  String id, {
  String kind = AppNotificationKinds.completed,
  String hostId = 'h1',
  String sessionId = 's1',
  String workspaceId = 'ws1',
  String title = '检查发布改动',
  String body = '这一轮任务已完成',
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

void main() {
  group('FocusedSessionProvider', () {
    test('默认无焦点；设置后仅匹配同电脑同会话且前台时可视为正在查看', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(focusedSessionProvider.notifier);
      final initial = container.read(focusedSessionProvider);
      expect(initial.isViewing('h1', 's1'), isFalse);

      notifier.setFocusedSession(hostId: 'h1', sessionId: 's1');
      expect(
        container.read(focusedSessionProvider).isViewing('h1', 's1'),
        isTrue,
      );
      expect(
        container.read(focusedSessionProvider).isViewing('h2', 's1'),
        isFalse,
      );
      expect(
        container.read(focusedSessionProvider).isViewing('h1', 's2'),
        isFalse,
      );

      notifier.setAppForeground(false);
      expect(
        container.read(focusedSessionProvider).isViewing('h1', 's1'),
        isFalse,
      );
      notifier.setAppForeground(true);
      expect(
        container.read(focusedSessionProvider).isViewing('h1', 's1'),
        isTrue,
      );

      notifier.setFocusedSession(hostId: 'h1', sessionId: '');
      expect(container.read(focusedSessionProvider).sessionId, isNull);
      expect(
        container.read(focusedSessionProvider).isViewing('h1', 's1'),
        isFalse,
      );
    });

    test('clearFocusedSession 只在 expected 匹配时清空，避免误清另一个会话', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(focusedSessionProvider.notifier);
      notifier.setFocusedSession(hostId: 'h1', sessionId: 's2');

      notifier.clearFocusedSession(
        expectedHostId: 'h1',
        expectedSessionId: 's1',
      );
      expect(container.read(focusedSessionProvider).sessionId, 's2');

      notifier.clearFocusedSession(
        expectedHostId: 'h1',
        expectedSessionId: 's2',
      );
      expect(container.read(focusedSessionProvider).sessionId, isNull);
    });
  });

  group('NotificationsLiveBridge 前台聚焦会话抑制', () {
    testWidgets('前台且正在查看同电脑同会话：只 upsert，不发横幅也不发系统通知', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final upserted = <AppNotificationItem>[];
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async => upserted.add(item),
        isSessionBeingViewed: (hostId, sessionId) =>
            hostId == 'h1' && sessionId == 's1',
      );
      addTearDown(bridge.dispose);
      bridge.foregroundOverride = () => true;
      await bridge.start();

      final alerts = <AppNotificationItem>[];
      final subscription = bridge.foregroundAlerts.listen(alerts.add);
      addTearDown(subscription.cancel);

      bridge.deliverNotificationItem(_item('live-done:h1:s1:1000'));
      await tester.pump();
      expect(upserted, hasLength(1));
      expect(alerts, isEmpty);
      expect(fake.alerts, isEmpty);
      expect(fake.permissionCalls, 0);

      // 另一会话照常弹前台横幅。
      bridge.deliverNotificationItem(
        _item('live-done:h1:s2:2000', sessionId: 's2', updatedAtMs: 2000),
      );
      await tester.pump();
      expect(upserted, hasLength(2));
      expect(alerts, hasLength(1));
      expect(alerts.single.sessionId, 's2');
      expect(fake.alerts, isEmpty);

      // 同 sessionId 但另一台电脑照常弹前台横幅。
      bridge.deliverNotificationItem(
        _item(
          'live-done:h2:s1:3000',
          hostId: 'h2',
          sessionId: 's1',
          updatedAtMs: 3000,
        ),
      );
      await tester.pump();
      expect(upserted, hasLength(3));
      expect(alerts, hasLength(2));
      expect(alerts.last.hostId, 'h2');
      expect(tester.takeException(), isNull);
    });

    testWidgets('App 在后台时即使仍标记查看该会话也不抑制系统推送', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final upserted = <AppNotificationItem>[];
      var viewing = true;
      final bridge = NotificationsLiveBridge(
        services: harness.services,
        systemNotifications: fake,
        onUpsertItem: (item) async => upserted.add(item),
        isSessionBeingViewed: (hostId, sessionId) => viewing,
      );
      addTearDown(bridge.dispose);
      bridge.foregroundOverride = () => false;
      await bridge.start();

      final alerts = <AppNotificationItem>[];
      final subscription = bridge.foregroundAlerts.listen(alerts.add);
      addTearDown(subscription.cancel);

      bridge.deliverNotificationItem(_item('live-done:h1:s1:1000'));
      await tester.pump();
      await tester.pump();

      expect(viewing, isTrue);
      expect(upserted, hasLength(1));
      expect(alerts, isEmpty);
      expect(fake.permissionCalls, 1);
      expect(fake.alerts, hasLength(1));
      expect(fake.alerts.single['id'], 'live-done:h1:s1:1000');
      expect(tester.takeException(), isNull);
    });

    testWidgets('provider 装配：正在查看的会话通知写入通知中心但立即标已读、未读不增加', (tester) async {
      final harness = await createTestHarness();
      addTearDown(harness.dispose);
      final fake = _FakeSystemNotificationGateway();
      final dataSource = _FakeNotificationsDataSource();
      final container = ProviderContainer(
        overrides: [
          appServicesProvider.overrideWithValue(harness.services),
          notificationsDataSourceProvider.overrideWithValue(dataSource),
          systemNotificationGatewayProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);
      container.listen(notificationsControllerProvider, (_, _) {});
      await container
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();

      container
          .read(focusedSessionProvider.notifier)
          .setFocusedSession(hostId: 'h1', sessionId: 's1');
      final bridge = container.read(notificationsLiveBridgeProvider);
      bridge.foregroundOverride = () => true;
      final alerts = <AppNotificationItem>[];
      final subscription = bridge.foregroundAlerts.listen(alerts.add);
      addTearDown(subscription.cancel);

      bridge.deliverNotificationItem(_item('live-done:h1:s1:1000'));
      await tester.pump();
      await tester.pump();

      expect(alerts, isEmpty);
      expect(fake.alerts, isEmpty);
      final state = container.read(notificationsControllerProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.isRead, isTrue);
      expect(container.read(notificationsUnreadCountProvider), 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('NotificationsController 去重与聚焦已读', () {
    late AppDatabase db;
    late AppServices services;
    late _FakeNotificationsDataSource dataSource;

    ProviderContainer createContainer() {
      final container = ProviderContainer(
        overrides: [
          appServicesProvider.overrideWithValue(services),
          notificationsDataSourceProvider.overrideWithValue(dataSource),
        ],
      );
      container.listen(notificationsControllerProvider, (_, _) {});
      return container;
    }

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      services = AppServices.create(
        db: db,
        secureCredentialStore: InMemorySecureCredentialStore(),
        authCredentialStore: InMemoryAuthCredentialStore(),
        onboardingPrefs: SettingsOnboardingPrefsStore(SettingsRepository(db)),
        enableNetworkIO: false,
      );
      dataSource = _FakeNotificationsDataSource();
    });

    tearDown(() async {
      await services.dispose();
      await db.close();
    });

    test('同一 (hostId, sessionId, kind) 连续 upsert 只保留最新一条且未读为 1', () async {
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();

      await notifier.upsertLiveNotification(
        _item('live-done:h1:s1:3000', body: '第一轮完成', updatedAtMs: 3000),
      );
      await notifier.upsertLiveNotification(
        _item('live-done:h1:s1:5000', body: '第二轮完成', updatedAtMs: 5000),
      );
      await notifier.upsertLiveNotification(
        _item('live-done:h1:s1:4000', body: '第三轮完成', updatedAtMs: 4000),
      );

      final state = container.read(notificationsControllerProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.id, 'live-done:h1:s1:5000');
      expect(state.items.single.body, '第二轮完成');
      expect(state.unreadCount, 1);
    });

    test('refresh 合并 live 与 fetched 后同样按会话种类去重', () async {
      dataSource.items = [
        _item('h1:s1:completed:2000', body: '旧完成', updatedAtMs: 2000),
        _item('h1:s1:completed:4000', body: '新完成', updatedAtMs: 4000),
      ];
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(
        container.read(notificationsControllerProvider).items,
        hasLength(1),
      );
      expect(
        container.read(notificationsControllerProvider).items.single.body,
        '新完成',
      );

      await notifier.upsertLiveNotification(
        _item('live-done:h1:s1:6000', body: '实时完成', updatedAtMs: 6000),
      );
      await notifier.refresh();
      final state = container.read(notificationsControllerProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.id, 'live-done:h1:s1:6000');
      expect(state.unreadCount, 1);
    });

    test('正在前台查看的会话收到 live 通知时立即标已读并持久化已读集合', () async {
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      container
          .read(focusedSessionProvider.notifier)
          .setFocusedSession(hostId: 'h1', sessionId: 's1');

      await notifier.upsertLiveNotification(
        _item('live-done:h1:s1:7000', body: '正在看的完成', updatedAtMs: 7000),
      );
      final state = container.read(notificationsControllerProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.isRead, isTrue);
      expect(state.unreadCount, 0);

      // 已读集合已持久化：重启容器后同 id 的未读远端记录也保持已读。
      dataSource.items = [
        _item('live-done:h1:s1:7000', body: '正在看的完成', updatedAtMs: 7000),
      ];
      final restarted = createContainer();
      addTearDown(restarted.dispose);
      await restarted
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();
      expect(restarted.read(notificationsUnreadCountProvider), 0);
      expect(
        restarted.read(notificationsControllerProvider).items.single.isRead,
        isTrue,
      );
    });
  });
}
