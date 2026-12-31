import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotifications extends NotificationsController {
  @override
  NotificationsState build() => const NotificationsState();

  @override
  Future<void> ensureLoaded() async {}
}

GoRouter _routerForInitial(String initial) {
  return GoRouter(
    initialLocation: initial,
    routes: <RouteBase>[
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: <RouteBase>[
          GoRoute(
            path: '/projects',
            builder: (_, _) => const Scaffold(body: Text('projects-page')),
          ),
          GoRoute(
            path: '/hosts',
            builder: (_, _) => const Scaffold(body: Text('hosts-page')),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, _) => const Scaffold(body: Text('settings-page')),
          ),
          GoRoute(
            path: '/hosts/add',
            builder: (_, _) => const Scaffold(body: Text('host-editor-page')),
          ),
        ],
      ),
    ],
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  for (final location in <String>['/hosts', '/settings']) {
    testWidgets('在 $location 主 Tab 按系统返回 replace 到项目页', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final router = _routerForInitial(location);
      addTearDown(router.dispose);
      ProviderContainer? captured;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsControllerProvider.overrideWith(
              _FakeNotifications.new,
            ),
          ],
          child: Builder(
            builder: (context) {
              captured = ProviderScope.containerOf(context);
              return MaterialApp.router(
                theme: KimiTheme.light(),
                routerConfig: router,
              );
            },
          ),
        ),
      );
      await _settle(tester);
      expect(router.state.uri.path, location);

      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(router.state.uri.path, '/projects');
      expect(router.canPop(), isFalse);
      expect(captured!.read(shellActiveTabProvider), ShellTab.projects);

      final popScopes = tester
          .widgetList<PopScope<Object?>>(
            find.descendant(
              of: find.byType(AppShell),
              matching: find.byType(PopScope),
            ),
          )
          .toList();
      expect(popScopes, isNotEmpty);
      expect(popScopes.every((p) => p.canPop), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('从项目页底部切到电脑页再按返回同样回项目页，详情页返回不被劫持', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = _routerForInitial('/projects');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsControllerProvider.overrideWith(_FakeNotifications.new),
        ],
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await _settle(tester);

    router.go('/hosts');
    await _settle(tester);
    router.push('/hosts/add');
    await _settle(tester);
    expect(router.state.uri.path, '/hosts/add');

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(router.state.uri.path, '/hosts');

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(router.state.uri.path, '/projects');
    expect(tester.takeException(), isNull);
  });
}
