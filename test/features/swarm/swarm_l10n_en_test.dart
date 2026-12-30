import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapEn(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}

Future<void> _pumpSteps(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('SwarmListView empty state renders English copy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrapEn(const SwarmListView(tasks: [])));
    await _pumpSteps(tester);

    expect(find.text('Subagents: 0 · Running: 0'), findsOneWidget);
    expect(find.text('No subagent tasks yet'), findsOneWidget);
    expect(
      find.text('Subtasks will show up here once Swarm mode is on'),
      findsOneWidget,
    );
    expect(find.text('当前暂无子 agent 任务'), findsNothing);
  });

  testWidgets('SwarmCard renders English status, dialog and actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final task = SwarmTaskItem.fromJson(<String, dynamic>{
      'task_id': 't1',
      'kind': 'subagent',
      'status': 'running',
      'phase': 'working',
      'description': 'Explore codebase',
      'model': 'k2',
      'thinking': 'high',
      'started_at': '2026-12-29T10:00:00.000Z',
    });
    await tester.pumpWidget(
      _wrapEn(
        SingleChildScrollView(
          child: SwarmCard(
            task: task,
            outputPreview: 'latest output line',
            now: DateTime.utc(2026, 12, 29, 10, 0, 45),
            onTap: () {},
            onStop: () {},
          ),
        ),
      ),
    );
    await _pumpSteps(tester);

    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Subagent'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('运行中'), findsNothing);

    await tester.tap(find.byKey(const Key('swarm-stop-t1')));
    await _pumpSteps(tester);
    expect(find.text('Stop subagent "Explore codebase"?'), findsOneWidget);
    expect(find.byKey(const Key('swarm-stop-confirm-message')), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Confirm stop'), findsOneWidget);
    await tester.tap(find.byKey(const Key('swarm-stop-cancel-button')));
    await _pumpSteps(tester);
  });

  testWidgets('SideChatTabs renders English main chat and close dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrapEn(
        SideChatTabs(
          sideChats: const <SideChatTabItem>[
            SideChatTabItem(agentId: 'btw-1', title: 'Chat 1', busy: true),
          ],
          activeAgentId: 'main',
          onSelectAgent: (_) {},
          onCloseAgent: (_) => null,
          onNewSideChat: () {},
        ),
      ),
    );
    await _pumpSteps(tester);

    expect(find.text('Main chat'), findsOneWidget);
    expect(find.text('Chat 1'), findsOneWidget);
    expect(find.text('Side chat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('side-chat-close-btw-1')));
    await _pumpSteps(tester);
    expect(find.text('Close side chat?'), findsOneWidget);
    expect(
      find.text(
        'Closing the side chat ends that session (history stays in the session log)',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('side-chat-close-cancel')));
    await _pumpSteps(tester);
  });
}
