import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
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

M3FloatingToolbar _toolbar(WidgetTester tester) =>
    tester.widget<M3FloatingToolbar>(find.byType(M3FloatingToolbar));

String _selectedLabel(WidgetTester tester) {
  final selected = _toolbar(tester).actions
      .where((action) => action.selected)
      .toList();
  expect(selected, hasLength(1));
  return selected.single.semanticLabel;
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required String localeMode,
}) async {
  await _setPhoneSize(tester);
  final harness = await createTestHarness(
    onboardingCompleted: true,
    localeMode: localeMode,
    hosts:
        const <({String hostId, String name, String baseUrl, HostMode mode})>[],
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
    () => find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
    reason: 'Shell 可见',
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _expectToolbarNavigation(
  WidgetTester tester, {
  required List<String> labels,
}) async {
  final toolbar = find.byType(M3FloatingToolbar);
  expect(toolbar, findsOneWidget);
  expect(find.byType(NavigationBar), findsNothing);
  expect(_selectedLabel(tester), labels.first);

  Finder toolbarText(String label) =>
      find.descendant(of: toolbar, matching: find.text(label));
  Finder toolbarTab(String label) =>
      find.descendant(of: toolbar, matching: find.byTooltip(label));

  for (final label in labels) {
    expect(toolbarTab(label), findsOneWidget, reason: 'Tab 提示: $label');
  }
  expect(toolbarText(labels.first), findsOneWidget);
  for (final label in labels.skip(1)) {
    expect(toolbarText(label), findsNothing, reason: '未选中项仅显示图标');
  }

  for (final label in [...labels.skip(1), labels.first]) {
    await tester.tap(toolbarTab(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(_selectedLabel(tester), label, reason: '切换后选中 $label');
    expect(toolbarText(label), findsOneWidget, reason: '选中项展开文字 $label');
    for (final other in labels.where((item) => item != label)) {
      expect(toolbarText(other), findsNothing, reason: '未选中项 $other 收起文字');
    }
    expect(tester.takeException(), isNull);
  }
}

void main() {
  testWidgets('英文 locale 下 Shell 底部 4 个 Tab 使用英文文案并可切换', (tester) async {
    await _pumpShell(tester, localeMode: 'en');
    await _expectToolbarNavigation(
      tester,
      labels: const ['Inbox', 'Projects', 'Devices', 'Settings'],
    );
  });

  testWidgets('中文 locale 下 Shell 底部 4 个 Tab 保持中文文案并可切换', (tester) async {
    await _pumpShell(tester, localeMode: 'zh');
    await _expectToolbarNavigation(
      tester,
      labels: const ['收件箱', '项目', '电脑', '设置'],
    );
  });
}
