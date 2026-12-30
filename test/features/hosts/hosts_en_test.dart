import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/host_service.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';
import 'package:kimi_client/features/hosts/ui/add_or_edit_host_page.dart';
import 'package:kimi_client/features/hosts/ui/hosts_page.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'host_test_support.dart';

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
  });

  tearDown(() async {
    await db.close();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
        hostAuthSummaryLoaderProvider.overrideWithValue(
          (hostId) async => HostAuthSummary(
            hostId: hostId,
            connectionState: HostAuthConnectionState.connectedAuthenticated,
            userName: 'Alice',
            systemRole: 'admin',
          ),
        ),
      ],
      child: MaterialApp(
        theme: KimiTheme.light(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: child,
      ),
    );
  }

  testWidgets('hosts page renders English labels and delete dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await repo.upsertHost(
      hostId: 'h1',
      name: 'Home computer',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      activeBaseUrl: 'http://192.168.31.47:18800',
      gatewayInstanceId: 'gw-instance-123456',
      nowMs: 100,
    );
    await tester.pumpWidget(wrap(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('hosts-refresh-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('hosts-add-button')), findsOneWidget);
    expect(find.text('Home computer'), findsOneWidget);
    expect(find.text('Local network'), findsOneWidget);
    expect(find.text('Connected · Signed in'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Add computer'), findsNothing);
    expect(find.text('Shared'), findsNothing);
    expect(find.text('http://192.168.31.47:18800'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('host-card-h1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('host-detail-name')), findsOneWidget);
    expect(find.text('Account & sign-in'), findsOneWidget);
    expect(find.text('Applies only to "Home computer"'), findsOneWidget);
    expect(find.text('Sign out on this computer'), findsOneWidget);
    expect(find.text('Connected · Signed in'), findsOneWidget);

    final deleteFinder = find.byKey(const ValueKey('delete-host-h1'));
    await tester.ensureVisible(deleteFinder);
    await tester.pump();
    await tester.tap(deleteFinder);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Delete "Home computer"?'), findsOneWidget);
    expect(
      find.text(
        'Unsent drafts on this device are kept by default. '
        'You can add this computer again anytime.',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('delete-host-dialog')),
        matching: find.text('Delete computer'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add host page renders English labels without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = HostService(
      repository: repo,
      credentialStore: credentials,
      probeClient: probe,
      nowMs: () => 1000,
    );
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();

    expect(find.text('Add computer'), findsOneWidget);
    expect(find.text('Device name (optional)'), findsOneWidget);
    expect(find.text('Connection type'), findsOneWidget);
    expect(find.text('Address'), findsOneWidget);
    expect(find.text('Shared'), findsOneWidget);
    expect(find.text('Direct'), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.1.8:18800',
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      find.text('Will connect to http://192.168.1.8:18800'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
