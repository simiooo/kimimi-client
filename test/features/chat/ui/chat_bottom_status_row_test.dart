import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_work_activity.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  testWidgets('收缩态任务清单与回到底部同行，展开详情后分行紧排且无溢出', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final todos = <Map<String, dynamic>>[
      for (var i = 0; i < 5; i++)
        <String, dynamic>{'title': '任务步骤 $i 已完成的内容摘要', 'status': 'completed'},
    ];
    final turns = <ChatTurn>[
      for (var i = 1; i <= 40; i++)
        makeTurn(
          turnId: 't$i',
          ordinal: i,
          items: <ChatItem>[userItem(itemId: 'u$i', text: '历史消息 $i')],
        ),
    ];
    final state = ConversationState(turns: turns, todos: todos);

    await tester.pumpWidget(
      wrapTestApp(ChatDetailPage(sessionId: 's1', title: '状态行', state: state)),
    );
    await pumpFrames(tester, frames: 12);

    final listView = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    listView.controller?.jumpTo(0);
    await pumpFrames(tester, frames: 10);

    final todo = find.byKey(const ValueKey('chat-todo-floating'));
    final jump = find.byKey(const Key('chat-jump-to-bottom'));
    expect(todo, findsOneWidget);
    expect(jump, findsOneWidget);

    final todoCenter = tester.getCenter(todo);
    final jumpCenter = tester.getCenter(jump);
    expect((todoCenter.dy - jumpCenter.dy).abs(), lessThan(4.0));
    expect(
      tester.getTopLeft(jump).dx - tester.getBottomRight(todo).dx,
      greaterThanOrEqualTo(0.0),
    );

    await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
    await pumpFrames(tester, frames: 10);
    expect(todo, findsOneWidget);
    expect(jump, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
    await pumpFrames(tester, frames: 10);
    final collapsedTodoCenter = tester.getCenter(todo);
    expect((collapsedTodoCenter.dy - jumpCenter.dy).abs(), lessThan(4.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏同时有任务清单与后台任务时分行不溢出，宽屏下同行', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final todos = <Map<String, dynamic>>[
      for (var i = 0; i < 6; i++)
        <String, dynamic>{'title': '任务 $i', 'status': 'completed'},
    ];
    final turns = <ChatTurn>[
      for (var i = 1; i <= 40; i++)
        makeTurn(
          turnId: 't$i',
          ordinal: i,
          items: <ChatItem>[userItem(itemId: 'u$i', text: '历史消息 $i')],
        ),
    ];
    final state = ConversationState(turns: turns, todos: todos);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: '断点测试',
          state: state,
          backgroundBashTasks: const <BackgroundBashTaskInfo>[
            BackgroundBashTaskInfo(id: 'b1', summary: 'sleep 60'),
          ],
        ),
      ),
    );
    await pumpFrames(tester, frames: 12);
    tester
        .widget<ListView>(find.byKey(const ValueKey('chat-history-list')))
        .controller
        ?.jumpTo(0);
    await pumpFrames(tester, frames: 10);

    final todo = find.byKey(const ValueKey('chat-todo-floating'));
    final work = find.byKey(const ValueKey('chat-bg-tasks-pill'));
    final jump = find.byKey(const Key('chat-jump-to-bottom'));
    expect(todo, findsOneWidget);
    expect(work, findsOneWidget);
    expect(jump, findsOneWidget);
    expect(tester.takeException(), isNull);

    // 窄屏：后台任务胶囊与回到底部同一行，任务清单在上方独占行且宽度充足不被压成省略号。
    expect(
      (tester.getCenter(work).dy - tester.getCenter(jump).dy).abs(),
      lessThan(4.0),
    );
    expect(tester.getCenter(todo).dy, lessThan(tester.getCenter(work).dy - 20));
    expect(tester.getSize(todo).width, greaterThanOrEqualTo(150.0));
    expect(
      tester.getBottomRight(work).dx,
      lessThanOrEqualTo(tester.getTopLeft(jump).dx),
    );

    // 宽屏（overlay 内容宽 >= 520）：三者同行。
    await tester.binding.setSurfaceSize(const Size(900, 900));
    await pumpFrames(tester, frames: 12);
    tester
        .widget<ListView>(find.byKey(const ValueKey('chat-history-list')))
        .controller
        ?.jumpTo(0);
    await pumpFrames(tester, frames: 10);
    final dyTodo = tester.getCenter(todo).dy;
    expect((tester.getCenter(work).dy - dyTodo).abs(), lessThan(4.0));
    expect((tester.getCenter(jump).dy - dyTodo).abs(), lessThan(4.0));
    expect(tester.takeException(), isNull);
  });
}
