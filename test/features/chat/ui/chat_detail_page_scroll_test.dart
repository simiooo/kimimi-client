import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/data/chat_scroll_position_store.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

class _FakeScrollPositionStore implements ChatScrollPositionStore {
  final Map<String, ChatScrollPosition> data = <String, ChatScrollPosition>{};
  final List<({String scope, ChatScrollPosition value})> writes =
      <({String scope, ChatScrollPosition value})>[];

  @override
  Future<ChatScrollPosition?> read(String scopeKey) async => data[scopeKey];

  @override
  Future<void> write(String scopeKey, ChatScrollPosition value) {
    data[scopeKey] = value;
    writes.add((scope: scopeKey, value: value));
    return Future<void>.value();
  }

  @override
  Future<void> remove(String scopeKey) async {
    data.remove(scopeKey);
  }

  @override
  Future<void> migrate(String fromScopeKey, String toScopeKey) async {
    if (!data.containsKey(toScopeKey) && data.containsKey(fromScopeKey)) {
      data[toScopeKey] = data[fromScopeKey]!;
    }
  }
}

ConversationState _stateWithMessages(int count, {String seed = 'a'}) {
  return ConversationState(
    agentStatus: 'idle',
    model: 'faux/test-model',
    turns: <ChatTurn>[
      makeTurn(
        turnId: 'turn-1',
        ordinal: 1,
        items: <ChatItem>[
          for (var i = 0; i < count; i++)
            if (i % 3 == 0)
              userItem(
                itemId: 'u-$seed-$i',
                text: '用户消息 $i\n${'多行内容 $i ' * (i % 4 + 1)}',
              )
            else if (i % 3 == 1)
              assistantItem(
                itemId: 'a-$seed-$i',
                text: '助手回复 $i\n${'markdown **$i** 行\n' * (i % 5 + 2)}',
              )
            else
              reasoningItem(itemId: 'r-$seed-$i', text: '思考过程 $i'),
        ],
      ),
    ],
  );
}

Widget _page({
  required String sessionId,
  required ChatScrollPositionStore store,
  required ChatViewController controller,
  String? scopeKey,
  bool isHistoryLoading = false,
}) {
  return wrapTestApp(
    ChatDetailPage(
      sessionId: sessionId,
      title: 'T',
      controller: controller,
      scrollPositionStore: store,
      scrollPositionScopeKey: scopeKey ?? sessionId,
      isHistoryLoading: isHistoryLoading,
    ),
  );
}

ScrollPosition _listPosition(WidgetTester tester) {
  final listFinder = find.byKey(const ValueKey('chat-history-list'));
  final listView = tester.widget<ListView>(listFinder);
  return listView.controller!.position;
}

void main() {
  testWidgets('默认无记录进入会话：骨架消失后贴底跟随', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 20);

    final position = _listPosition(tester);
    expect(position.maxScrollExtent, greaterThan(0));
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);
  });

  testWidgets('上滑离开底部后出现回到底部按钮并 debounce 写入锚点记录', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 20);
    final position = _listPosition(tester);
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pump();
    await pumpFrames(tester, frames: 5);

    final distance = position.maxScrollExtent - position.pixels;
    expect(distance, greaterThan(80));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 350));
    expect(store.writes, isNotEmpty);
    final record = store.writes.last;
    expect(record.scope, 's1');
    expect(record.value.followBottom, isFalse);
    expect(record.value.anchorKey, isNotNull);
    expect(record.value.anchorKey, isNotEmpty);

    // 点回到底部后恢复跟随并保存 followBottom=true。
    await tester.tap(find.byKey(const Key('chat-jump-to-bottom')));
    await pumpFrames(tester, frames: 20);
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);
    expect(store.data['s1']!.followBottom, isTrue);
  });

  testWidgets('离开再进入恢复到原阅读锚点，流式新消息不拉到底部', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 20);
    await tester.drag(find.byType(ListView), const Offset(0, 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await pumpFrames(tester, frames: 3);

    final savedPixels = _listPosition(tester).pixels;
    final savedMax = _listPosition(tester).maxScrollExtent;
    expect(savedMax - savedPixels, greaterThan(80));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
    final savedRecord = store.data['s1'];
    expect(savedRecord, isNotNull);
    expect(savedRecord!.followBottom, isFalse);
    expect(savedRecord.anchorKey, isNotNull);

    await tester.pumpWidget(wrapTestApp(const SizedBox()));
    await tester.pump();

    final reenterController = ChatViewController(
      initialState: _stateWithMessages(40),
    );
    addTearDown(reenterController.dispose);
    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: reenterController),
    );
    await pumpFrames(tester, frames: 30);

    final restored = _listPosition(tester);
    expect(restored.pixels, closeTo(savedPixels, 2));
    expect(restored.maxScrollExtent - restored.pixels, greaterThan(80));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);

    // 流式/后台新消息到达时不能把用户拉到底部。
    reenterController.updateState(_stateWithMessages(46));
    await pumpFrames(tester, frames: 6);
    expect(restored.maxScrollExtent, greaterThan(savedMax));
    expect(restored.pixels, closeTo(savedPixels, 2));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
  });

  testWidgets('followBottom=true 记录在内容加载完成后贴底并随增长继续跟随', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    store.data['s1'] = const ChatScrollPosition(
      followBottom: true,
      anchorKey: null,
      offsetWithinItem: 0,
      pixels: 42,
      updatedAtMs: 1700000000000,
    );
    final controller = ChatViewController(
      initialState: const ConversationState(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(
        sessionId: 's1',
        store: store,
        controller: controller,
        isHistoryLoading: true,
      ),
    );
    await pumpFrames(tester, frames: 5);
    expect(find.byKey(const ValueKey('chat-history-skeleton')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-history-list')), findsNothing);

    controller.updateState(_stateWithMessages(30));
    await tester.pumpWidget(
      _page(
        sessionId: 's1',
        store: store,
        controller: controller,
        isHistoryLoading: false,
      ),
    );
    await pumpFrames(tester, frames: 20);

    final position = _listPosition(tester);
    expect(position.maxScrollExtent, greaterThan(0));
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);

    controller.updateState(_stateWithMessages(38));
    await pumpFrames(tester, frames: 6);
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
  });

  testWidgets('同一 State 原地切换 sessionId：保存旧会话位置并恢复新会话位置', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(
      initialState: _stateWithMessages(60, seed: 'one'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 20);
    await tester.drag(find.byType(ListView), const Offset(0, 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await pumpFrames(tester, frames: 3);
    final s1Position = _listPosition(tester);
    final s1Pixels = s1Position.pixels;
    expect(s1Position.maxScrollExtent - s1Pixels, greaterThan(80));

    controller.updateState(_stateWithMessages(14, seed: 'two'));
    await tester.pumpWidget(
      _page(sessionId: 's2', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 30);

    expect(store.data.containsKey('s1'), isTrue);
    expect(store.data['s1']!.followBottom, isFalse);
    expect(store.data['s1']!.anchorKey, isNotNull);

    final s2Position = _listPosition(tester);
    expect(s2Position.maxScrollExtent, greaterThan(0));
    expect(s2Position.pixels, closeTo(s2Position.maxScrollExtent, 1));
    expect(
      (s2Position.pixels - s1Pixels).abs(),
      greaterThan(80),
      reason: '切换到新会话后不能沿用旧会话的滚动像素',
    );
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);
  });

  testWidgets('草稿会话首次发送变为真实 sessionId 时继承原滚动位置', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 'new',
          title: 'T',
          controller: controller,
          isDraftNew: true,
          scrollPositionStore: store,
          scrollPositionScopeKey: 'new',
        ),
      ),
    );
    await pumpFrames(tester, frames: 20);
    await tester.drag(find.byType(ListView), const Offset(0, 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await pumpFrames(tester, frames: 3);
    final draftPixels = _listPosition(tester).pixels;
    expect(
      _listPosition(tester).maxScrollExtent - draftPixels,
      greaterThan(80),
    );

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's-real',
          title: 'T',
          controller: controller,
          scrollPositionStore: store,
          scrollPositionScopeKey: 's-real',
        ),
      ),
    );
    await pumpFrames(tester, frames: 30);

    final restored = _listPosition(tester);
    expect(restored.pixels, closeTo(draftPixels, 2));
    expect(restored.maxScrollExtent - restored.pixels, greaterThan(80));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
    expect(store.data.containsKey('s-real'), isTrue);
    expect(store.data['s-real']!.followBottom, isFalse);
  });

  testWidgets('debounce 尚未触发时页面销毁也会在 dispose 同步落盘位置', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 20);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final position = _listPosition(tester);
    expect(position.maxScrollExtent - position.pixels, greaterThan(80));

    await tester.pumpWidget(wrapTestApp(const SizedBox()));
    await tester.pump();

    expect(store.data.containsKey('s1'), isTrue);
    expect(store.data['s1']!.followBottom, isFalse);
    expect(store.data['s1']!.pixels, closeTo(position.pixels, 1));
  });

  testWidgets('锚点条目已不存在时回退到 pixels 夹取位置且不抛异常', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    store.data['s1'] = const ChatScrollPosition(
      followBottom: false,
      anchorKey: 'entry:removed-entry',
      offsetWithinItem: -12,
      pixels: 500,
      updatedAtMs: 1700000000000,
    );
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _page(sessionId: 's1', store: store, controller: controller),
    );
    await pumpFrames(tester, frames: 25);

    expect(tester.takeException(), isNull);
    final position = _listPosition(tester);
    expect(position.pixels, closeTo(500, 1));
    expect(position.maxScrollExtent - position.pixels, greaterThan(80));
    expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
  });

  testWidgets('消息列表开启拖拽收起键盘，滑动时输入框失焦并保留草稿文本', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    final draftController = TextEditingController(text: '未发送草稿');
    final draftFocusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(draftController.dispose);
    addTearDown(draftFocusNode.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        Stack(
          children: [
            _page(sessionId: 's1', store: store, controller: controller),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Material(
                child: TextField(
                  key: const ValueKey('external-draft-input'),
                  controller: draftController,
                  focusNode: draftFocusNode,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await pumpFrames(tester, frames: 20);

    final listView = tester.widget<ListView>(
      find.byKey(const ValueKey('chat-history-list')),
    );
    expect(
      listView.keyboardDismissBehavior,
      ScrollViewKeyboardDismissBehavior.manual,
    );

    draftFocusNode.requestFocus();
    await tester.pump();
    expect(draftFocusNode.hasFocus, isTrue);

    await tester.drag(
      find.byKey(const ValueKey('chat-history-list')),
      const Offset(0, 300),
    );
    await pumpFrames(tester, frames: 10);

    expect(draftFocusNode.hasFocus, isFalse);
    expect(draftController.text, '未发送草稿');
  });

  testWidgets('非拖拽滚动（滚轮/触控板方向通知）也会让输入框失焦', (tester) async {
    await setTestSurface(tester, const Size(400, 600));
    final store = _FakeScrollPositionStore();
    final controller = ChatViewController(initialState: _stateWithMessages(40));
    final draftFocusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(draftFocusNode.dispose);

    await tester.pumpWidget(
      wrapTestApp(
        Stack(
          children: [
            _page(sessionId: 's1', store: store, controller: controller),
            Positioned(
              left: 0,
              top: 120,
              child: SizedBox(
                width: 80,
                height: 40,
                child: Focus(
                  focusNode: draftFocusNode,
                  child: const ColoredBox(color: Color(0x00000000)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await pumpFrames(tester, frames: 20);

    draftFocusNode.requestFocus();
    await tester.pump();
    expect(draftFocusNode.hasFocus, isTrue);

    final position = _listPosition(tester);
    final listContext = position.context.notificationContext!;
    UserScrollNotification(
      metrics: position,
      context: listContext,
      direction: ScrollDirection.reverse,
    ).dispatch(listContext);
    await tester.pump();

    expect(draftFocusNode.hasFocus, isFalse);
  });
}
