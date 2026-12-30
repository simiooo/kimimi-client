import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapEn(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: child,
  );
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxSteps = 60,
  Duration step = const Duration(milliseconds: 20),
  String reason = 'condition',
}) async {
  for (var i = 0; i < maxSteps; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
  fail('Timed out waiting for: $reason');
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Map<String, dynamic> _session(
  String id, {
  required String title,
  String workspaceName = 'Client',
  String pendingInteraction = 'none',
  String activity = 'idle',
  int subagents = 0,
  required int updatedAtMs,
}) {
  return <String, dynamic>{
    'id': id,
    'title': title,
    'workspace_id': 'ws-$id',
    'workspace_name': workspaceName,
    'pending_interaction': pendingInteraction,
    'pending_approval_count': pendingInteraction == 'approval' ? 1 : 0,
    'pending_question_count': 0,
    'activity': activity,
    'running_subagent_count': subagents,
    'updated_at_ms': updatedAtMs,
    'interaction_id': pendingInteraction == 'approval' ? 'int-$id' : null,
  };
}

void main() {
  testWidgets('InboxPage renders English copy under en locale', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    const updatedAtMs = 1700000000000;
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[
        InboxHostDescriptor(
          hostId: 'h1',
          name: 'Home PC',
          baseUrl: 'http://h1.local',
        ),
      ],
      fetcher: (host) async => <Map<String, dynamic>>[
        _session(
          's1',
          title: 'Fix login',
          pendingInteraction: 'approval',
          updatedAtMs: updatedAtMs,
        ),
        _session(
          's2',
          title: 'Run tests',
          activity: 'turn',
          subagents: 2,
          updatedAtMs: updatedAtMs,
        ),
      ],
      autoRefreshInterval: null,
    );
    addTearDown(controller.dispose);
    final now = DateTime.fromMillisecondsSinceEpoch(
      updatedAtMs + 3 * 60 * 1000,
    );

    await tester.pumpWidget(
      _wrapEn(
        InboxPage(
          controller: controller,
          autoRefresh: false,
          clock: () => now,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => controller.items.length == 2 && !controller.isLoading,
    );

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Needs your review'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('Running (1)'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('All devices'), findsOneWidget);
    expect(find.text('Pending approval'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('3 min ago'), findsNWidgets(2));
    expect(find.text('Subtasks: 2'), findsOneWidget);
    expect(find.text('待你处理'), findsNothing);
    expect(find.text('去处理'), findsNothing);
  });
}
