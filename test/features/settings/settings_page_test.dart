import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  testWidgets('renders global settings and ignores per-computer legacy props', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));

    final themeChanges = <ThemeMode>[];
    final localeChanges = <String>[];
    var openAdminCalls = 0;
    var openCacheCalls = 0;
    var openArchivedCalls = 0;
    var manageCalls = 0;
    var permissionCalls = 0;

    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          // 旧参数：设置页不再展示任何单台电脑的用户、状态、维护或账号操作。
          userName: 'alice',
          systemRole: 'admin',
          hostName: 'Mac mini',
          gatewayUrl: 'http://192.168.31.47:18800',
          gatewayVersion: '1.4.0',
          hostStatusLabel: '已连接 · 已认证',
          isAdmin: true,
          showAdminEntry: true,
          appVersion: '1.0.0',
          connectionSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.online,
            rttMs: 42,
          ),
          onThemeModeChanged: themeChanges.add,
          onLocaleModeChanged: localeChanges.add,
          onOpenArchived: () => openArchivedCalls++,
          onOpenGatewayAdmin: () => openAdminCalls++,
          onOpenCacheStorage: () => openCacheCalls++,
          onManageHost: () => manageCalls++,
          onOpenPermissionRules: () => permissionCalls++,
        ),
      ),
    );
    await pumpFrames(tester);

    // 实例元素一律不再出现
    expect(find.text('alice'), findsNothing);
    expect(find.text('管理员'), findsNothing);
    expect(find.text('Mac mini'), findsNothing);
    expect(find.text('版本 1.4.0'), findsNothing);
    expect(find.text('已连接 · 已认证'), findsNothing);
    expect(find.byKey(const ValueKey('settings-profile-card')), findsNothing);
    expect(
      find.byKey(const ValueKey('connection-diagnostics-tile')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('settings-permission-rules-tile')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('admin-entry-tile')), findsNothing);
    expect(find.byKey(const ValueKey('logout-tile')), findsNothing);
    expect(find.byKey(const ValueKey('change-password-tile')), findsNothing);
    expect(find.byKey(const ValueKey('account-management-tile')), findsNothing);
    expect(
      find.byKey(const ValueKey('profile-connection-action')),
      findsNothing,
    );

    // 全局项正常渲染
    expect(find.byKey(const ValueKey('theme-settings-tile')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('language-settings-tile')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('archived-projects-tile')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('cache-storage-tile')), findsOneWidget);
    expect(find.text('版本 1.0.0'), findsOneWidget);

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
      find.byKey(const ValueKey('language-settings-tile')),
    );
    await pumpFrames(tester, frames: 25);
    await tester.tap(find.byKey(const ValueKey('language-option-en')));
    await pumpFrames(tester, frames: 25);
    expect(localeChanges, <String>['en']);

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

    // 旧实例回调绝不会从设置页触发
    expect(openAdminCalls, 0);
    expect(manageCalls, 0);
    expect(permissionCalls, 0);

    await disposeTree(tester);
  });

  testWidgets(
    'cache entry falls back to /settings/cache route when no callback',
    (tester) async {
      setTestSurface(tester, const Size(390, 844));
      final router = GoRouter(
        initialLocation: '/',
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const SettingsPage(appVersion: '2.0.0'),
          ),
          GoRoute(
            path: '/settings/cache',
            builder: (context, state) =>
                const Scaffold(body: Text('cache-storage-route-page')),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpFrames(tester);
      final cacheTile = find.byKey(const ValueKey('cache-storage-tile'));
      await tester.ensureVisible(cacheTile);
      await tester.pump();
      await tester.tap(cacheTile);
      await pumpFrames(tester, frames: 25);
      expect(find.text('cache-storage-route-page'), findsOneWidget);
      await disposeTree(tester);
    },
  );

  testWidgets('cacheStorageBuilder still opens custom cache page', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          cacheStorageBuilder: (_) =>
              const Scaffold(body: Text('custom-cache-page')),
        ),
      ),
    );
    await pumpFrames(tester);
    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('cache-storage-tile')),
    );
    await pumpFrames(tester, frames: 25);
    expect(find.text('custom-cache-page'), findsOneWidget);
    await disposeTree(tester);
  });
}
