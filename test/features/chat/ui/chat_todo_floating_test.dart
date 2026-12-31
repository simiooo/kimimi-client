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

    final pillFinder = find.byKey(const ValueKey('chat-todo-floating'));
    expect(pillFinder, findsOneWidget);
    final compactRect = tester.getRect(pillFinder);
    expect(compactRect.height, lessThan(48));
    // 不铺满整行：按内容宽度收缩。
    expect(compactRect.width, lessThan(300.0));
    // 无外描边。
    final material = tester.widget<Material>(pillFinder);
    final shape = material.shape! as RoundedSuperellipseBorder;
    expect(shape.side, BorderSide.none);
    // 图标与文字同色且非品牌蓝。
    final firstIcon = tester.widget<Icon>(
      find.descendant(of: pillFinder, matching: find.byType(Icon)).first,
    );
    final lineText = tester.widget<Text>(
      find.byKey(const Key('chat-todo-floating-line')),
    );
    expect(firstIcon.color, lineText.style!.color);
    expect(find.text('正在进行的关键任务内容比较长需要省略号处理的一行标题'), findsOneWidget);
    expect(find.text('待办第三项'), findsNothing);
    expect(find.byKey(const Key('chat-todo-floating-list')), findsNothing);

    await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
    await pumpFrames(tester, frames: 4);
    expect(find.byKey(const Key('chat-todo-floating-list')), findsOneWidget);
    expect(find.text('已完成项'), findsOneWidget);
    expect(find.text('待办第三项'), findsOneWidget);
    expect(find.text('待办第四项'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('待开始'), findsNWidgets(2));
    // 详情模式也不铺满整行且无蓝色图标。
    expect(tester.getSize(pillFinder).width, lessThan(300.0));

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

  testWidgets('全部完成且无进行中任务时收缩态显示完成摘要', (tester) async {
    await tester.pumpWidget(
      wrapTestApp(
        const Scaffold(
          body: ChatTodoFloatingWidget(
            todos: [
              {'title': '任务一', 'status': 'completed'},
              {'title': '任务二', 'status': 'done'},
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 4);
    expect(find.text('已完成全部任务'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('短标题收缩态胶囊宽度明显小于长标题与整行宽度', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      wrapTestApp(
        const Scaffold(
          body: ChatTodoFloatingWidget(
            todos: [
              {'title': '改样式', 'status': 'in_progress'},
            ],
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 4);
    final w = tester
        .getSize(find.byKey(const ValueKey('chat-todo-floating')))
        .width;
    expect(w, lessThan(170.0));
    expect(tester.takeException(), isNull);
  });
}
