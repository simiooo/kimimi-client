import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  testWidgets('settings page renders global English labels under en locale', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    final themeChanges = <ThemeMode>[];
    var archivedCalls = 0;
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
          onThemeModeChanged: themeChanges.add,
          onOpenArchived: () => archivedCalls++,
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

    // 英文界面下同样不展示任何单台电脑信息
    expect(find.text('alice'), findsNothing);
    expect(find.text('Admin'), findsNothing);
    expect(find.text('Mac mini'), findsNothing);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Version 1.4.0'), findsNothing);

    await expectVisible(find.text('Theme mode'));
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('theme-settings-tile')));
    await pumpFrames(tester, frames: 25);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('theme-option-light')));
    await pumpFrames(tester, frames: 25);
    expect(themeChanges, <ThemeMode>[ThemeMode.light]);
    expect(find.text('Light'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('archived-projects-tile')),
      150,
      scrollable: scrollable,
    );
    await tester.tap(find.byKey(const ValueKey('archived-projects-tile')));
    await pumpFrames(tester);
    expect(archivedCalls, 1);

    await expectVisible(find.text('Storage & Cache').first);
    expect(find.text('Connection status'), findsNothing);
    expect(find.text('Connection & Device Maintenance'), findsNothing);
    expect(find.byKey(const ValueKey('change-password-tile')), findsNothing);
    expect(find.byKey(const ValueKey('logout-tile')), findsNothing);
    await expectVisible(find.text('Version 1.0.0'));

    await disposeTree(tester);
  });
}
