import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void _mockClipboard(WidgetTester tester, List<String> copiedTexts) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = (call.arguments as Map).cast<String, dynamic>();
        copiedTexts.add(args['text']?.toString() ?? '');
      } else if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{
          'text': copiedTexts.isEmpty ? '' : copiedTexts.last,
        };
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
}

void main() {
  testWidgets('聊天列表处于 SelectionArea 下且 Markdown 富文本已挂选择注册器', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final state = ConversationState(
      turns: <ChatTurn>[
        makeTurn(
          turnId: 'ta',
          ordinal: 1,
          items: <ChatItem>[
            assistantItem(
              itemId: 'a1',
              text: '第一段正文 **加粗内容** 可以直接选择。\n\n第二段内容用于跨段落选择测试。',
            ),
          ],
        ),
        makeTurn(
          turnId: 'tu',
          ordinal: 2,
          items: <ChatItem>[userItem(itemId: 'u1', text: '用户消息正文可局部复制')],
        ),
      ],
    );

    await tester.pumpWidget(
      wrapTestApp(ChatDetailPage(sessionId: 's1', title: '选择测试', state: state)),
    );
    await pumpFrames(tester, frames: 12);

    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('chat-history-list')),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );

    final assistantRichTexts = find.descendant(
      of: find.byKey(const ValueKey('assistant-message-a1')),
      matching: find.byType(RichText),
    );
    expect(assistantRichTexts, findsWidgets);
    var registeredCount = 0;
    for (final element in assistantRichTexts.evaluate()) {
      final widget = element.widget as RichText;
      if (widget.selectionRegistrar != null) registeredCount++;
    }
    expect(registeredCount, greaterThan(0));

    final userRichTexts = find.descendant(
      of: find.byKey(const ValueKey('user-message-text-u1')),
      matching: find.byType(RichText),
    );
    for (final element in userRichTexts.evaluate()) {
      expect((element.widget as RichText).selectionRegistrar, isNotNull);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('长按拖动正文产生局部选区且不弹气泡菜单，工具栏可复制', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final copiedTexts = <String>[];
    _mockClipboard(tester, copiedTexts);
    const fullText = 'abcdefghij klmnopqrst uvwxyz';
    final state = ConversationState(
      turns: <ChatTurn>[
        makeTurn(
          turnId: 'tu',
          ordinal: 1,
          items: <ChatItem>[userItem(itemId: 'u1', text: fullText)],
        ),
      ],
    );

    await tester.pumpWidget(
      wrapTestApp(ChatDetailPage(sessionId: 's1', title: '选择测试', state: state)),
    );
    await pumpFrames(tester, frames: 12);

    final textFinder = find.byKey(const ValueKey('user-message-text-u1'));
    expect(textFinder, findsOneWidget);
    final center = tester.getCenter(textFinder);

    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(48, 0));
    await tester.pump(const Duration(milliseconds: 80));
    await gesture.up();
    await pumpFrames(tester, frames: 12);

    expect(find.byKey(const Key('user-message-menu-copy')), findsNothing);

    final richTextElement = find
        .descendant(of: textFinder, matching: find.byType(RichText))
        .evaluate()
        .first;
    final renderObject = richTextElement.renderObject;
    expect(renderObject, isA<RenderParagraph>());
    final paragraph = renderObject! as RenderParagraph;
    final selection = paragraph.selections.isEmpty
        ? null
        : paragraph.selections.first;
    expect(selection, isNotNull);
    final plain = paragraph.text.toPlainText();
    final start = selection!.start.clamp(0, plain.length);
    final end = selection.end.clamp(0, plain.length);
    final selectedText = plain.substring(start, end);
    expect(selectedText.trim(), isNotEmpty);

    final copyToolbarButton = find.text('Copy');
    expect(copyToolbarButton, findsWidgets);
    await tester.tap(copyToolbarButton.last);
    await pumpFrames(tester, frames: 8);
    expect(copiedTexts, isNotEmpty);
    expect(copiedTexts.last.trim(), selectedText.trim());
    expect(tester.takeException(), isNull);
  });

  testWidgets('用户气泡复制图标复制全文，更多图标打开分叉撤回菜单', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final copiedTexts = <String>[];
    _mockClipboard(tester, copiedTexts);
    var forked = '';
    final state = ConversationState(
      turns: <ChatTurn>[
        makeTurn(
          turnId: 'turn-9',
          ordinal: 1,
          items: <ChatItem>[userItem(itemId: 'u9', text: '要复制的整段内容')],
        ),
      ],
    );

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '气泡操作',
          state: state,
          onForkFromTurn: (id) => forked = id,
        ),
      ),
    );
    await pumpFrames(tester, frames: 12);

    await tester.tap(find.byKey(const ValueKey('user-message-copy-u9')));
    await pumpFrames(tester, frames: 3);
    expect(copiedTexts, contains('要复制的整段内容'));

    await tester.tap(find.byKey(const ValueKey('user-message-more-u9')));
    await pumpFrames(tester, frames: 15);
    expect(find.byKey(const Key('user-message-menu-copy')), findsOneWidget);
    await tester.tap(find.byKey(const Key('user-message-menu-fork')));
    await pumpFrames(tester, frames: 10);
    expect(forked, 'turn-9');
    expect(tester.takeException(), isNull);
  });
}
