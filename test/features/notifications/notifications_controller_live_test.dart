import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';

class _FakeNotificationsDataSource implements NotificationsDataSource {
  List<AppNotificationItem> items = <AppNotificationItem>[];

  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    return List<AppNotificationItem>.of(items);
  }
}

AppNotificationItem _item(
  String id,
  String kind, {
  String hostId = 'h1',
  String sessionId = 's1',
  String title = '会话',
  String body = '摘要',
  int updatedAtMs = 1000,
}) {
  return AppNotificationItem(
    id: id,
    hostId: hostId,
    sessionId: sessionId,
    title: title,
    body: body,
    kind: kind,
    updatedAtMs: updatedAtMs,
  );
}

void main() {
  group('NotificationsController.upsertLiveNotification', () {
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

    test('立即增加未读数，同 id 重复调用幂等', () async {
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(notificationsUnreadCountProvider), 0);

      final live = _item(
        'live-appr:h1:s1:1:5000',
        AppNotificationKinds.approval,
        title: '实时审批',
        updatedAtMs: 5000,
      );
      final pending = notifier.upsertLiveNotification(live);
      expect(container.read(notificationsUnreadCountProvider), 1);
      await pending;
      expect(container.read(notificationsUnreadCountProvider), 1);

      // 同 id 同内容重复写入不改变未读也不重排。
      await notifier.upsertLiveNotification(live);
      expect(container.read(notificationsUnreadCountProvider), 1);
      expect(
        container.read(notificationsControllerProvider).items,
        hasLength(1),
      );
    });

    test('markRead 后未读减少，refresh 拉取 REST 后 live 条目保留且已读不回跳', () async {
      dataSource.items = [
        _item(
          'h1:s1:approval:4000',
          AppNotificationKinds.approval,
          updatedAtMs: 4000,
        ),
      ];
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(notificationsUnreadCountProvider), 1);

      const liveId = 'live-done:h1:s2:5000';
      await notifier.upsertLiveNotification(
        _item(
          liveId,
          AppNotificationKinds.completed,
          sessionId: 's2',
          title: '实时完成',
          updatedAtMs: 5000,
        ),
      );
      expect(container.read(notificationsUnreadCountProvider), 2);

      await notifier.markRead(liveId);
      expect(container.read(notificationsUnreadCountProvider), 1);

      await notifier.refresh();
      final state = container.read(notificationsControllerProvider);
      final live = state.items.firstWhere((item) => item.id == liveId);
      expect(live.isRead, isTrue);
      expect(live.title, '实时完成');
      expect(container.read(notificationsUnreadCountProvider), 1);
      expect(state.items.where((item) => item.id == liveId), hasLength(1));
    });

    test('重启新容器后缓存中的 live 条目仍在且保持已读', () async {
      dataSource.items = <AppNotificationItem>[];
      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();

      const liveId = 'live-err:h1:s3:6000';
      await notifier.upsertLiveNotification(
        _item(
          liveId,
          AppNotificationKinds.error,
          sessionId: 's3',
          title: '出错中断',
          body: '任务出错中断了，点进来查看原因',
          updatedAtMs: 6000,
        ),
      );
      await notifier.markRead(liveId);
      expect(container.read(notificationsUnreadCountProvider), 0);

      final restarted = createContainer();
      addTearDown(restarted.dispose);
      await restarted
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();
      final state = restarted.read(notificationsControllerProvider);
      final live = state.items.firstWhere((item) => item.id == liveId);
      expect(live.kind, AppNotificationKinds.error);
      expect(live.isRead, isTrue);
      expect(restarted.read(notificationsUnreadCountProvider), 0);
    });
  });
}
