import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/queue_model.dart';
import 'package:kimi_client/features/queue/queue_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

Widget _wrapEn(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}

Future<void> _pumpSteps(WidgetTester tester, {int steps = 4}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

QueuedPromptItem _item(
  String id, {
  String? steer,
  required int createdAtMs,
  List<Map<String, dynamic>> skills = const <Map<String, dynamic>>[],
}) {
  return QueuedPromptItem(
    promptId: id,
    textPreview: 'message $id',
    steer: steer,
    createdAtMs: createdAtMs,
    skills: skills,
  );
}

void main() {
  testWidgets('QueuePanel renders English copy under en locale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 1, 1, 12);
    final staleMs = now
        .subtract(const Duration(minutes: 61))
        .millisecondsSinceEpoch;
    final freshMs = now
        .subtract(const Duration(minutes: 2))
        .millisecondsSinceEpoch;
    final port = FakeSessionCommandPort();
    final controller = QueuePanelController(
      initialSnapshot: QueueSnapshot(
        queued: <QueuedPromptItem>[
          _item(
            'p1',
            createdAtMs: staleMs,
            skills: <Map<String, dynamic>>[
              <String, dynamic>{'name': 'coder'},
            ],
          ),
          _item('p2', steer: 'checking', createdAtMs: freshMs),
          _item('p3', steer: 'refused', createdAtMs: freshMs),
          _item('p4', createdAtMs: freshMs),
        ],
      ),
      commandPort: port,
      clock: () => now,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrapEn(QueuePanel(controller: controller)));
    await _pumpSteps(tester);

    expect(find.text('Message queue (4)'), findsOneWidget);
    expect(find.text('Waiting 1 h 1 min'), findsOneWidget);
    expect(find.byTooltip('Queued for over 60 min'), findsOneWidget);
    expect(find.text('Checking steer…'), findsOneWidget);
    expect(find.text('Steer declined · Back in queue'), findsOneWidget);
    expect(find.byTooltip('Steer'), findsWidgets);
    expect(find.byTooltip('Withdraw'), findsWidgets);
    expect(find.text('Steer'), findsNothing);
    expect(find.text('Withdraw'), findsNothing);
    expect(find.text('Withdraw all'), findsOneWidget);
    expect(find.byTooltip('Move to top'), findsNothing);
    expect(find.byTooltip('Move up'), findsNothing);
    expect(find.byTooltip('Move down'), findsNothing);
    expect(find.byTooltip('Move to bottom'), findsNothing);
    expect(find.text('撤回全部'), findsNothing);

    await tester.tap(find.byKey(const Key('queue-abort-all-button')));
    await _pumpSteps(tester);
    expect(find.text('Withdraw all queued messages?'), findsOneWidget);
    expect(find.textContaining('4 queued messages'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.byKey(const Key('queue-abort-all-cancel')));
    await _pumpSteps(tester);
  });
}
