import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  testWidgets('settings page renders English labels under en locale', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: SettingsPage(
          userName: 'alice',
          systemRole: 'admin',
          hostName: 'Mac mini',
          gatewayUrl: 'http://192.168.31.47:18800',
          gatewayVersion: '1.4.0',
          appVersion: '1.0.0',
          isAdmin: true,
          connectionSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.online,
          ),
        ),
      ),
    );
    await pumpFrames(tester);

    final scrollable = find.byType(Scrollable).first;
    Future<void> expectVisible(Finder finder) async {
      await tester.scrollUntilVisible(finder, 150, scrollable: scrollable);
      expect(finder, findsWidgets);
    }

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Version 1.4.0'), findsOneWidget);

    await expectVisible(find.text('Appearance'));
    await expectVisible(find.text('Theme mode'));
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);

    await expectVisible(find.text('Connection & Devices'));
    expect(find.text('Connection status'), findsOneWidget);
    expect(find.text('Connection & Device Maintenance'), findsOneWidget);
    await expectVisible(find.text('Storage & Cache').first);
    await expectVisible(find.text('Account & Security'));
    expect(find.text('Change password'), findsOneWidget);
    expect(find.text('Sign out of this account'), findsOneWidget);
    await expectVisible(find.text('Version 1.0.0'));

    await disposeTree(tester);
  });
}
