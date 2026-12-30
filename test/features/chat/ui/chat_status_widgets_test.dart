import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('对话状态条全阶段覆盖', () {
    testWidgets('各 ConversationPhase 映射正确状态文案', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final nowMs = 1767225600000;
      final fixedClock = DateTime.fromMillisecondsSinceEpoch(nowMs);

      Future<void> expectPhase({
        required ConversationState state,
        required String expectedLabel,
        ChatViewController? controller,
        DateTime Function()? clock,
        bool expectSpinner = false,
      }) async {
        final owned = controller == null
            ? ChatViewController(initialState: state)
            : null;
        final c = controller ?? owned!;
        await tester.pumpWidget(
          wrapTestApp(
            ChatDetailPage(
              sessionId: 's1',
              title: 'T',
              controller: c,
              clock: clock,
            ),
          ),
        );
        await pumpFrames(tester);
        final label = tester.widget<Text>(
          find.byKey(const Key('status-label')),
        );
        expect(label.data, expectedLabel);
        if (expectSpinner) {
          expect(
            find.byKey(const Key('conversation-status-spinner')),
            findsOneWidget,
          );
        }
        if (owned != null) {
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
          owned.dispose();
        }
      }

      await expectPhase(
        state: ConversationState(
          agentStatus: 'running',
          turns: <ChatTurn>[
            makeTurn(
              status: 'running',
              outcome: null,
              items: <ChatItem>[reasoningItem(status: 'running')],
            ),
          ],
        ),
        expectedLabel: '思考中…',
        expectSpinner: true,
      );

      await expectPhase(
        state: ConversationState(
          agentStatus: 'running',
          turns: <ChatTurn>[
            makeTurn(
              status: 'running',
              outcome: null,
              items: <ChatItem>[assistantItem(status: 'running', text: 'x')],
            ),
          ],
        ),
        expectedLabel: '正在生成回复',
        expectSpinner: true,
      );

      await expectPhase(
        state: ConversationState(
          agentStatus: 'running',
          turns: <ChatTurn>[
            makeTurn(
              status: 'running',
              outcome: null,
              items: <ChatItem>[
                toolItem(
                  itemId: 't1',
                  name: 'Bash',
                  status: 'running',
                  stage: 'executing',
                ),
              ],
            ),
          ],
        ),
        expectedLabel: '正在运行工具 · Bash',
        expectSpinner: true,
      );

      await expectPhase(
        state: ConversationState(
          interactions: <String, Map<String, dynamic>>{
            'int-a': approvalInteraction(expiresAt: '2099-01-01T00:00:00.000Z'),
          },
        ),
        expectedLabel: '等待你的确认',
      );

      await expectPhase(
        state: ConversationState(
          interactions: <String, Map<String, dynamic>>{
            'int-q': questionInteraction(),
          },
        ),
        expectedLabel: '等待你的回答',
      );

      var retryNow = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            clock: () => fixedClock,
            onRetryNow: () => retryNow++,
            state: ConversationState(
              agentStatus: 'running',
              retryInfo: RetryInfo(
                attempt: 2,
                maxAttempts: 5,
                retryAtMs: nowMs + 5000,
                reason: 'network',
              ),
              turns: <ChatTurn>[
                makeTurn(
                  status: 'running',
                  outcome: null,
                  retry: RetryInfo(
                    attempt: 2,
                    maxAttempts: 5,
                    retryAtMs: nowMs + 5000,
                    reason: 'network',
                  ),
                  items: <ChatItem>[assistantItem(status: 'running', text: '')],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('连接中断，第 2 次重试…'), findsOneWidget);
      expect(find.text('5 秒后重试'), findsOneWidget);
      await tester.tap(find.byKey(const Key('status-retry-now-button')));
      await pumpFrames(tester);
      expect(retryNow, 1);

      await expectPhase(
        state: const ConversationState(compacting: true),
        expectedLabel: '压缩上下文中',
        expectSpinner: true,
      );

      await expectPhase(
        state: const ConversationState(
          pendingCompaction: <String, dynamic>{'prompt_id': 'p-1'},
        ),
        expectedLabel: '已安排压缩，将在本轮结束后执行',
      );

      final haltingController = ChatViewController(
        initialState: ConversationState(
          agentStatus: 'running',
          turns: <ChatTurn>[
            makeTurn(
              status: 'running',
              outcome: null,
              items: <ChatItem>[reasoningItem(status: 'running')],
            ),
          ],
        ),
      );
      haltingController.setUserHalting(true);
      await expectPhase(
        controller: haltingController,
        state: haltingController.state,
        expectedLabel: '正在停止…',
        expectSpinner: true,
      );
      expect(find.byKey(const Key('chat-stop-button')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      haltingController.dispose();

      await expectPhase(
        state: ConversationState(
          turns: <ChatTurn>[
            makeTurn(outcome: 'interrupted', endReason: 'user_cancelled'),
          ],
        ),
        expectedLabel: '已停止',
      );

      await expectPhase(
        state: ConversationState(
          turns: <ChatTurn>[
            makeTurn(
              outcome: 'failed',
              error: const <String, dynamic>{'retryable': false},
            ),
          ],
        ),
        expectedLabel: '回复失败',
      );

      await expectPhase(
        state: ConversationState(
          turns: <ChatTurn>[
            makeTurn(
              outcome: 'failed',
              error: const <String, dynamic>{'retryable': true},
            ),
          ],
        ),
        expectedLabel: '回复失败，可重试',
      );

      final backgroundController = ChatViewController();
      backgroundController.setActiveBackgroundTasks(2);
      await expectPhase(
        controller: backgroundController,
        state: backgroundController.state,
        expectedLabel: '后台任务运行中 · 2 个',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      backgroundController.dispose();

      await tester.pumpWidget(
        wrapTestApp(
          const ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              queue: QueueSnapshot(
                queued: <QueuedPromptItem>[
                  QueuedPromptItem(promptId: 'q1'),
                  QueuedPromptItem(promptId: 'q2'),
                ],
              ),
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('status-queue-chip')), findsNothing);
      expect(find.byKey(const ValueKey('chat-queue-floating')), findsOneWidget);
      expect(find.text('排队 2 条'), findsOneWidget);
    });
  });

  group('停止按钮与全范围停止确认', () {
    testWidgets('点击停止弹出两种 scope，选择 active 回调正确', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final calls = <(StopScope, bool)>[];
      final runningState = ConversationState(
        agentStatus: 'running',
        turns: <ChatTurn>[
          makeTurn(
            status: 'running',
            outcome: null,
            items: <ChatItem>[reasoningItem(status: 'running')],
          ),
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: runningState,
            onStop: (scope, includeBackground) async {
              calls.add((scope, includeBackground));
              return const StopResult(cancelled: true);
            },
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('chat-stop-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat-stop-button')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(find.byKey(const Key('stop-scope-sheet')), findsOneWidget);
      expect(find.text('停止当前回复'), findsOneWidget);
      expect(find.text('停止并撤回全部排队'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stop-option-active')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(calls, <(StopScope, bool)>[(StopScope.active, false)]);
      expect(find.text('正在停止…'), findsOneWidget);
    });

    testWidgets('选择 allPending 且 outbox 未投递>0 时 SnackBar 提供一并撤回', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      final calls = <(StopScope, bool)>[];
      var withdrawAll = 0;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              agentStatus: 'running',
              queue: const QueueSnapshot(
                queued: <QueuedPromptItem>[
                  QueuedPromptItem(promptId: 'q1', textPreview: '排队内容'),
                ],
              ),
              turns: <ChatTurn>[
                makeTurn(
                  status: 'running',
                  outcome: null,
                  items: <ChatItem>[reasoningItem(status: 'running')],
                ),
              ],
            ),
            onStop: (scope, includeBackground) async {
              calls.add((scope, includeBackground));
              return const StopResult(
                cancelled: true,
                withdrawnCount: 1,
                gatewayOutboxPendingCount: 2,
              );
            },
            onWithdrawAllOutbox: () => withdrawAll++,
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('chat-stop-button')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      await tester.tap(find.byKey(const Key('stop-option-all-pending')));
      await pumpFrames(
        tester,
        frames: 20,
        step: const Duration(milliseconds: 20),
      );
      expect(calls, <(StopScope, bool)>[(StopScope.allPending, false)]);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('还有 2 条未投递消息保留在发送队列中'), findsOneWidget);
      expect(find.text('一并撤回'), findsOneWidget);
      await tester.tap(find.text('一并撤回'), warnIfMissed: false);
      await pumpFrames(tester);
      final action = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
      if (withdrawAll == 0) {
        action.onPressed();
        await pumpFrames(tester);
      }
      expect(withdrawAll, 1);
      final messenger = tester.state<ScaffoldMessengerState>(
        find.byType(ScaffoldMessenger),
      );
      messenger.removeCurrentSnackBar();
      await pumpFrames(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });

  group('FallbackComposer', () {
    testWidgets('发送按钮与停止按钮随 isRunning 切换并触发回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final sent = <String>[];
      var stopped = 0;
      await tester.pumpWidget(
        wrapScaffold(
          Column(
            children: [
              FallbackComposer(
                isRunning: false,
                onSend: sent.add,
                onStop: () => stopped++,
              ),
            ],
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('fallback-composer-send-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('fallback-composer-stop-button')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const Key('fallback-composer-field')),
        'hello world',
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('fallback-composer-send-button')));
      await pumpFrames(tester);
      expect(sent, ['hello world']);
      final field = tester.widget<TextField>(
        find.byKey(const Key('fallback-composer-field')),
      );
      expect(field.controller?.text, isEmpty);

      await tester.pumpWidget(
        wrapScaffold(
          Column(
            children: [
              FallbackComposer(
                isRunning: true,
                onSend: sent.add,
                onStop: () => stopped++,
              ),
            ],
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('fallback-composer-stop-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('fallback-composer-send-button')),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('fallback-composer-stop-button')));
      await pumpFrames(tester);
      expect(stopped, 1);
    });
  });
}
