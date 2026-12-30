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
  Object? error;
  int fetchCalls = 0;

  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    fetchCalls++;
    if (error != null) throw error!;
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
  bool isRead = false,
}) {
  return AppNotificationItem(
    id: id,
    hostId: hostId,
    sessionId: sessionId,
    title: title,
    body: body,
    kind: kind,
    updatedAtMs: updatedAtMs,
    isRead: isRead,
  );
}

class _Harness {
  _Harness({
    required this.db,
    required this.services,
    required this.dataSource,
  });

  final AppDatabase db;
  final AppServices services;
  final _FakeNotificationsDataSource dataSource;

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

  Future<void> dispose() async {
    await services.dispose();
    await db.close();
  }
}

Future<_Harness> _createHarness() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  final services = AppServices.create(
    db: db,
    secureCredentialStore: InMemorySecureCredentialStore(),
    authCredentialStore: InMemoryAuthCredentialStore(),
    onboardingPrefs: SettingsOnboardingPrefsStore(SettingsRepository(db)),
    enableNetworkIO: false,
  );
  return _Harness(
    db: db,
    services: services,
    dataSource: _FakeNotificationsDataSource(),
  );
}

void main() {
  group('NotificationsController', () {
    late _Harness harness;

    setUp(() async {
      harness = await _createHarness();
    });

    tearDown(() async {
      await harness.dispose();
    });

    test(
      '初始拉取后未读数只统计 approval/question/completed/update，running 不计入',
      () async {
        harness.dataSource.items = [
          _item('a1', AppNotificationKinds.approval, updatedAtMs: 5000),
          _item('q1', AppNotificationKinds.question, updatedAtMs: 4000),
          _item('c1', AppNotificationKinds.completed, updatedAtMs: 3000),
          _item('r1', AppNotificationKinds.running, updatedAtMs: 2000),
          _item('u1', AppNotificationKinds.update, updatedAtMs: 1000),
        ];
        final container = harness.createContainer();
        addTearDown(container.dispose);
        final notifier = container.read(
          notificationsControllerProvider.notifier,
        );
        await notifier.ensureLoaded();

        final state = container.read(notificationsControllerProvider);
        expect(state.hasLoaded, isTrue);
        expect(state.isLoading, isFalse);
        expect(state.errorMessage, isNull);
        expect(state.items, hasLength(5));
        expect(state.unreadCount, 4);
        expect(container.read(notificationsUnreadCountProvider), 4);
        final running = state.items.firstWhere(
          (item) => item.kind == AppNotificationKinds.running,
        );
        expect(running.isUnread, isFalse);
        expect(running.isRead, isFalse);
      },
    );

    test('ensureLoaded 重复调用只触发一次拉取', () async {
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await Future.wait([notifier.ensureLoaded(), notifier.ensureLoaded()]);
      expect(harness.dataSource.fetchCalls, 1);
    });

    test('markRead 同步立即减少未读，持久化后新容器仍保留已读', () async {
      harness.dataSource.items = [
        _item('a1', AppNotificationKinds.approval, updatedAtMs: 5000),
        _item('q1', AppNotificationKinds.question, updatedAtMs: 4000),
      ];
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(notificationsUnreadCountProvider), 2);

      final pending = notifier.markRead('a1');
      // 不等待任何 await，同步检查内存状态与角标计数。
      expect(container.read(notificationsUnreadCountProvider), 1);
      expect(
        container
            .read(notificationsControllerProvider)
            .items
            .firstWhere((item) => item.id == 'a1')
            .isRead,
        isTrue,
      );
      await pending;

      final restarted = harness.createContainer();
      addTearDown(restarted.dispose);
      await restarted
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();
      expect(restarted.read(notificationsUnreadCountProvider), 1);
      final a1 = restarted
          .read(notificationsControllerProvider)
          .items
          .firstWhere((item) => item.id == 'a1');
      expect(a1.isRead, isTrue);
    });

    test('markAllRead 同步归零并持久化到新容器', () async {
      harness.dataSource.items = [
        _item('a1', AppNotificationKinds.approval, updatedAtMs: 5000),
        _item('q1', AppNotificationKinds.question, updatedAtMs: 4000),
        _item('r1', AppNotificationKinds.running, updatedAtMs: 3000),
      ];
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(notificationsUnreadCountProvider), 2);

      final pending = notifier.markAllRead();
      expect(container.read(notificationsUnreadCountProvider), 0);
      final afterAll = container.read(notificationsControllerProvider).items;
      expect(afterAll.every((item) => !item.isUnread), isTrue);
      expect(
        afterAll
            .where((item) => item.kind != AppNotificationKinds.running)
            .every((item) => item.isRead),
        isTrue,
      );
      await pending;

      final restarted = harness.createContainer();
      addTearDown(restarted.dispose);
      await restarted
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();
      expect(restarted.read(notificationsUnreadCountProvider), 0);
    });

    test('数据源抛异常时 refresh 不向外抛，保留旧列表并设 errorMessage', () async {
      harness.dataSource.items = [
        _item('a1', AppNotificationKinds.approval, updatedAtMs: 5000),
      ];
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(
        container.read(notificationsControllerProvider).items,
        hasLength(1),
      );

      harness.dataSource.error = Exception('network down');
      await expectLater(notifier.refresh(), completes);
      final state = container.read(notificationsControllerProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.id, 'a1');
      expect(state.errorMessage, isNotNull);
      expect(state.isOfflineLikeStale, isTrue);
      expect(container.read(notificationsUnreadCountProvider), 1);
    });

    test('首次加载失败不向外抛并设置 errorMessage', () async {
      harness.dataSource.error = Exception('network down');
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await expectLater(notifier.ensureLoaded(), completes);
      final state = container.read(notificationsControllerProvider);
      expect(state.items, isEmpty);
      expect(state.hasLoaded, isTrue);
      expect(state.errorMessage, isNotNull);
      expect(state.isOfflineLikeStale, isFalse);
    });

    test('运行中会话结束后生成 completed 通知并计入未读，首次加载不误报', () async {
      // 首次加载：只有空闲会话，不生成 completed。
      harness.dataSource.items = [
        _item(
          'h1:sidle:question:1000',
          AppNotificationKinds.question,
          sessionId: 'sidle',
          updatedAtMs: 1000,
        ),
      ];
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(
        container
            .read(notificationsControllerProvider)
            .items
            .where((item) => item.kind == AppNotificationKinds.completed),
        isEmpty,
      );

      // 第一次看到运行中会话。
      harness.dataSource.items = [
        _item(
          'h1:srun:running:2000',
          AppNotificationKinds.running,
          sessionId: 'srun',
          title: '正在跑的任务',
          updatedAtMs: 2000,
        ),
      ];
      await notifier.refresh();
      expect(container.read(notificationsUnreadCountProvider), 0);
      expect(
        harness.dataSource.items.single.kind,
        AppNotificationKinds.running,
      );

      // 会话结束（不再 running）→ 生成 completed 未读通知。
      harness.dataSource.items = <AppNotificationItem>[];
      await notifier.refresh();
      final state = container.read(notificationsControllerProvider);
      final completed = state.items
          .where((item) => item.kind == AppNotificationKinds.completed)
          .toList();
      expect(completed, hasLength(1));
      expect(completed.single.sessionId, 'srun');
      expect(completed.single.title, '正在跑的任务');
      expect(completed.single.isUnread, isTrue);
      expect(container.read(notificationsUnreadCountProvider), 1);
    });

    test('markSessionRead 同步清除该会话未读并后台持久化', () async {
      harness.dataSource.items = [
        _item(
          'h1:s1:approval:5000',
          AppNotificationKinds.approval,
          sessionId: 's1',
          updatedAtMs: 5000,
        ),
        _item(
          'h1:s2:approval:4000',
          AppNotificationKinds.approval,
          sessionId: 's2',
          updatedAtMs: 4000,
        ),
      ];
      final container = harness.createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(notificationsControllerProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(notificationsUnreadCountProvider), 2);

      notifier.markSessionRead('h1', 's1');
      expect(container.read(notificationsUnreadCountProvider), 1);
      expect(
        container
            .read(notificationsControllerProvider)
            .items
            .firstWhere((item) => item.sessionId == 's1')
            .isRead,
        isTrue,
      );
      // 等待后台持久化完成。
      await Future<void>.delayed(Duration.zero);
      final restarted = harness.createContainer();
      addTearDown(restarted.dispose);
      await restarted
          .read(notificationsControllerProvider.notifier)
          .ensureLoaded();
      expect(restarted.read(notificationsUnreadCountProvider), 1);
    });

    test('enableNetworkIO 关闭时生产数据源返回空列表且不发网络请求', () async {
      await HostProfileRepository(harness.db).upsertHost(
        hostId: 'h1',
        name: '家中电脑',
        mode: HostModes.gateway,
        nowMs: 100,
        lanBaseUrl: 'http://127.0.0.1:18800',
        activeBaseUrl: 'http://127.0.0.1:18800',
      );
      final container = ProviderContainer(
        overrides: [appServicesProvider.overrideWithValue(harness.services)],
      );
      addTearDown(container.dispose);
      final dataSource = container.read(notificationsDataSourceProvider);
      expect(await dataSource.fetchItems(), isEmpty);
    });
  });
}
