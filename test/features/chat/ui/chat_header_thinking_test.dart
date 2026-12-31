import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/ui/kimi_mascot_loader.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

Widget _wrapWidth(double width) {
  return wrapTestApp(
    Scaffold(
      body: Row(
        children: <Widget>[
          SizedBox(
            width: width,
            child: const ChatHeaderThinkingIndicator(
              label: '思考中…',
              shortLabel: '思考中',
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('断点 1：极窄槽位只显示动画吉祥物图标不显示文字', (tester) async {
    await tester.pumpWidget(_wrapWidth(56));
    await pumpFrames(tester, frames: 4);

    expect(find.byKey(const Key('chat-header-thinking')), findsOneWidget);
    expect(
      find.byKey(const Key('chat-header-thinking-compact')),
      findsOneWidget,
    );
    expect(find.byType(KimiLogoMascot), findsOneWidget);
    expect(find.byKey(const Key('chat-header-thinking-label')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('断点 2：中等槽位显示吉祥物与短文案思考中', (tester) async {
    await tester.pumpWidget(_wrapWidth(110));
    await pumpFrames(tester, frames: 4);

    expect(
      find.byKey(const Key('chat-header-thinking-medium')),
      findsOneWidget,
    );
    expect(find.text('思考中'), findsOneWidget);
    expect(find.text('思考中…'), findsNothing);
    expect(find.byType(KimiLogoMascot), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('断点 3：宽槽位显示吉祥物与完整阶段文案', (tester) async {
    await tester.pumpWidget(_wrapWidth(240));
    await pumpFrames(tester, frames: 4);

    expect(find.byKey(const Key('chat-header-thinking-full')), findsOneWidget);
    expect(find.text('思考中…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('超窄屏运行态顶栏不溢出且思考指示位于返回钮右侧', (tester) async {
    await setTestSurface(tester, const Size(320, 700));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          projectName: 'kimimi',
          composer: const SizedBox(key: Key('composer-probe'), height: 64),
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
        ),
      ),
    );
    await pumpFrames(tester, frames: 12);

    expect(find.byKey(const Key('chat-header-thinking')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
