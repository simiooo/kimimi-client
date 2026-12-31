import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class _FakeDataSource implements NotificationsDataSource {
  List<AppNotificationItem> items = <AppNotificationItem>[];

  @override
  Future<List<AppNotificationItem>> fetchItems() async =>
      List<AppNotificationItem>.of(items);
}

AppNotificationItem _item(
  String id,
  String kind, {
  String sessionId = 's1',
  int updatedAtMs = 1000,
  bool isRead = false,
}) {
  return AppNotificationItem(
    id: id,
    hostId: 'h1',
    sessionId: sessionId,
    title: '会话 $sessionId',
    body: '正文',
    kind: kind,
    updatedAtMs: updatedAtMs,
    isRead: isRead,
  );
}

Future<
  ({
    AppDatabase db,
    AppServices services,
    _FakeDataSource dataSource,
    ProviderContainer Function() newContainer,
  })
>
_harness() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  final services = AppServices.create(
    db: db,
    secureCredentialStore: InMemorySecureCredentialStore(),
    authCredentialStore: InMemoryAuthCredentialStore(),
    onboardingPrefs: SettingsOnboardingPrefsStore(SettingsRepository(db)),
    enableNetworkIO: false,
  );
  final dataSource = _FakeDataSource();
  ProviderContainer newContainer() {
    final c = ProviderContainer(
      overrides: [
        appServicesProvider.overrideWithValue(services),
        notificationsDataSourceProvider.overrideWithValue(dataSource),
      ],
    );
    c.listen(notificationsControllerProvider, (_, _) {});
    return c;
  }

  return (
    db: db,
    services: services,
    dataSource: dataSource,
    newContainer: newContainer,
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  test('全部已读后列表消掉非运行中告警，会话 updatedAtMs 变化与重启均不复活', () async {
    final h = await _harness();
    addTearDown(() async {
      await h.services.dispose();
      await h.db.close();
    });
    h.dataSource.items = <AppNotificationItem>[
      _item('h1:s1:approval:1000', AppNotificationKinds.approval),
      _item(
        'h1:s2:running:900',
        AppNotificationKinds.running,
        sessionId: 's2',
        isRead: true,
      ),
    ];
    final c = h.newContainer();
    final notifier = c.read(notificationsControllerProvider.notifier);
    await notifier.ensureLoaded();
    expect(c.read(notificationsControllerProvider).visibleItems, hasLength(2));

    await notifier.markAllRead();
    var state = c.read(notificationsControllerProvider);
    expect(state.unreadCount, 0);
    expect(state.visibleItems, hasLength(1));
    expect(state.visibleItems.single.kind, AppNotificationKinds.running);
    c.dispose();

    // 会话活动后 updatedAtMs 变了导致拉取的 ID 变了，消隐键仍应挡住。
    h.dataSource.items = <AppNotificationItem>[
      _item('h1:s1:approval:8888', AppNotificationKinds.approval),
      _item(
        'h1:s2:running:8889',
        AppNotificationKinds.running,
        sessionId: 's2',
        isRead: true,
      ),
    ];
    final c2 = h.newContainer();
    addTearDown(c2.dispose);
    final n2 = c2.read(notificationsControllerProvider.notifier);
    await n2.ensureLoaded();
    await n2.refresh();
    state = c2.read(notificationsControllerProvider);
    expect(state.unreadCount, 0);
    expect(state.visibleItems, hasLength(1));
    expect(state.visibleItems.single.kind, AppNotificationKinds.running);
  });

  test('单条消隐跨重启保留；直接进会话只消隐该会话告警，后续新实时告警仍会提醒', () async {
    final h = await _harness();
    addTearDown(() async {
      await h.services.dispose();
      await h.db.close();
    });
    h.dataSource.items = <AppNotificationItem>[
      _item('a-s1', AppNotificationKinds.approval, sessionId: 's1'),
      _item('a-s2', AppNotificationKinds.approval, sessionId: 's2'),
    ];
    final c = h.newContainer();
    final notifier = c.read(notificationsControllerProvider.notifier);
    await notifier.ensureLoaded();

    // 直接进 s1 会话处理/查看。
    notifier.markSessionRead('h1', 's1');
    var visible = c.read(notificationsControllerProvider).visibleItems;
    expect(visible, hasLength(1));
    expect(visible.single.sessionId, 's2');
    c.dispose();

    final c2 = h.newContainer();
    addTearDown(c2.dispose);
    final n2 = c2.read(notificationsControllerProvider.notifier);
    await n2.ensureLoaded();
    visible = c2.read(notificationsControllerProvider).visibleItems;
    expect(visible.map((e) => e.sessionId), contains('s2'));
    expect(visible.any((e) => e.sessionId == 's1'), isFalse);

    // 消隐后若收到新的实时权限告警事件，应重新解除消隐显示。
    await n2.upsertLiveNotification(
      _item(
        'new-live-approval',
        AppNotificationKinds.approval,
        sessionId: 's1',
        updatedAtMs: 99999999,
      ),
    );
    visible = c2.read(notificationsControllerProvider).visibleItems;
    expect(visible.any((e) => e.id == 'live-new-live-approval'), isTrue);
  });

  testWidgets('左右滑均可消除通知行并从列表移除', (tester) async {
    final h = await _harness();
    addTearDown(() async {
      await h.services.dispose();
      await h.db.close();
    });
    h.dataSource.items = <AppNotificationItem>[
      _item('a1', AppNotificationKinds.approval, sessionId: 's1'),
      _item('b1', AppNotificationKinds.question, sessionId: 's2'),
    ];
    final container = h.newContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KimiTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const NotificationsPage(),
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('notification-item-a1')), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-item-b1')), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('notification-item-a1')),
      const Offset(-400, 0),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('notification-item-a1')), findsNothing);
    expect(find.byKey(const ValueKey('notification-item-b1')), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('notification-item-b1')),
      const Offset(400, 0),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('notification-item-b1')), findsNothing);
    expect(find.byKey(const ValueKey('notifications-empty')), findsOneWidget);
    expect(container.read(notificationsUnreadCountProvider), 0);
    expect(tester.takeException(), isNull);
  });
}
