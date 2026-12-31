import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('浅色主题下聊天页状态栏为深色图标，项目名在悬浮顶栏返回钮旁且不混入消息列表', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          projectName: 'company',
          state: ConversationState(
            turns: <ChatTurn>[
              makeTurn(
                items: <ChatItem>[userItem(itemId: 'u1', text: '正文内容')],
              ),
            ],
          ),
        ),
      ),
    );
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
    final subtitleFinder = find.byKey(const Key('chat-subtitle'));
    final subtitleRect = tester.getRect(subtitleFinder);
    final optionsRect = tester.getRect(
      find.byKey(const Key('chat-options-button')),
    );

    expect(subtitleRect.left, greaterThan(backRect.right));
    expect(subtitleRect.right, lessThan(optionsRect.left));
    expect(subtitleRect.center.dy, closeTo(backRect.center.dy, 6));

    // 项目名胶囊不在 ListView 内部，不会随消息流滚动穿过顶栏。
    expect(
      find.descendant(of: find.byType(ListView), matching: subtitleFinder),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('chat-header-scrim')), findsOneWidget);
  });
}
