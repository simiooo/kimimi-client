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

    expect(find.byKey(const ValueKey('logout-tile')), findsNothing);
    expect(find.byKey(const ValueKey('change-password-tile')), findsNothing);
    expect(find.byKey(const ValueKey('account-management-tile')), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-permission-rules-tile')),
      findsNothing,
    );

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
      expect(
        find.byKey(const ValueKey('connection-status-card')),
        findsOneWidget,
      );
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

  testWidgets(
    'per-host account controls live on computer detail, not global settings',
    (tester) async {
      setTestSurface(tester, const Size(390, 844));
      var permCalls = 0;
      var manageCalls = 0;
      await tester.pumpWidget(
        buildTestApp(
          SettingsPage(
            hostName: '办公电脑',
            hostStatusLabel: '已连接 · 未认证',
            onManageHost: () => manageCalls++,
            onOpenPermissionRules: () => permCalls++,
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('办公电脑'), findsOneWidget);
      expect(find.text('已连接 · 未认证'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('account-management-tile')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('change-password-tile')), findsNothing);
      expect(find.byKey(const ValueKey('logout-tile')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('profile-connection-action')));
      expect(manageCalls, 1);

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('settings-permission-rules-tile')),
      );
      expect(permCalls, 1);
      await disposeTree(tester);
    },
  );
}
