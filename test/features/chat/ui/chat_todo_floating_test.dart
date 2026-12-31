import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_todo_floating.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  const todos = <Map<String, dynamic>>[
    {'title': '已完成项', 'status': 'done'},
    {'title': '正在进行的关键任务内容比较长需要省略号处理的一行标题', 'status': 'in_progress'},
    {'title': '待办第三项', 'status': 'pending'},
    {'title': '待办第四项', 'status': 'pending'},
  ];

  testWidgets('默认只展示一行当前任务摘要，点击后展开详情模式并支持折叠', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: ChatTodoFloatingWidget(todos: todos),
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(find.byKey(const ValueKey('chat-todo-floating')), findsOneWidget);
    final compactRect = tester.getRect(
      find.byKey(const ValueKey('chat-todo-floating')),
    );
    expect(compactRect.height, lessThan(52));
    expect(find.text('正在进行的关键任务内容比较长需要省略号处理的一行标题'), findsOneWidget);
    expect(find.text('待办第三项'), findsNothing);
    expect(find.byKey(const Key('chat-todo-floating-list')), findsNothing);

    await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
    await pumpFrames(tester, frames: 4);
    expect(find.byKey(const Key('chat-todo-floating-list')), findsOneWidget);
    expect(find.text('已完成项'), findsOneWidget);
    expect(find.text('待办第三项'), findsOneWidget);
    expect(find.text('待办第四项'), findsOneWidget);

    await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
    await pumpFrames(tester, frames: 4);
    expect(find.byKey(const Key('chat-todo-floating-list')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('任务清单在会话页渲染为悬浮控件且不再插入消息列表', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          state: const ConversationState(
            todos: <Map<String, dynamic>>[
              {'title': '悬浮任务一', 'status': 'in_progress'},
              {'title': '悬浮任务二', 'status': 'pending'},
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 10);

    final floating = find.byKey(const ValueKey('chat-todo-floating'));
    expect(floating, findsOneWidget);
    expect(
      find.descendant(of: find.byType(ListView), matching: floating),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
