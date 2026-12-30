import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/assembly_support.dart';

Future<void> _setPhoneSize(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

InboxController _emptyInbox() {
  return InboxController(
    hosts: const <InboxHostDescriptor>[],
    fetcher: (host) async => const <Map<String, dynamic>>[],
    autoRefreshInterval: null,
  );
}

void main() {
  testWidgets('英文 locale 下 Shell 底部 4 个 Tab 显示英文标签', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: true,
      localeMode: 'en',
    );
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );
    await tester.pump(const Duration(milliseconds: 400));

    Finder navLabel(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    for (final label in const ['Inbox', 'Projects', 'Devices', 'Settings']) {
      expect(navLabel(label), findsOneWidget, reason: '英文 Tab: $label');
    }
  });

  testWidgets('中文 locale 下 Shell 底部 4 个 Tab 保持中文标签', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(
      onboardingCompleted: true,
      localeMode: 'zh',
    );
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(_emptyInbox()),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );
    await tester.pump(const Duration(milliseconds: 400));

    Finder navLabel(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    for (final label in const ['收件箱', '项目', '电脑', '设置']) {
      expect(navLabel(label), findsOneWidget, reason: '中文 Tab: $label');
    }
  });
}
