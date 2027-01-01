import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/pages/route_pages.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assembly/support/assembly_support.dart';

void main() {
  testWidgets('添加电脑保存后去登录，登录成功落到电脑页而不是回到地址输入页', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);

    final router = GoRouter(
      initialLocation: '/hosts/add',
      routes: <RouteBase>[
        GoRoute(
          path: '/hosts/add',
          builder: (context, state) => const HostEditorRoutePage(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginRoutePage(
            hostId: state.uri.queryParameters['hostId'],
            baseUrl: state.uri.queryParameters['baseUrl'] ?? '',
            tab: state.uri.queryParameters['tab'],
            code: state.uri.queryParameters['code'] ?? '',
            raw: state.uri.queryParameters['raw'] ?? '',
            token: state.uri.queryParameters['token'] ?? '',
            returnTo: state.uri.queryParameters['returnTo'],
          ),
        ),
        GoRoute(
          path: '/hosts',
          builder: (context, state) =>
              const Scaffold(body: Text('hosts-page-target')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides(harness.services),
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          routerConfig: router,
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('host-lan-url-field'))
          .evaluate()
          .isNotEmpty,
      reason: '添加电脑页加载完成',
    );

    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.99',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('save-host-button')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('save-host-button')));
    await pumpUntil(
      tester,
      () => find.byType(LoginRoutePage).evaluate().isNotEmpty,
      reason: '保存成功且未登录时进入登录页',
    );

    final login = tester.widget<LoginRoutePage>(find.byType(LoginRoutePage));
    expect(login.returnTo, '/hosts');

    final authFlow = tester.widget<AuthFlowPage>(find.byType(AuthFlowPage));
    authFlow.onAuthenticated!(
      const AuthSessionData(
        accessToken: 'access-add-flow',
        refreshToken: 'refresh-add-flow',
        userId: 'u_add',
        username: 'bob',
        systemRole: 'member',
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('hosts-page-target').evaluate().isNotEmpty,
      reason: '登录成功后进入电脑页',
    );

    await pumpUntil(
      tester,
      () => find.byType(LoginRoutePage).evaluate().isEmpty,
      reason: '登录路由退场动画完成',
    );
    final location = router.routerDelegate.currentConfiguration.uri;
    expect(location.path, '/hosts');
    expect(find.byType(LoginRoutePage), findsNothing);
    expect(router.canPop(), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
