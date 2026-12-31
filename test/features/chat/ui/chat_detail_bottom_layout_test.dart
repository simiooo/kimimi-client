import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/chat/ui/chat_work_activity.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

double _listBottomPadding(WidgetTester tester) {
  final list = tester.widget<ListView>(
    find.byKey(const ValueKey('chat-history-list')),
  );
  return list.padding!.resolve(TextDirection.ltr).bottom;
}

double _overlayHeight(WidgetTester tester) {
  return tester
      .getSize(find.byKey(const ValueKey('chat-bottom-overlay')))
      .height;
}

ConversationState _longConversation({String lastText = '最后一条完整正文内容'}) {
  return ConversationState(
    agentStatus: 'idle',
    turns: <ChatTurn>[
      makeTurn(
        turnId: 'turn-1',
        ordinal: 1,
        items: <ChatItem>[
          for (var i = 0; i < 40; i++)
            userItem(
              itemId: 'u-$i',
              text: i == 39 ? lastText : '用户消息 $i\n${'多行内容 $i ' * (i % 3 + 1)}',
            ),
        ],
      ),
    ],
  );
}

void main() {
  group('底部真悬浮与动态身位', () {
    testWidgets('列表底部 padding 跟随底部浮层实测高度且不小于输入框高度', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(ChatDetailPage(sessionId: 's1', title: 'T')),
      );
      await pumpFrames(tester, frames: 10);

      final paddingBottom = _listBottomPadding(tester);
      final overlayHeight = _overlayHeight(tester);
      final composerRect = tester.getRect(find.byType(FallbackComposer));

      expect(overlayHeight, greaterThan(0));
      expect(paddingBottom, closeTo(overlayHeight + 8, 1));
      expect(paddingBottom, greaterThanOrEqualTo(composerRect.height));
      expect(paddingBottom, greaterThan(16));
      expect(
        overlayHeight,
        greaterThanOrEqualTo(composerRect.height),
        reason: '底部浮层高度至少覆盖输入框本身',
      );
    });

    testWidgets('输入框高度变化时底部身位与回到底部按钮位置同步更新', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var composerHeight = 120.0;
      late StateSetter setHostState;
      await tester.pumpWidget(
        wrapTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return ChatDetailPage(
                sessionId: 's1',
                title: 'T',
                state: _longConversation(),
                composer: SizedBox(
                  key: const Key('composer-probe'),
                  height: composerHeight,
                ),
              );
            },
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);

      final firstPadding = _listBottomPadding(tester);
      expect(firstPadding, closeTo(composerHeight + 8, 1));
      expect(firstPadding, greaterThanOrEqualTo(120));

      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await pumpFrames(tester, frames: 5);
      expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);
      final pillBottomBefore = tester
          .getRect(find.byKey(const Key('chat-jump-to-bottom')))
          .bottom;
      expect(
        pillBottomBefore,
        closeTo(
          tester.getRect(find.byKey(const Key('composer-probe'))).top - 6,
          1,
        ),
      );

      setHostState(() => composerHeight = 200);
      await pumpFrames(tester, frames: 10);
      final secondPadding = _listBottomPadding(tester);
      expect(secondPadding, closeTo(_overlayHeight(tester) + 8, 1));
      expect(secondPadding, greaterThan(firstPadding));
      final pillBottomAfter = tester
          .getRect(find.byKey(const Key('chat-jump-to-bottom')))
          .bottom;
      expect(
        pillBottomAfter,
        closeTo(
          tester.getRect(find.byKey(const Key('composer-probe'))).top - 6,
          1,
        ),
      );
    });

    testWidgets('滑到最底部时最后一条正文完整停在输入框白卡上方', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: _longConversation(lastText: '最后一条完整正文内容'),
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);

      final listView = tester.widget<ListView>(
        find.byKey(const ValueKey('chat-history-list')),
      );
      final position = listView.controller!.position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));

      final lastTextRect = tester.getRect(find.text('最后一条完整正文内容'));
      final composerTop = tester.getRect(find.byType(FallbackComposer)).top + 4;
      expect(
        lastTextRect.bottom,
        lessThanOrEqualTo(composerTop + 2),
        reason: '最后一行正文应完整停在输入框白卡顶边上方，不被白卡遮挡',
      );
    });

    testWidgets('键盘弹起时输入框贴在键盘上方且无溢出', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: _longConversation(),
            composer: const SizedBox(key: Key('composer-probe'), height: 96),
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      final dpr = tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: 300 * dpr);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await pumpFrames(tester, frames: 8);
      expect(tester.takeException(), isNull);

      final probeRect = tester.getRect(find.byKey(const Key('composer-probe')));
      final keyboardTop = 844 - 300;
      expect(
        probeRect.bottom,
        closeTo(keyboardTop, 1.5),
        reason: '键盘弹起后底部浮层应紧贴键盘顶部，不保留大块灰底空隙',
      );
      expect(_listBottomPadding(tester), closeTo(96 + 8, 1));
    });

    testWidgets('回到底部胶囊使用极轻悬浮阴影且无 Material elevation', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: _longConversation(),
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await pumpFrames(tester, frames: 5);

      final pillFinder = find.byKey(const Key('chat-jump-to-bottom'));
      expect(pillFinder, findsOneWidget);

      final materials = tester.widgetList<Material>(
        find.ancestor(of: pillFinder, matching: find.byType(Material)),
      );
      expect(materials, isNotEmpty);
      expect(materials.first.elevation, 0);

      final decoratedBoxes = tester.widgetList<DecoratedBox>(
        find.ancestor(of: pillFinder, matching: find.byType(DecoratedBox)),
      );
      expect(
        decoratedBoxes.any((box) {
          final decoration = box.decoration;
          if (decoration is! ShapeDecoration) return false;
          return decoration.shadows == kFloatingSoftShadow;
        }),
        isTrue,
        reason: '回到底部胶囊应使用 kFloatingSoftShadow',
      );

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chat-bottom-overlay')),
          matching: pillFinder,
        ),
        findsOneWidget,
      );
      final pillRect = tester.getRect(pillFinder);
      expect(pillRect.right, closeTo(390 - 16, 1));
      expect(
        pillRect.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(FallbackComposer)).dy),
      );

      await tester.tap(pillFinder);
      await pumpFrames(tester, frames: 5);
      expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);
    });

    testWidgets('回到底部与后台任务胶囊同一行 space-between 左右对齐', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: _longConversation(),
            backgroundBashTasks: const <BackgroundBashTaskInfo>[
              BackgroundBashTaskInfo(id: 'bg1', summary: 'sleep 60'),
            ],
          ),
        ),
      );
      await pumpFrames(tester, frames: 25);
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await pumpFrames(tester, frames: 8);

      final jumpFinder = find.byKey(const Key('chat-jump-to-bottom'));
      expect(jumpFinder, findsOneWidget);
      final workLabel = find.textContaining('后台任务');
      expect(workLabel, findsWidgets);

      final jumpRect = tester.getRect(jumpFinder);
      final workPill = find
          .ancestor(of: workLabel.first, matching: find.byType(Material))
          .first;
      final workRect = tester.getRect(workPill);

      expect(jumpRect.center.dy, closeTo(workRect.center.dy, 4));
      expect(workRect.left, greaterThanOrEqualTo(10));
      expect(workRect.left, lessThanOrEqualTo(20));
      expect(jumpRect.right, closeTo(390 - 16, 2));
      expect(workRect.right, lessThan(jumpRect.left));
    });

    testWidgets('运行状态条为实色画布底且紧贴输入框正上方（位于其他浮层胶囊之下）', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              agentStatus: 'running',
              planMode: true,
              turns: <ChatTurn>[
                makeTurn(
                  turnId: 'turn-run',
                  ordinal: 1,
                  status: 'running',
                  outcome: null,
                  items: <ChatItem>[reasoningItem(status: 'running')],
                ),
              ],
            ),
            composer: const SizedBox(key: Key('composer-probe'), height: 120),
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);

      final statusFinder = find.byKey(const Key('conversation-status-bar'));
      final composerFinder = find.byKey(const Key('composer-probe'));
      final planFinder = find.byKey(const ValueKey('chat-plan-floating'));
      expect(statusFinder, findsOneWidget);
      expect(planFinder, findsOneWidget);

      final statusContainer = tester.widget<Container>(statusFinder);
      expect(statusContainer.color, isNotNull);
      expect(statusContainer.color!.a, 1.0);
      expect(statusContainer.color, const Color(0xFFF3F4F6));
      final scaffold = tester.widget<Scaffold>(
        find.ancestor(of: statusFinder, matching: find.byType(Scaffold)).first,
      );
      expect(scaffold.backgroundColor, const Color(0xFFF3F4F6));

      final statusRect = tester.getRect(statusFinder);
      final composerRect = tester.getRect(composerFinder);
      final planRect = tester.getRect(planFinder);
      expect(statusRect.bottom, closeTo(composerRect.top, 0.5));
      expect(planRect.bottom, lessThanOrEqualTo(statusRect.top));

      final overlayHeight = _overlayHeight(tester);
      expect(_listBottomPadding(tester), closeTo(overlayHeight + 8, 1));
    });
  });
}
