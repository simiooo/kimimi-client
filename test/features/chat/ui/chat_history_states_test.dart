import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('ChatDetailPage 历史加载三态互斥', () {
    testWidgets('loading 态显示骨架且不渲染暂无消息', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            isHistoryLoading: true,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('chat-history-skeleton')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('chat-empty-state')), findsNothing);
      expect(find.text('暂无消息'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('error 态显示错误视图、重试与去登录回调，且不渲染暂无消息', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var retried = 0;
      var login = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            isHistoryLoading: false,
            historyLoadError: '会话内容加载超时，请检查网络后重试',
            onRetryHistoryLoad: () => retried++,
            onOpenLogin: () => login++,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('chat-history-error-view')),
        findsOneWidget,
      );
      expect(find.text('会话内容加载超时，请检查网络后重试'), findsOneWidget);
      expect(find.byKey(const Key('chat-empty-state')), findsNothing);
      expect(find.text('暂无消息'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('chat-history-retry-button')));
      await pumpFrames(tester);
      expect(retried, 1);

      await tester.tap(find.byKey(const ValueKey('chat-error-login-button')));
      await pumpFrames(tester);
      expect(login, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('error 态未传 onOpenLogin 时不显示去登录按钮', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            historyLoadError: '加载失败',
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('chat-history-error-view')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('chat-error-login-button')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('chat-empty-state')), findsNothing);
      expect(find.text('暂无消息'), findsNothing);
    });

    testWidgets('加载成功但无消息时才显示暂无消息空态', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            isHistoryLoading: false,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('chat-history-skeleton')), findsNothing);
      expect(
        find.byKey(const ValueKey('chat-history-error-view')),
        findsNothing,
      );
      expect(find.byKey(const Key('chat-empty-state')), findsOneWidget);
      expect(find.text('暂无消息'), findsOneWidget);
    });
  });

  group('ChatDetailPage 悬浮顶栏不占布局', () {
    testWidgets('消息列表视口从屏幕顶部开始，内容可滚入悬浮按钮后方', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var backCalls = 0;
      final state = ConversationState(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              userItem(itemId: 'u1', text: '第一行消息不应被顶栏硬切'),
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
            projectName: 'kimimi',
            state: state,
            onBack: () => backCalls++,
          ),
        ),
      );
      await pumpFrames(tester);

      final listFinder = find.byKey(const ValueKey('chat-history-list'));
      expect(listFinder, findsOneWidget);
      final listRect = tester.getRect(listFinder);
      expect(listRect.top, 0);

      final listView = tester.widget<ListView>(listFinder);
      final padding = listView.padding! as EdgeInsets;
      final mediaTop = MediaQuery.paddingOf(tester.element(listFinder)).top;
      expect(padding.top, greaterThanOrEqualTo(mediaTop + 60));

      final backFinder = find.byKey(const Key('chat-back-button'));
      expect(backFinder, findsOneWidget);
      await tester.tap(backFinder);
      await pumpFrames(tester);
      expect(backCalls, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
