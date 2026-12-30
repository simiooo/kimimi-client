import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';
import 'package:kimi_client/features/auth/ui/auth_flow_page.dart';
import 'package:kimi_client/features/auth/ui/login_page.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_test_support.dart';

void main() {
  late FakeAuthApi api;
  late InMemoryAuthCredentialStore store;
  late AuthSessionManager manager;

  setUp(() {
    api = FakeAuthApi();
    store = InMemoryAuthCredentialStore();
    manager = AuthSessionManager(api: api, credentialStore: store);
  });

  tearDown(() {
    manager.dispose();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      child: MaterialApp(
        theme: KimiTheme.light(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: child,
      ),
    );
  }

  testWidgets('login page renders English labels and validation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(LoginPage(sessionManager: manager)));
    await tester.pump();

    expect(find.text('Kimi Remote'), findsOneWidget);
    expect(find.text('Address'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Set up admin account'), findsOneWidget);
    expect(find.text('Register with invite code'), findsOneWidget);

    final submit = find.byKey(const ValueKey('login-submit-button'));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Enter your username'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(api.loginCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('auth flow renders English tabs, bootstrap and invite labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrap(
        AuthFlowPage(
          sessionManager: manager,
          initialTab: 'bootstrap',
          needsBootstrapLoader: (_) async => true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Set up this computer'), findsOneWidget);
    expect(find.text('Setup code'), findsOneWidget);
    expect(find.text('Admin username'), findsOneWidget);
    expect(find.text('Finish setup'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Set up'), findsOneWidget);
    expect(find.text('Invite'), findsOneWidget);

    await tester.tap(find.text('Invite'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Register with an invite code'), findsOneWidget);
    expect(find.text('Invite code'), findsOneWidget);
    expect(find.text('Register and sign in'), findsOneWidget);

    await tester.tap(find.text('Sign in').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Kimi Remote'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-username-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-submit-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
