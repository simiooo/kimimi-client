import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('浅色主题深色状态栏图标；思考指示位于顶栏返回钮旁且空闲隐藏', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final runningState = ConversationState(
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
    );
    Widget buildFor(ConversationState state) => wrapTestApp(
      ChatDetailPage(
        sessionId: 's1',
        title: 'T',
        projectName: 'company',
        composer: const SizedBox(key: Key('composer-probe'), height: 64),
        state: state,
      ),
    );
    await tester.pumpWidget(buildFor(runningState));
    await pumpFrames(tester, frames: 10);

    expect(
      find.byWidgetPredicate(
        (w) =>
            w is AnnotatedRegion<SystemUiOverlayStyle> &&
            w.value.statusBarIconBrightness == Brightness.dark &&
            w.value.statusBarBrightness == Brightness.light,
      ),
      findsWidgets,
    );
    expect(
      KimiTheme.light().appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.dark,
    );
    expect(
      KimiTheme.dark().appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.light,
    );

    final backRect = tester.getRect(find.byKey(const Key('chat-back-button')));
    final indicatorFinder = find.byKey(const Key('chat-header-thinking'));
    final indicatorRect = tester.getRect(indicatorFinder);
    final optionsRect = tester.getRect(
      find.byKey(const Key('chat-options-button')),
    );

    expect(indicatorRect.left, greaterThan(backRect.right));
    expect(indicatorRect.right, lessThan(optionsRect.left));
    expect(indicatorRect.center.dy, closeTo(backRect.center.dy, 6));
    expect(find.text('company'), findsNothing);
    expect(
      find.descendant(of: find.byType(ListView), matching: indicatorFinder),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('chat-header-scrim')), findsOneWidget);

    await tester.pumpWidget(
      buildFor(
        ConversationState(
          turns: <ChatTurn>[
            makeTurn(
              turnId: 't1',
              ordinal: 1,
              items: <ChatItem>[userItem(itemId: 'u1', text: '正文内容')],
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await pumpFrames(tester, frames: 4);
    expect(find.byKey(const Key('chat-header-thinking')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
