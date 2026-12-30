import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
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

    await tester.pumpWidget(KimimiApp(services: harness.services));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Projects').evaluate().isNotEmpty) break;
    }
    expect(find.text('Projects'), findsWidgets);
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
      if (find.text('项目').evaluate().isNotEmpty) break;
    }
    expect(find.text('项目'), findsWidgets);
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
