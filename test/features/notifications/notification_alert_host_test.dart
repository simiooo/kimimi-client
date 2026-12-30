import 'dart:async';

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
import 'package:material_ui/material_ui.dart';

class _FakeNotificationsDataSource implements NotificationsDataSource {
  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    return const <AppNotificationItem>[];
  }
}

class _FakeSystemNotificationGateway implements SystemNotificationGateway {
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

AppNotificationItem _item(
  String id, {
  required String kind,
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

void main() {
  testWidgets('前台提醒卡：出现、点击跳转并减未读、关闭按钮、4 秒自动消失', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final services = AppServices.create(
      db: db,
      secureCredentialStore: InMemorySecureCredentialStore(),
      authCredentialStore: InMemoryAuthCredentialStore(),
      onboardingPrefs: SettingsOnboardingPrefsStore(SettingsRepository(db)),
      enableNetworkIO: false,
    );
    addTearDown(() async {
      await services.dispose();
      await db.close();
    });

    final dataSource = _FakeNotificationsDataSource();
    final fakeGateway = _FakeSystemNotificationGateway();
    final opened = <AppNotificationItem>[];

    final container = ProviderContainer(
      overrides: [
        appServicesProvider.overrideWithValue(services),
        notificationsDataSourceProvider.overrideWithValue(dataSource),
        notificationsLiveBridgeProvider.overrideWith((ref) {
          final bridge = NotificationsLiveBridge(
            services: ref.watch(appServicesProvider),
            systemNotifications: fakeGateway,
            onUpsertItem: (item) => ref
                .read(notificationsControllerProvider.notifier)
                .upsertLiveNotification(item),
          );
          ref.onDispose(() => unawaited(bridge.dispose()));
          return bridge;
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KimiTheme.light(),
          home: NotificationsAlertHost(
            onOpenNotification: opened.add,
            child: const Scaffold(body: Center(child: Text('底层内容'))),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsNothing);
    expect(find.text('底层内容'), findsOneWidget);

    final bridge = container.read(notificationsLiveBridgeProvider);
    bridge.foregroundOverride = () => true;

    // 1. 触发一条前台提醒，卡片出现并计入未读。
    final item1 = _item(
      'live-appr:h1:s1:1:1000',
      kind: AppNotificationKinds.approval,
      title: '检查发布改动',
    );
    bridge.deliverNotificationItem(item1);
    await tester.pump();
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsOneWidget);
    expect(find.text('检查发布改动'), findsOneWidget);
    expect(find.text('有个权限请求在等你确认'), findsOneWidget);
    expect(container.read(notificationsUnreadCountProvider), 1);

    // 2. 点击卡片：回调打开通知、未读减 1、卡片消失。
    await tester.tap(find.byKey(const ValueKey('foreground-alert-card')));
    await tester.pump();
    expect(opened, hasLength(1));
    expect(opened.single.id, item1.id);
    expect(container.read(notificationsUnreadCountProvider), 0);
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsNothing);

    // 3. 再触发一条，点关闭按钮只关横幅不跳转。
    final item2 = _item(
      'live-ask:h1:s2:1:2000',
      kind: AppNotificationKinds.question,
      sessionId: 's2',
      title: '确认目录选择',
      body: 'AI 有个问题等你回复',
      updatedAtMs: 2000,
    );
    bridge.deliverNotificationItem(item2);
    await tester.pump();
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('foreground-alert-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsNothing);
    expect(opened, hasLength(1));

    // 4. 再触发一条，4 秒后自动消失。
    final item3 = _item(
      'live-done:h1:s3:3000',
      kind: AppNotificationKinds.completed,
      sessionId: 's3',
      title: '任务完成',
      body: '这一轮任务已完成，点击查看回复',
      updatedAtMs: 3000,
    );
    bridge.deliverNotificationItem(item3);
    await tester.pump();
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const ValueKey('foreground-alert-card')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
