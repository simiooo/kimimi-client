import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedUserAssets() async {
    await db
        .into(db.composerStates)
        .insert(
          ComposerStatesCompanion.insert(
            hostId: 'host-a',
            ownerUserKey: 'alice',
            scopeKey: 's:sess-1:a:main',
            snapshotBlob: Uint8List.fromList(<int>[1, 2, 3]),
            plainTextPreview: const Value('未发送草稿'),
            createdAtMs: 1000,
            updatedAtMs: 1000,
          ),
        );
    await db
        .into(db.localOutbox)
        .insert(
          LocalOutboxCompanion.insert(
            hostId: 'host-a',
            promptId: 'prompt-1',
            ownerUserKey: 'alice',
            scopeKey: 's:sess-1:a:main',
            firstPayloadSource: 'fixed_payload',
            frozenPayloadJson: '{"content":"hi"}',
            deliveryState: OutboxDeliveryStates.queuedLocal,
            createdAtMs: 1000,
            updatedAtMs: 1000,
          ),
        );
    await db
        .into(db.cachedProjects)
        .insert(
          CachedProjectsCompanion.insert(
            hostId: 'host-a',
            workspaceId: 'ws-1',
            payloadJson: '{}',
            updatedAtMs: 1000,
          ),
        );
  }

  testWidgets('renders profile, theme switching, entries and logout gating', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await seedUserAssets();

    final themeChanges = <ThemeMode>[];
    var logoutCalls = 0;
    var openAdminCalls = 0;
    var openCacheCalls = 0;
    var openArchivedCalls = 0;

    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          userName: 'alice',
          systemRole: 'admin',
          hostName: 'Mac mini',
          gatewayUrl: 'http://192.168.31.47:18800',
          gatewayVersion: '1.4.0',
          isAdmin: true,
          connectionSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.online,
            rttMs: 42,
          ),
          onThemeModeChanged: themeChanges.add,
          onOpenArchived: () => openArchivedCalls++,
          onOpenGatewayAdmin: () => openAdminCalls++,
          onOpenCacheStorage: () => openCacheCalls++,
          onLogout: () => logoutCalls++,
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('alice'), findsOneWidget);
    expect(find.text('管理员'), findsOneWidget);
    expect(find.text('Mac mini'), findsOneWidget);
    expect(find.text('版本 1.4.0'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('settings-connection-phase')))
          .data,
      '已连接',
    );

    Future<void> pickTheme(String optionKey) async {
      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('theme-settings-tile')),
      );
      await pumpFrames(tester, frames: 25);
      await tester.tap(find.byKey(ValueKey(optionKey)));
      await pumpFrames(tester, frames: 25);
    }

    await pickTheme('theme-option-light');
    expect(themeChanges, <ThemeMode>[ThemeMode.light]);
    await pickTheme('theme-option-dark');
    expect(themeChanges.last, ThemeMode.dark);
    await pickTheme('theme-option-system');
    expect(themeChanges.last, ThemeMode.system);
    expect(themeChanges, <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ]);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('archived-projects-tile')),
    );
    expect(openArchivedCalls, 1);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('cache-storage-tile')),
    );
    expect(openCacheCalls, 1);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('admin-entry-tile')),
    );
    expect(openAdminCalls, 1);

    await scrollToAndTap(tester, find.byKey(const ValueKey('logout-tile')));
    await pumpFrames(tester);
    expect(find.text('退出当前账号'), findsWidgets);
    expect(
      find.textContaining('退出登录不会删除本机已保存的草稿与未发送消息，重新登录同一账号后会自动恢复'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('logout-cancel-button')));
    await pumpFrames(tester, frames: 25);
    expect(find.byKey(const ValueKey('logout-confirm-button')), findsNothing);
    expect(logoutCalls, 0);

    await scrollToAndTap(tester, find.byKey(const ValueKey('logout-tile')));
    await pumpFrames(tester, frames: 25);
    await tester.tap(find.byKey(const ValueKey('logout-confirm-button')));
    await pumpFrames(tester, frames: 25);
    expect(logoutCalls, 1);

    expect(await db.select(db.composerStates).get(), hasLength(1));
    expect(await db.select(db.localOutbox).get(), hasLength(1));
    expect(await db.select(db.cachedProjects).get(), hasLength(1));

    await disposeTree(tester);
  });

  testWidgets(
    'non-admin hides admin entry and can open connection diagnostics',
    (tester) async {
      setTestSurface(tester, const Size(390, 844));
      await seedUserAssets();

      await tester.pumpWidget(
        buildTestApp(
          SettingsPage(
            userName: 'bob',
            systemRole: 'member',
            connectionSnapshot: const ConnectionSnapshot(
              phase: ConnectionPhase.online,
            ),
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('bob'), findsOneWidget);
      expect(find.text('成员'), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-entry-tile')), findsNothing);
      expect(
        find.byKey(const ValueKey('connection-diagnostics-tile')),
        findsOneWidget,
      );

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('connection-diagnostics-tile')),
      );
      await pumpFrames(tester, frames: 25);
      expect(find.text('连接状态'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('connection-phase-label')))
            .data,
        '已连接',
      );
      await disposeTree(tester);
    },
  );

  testWidgets('showAdminEntry reveals admin tile for non-admin', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    var openAdminCalls = 0;
    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          userName: 'carol',
          systemRole: 'member',
          showAdminEntry: true,
          onOpenGatewayAdmin: () => openAdminCalls++,
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('admin-entry-tile')), findsOneWidget);
    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('admin-entry-tile')),
    );
    expect(openAdminCalls, 1);
    await disposeTree(tester);
  });

  testWidgets('admin sees account management tile and triggers callback', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    var openAccountCalls = 0;
    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          userName: 'alice',
          systemRole: 'admin',
          isAdmin: true,
          onOpenAccountManagement: () => openAccountCalls++,
        ),
      ),
    );
    await pumpFrames(tester);

    final tile = find.byKey(const ValueKey('account-management-tile'));
    await scrollToAndTap(tester, tile);
    expect(openAccountCalls, 1);
    expect(find.text('账号管理'), findsOneWidget);
    expect(find.byKey(const ValueKey('change-password-tile')), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets('non-admin hides account management tile', (tester) async {
    setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          userName: 'bob',
          systemRole: 'member',
          showAdminEntry: true,
        ),
      ),
    );
    await pumpFrames(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('change-password-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('account-management-tile')), findsNothing);
    expect(find.text('账号管理'), findsNothing);
    expect(find.byKey(const ValueKey('change-password-tile')), findsOneWidget);
    await disposeTree(tester);
  });
}
