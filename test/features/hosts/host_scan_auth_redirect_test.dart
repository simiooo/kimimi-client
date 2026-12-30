import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/pages/route_pages.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/hosts/ui/add_or_edit_host_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assembly/support/assembly_support.dart';

void main() {
  testWidgets('电脑添加页扫 /connect#b= 初始化链接跳转统一认证页并预填', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);

    final router = GoRouter(
      initialLocation: '/hosts/add',
      routes: <RouteBase>[
        GoRoute(
          path: '/hosts/add',
          builder: (context, state) => AddOrEditHostPage(
            scanQrCode: (context) async =>
                'http://192.168.1.8:18800/connect#b=K7M9-2Q4X',
          ),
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
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides(harness.services),
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-scan-qr-button')));
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('bootstrap-token-field'))
          .evaluate()
          .isNotEmpty,
      reason: '进入统一认证页初始化分段',
    );

    final login = tester.widget<LoginRoutePage>(find.byType(LoginRoutePage));
    expect(login.tab, 'bootstrap');
    expect(login.baseUrl, 'http://192.168.1.8:18800');
    expect(login.token, 'K7M9-2Q4X');
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields, contains('K7M9-2Q4X'));
    expect(fields, contains('http://192.168.1.8:18800'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('编辑电脑页扫 /connect#i= 邀请链接带上 hostId 跳转邀请分段', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);

    final router = GoRouter(
      initialLocation: '/hosts/edit/h1',
      routes: <RouteBase>[
        GoRoute(
          path: '/hosts/edit/:hostId',
          builder: (context, state) => AddOrEditHostPage(
            hostId: state.pathParameters['hostId'],
            scanQrCode: (context) async =>
                'http://192.168.1.8:18800/connect#i=ABCD1234efgh',
          ),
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
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides(harness.services),
        child: MaterialApp.router(
          theme: KimiTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-scan-qr-button')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('invite-code-field')).evaluate().isNotEmpty,
      reason: '进入统一认证页邀请分段',
    );

    final login = tester.widget<LoginRoutePage>(find.byType(LoginRoutePage));
    expect(login.tab, 'invite');
    expect(login.hostId, 'h1');
    expect(login.baseUrl, 'http://192.168.1.8:18800');
    expect(login.code, 'ABCD1234efgh');
    final inviteField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('invite-code-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(inviteField.controller.text, 'ABCD1234efgh');
    expect(tester.takeException(), isNull);
  });
}
