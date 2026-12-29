import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';
import 'package:kimi_client/features/auth/domain/auth_models.dart';
import 'package:kimi_client/features/auth/ui/invite_register_page.dart';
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
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pumpAndSettle();
  }

  EditableText editableOf(WidgetTester tester, Key key) {
    return tester.widget<EditableText>(
      find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
    );
  }

  Future<void> fillCredentials(
    WidgetTester tester, {
    String username = 'bob',
    String password = 'password1',
    String? confirm,
  }) async {
    await tester.enterText(
      find.byKey(const ValueKey('invite-username-field')),
      username,
    );
    await tester.enterText(
      find.byKey(const ValueKey('invite-password-field')),
      password,
    );
    await tester.enterText(
      find.byKey(const ValueKey('invite-confirm-password-field')),
      confirm ?? password,
    );
  }

  testWidgets('initial invite link prefills code and gateway url', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-777',
        ),
      ),
    );
    await tester.pump();
    expect(
      editableOf(tester, const ValueKey('invite-code-field')).controller.text,
      'INV-777',
    );
    expect(
      editableOf(
        tester,
        const ValueKey('invite-gateway-url-field'),
      ).controller.text,
      'http://192.168.31.47:18800',
    );
    expect(find.byKey(const ValueKey('invite-prefill-notice')), findsOneWidget);
  });

  testWidgets('initial pure code prefills code only', (tester) async {
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'PURE-CODE',
          initialGatewayUrl: 'https://gw.example.com',
        ),
      ),
    );
    await tester.pump();
    expect(
      editableOf(tester, const ValueKey('invite-code-field')).controller.text,
      'PURE-CODE',
    );
    expect(
      editableOf(
        tester,
        const ValueKey('invite-gateway-url-field'),
      ).controller.text,
      'https://gw.example.com',
    );
  });

  testWidgets('invalid initial invite link shows inline error', (tester) async {
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'kimiapp://invite?url=http%3A%2F%2Fh',
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('invite-error-text')), findsOneWidget);
    expect(find.textContaining('缺少邀请码'), findsOneWidget);
  });

  testWidgets('mismatched confirm password shows error and blocks submit', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'INV-1',
        ),
      ),
    );
    await tester.pump();
    await fillCredentials(tester, password: 'password1', confirm: 'password2');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('invite-submit-button')),
    );
    await settle(tester);
    expect(find.text('两次输入的密码不一致'), findsOneWidget);
    expect(api.registerCalls, 0);
  });

  testWidgets('password shorter than 8 chars is rejected', (tester) async {
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'INV-1',
        ),
      ),
    );
    await tester.pump();
    await fillCredentials(tester, password: 'short');
    await tapVisible(
      tester,
      find.byKey(const ValueKey('invite-submit-button')),
    );
    await settle(tester);
    expect(find.text('密码至少需要 8 位'), findsOneWidget);
    expect(api.registerCalls, 0);
  });

  testWidgets('successful invite registration logs in and calls callback', (
    tester,
  ) async {
    AuthSessionData? authenticated;
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          hostId: 'h1',
          sessionManager: manager,
          initialInviteLinkOrCode: 'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-9',
          onAuthenticated: (session) => authenticated = session,
        ),
      ),
    );
    await tester.pump();
    await fillCredentials(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('invite-submit-button')),
    );
    await settle(tester);
    expect(api.registerCalls, 1);
    expect(api.lastInviteCode, 'INV-9');
    expect(api.lastUsername, 'bob');
    expect(authenticated, isNotNull);
    expect(authenticated!.systemRole, 'member');
    expect(await store.read('access_token:h1'), 'access-1');
    expect(
      await store.read('gateway_base_url:h1'),
      'http://192.168.31.47:18800',
    );
  });

  testWidgets('server validation error is shown inline', (tester) async {
    api.onRegister = () async => throw GatewayApiException(
      ApiError.fromEnvelope(code: 40001, msg: '邀请码已失效或次数已用完', httpStatus: 400),
    );
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'EXPIRED',
        ),
      ),
    );
    await tester.pump();
    await fillCredentials(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('invite-submit-button')),
    );
    await settle(tester);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('invite-error-text')),
    );
    expect(error.data, '邀请码已失效或次数已用完');
  });

  testWidgets('dispose while register pending completes without exception', (
    tester,
  ) async {
    final completer = Completer<AuthSessionData>();
    api.onRegister = () => completer.future;
    await tester.pumpWidget(
      wrap(
        InviteRegisterPage(
          sessionManager: manager,
          initialInviteLinkOrCode: 'INV-1',
        ),
      ),
    );
    await tester.pump();
    await fillCredentials(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('invite-submit-button')),
    );
    await tester.pump();
    expect(api.registerCalls, 1);
    await tester.pumpWidget(const SizedBox());
    completer.complete(sampleSession(systemRole: 'member'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  });
}
