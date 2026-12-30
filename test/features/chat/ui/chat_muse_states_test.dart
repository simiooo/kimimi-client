import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('初次加载骨架态', () {
    testWidgets('isHistoryLoading 空 turn 时显示骨架、不渲染空态与 stale 黄条，加载完成切换为列表', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      var openedQueue = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            isHistoryLoading: true,
            connectionBanner: const ConnectionBannerData.stale(),
            onOpenQueue: () => openedQueue++,
            composer: const SizedBox(key: Key('composer-probe'), height: 48),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('chat-history-skeleton')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('chat-empty-state')), findsNothing);
      expect(find.byKey(const Key('connection-banner')), findsNothing);
      expect(find.byKey(const Key('composer-probe')), findsOneWidget);
      expect(find.byKey(const Key('chat-model-pill')), findsNothing);
      expect(openedQueue, 0);

      final loadedState = ConversationState(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              userItem(itemId: 'u1', text: '加载完成的消息'),
              assistantItem(itemId: 'a1', text: '回复内容'),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            isHistoryLoading: false,
            state: loadedState,
            composer: const SizedBox(key: Key('composer-probe'), height: 48),
          ),
        ),
      );
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const ValueKey('chat-history-skeleton')), findsNothing);
      expect(find.text('加载完成的消息'), findsOneWidget);
      expect(find.byKey(const Key('chat-empty-state')), findsNothing);
    });
  });

  group('排队 / Plan / Goal 悬浮层', () {
    testWidgets('队列为空不显示悬浮层，有队列时显示摘要并可点击打开队列', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('chat-queue-floating')), findsNothing);

      var opened = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(
              queue: QueueSnapshot(
                queued: <QueuedPromptItem>[
                  QueuedPromptItem(promptId: 'q1', textPreview: '帮我检查一下构建'),
                  QueuedPromptItem(promptId: 'q2'),
                ],
              ),
            ),
            onOpenQueue: () => opened++,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('chat-queue-floating')), findsOneWidget);
      expect(find.text('排队 2 条'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chat-queue-floating')),
          matching: find.text('帮我检查一下构建'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('chat-queue-floating')));
      await pumpFrames(tester);
      expect(opened, 1);
    });

    testWidgets('Plan 与 Goal 悬浮层按状态显隐并触发目标操作回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('chat-plan-floating')), findsNothing);
      expect(find.byKey(const ValueKey('chat-goal-floating')), findsNothing);

      final controls = <String>[];
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(
              planMode: true,
              goal: <String, dynamic>{
                'objective': '完成输入框重构',
                'status': 'active',
              },
            ),
            onGoalControl: controls.add,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('chat-plan-floating')), findsOneWidget);
      expect(find.text('Plan 模式'), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-goal-floating')), findsOneWidget);
      expect(find.text('完成输入框重构'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('goal-floating-pause-button')),
      );
      await pumpFrames(tester);
      await tester.tap(
        find.byKey(const ValueKey('goal-floating-cancel-button')),
      );
      await pumpFrames(tester);
      expect(controls, <String>['pause', 'cancel']);

      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: const ConversationState(
              goal: <String, dynamic>{'objective': '已暂停目标', 'status': 'paused'},
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('goal-floating-resume-button')),
        findsOneWidget,
      );
    });
  });
}
