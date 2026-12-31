import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/theme/kimi_theme.dart';

import '../chat/ui/ui_test_support.dart' show makeTurn, reasoningItem;
import 'test_support.dart';

Future<void> _pump(WidgetTester tester, {int frames = 16}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  configureTestDrift();

  testWidgets('思考状态显示在顶栏左上角，输入框模型行不再显示状态胶囊', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = createMemoryDbSync();
    addTearDown(() async => db.close());
    final controller = ComposerDraftController(
      scope: sessionScope(),
      database: db,
    );
    await controller.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            projectName: 'kimimi',
            state: ConversationState(
              agentStatus: 'running',
              turns: <ChatTurn>[
                makeTurn(
                  turnId: 't-run',
                  ordinal: 1,
                  status: 'running',
                  outcome: null,
                  items: <ChatItem>[reasoningItem(status: 'running')],
                ),
              ],
            ),
            composer: ComposerBar(
              draftController: controller,
              onSubmit: FakeSubmitHandler().call,
              currentModel: 'm1',
              currentThinking: 'high',
            ),
          ),
        ),
      ),
    );
    await _pump(tester);

    expect(find.byKey(const Key('conversation-status-bar')), findsNothing);
    expect(find.byKey(const Key('composer-inline-status')), findsNothing);
    expect(find.text('kimimi'), findsNothing);
    expect(find.byKey(const Key('chat-header-thinking')), findsOneWidget);
    expect(find.byKey(const Key('chat-header-thinking-label')), findsOneWidget);

    final backCenter = tester.getCenter(
      find.byKey(const Key('chat-back-button')),
    );
    final statusCenter = tester.getCenter(
      find.byKey(const Key('chat-header-thinking')),
    );
    final modelPillCenter = tester.getCenter(
      find.byKey(const Key('composer-model-pill')),
    );
    expect(statusCenter.dx, greaterThan(backCenter.dx));
    expect(statusCenter.dy, closeTo(backCenter.dy, 6));
    expect(statusCenter.dy, lessThan(modelPillCenter.dy));
    expect(tester.takeException(), isNull);
    controller.dispose();
    await controller.awaitPersistence();
  });

  testWidgets('模型面板展开思考等级时所有胶囊完整包含在思考分组卡片内且无重叠溢出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: ModelThinkingSheet(
            models: const <ComposerModelOption>[
              ComposerModelOption(
                modelId: 'm1',
                label: 'K3.2 Flash',
                thinkingLevels: <String>['off', 'low', 'medium', 'high'],
              ),
            ],
            currentModel: 'm1',
            currentThinking: 'high',
          ),
        ),
      ),
    );
    await _pump(tester);
    await tester.tap(find.byKey(const Key('model-thinking-row')));
    await _pump(tester, frames: 10);

    expect(tester.takeException(), isNull);
    final rowRect = tester.getRect(find.byKey(const Key('model-thinking-row')));
    final thinkingGroup = find
        .ancestor(
          of: find.byKey(const Key('model-thinking-row')),
          matching: find.byType(Container),
        )
        .first;
    final groupRect = tester.getRect(thinkingGroup);
    expect(groupRect.height, greaterThan(rowRect.height + 20));

    final chipRects = <Rect>[];
    for (final level in <String>['off', 'low', 'medium', 'high']) {
      final chipFinder = find.byKey(Key('thinking-option-$level'));
      expect(chipFinder, findsOneWidget);
      final r = tester.getRect(chipFinder);
      expect(groupRect.left, lessThanOrEqualTo(r.left));
      expect(groupRect.right, greaterThanOrEqualTo(r.right));
      expect(groupRect.bottom, greaterThanOrEqualTo(r.bottom));
      chipRects.add(r);
    }
    for (var i = 0; i < chipRects.length; i++) {
      for (var j = i + 1; j < chipRects.length; j++) {
        expect(chipRects[i].overlaps(chipRects[j]), isFalse);
      }
    }
  });
}
