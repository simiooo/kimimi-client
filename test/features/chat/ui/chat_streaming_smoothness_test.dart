import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

int _maxRichTextLength(WidgetTester tester) {
  var max = 0;
  for (final rich in tester.widgetList<RichText>(
    find.descendant(
      of: find.byType(ChatMarkdown),
      matching: find.byType(RichText),
    ),
  )) {
    final length = rich.text.toPlainText().length;
    if (length > max) max = length;
  }
  return max;
}

ScrollPosition _position(WidgetTester tester) {
  final list = tester.widget<ListView>(
    find.byKey(const ValueKey('chat-history-list')),
  );
  return list.controller!.position;
}

void main() {
  testWidgets('ChatMarkdown 挂载即全量显示，追加文字分批出现并最终完整落字', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    const initial = '这是挂载时已经存在的回答。';
    const extra = '随后追加的一段新内容用来验证文字不会一帧全部蹦出来而是按节奏平滑出现并且最终能够完整显示。';
    var text = initial;
    late StateSetter setHostState;

    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Align(
                alignment: Alignment.topLeft,
                child: ChatMarkdown(text, isStreaming: true),
              );
            },
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 5);
    expect(_maxRichTextLength(tester), initial.length);

    setHostState(() => text = '$initial$extra');
    await tester.pump(const Duration(milliseconds: 16));
    final midReveal = _maxRichTextLength(tester);
    expect(midReveal, lessThan(initial.length + extra.length));

    await pumpFrames(tester, frames: 90);
    expect(_maxRichTextLength(tester), initial.length + extra.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开启减弱动态效果时流式追加文字直接全量显示', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    var text = '开头内容';
    late StateSetter setHostState;

    await tester.pumpWidget(
      wrapTestApp(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return ChatMarkdown(text, isStreaming: true);
              },
            ),
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 3);
    setHostState(() => text = '$text，后面追加的一整段话应当立即完整呈现');
    await tester.pump(const Duration(milliseconds: 16));
    expect(_maxRichTextLength(tester), text.length);
  });

  testWidgets('贴底跟随时流式增长在同一帧补偿滚动偏移，离底后不抢滚动', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    var reply = '第一段回复。';
    ConversationState buildState() => ConversationState(
      agentStatus: 'running',
      turns: <ChatTurn>[
        makeTurn(
          status: 'running',
          outcome: null,
          items: <ChatItem>[
            for (var i = 0; i < 20; i++)
              userItem(itemId: 'u-$i', text: '历史消息 $i：这是一段用于撑出滚动高度的内容'),
            userItem(itemId: 'u-last', text: '请解释一下这个问题'),
            assistantItem(itemId: 'a1', text: reply, status: 'running'),
          ],
        ),
      ],
    );
    final controller = ChatViewController(initialState: buildState());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapTestApp(ChatDetailPage(sessionId: 's1', controller: controller)),
    );
    await pumpFrames(tester, frames: 25);
    final pos = _position(tester);
    expect((pos.maxScrollExtent - pos.pixels).abs(), lessThan(1.5));

    reply = List<String>.filled(8, '继续输出新的回答内容，让段落高度明显增长。').join();
    controller.updateState(buildState());
    await tester.pump();
    expect((pos.maxScrollExtent - pos.pixels).abs(), lessThan(1.5));
    expect(pos.activity, isA<IdleScrollActivity>());
    await pumpFrames(tester, frames: 90);

    pos.jumpTo(pos.maxScrollExtent - 400);
    await pumpFrames(tester, frames: 5);
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
    final readingPixels = pos.pixels;

    reply = '$reply\n\n再补充一段离底阅读时不应拉动视口的内容。';
    controller.updateState(buildState());
    await pumpFrames(tester, frames: 5);
    expect((pos.pixels - readingPixels).abs(), lessThan(1.0));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
  });

  testWidgets('助手流式结束后复制入口平滑展开且可正常复制', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = (call.arguments as Map).cast<String, dynamic>();
          copied.add(args['text']?.toString() ?? '');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    const fullText = '这是助手完整回复内容';
    late StateSetter setHostState;
    var ended = false;

    await tester.pumpWidget(
      wrapTestApp(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return ChatDetailPage(
              sessionId: 's1',
              title: 'T',
              state: ConversationState(
                agentStatus: ended ? 'idle' : 'running',
                turns: <ChatTurn>[
                  makeTurn(
                    status: ended ? 'ended' : 'running',
                    outcome: ended ? 'completed' : null,
                    items: <ChatItem>[
                      assistantItem(
                        itemId: 'a1',
                        text: fullText,
                        status: ended ? 'ended' : 'running',
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await pumpFrames(tester, frames: 20);
    final copyKey = find.byKey(const ValueKey('assistant-copy-a1'));
    expect(copyKey, findsOneWidget);

    setHostState(() => ended = true);
    await pumpFrames(tester, frames: 2);
    expect(copyKey, findsOneWidget);

    await pumpFrames(tester, frames: 20);
    await tester.tap(copyKey);
    await pumpFrames(tester, frames: 3);
    expect(copied, contains(fullText));
    expect(tester.takeException(), isNull);
  });
}
