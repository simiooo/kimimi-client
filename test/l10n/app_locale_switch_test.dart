import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
import 'package:material_ui/material_ui.dart';

import '../app/assembly/support/assembly_support.dart';

void main() {
  testWidgets('English start then switch to Chinese updates live UI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(
      onboardingCompleted: true,
      localeMode: 'en',
    );
    addTearDown(harness.dispose);
    final inbox = InboxController(
      hosts: const <InboxHostDescriptor>[],
      fetcher: (host) async => const <Map<String, dynamic>>[],
      autoRefreshInterval: null,
    );
    addTearDown(inbox.dispose);

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(inbox),
        ],
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Inbox').evaluate().isNotEmpty) break;
    }
    expect(find.text('Inbox'), findsWidgets);
    final toolbar = find.byType(M3FloatingToolbar);
    expect(
      find.descendant(of: toolbar, matching: find.byTooltip('Projects')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: toolbar, matching: find.byTooltip('Settings')),
      findsOneWidget,
    );

    final scope = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );
    await scope.read(appLocaleModeProvider.notifier).setMode(AppLocaleMode.zh);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('收件箱').evaluate().isNotEmpty) break;
    }
    expect(find.text('收件箱'), findsWidgets);
    expect(
      find.descendant(of: toolbar, matching: find.byTooltip('项目')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: toolbar, matching: find.byTooltip('设置')),
      findsOneWidget,
    );
  });
}
