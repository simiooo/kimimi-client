import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/main.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
import 'package:material_ui/material_ui.dart';

import 'app/assembly/support/assembly_support.dart';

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

Future<void> _writeLocalDraft(
  TestHarness harness, {
  required String text,
}) async {
  final controller = ComposerDraftController(
    scope: DraftScope.session(
      hostId: 'h1',
      ownerUserKey: 'device',
      sessionId: 's_draft',
      agentId: 'main',
      workspaceId: 'ws1',
    ),
    database: harness.db,
    throttle: const Duration(milliseconds: 10),
    selectionDebounce: const Duration(milliseconds: 5),
  );
  await controller.load();
  controller.applyDisplayEdit(text);
  await controller.flush();
  controller.dispose();
  await controller.awaitPersistence();
}

void main() {
  testWidgets('首启显示引导，完成后落收件箱；再次启动直接进主 Shell', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: false);
    addTearDown(harness.dispose);
    final inbox = _emptyInbox();

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(inbox),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('灵感，接着聊'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding_skip')));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '进入主 Shell',
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('收件箱'), findsWidgets);
    final prefs = SettingsOnboardingPrefsStore(SettingsRepository(harness.db));
    expect(await prefs.isCompleted(), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '重启后直接进入主 Shell',
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('灵感，接着聊'), findsNothing);
    expect(find.text('收件箱'), findsWidgets);
  });

  testWidgets('4 Tab 切换渲染真实页面，顶栏草稿箱入口可打开并返回', (tester) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    await _writeLocalDraft(harness, text: '草稿预览内容');

    final projects = FakeProjectsDataSource()
      ..projects = <ProjectItem>[
        const ProjectItem(
          workspaceId: 'ws1',
          projectId: 'p1',
          name: 'Alpha 项目',
          root: '/tmp/alpha',
          claimed: true,
          isMember: true,
          myRole: 'owner',
          sessionCount: 2,
        ),
      ];
    final inbox = _emptyInbox();

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(inbox),
          projectsDataSourceProvider.overrideWithValue(projects),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );

    Finder navTab(String label) => find.descendant(
      of: find.byType(M3FloatingToolbar),
      matching: find.byTooltip(label),
    );

    await tester.tap(navTab('项目'));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('project-name-ws1')).evaluate().isNotEmpty,
      reason: '项目卡片渲染',
    );
    expect(find.text('Alpha 项目'), findsWidgets);

    await tester.tap(navTab('电脑'));
    await pumpUntil(
      tester,
      () => find.text('我的电脑').evaluate().isNotEmpty,
      reason: '电脑页渲染',
    );
    expect(find.text('家中电脑'), findsWidgets);

    await tester.tap(navTab('设置'));
    await pumpUntil(
      tester,
      () => find.text('未登录用户').evaluate().isNotEmpty,
      reason: '设置页渲染',
    );

    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('shell-drafts-action'))
          .evaluate()
          .isNotEmpty,
      reason: '草稿箱入口可见',
    );
    await tester.tap(find.byKey(const ValueKey('shell-drafts-action')));
    await pumpUntil(
      tester,
      () => find.text('草稿箱').evaluate().isNotEmpty,
      reason: '草稿箱页打开',
    );
    await pumpUntil(
      tester,
      () => find.textContaining('草稿预览内容').evaluate().isNotEmpty,
      reason: '本地草稿列表显示预览',
    );

    await tester.tap(find.byType(BackButton));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: '返回主 Shell',
    );
  });

  testWidgets('平板 1200x900 双栏布局无溢出：Rail + 当前 Tab 列表 + 空态', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final inbox = _emptyInbox();

    await tester.pumpWidget(
      KimimiApp(
        services: harness.services,
        providerOverrides: <Override>[
          inboxControllerProvider.overrideWithValue(inbox),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('shell-navigation-rail'))
          .evaluate()
          .isNotEmpty,
      reason: '平板 Rail 可见',
    );
    expect(find.byKey(const ValueKey('shell-detail-empty')), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(M3FloatingToolbar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机端悬浮底栏为 M3FloatingToolbar 胶囊，居中悬浮且 390x844 无溢出', (
    tester,
  ) async {
    await _setPhoneSize(tester);
    final harness = await createTestHarness(onboardingCompleted: true);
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
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(NavigationBar), findsNothing);
    final toolbar = find.byType(M3FloatingToolbar);
    expect(toolbar, findsOneWidget);
    final capsule = find.byKey(const ValueKey('app-floating-toolbar'));
    expect(capsule, findsOneWidget);
    final material = tester.widget<Material>(capsule);
    expect(material.shape, const StadiumBorder());
    expect(material.elevation, 4);
    final scaffold = tester.widget<Scaffold>(
      find.ancestor(of: capsule, matching: find.byType(Scaffold)).first,
    );
    expect(scaffold.extendBody, isTrue);
    expect(scaffold.bottomNavigationBar, isNull);
    final rect = tester.getRect(capsule);
    expect(rect.left, greaterThanOrEqualTo(16.0 - 0.01));
    expect(rect.right, lessThanOrEqualTo(390.0 - 16.0 + 0.01));
    expect(rect.bottom, lessThanOrEqualTo(844.0 - 12.0 + 0.01));
    expect(rect.center.dx, closeTo(195.0, 0.5));
    expect(rect.width, lessThan(390.0 - 32.0));
    expect(tester.takeException(), isNull);

    Finder toolbarTab(String label) =>
        find.descendant(of: toolbar, matching: find.byTooltip(label));
    String selectedLabel() {
      final actions = tester.widget<M3FloatingToolbar>(toolbar).actions;
      final selected = actions.where((action) => action.selected).toList();
      expect(selected, hasLength(1));
      return selected.single.semanticLabel;
    }

    expect(
      find.descendant(of: toolbar, matching: find.text('收件箱')),
      findsOneWidget,
    );
    for (final label in const ['项目', '电脑', '设置', '收件箱']) {
      await tester.tap(toolbarTab(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(selectedLabel(), label, reason: '切换到 $label 选中态更新');
      expect(
        find.descendant(of: toolbar, matching: find.text(label)),
        findsOneWidget,
        reason: '仅选中项展开文字 $label',
      );
      expect(tester.takeException(), isNull, reason: '切换到 $label 无溢出');
    }
  });
}
