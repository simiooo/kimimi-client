import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('ChatDetailPage 悬浮顶栏骨架', () {
    testWidgets('悬浮顶栏无会话标题、项目上下文胶囊与返回按钮回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var backCalls = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: '我希望我们创建一个 flutter 项目的非常非常长的会话标题需要省略号截断',
            projectName: 'kimimi',
            permissionMode: 'auto',
            onBack: () => backCalls++,
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.byType(AppBar), findsNothing);
      expect(find.byKey(const Key('chat-title')), findsNothing);
      expect(find.text('kimimi'), findsNothing);
      expect(find.byKey(const Key('chat-header-thinking')), findsNothing);
      expect(find.byKey(const Key('chat-back-button')), findsOneWidget);

      final permissionIcon = tester.widget<Icon>(
        find.byKey(const Key('chat-permission-icon')),
      );
      expect(
        permissionIcon.color,
        KimiTokens.of(
          tester.element(find.byKey(const Key('chat-permission-icon'))),
        ).danger,
      );

      await tester.tap(find.byKey(const Key('chat-back-button')));
      await pumpFrames(tester);
      expect(backCalls, 1);
    });

    testWidgets('权限按钮弹出 BottomSheet 三档并回调选中模式', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      String? selected;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            permissionMode: 'manual',
            onPermissionModeChanged: (mode) => selected = mode,
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('chat-permission-button')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('permission-sheet')), findsOneWidget);
      expect(find.text('始终询问'), findsOneWidget);
      expect(find.text('必要时询问'), findsOneWidget);
      expect(find.text('完全自动'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('permission-option-yolo')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(selected, 'yolo');
    });

    testWidgets('... 打开 Options 菜单六项，并支持自定义 onOpenOptions 覆盖', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            workspaceId: 'ws1',
            title: 'Session Title',
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('chat-options-button')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.text('会话选项'), findsOneWidget);
      expect(find.byKey(const Key('options-label-pin')), findsOneWidget);
      expect(find.byKey(const Key('options-label-rename')), findsOneWidget);
      expect(find.byKey(const Key('options-label-fork')), findsOneWidget);
      expect(find.byKey(const Key('options-label-side-chat')), findsOneWidget);
      expect(find.byKey(const Key('options-label-archive')), findsOneWidget);
      expect(find.byKey(const Key('options-label-delete')), findsOneWidget);
      await tester.tap(find.byKey(const Key('options-item-delete')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );

      var opened = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'Session Title',
            onOpenOptions: () => opened++,
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('chat-options-button')));
      await pumpFrames(tester);
      expect(opened, 1);
      expect(find.text('Options'), findsNothing);
    });

    testWidgets('在线成员头像叠放（最多 3 个 +N）与成员面板展示', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final members = <PresenceMember>[
        const PresenceMember(
          userId: 'u1',
          name: 'Alice',
          isTyping: true,
          cursorLabel: '第 2 行第 5 列',
        ),
        const PresenceMember(userId: 'u2', name: 'Bob'),
        const PresenceMember(userId: 'u3', name: 'Carol'),
        const PresenceMember(userId: 'u4', name: 'Dave'),
      ];
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(sessionId: 's1', title: 'T', onlineMembers: members),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('presence-avatars-button')), findsNothing);
      expect(
        find.byKey(const Key('chat-presence-status-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('chat-presence-status-button')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('presence-sheet')), findsOneWidget);
      expect(find.text('在线成员与正在编辑'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('presence-online-dot-u1')),
        findsOneWidget,
      );
      expect(find.text('Alice 正在编辑草稿…'), findsOneWidget);
      expect(find.textContaining('第 2 行第 5 列'), findsOneWidget);
      expect(find.byKey(const ValueKey('presence-name-u4')), findsOneWidget);
    });

    testWidgets('未传 onlineMembers 时不显示成员入口', (tester) async {
      await tester.pumpWidget(
        wrapTestApp(const ChatDetailPage(sessionId: 's1', title: 'T')),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('chat-presence-status-button')),
        findsNothing,
      );
    });

    testWidgets('仅 1 人在线时不显示圆形状态指示器，多人时显示', (tester) async {
      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            onlineMembers: [PresenceMember(userId: 'me', name: '我')],
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('chat-presence-status-button')),
        findsNothing,
      );

      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            onlineMembers: [
              PresenceMember(userId: 'me', name: '我'),
              PresenceMember(userId: 'other', name: '同伴'),
            ],
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('chat-presence-status-button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('页面状态与横幅', () {
    testWidgets('lastNotice 只弹一次 Snackbar（连续 rebuild/流式切换不重复）', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final notice = <String, dynamic>{
        'notice_id': 'n-1',
        'title': '模型未配置',
        'detail': '请前往设置',
      };
      final state = ConversationState(lastNotice: notice);
      await tester.pumpWidget(
        wrapTestApp(ChatDetailPage(sessionId: 's1', title: 'T', state: state)),
      );
      await pumpFrames(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('模型未配置：请前往设置'), findsOneWidget);

      // 连续 rebuild 不应重复弹出。
      await tester.pumpWidget(
        wrapTestApp(ChatDetailPage(sessionId: 's1', title: 'T', state: state)),
      );
      await pumpFrames(tester);
      await tester.pumpWidget(
        wrapTestApp(ChatDetailPage(sessionId: 's1', title: 'T', state: state)),
      );
      await pumpFrames(tester);
      expect(find.byType(SnackBar), findsOneWidget);

      // 清理 SnackBar 定时器。
      final messenger = tester.state<ScaffoldMessengerState>(
        find.byType(ScaffoldMessenger),
      );
      messenger.removeCurrentSnackBar();
      await pumpFrames(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('stateStream 快速切换多条状态时 notice 只消费一次且 dispose 清理', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      final stream = StreamController<ConversationState>.broadcast();
      addTearDown(stream.close);
      var consumed = 0;
      final notice = <String, dynamic>{
        'notice_id': 'n-2',
        'title': '系统提示',
        'msg': '一次就好',
      };
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            stateStream: stream.stream,
            onNoticeConsumed: () => consumed++,
          ),
        ),
      );
      final stateWithNotice = ConversationState(lastNotice: notice);
      stream.add(stateWithNotice);
      stream.add(stateWithNotice);
      stream.add(stateWithNotice);
      await pumpFrames(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(consumed, 1);
      final messenger = tester.state<ScaffoldMessengerState>(
        find.byType(ScaffoldMessenger),
      );
      messenger.removeCurrentSnackBar();
      await pumpFrames(tester);
      expect(find.byType(SnackBar), findsNothing);
      stream.add(const ConversationState());
      await pumpFrames(tester);
      // 旧 notice 清理后再次出现同内容 notice 不会重新弹（幂等缓存）。
      stream.add(stateWithNotice);
      await pumpFrames(tester);
      expect(find.byType(SnackBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('弱网/离线横幅与立即重连回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var reconnects = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            connectionBanner: const ConnectionBannerData.reconnecting(),
            onReconnect: () => reconnects++,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('connection-banner')), findsOneWidget);
      expect(find.text('连接中断，正在重连…'), findsOneWidget);
      expect(
        find.byKey(const Key('connection-reconnecting-spinner')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('connection-reconnect-button')));
      await pumpFrames(tester);
      expect(reconnects, 1);

      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            connectionBanner: const ConnectionBannerData.offline(
              outboxPendingCount: 2,
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('离线中，消息将保存在本机并在恢复后自动发送'), findsOneWidget);

      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            connectionBanner: const ConnectionBannerData(),
          ),
        ),
      );
      await pumpFrames(
        tester,
        frames: 30,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('connection-banner')), findsNothing);
    });

    testWidgets('Goal 暂停/恢复/取消回调与 Todo 折叠展示', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final controls = <String>[];
      final state = ConversationState(
        goal: const <String, dynamic>{
          'objective': '完成客户端会话详情页并保证全部测试通过',
          'status': 'active',
          'turns_used': 3,
          'tokens_used': 12000,
          'wall_clock_ms': 65000,
        },
        todos: const <Map<String, dynamic>>[
          <String, dynamic>{'title': '任务 A', 'status': 'done'},
          <String, dynamic>{'title': '任务 B', 'status': 'in_progress'},
          <String, dynamic>{'title': '任务 C', 'status': 'pending'},
          <String, dynamic>{'title': '任务 D', 'status': 'pending'},
          <String, dynamic>{'title': '任务 E', 'status': 'pending'},
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: state,
            onGoalControl: controls.add,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('goal-card')), findsNothing);
      expect(find.byKey(const ValueKey('chat-goal-floating')), findsOneWidget);
      expect(find.text('完成客户端会话详情页并保证全部测试通过'), findsWidgets);
      expect(find.text('进行中'), findsOneWidget);
      await tester.tap(find.byKey(const Key('goal-floating-pause-button')));
      await pumpFrames(tester);

      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: state.copyWith(
              goal: <String, dynamic>{
                'objective': '完成客户端会话详情页并保证全部测试通过',
                'status': 'paused',
              },
            ),
            onGoalControl: controls.add,
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('goal-floating-resume-button')));
      await tester.tap(find.byKey(const Key('goal-floating-cancel-button')));
      await pumpFrames(tester);
      expect(controls, ['pause', 'resume', 'cancel']);

      expect(find.byKey(const Key('todo-card')), findsNothing);
      expect(find.byKey(const ValueKey('chat-todo-floating')), findsOneWidget);
      expect(find.text('1/5'), findsOneWidget);
      expect(find.text('任务 B'), findsOneWidget);
      expect(find.text('任务 C'), findsNothing);
      expect(find.text('任务 D'), findsNothing);
      await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
      await pumpFrames(tester);
      expect(find.text('任务 A'), findsOneWidget);
      expect(find.text('任务 C'), findsOneWidget);
      expect(find.text('任务 D'), findsOneWidget);
      expect(find.text('任务 E'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat-todo-floating-toggle')));
      await pumpFrames(tester);
      expect(find.text('任务 D'), findsNothing);
      expect(find.text('任务 E'), findsNothing);
    });
  });

  group('屏幕尺寸适配', () {
    testWidgets('手机 390x844 与平板 1400x1000 各状态无溢出', (tester) async {
      for (final size in const <Size>[Size(390, 844), Size(1400, 1000)]) {
        await tester.binding.setSurfaceSize(size);
        final state = ConversationState(
          agentStatus: 'idle',
          model: 'faux/test-model',
          thinking: 'on',
          contextTokens: 46000,
          maxContextTokens: 200000,
          goal: const <String, dynamic>{
            'objective': '一个非常长的目标标题用于检查在多行截断时不会造成横向溢出',
            'status': 'active',
          },
          todos: const <Map<String, dynamic>>[
            <String, dynamic>{'title': '任务一', 'status': 'done'},
            <String, dynamic>{'title': '任务二', 'status': 'in_progress'},
            <String, dynamic>{'title': '任务三', 'status': 'pending'},
            <String, dynamic>{'title': '任务四', 'status': 'pending'},
          ],
          interactions: <String, Map<String, dynamic>>{
            'int-a': approvalInteraction(
              toolInputDisplay: <String, dynamic>{
                'command': 'echo ${'very-long-argument ' * 12}',
              },
            ),
            'int-q': questionInteraction(),
          },
          turns: <ChatTurn>[
            makeTurn(
              turnId: 'turn-1',
              items: <ChatItem>[
                userItem(itemId: 'u1', text: '请帮我分析这个问题并给出详细的修复步骤和验证方案'),
                reasoningItem(itemId: 'r1'),
                toolItem(
                  itemId: 't1',
                  status: 'ended',
                  input: const <String, dynamic>{'command': 'flutter test'},
                  output: 'ALL TESTS PASSED\n' * 30,
                  fields: const <String, dynamic>{'duration_ms': 14000},
                ),
                assistantItem(
                  itemId: 'a1',
                  text: '# 修复步骤\n\n1. 修改 `chat_detail_page.dart`\n\n```dart\nvoid main() {}\n```\n',
                ),
              ],
            ),
          ],
        );
        await tester.pumpWidget(
          wrapTestApp(
            ChatDetailPage(
              sessionId: 's1',
              title: '一个非常非常长的会话标题需要被省略号截断避免顶栏溢出',
              projectName: 'kimimi',
              workspaceId: 'ws1',
              modelLabel: 'faux/test-model',
              state: state,
              onlineMembers: const <PresenceMember>[
                PresenceMember(userId: 'u1', name: 'Alice', isTyping: true),
                PresenceMember(userId: 'u2', name: 'Bob'),
                PresenceMember(userId: 'u3', name: 'Carol'),
                PresenceMember(userId: 'u4', name: 'Dave'),
              ],
              connectionBanner: const ConnectionBannerData.stale(),
            ),
          ),
        );
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        // 打开上下文面板检查 sheet 也不溢出。
        await tester.tap(find.byKey(const Key('context-usage-ring')));
        await pumpFrames(
          tester,
          frames: 20,
          step: const Duration(milliseconds: 20),
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('context-sheet-title')), findsOneWidget);
        await tester.tap(find.byKey(const Key('context-usage-close')));
        await pumpFrames(
          tester,
          frames: 20,
          step: const Duration(milliseconds: 20),
        );
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}
