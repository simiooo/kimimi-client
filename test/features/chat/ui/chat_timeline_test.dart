import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

void main() {
  group('默认全折叠与展开/收起', () {
    testWidgets('思考、ActivityRunGroup、工具详情默认折叠；逐个展开收起并在 delta 后保持', (
      tester,
    ) async {
      await setTestSurface(tester, const Size(390, 844));
      final initialState = ConversationState(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              userItem(itemId: 'u1', text: '请执行命令'),
              reasoningItem(
                itemId: 'r1',
                text: 'SECRET_THINKING_CONTENT',
                durationMs: 3200,
              ),
              toolItem(
                itemId: 't1',
                status: 'ended',
                stage: 'executing',
                input: const <String, dynamic>{'command': 'echo hi'},
                output: 'TOOL_OUTPUT_SECRET',
                fields: const <String, dynamic>{'duration_ms': 14000},
              ),
              assistantItem(itemId: 'a1', text: '完成'),
            ],
          ),
        ],
      );
      final controller = ChatViewController(initialState: initialState);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(sessionId: 's1', title: 'T', controller: controller),
        ),
      );
      await pumpFrames(tester);

      // 默认全部不展开：思考正文/工具详情不 mount 到 Widget 树。
      expect(find.text('思考过程 · 3s'), findsOneWidget);
      expect(find.text('SECRET_THINKING_CONTENT'), findsNothing);
      expect(find.byKey(const ValueKey('thinking-body-r1')), findsNothing);
      expect(find.textContaining('执行了 1 条命令'), findsOneWidget);
      expect(find.textContaining('14s'), findsOneWidget);
      expect(find.text('Bash'), findsNothing);
      expect(find.text('TOOL_OUTPUT_SECRET'), findsNothing);
      expect(
        find.byKey(const ValueKey('activity-body-activity:t1')),
        findsNothing,
      );

      // 展开思考块。
      await tester.tap(find.byKey(const ValueKey('thinking-toggle-r1')));
      await pumpFrames(tester);
      expect(find.text('SECRET_THINKING_CONTENT'), findsOneWidget);
      expect(find.byKey(const ValueKey('thinking-body-r1')), findsOneWidget);

      // 流式 delta 更新后，用户展开的思考块保持展开。
      final updatedState = initialState.copyWith(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              userItem(itemId: 'u1', text: '请执行命令'),
              reasoningItem(
                itemId: 'r1',
                text: 'SECRET_THINKING_CONTENT_STREAMED',
                durationMs: 3200,
              ),
              toolItem(
                itemId: 't1',
                status: 'ended',
                stage: 'executing',
                input: const <String, dynamic>{'command': 'echo hi'},
                output: 'TOOL_OUTPUT_SECRET',
                fields: const <String, dynamic>{'duration_ms': 14000},
              ),
              assistantItem(itemId: 'a1', text: '完成'),
            ],
          ),
        ],
      );
      controller.updateState(updatedState);
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('thinking-body-r1')), findsOneWidget);
      expect(find.text('SECRET_THINKING_CONTENT_STREAMED'), findsOneWidget);
      expect(find.text('SECRET_THINKING_CONTENT'), findsNothing);

      // 再次点击收起，正文从树中移除。
      await tester.tap(find.byKey(const ValueKey('thinking-toggle-r1')));
      await pumpFrames(tester);
      expect(find.text('SECRET_THINKING_CONTENT_STREAMED'), findsNothing);
      expect(find.byKey(const ValueKey('thinking-body-r1')), findsNothing);

      // 展开 ActivityRunGroup：显示子工具行，但工具自身仍默认折叠。
      await tester.tap(
        find.byKey(const ValueKey('activity-toggle-activity:t1')),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('activity-body-activity:t1')),
        findsOneWidget,
      );
      expect(find.text('Bash'), findsOneWidget);
      expect(find.text(r'$ echo hi'), findsOneWidget);
      expect(find.text('TOOL_OUTPUT_SECRET'), findsNothing);

      // 展开工具块显示输出，再收起。
      await tester.tap(find.byKey(const ValueKey('tool-toggle-t1')));
      await pumpFrames(tester);
      expect(find.text('TOOL_OUTPUT_SECRET'), findsOneWidget);
      expect(find.byKey(const ValueKey('tool-body-t1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tool-toggle-t1')));
      await pumpFrames(tester);
      expect(find.text('TOOL_OUTPUT_SECRET'), findsNothing);

      // 收起 ActivityRunGroup 后子行消失。
      await tester.tap(
        find.byKey(const ValueKey('activity-toggle-activity:t1')),
      );
      await pumpFrames(tester);
      expect(find.text('Bash'), findsNothing);
      expect(
        find.byKey(const ValueKey('activity-body-activity:t1')),
        findsNothing,
      );
    });

    testWidgets('locale=en 时 ActivityRunGroup 显示官方英文 Ran 1 command', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            locale: 'en',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  items: <ChatItem>[
                    toolItem(
                      itemId: 't1',
                      status: 'ended',
                      stage: 'executing',
                      input: const <String, dynamic>{'command': 'echo hi'},
                      fields: const <String, dynamic>{'duration_ms': 14000},
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('Ran 1 command · 14s'), findsOneWidget);
    });

    testWidgets('关闭工具汇总后工具独立折叠行：状态图标、展开输出', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final state = ConversationState(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              toolItem(
                itemId: 't-run',
                name: 'Read',
                status: 'running',
                stage: 'executing',
                input: const <String, dynamic>{'file_path': '/tmp/a.dart'},
              ),
              toolItem(
                itemId: 't-ok',
                name: 'Bash',
                status: 'ended',
                stage: 'executing',
                input: const <String, dynamic>{'command': 'echo ok'},
                output: 'OUTPUT_OK',
              ),
              toolItem(
                itemId: 't-err',
                name: 'Edit',
                status: 'ended',
                stage: 'executing',
                error: 'permission denied',
                input: const <String, dynamic>{'file_path': '/tmp/b.dart'},
              ),
              toolItem(
                itemId: 't-await',
                name: 'Bash',
                status: 'running',
                stage: 'awaiting_approval',
                input: const <String, dynamic>{'command': 'rm -rf /tmp/x'},
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            activityRunFolding: false,
            state: state,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('tool-status-running-t-run')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('tool-status-ok-t-ok')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('tool-status-error-t-err')),
        findsOneWidget,
      );
      expect(find.text('待审批'), findsOneWidget);
      expect(find.text('Bash'), findsNWidgets(2));
      expect(find.text('OUTPUT_OK'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('tool-toggle-t-ok')));
      await pumpFrames(tester);
      expect(find.text('OUTPUT_OK'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tool-toggle-t-ok')));
      await pumpFrames(tester);
      expect(find.text('OUTPUT_OK'), findsNothing);
    });
  });

  group('用户/助手消息与 Markdown', () {
    testWidgets('用户消息附件/skills/插队标签与长按菜单 Fork/Undo 回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      String? forkedTurn;
      String? undoneTurn;
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            onForkFromTurn: (turnId) => forkedTurn = turnId,
            onUndoFromTurn: (turnId) => undoneTurn = turnId,
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  turnId: 'turn-42',
                  items: <ChatItem>[
                    userItem(
                      itemId: 'u1',
                      text: 'USER_BUBBLE_TEXT',
                      placement: 'steer',
                      attachments: const <Map<String, dynamic>>[
                        <String, dynamic>{'name': 'spec.pdf', 'type': 'file'},
                      ],
                      skills: const <Map<String, dynamic>>[
                        <String, dynamic>{'name': 'review'},
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('USER_BUBBLE_TEXT'), findsOneWidget);
      expect(find.text('spec.pdf'), findsOneWidget);
      expect(find.text('review'), findsOneWidget);
      expect(find.text('插队引导'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('user-message-more-u1')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 30),
      );
      expect(find.byKey(const Key('user-message-menu-copy')), findsOneWidget);
      expect(find.text('Fork 从此处分叉'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('user-message-menu-fork')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 30),
      );
      expect(forkedTurn, 'turn-42');

      await tester.tap(find.byKey(const ValueKey('user-message-more-u1')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 30),
      );
      await tester.tap(find.byKey(const Key('user-message-menu-undo')));
      await pumpFrames(
        tester,
        frames: 12,
        step: const Duration(milliseconds: 30),
      );
      expect(undoneTurn, 'turn-42');
    });

    testWidgets('助手 Markdown 渲染与代码块语言标签/复制/长代码折叠', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final longLines = List<String>.generate(
        20,
        (i) => 'line$i();',
      ).join('\n');
      final markdown = '# 标题\n\n**加粗** 与 `inline`\n\n```dart\n$longLines\n```';
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  items: <ChatItem>[
                    assistantItem(
                      itemId: 'a1',
                      text: markdown,
                      status: 'running',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);
      expect(find.byType(ChatMarkdown), findsOneWidget);
      expect(find.byType(ChatCodeBlock), findsOneWidget);
      expect(find.text('dart'), findsOneWidget);
      expect(find.text('复制'), findsOneWidget);
      expect(find.textContaining('line0();'), findsOneWidget);
      expect(find.textContaining('line19();'), findsNothing);
      expect(find.textContaining('展开全部（20 行）'), findsOneWidget);
      await tester.tap(find.textContaining('展开全部（20 行）'));
      await pumpFrames(tester);
      expect(find.textContaining('line19();'), findsOneWidget);
      expect(find.text('收起'), findsOneWidget);
      // 复制按钮点击无异常，2 秒后恢复可再次复制。
      await tester.tap(find.text('复制'));
      await pumpFrames(tester);
      expect(find.text('已复制'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await pumpFrames(tester);
      expect(find.text('复制'), findsOneWidget);
      expect(find.text('已复制'), findsNothing);
    });

    testWidgets('流式未闭合代码围栏渲染不抛异常', (tester) async {
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  status: 'running',
                  outcome: null,
                  items: <ChatItem>[
                    assistantItem(
                      itemId: 'a1',
                      status: 'running',
                      text: '开始输出：\n\n```dart\nvoid partial() {',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 20);
      expect(tester.takeException(), isNull);
      expect(find.byType(ChatCodeBlock), findsOneWidget);
      expect(find.text('dart'), findsOneWidget);
    });
  });

  group('乐观气泡与内联队列', () {
    testWidgets('各阶段标签、失败/过期重试撤回与迟到送达标记', (tester) async {
      await setTestSurface(tester, const Size(800, 2200));
      final retried = <String>[];
      final withdrawn = <String>[];
      stateWithOptimistic() => ConversationState(
        optimistic: const <OptimisticMessage>[
          OptimisticMessage(
            promptId: 'p-sending',
            text: '发送中消息',
            createdAtMs: 1,
            deliveryState: OptimisticDeliveryState.queuedLocal,
          ),
          OptimisticMessage(
            promptId: 'p-queued',
            text: '排队消息',
            createdAtMs: 2,
            deliveryState: OptimisticDeliveryState.submitted,
            acceptedAs: 'queue',
            queuePosition: 2,
          ),
          OptimisticMessage(
            promptId: 'p-failed',
            text: '失败消息',
            createdAtMs: 3,
            deliveryState: OptimisticDeliveryState.failed,
            attempt: 2,
            maxAttempts: 5,
            errorMessage: 'network down',
          ),
          OptimisticMessage(
            promptId: 'p-expired',
            text: '过期消息',
            createdAtMs: 4,
            deliveryState: OptimisticDeliveryState.expiredToDraft,
          ),
          OptimisticMessage(
            promptId: 'p-withdrawn',
            text: '撤回消息',
            createdAtMs: 5,
            deliveryState: OptimisticDeliveryState.withdrawn,
          ),
          OptimisticMessage(
            promptId: 'p-stopped',
            text: '停止消息',
            createdAtMs: 6,
            deliveryState: OptimisticDeliveryState.withdrawn,
            stopped: true,
          ),
          OptimisticMessage(
            promptId: 'p-late',
            text: '迟到消息',
            createdAtMs: 7,
            deliveryState: OptimisticDeliveryState.submitted,
            lateDelivered: true,
          ),
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: stateWithOptimistic(),
            onRetryPrompt: retried.add,
            onWithdrawPrompt: withdrawn.add,
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('发送中…'), findsOneWidget);
      expect(find.text('排队中（第 2 位）'), findsOneWidget);
      expect(find.textContaining('发送失败 · 点击重试'), findsOneWidget);
      expect(find.textContaining('Attempt 2/5'), findsOneWidget);
      expect(find.text('已过期，已退回草稿'), findsOneWidget);
      expect(find.text('已撤回'), findsOneWidget);
      expect(find.text('已停止'), findsOneWidget);
      expect(find.text('已送达（迟到）'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('optimistic-retry-p-failed')));
      await tester.tap(
        find.byKey(const ValueKey('optimistic-withdraw-p-failed')),
      );
      await tester.tap(
        find.byKey(const ValueKey('optimistic-retry-p-expired')),
      );
      await tester.tap(
        find.byKey(const ValueKey('optimistic-withdraw-p-expired')),
      );
      await tester.tap(
        find.byKey(const ValueKey('optimistic-withdraw-p-queued')),
      );
      await pumpFrames(tester);
      expect(retried, ['p-failed', 'p-expired']);
      expect(withdrawn, ['p-failed', 'p-expired', 'p-queued']);
    });

    testWidgets('排队只显示底部悬浮排队框，消息流内不再重复内联队列卡', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var opened = 0;
      final state = ConversationState(
        queue: const QueueSnapshot(
          queued: <QueuedPromptItem>[
            QueuedPromptItem(promptId: 'q1', textPreview: '排队内容'),
            QueuedPromptItem(promptId: 'q2', textPreview: '第二条'),
          ],
        ),
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: state,
            onOpenQueue: () => opened++,
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);
      expect(find.byKey(const ValueKey('queue-inline-q1')), findsNothing);
      expect(find.byKey(const ValueKey('queue-inline-q2')), findsNothing);
      expect(find.byKey(const ValueKey('chat-queue-floating')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chat-queue-floating')));
      await pumpFrames(tester);
      expect(opened, 1);
    });
  });

  group('压缩分隔、系统提示与恢复记录', () {
    testWidgets('压缩卡默认折叠摘要，展开显示摘要与 token 变化', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(items: <ChatItem>[compactionItem()]),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('已压缩上下文'), findsOneWidget);
      expect(find.text('COMPACTION_SUMMARY_SECRET'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('compaction-toggle-c1')));
      await pumpFrames(tester);
      expect(find.text('COMPACTION_SUMMARY_SECRET'), findsOneWidget);
      expect(find.textContaining('180k → 32.0k'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('compaction-toggle-c1')));
      await pumpFrames(tester);
      expect(find.text('COMPACTION_SUMMARY_SECRET'), findsNothing);
    });

    testWidgets('恢复记录默认折叠一行，错误通知展开与重试回调', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final retried = <String>[];
      final state = ConversationState(
        turns: <ChatTurn>[
          makeTurn(
            items: <ChatItem>[
              userItem(
                itemId: 'rec1',
                text: '恢复原因行\nRECOVERY_BODY_SECRET',
                metadata: const <String, dynamic>{
                  'gateway_event': 'recovery_feedback',
                },
              ),
              notificationItem(
                itemId: 'n1',
                notificationId: 'nid-1',
                title: '错误通知',
                body: '第一行摘要\nSECOND_LINE_SECRET',
                severity: 'error',
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: state,
            onRetryNotice: retried.add,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('自动恢复记录 · 恢复原因行'), findsOneWidget);
      expect(find.textContaining('RECOVERY_BODY_SECRET'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('notice-toggle-recovery:rec1')),
      );
      await pumpFrames(tester);
      expect(find.textContaining('RECOVERY_BODY_SECRET'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('notice-toggle-recovery:rec1')),
      );
      await pumpFrames(tester);
      expect(find.textContaining('RECOVERY_BODY_SECRET'), findsNothing);

      expect(find.text('错误通知'), findsOneWidget);
      expect(find.textContaining('SECOND_LINE_SECRET'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('notice-retry-notification:n1')),
      );
      await pumpFrames(tester);
      expect(retried, ['nid-1']);
      await tester.tap(
        find.byKey(const ValueKey('notice-toggle-notification:n1')),
      );
      await pumpFrames(tester);
      expect(find.textContaining('SECOND_LINE_SECRET'), findsOneWidget);
    });
  });

  group('自动滚动与回到底部', () {
    testWidgets('上滑离开底部出现回到底部按钮，点击恢复跟随并自动滚到新内容底部', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      List<ChatItem> buildMessages(int count) => <ChatItem>[
        for (var i = 0; i < count; i++)
          userItem(itemId: 'u-$i', text: '消息 $i\n第二行内容 $i'),
      ];
      final controller = ChatViewController(
        initialState: ConversationState(
          turns: <ChatTurn>[makeTurn(items: buildMessages(30))],
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(sessionId: 's1', title: 'T', controller: controller),
        ),
      );
      await pumpFrames(tester);
      final listView = tester.widget<ListView>(find.byType(ListView));
      final position = listView.controller!.position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));
      expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);

      // 向下拖拽手指 = 上滑内容离开底部。
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await pumpFrames(tester);
      expect(find.byKey(const Key('chat-jump-to-bottom')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat-jump-to-bottom')));
      await pumpFrames(tester, frames: 20);
      expect(find.byKey(const Key('chat-jump-to-bottom')), findsNothing);
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));

      // 新内容到达后自动跟随贴底。
      controller.updateState(
        ConversationState(
          turns: <ChatTurn>[makeTurn(items: buildMessages(34))],
        ),
      );
      await pumpFrames(tester, frames: 4);
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });

  group('assistant 复制与系统提示卡', () {
    testWidgets('助手消息底部快捷复制按钮与长按菜单均复制完整 Markdown', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final copiedTexts = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = (call.arguments as Map).cast<String, dynamic>();
            copiedTexts.add(args['text']?.toString() ?? '');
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

      const fullText = '这是助手完整回复 **Markdown** 与 `code`';
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  items: <ChatItem>[
                    assistantItem(
                      itemId: 'a-copy',
                      text: fullText,
                      status: 'ended',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      final copyBtn = find.byKey(const ValueKey('assistant-copy-a-copy'));
      expect(copyBtn, findsOneWidget);
      await tester.tap(copyBtn);
      await pumpFrames(tester);
      expect(copiedTexts, contains(fullText));
      await tester.pump(const Duration(seconds: 3));
      await pumpFrames(tester);

      await tester.tap(
        find.byKey(const ValueKey('assistant-message-a-copy')),
        buttons: kSecondaryMouseButton,
      );
      await pumpFrames(tester, frames: 12);
      final menuCopy = find.byKey(const ValueKey('assistant-menu-copy-a-copy'));
      expect(menuCopy, findsOneWidget);
      await tester.tap(menuCopy);
      await pumpFrames(tester, frames: 30);
      expect(
        copiedTexts.where((t) => t == fullText).length,
        greaterThanOrEqualTo(2),
      );
      expect(menuCopy, findsNothing);
    });

    testWidgets('普通系统提示卡使用白色超椭圆卡与灰色正文画布区分', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  items: <ChatItem>[
                    notificationItem(
                      itemId: 'bg-done',
                      notificationId: 'n-bg',
                      title: 'Background process completed',
                      body: '任务已结束',
                      severity: 'info',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      final card = tester.widget<Material>(
        find.byKey(const ValueKey('notice-card-notification:bg-done')),
      );
      expect(card.color, const Color(0xFFFFFFFF));
      final shape = card.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius.resolve(TextDirection.ltr).topLeft.x, 20);
    });
  });

  group('用户气泡外观', () {
    testWidgets('正式与乐观用户气泡使用白色超椭圆大圆角背景并右对齐', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            state: ConversationState(
              turns: <ChatTurn>[
                makeTurn(
                  turnId: 'turn-b',
                  items: <ChatItem>[
                    userItem(itemId: 'u-bubble', text: '正式消息气泡'),
                  ],
                ),
              ],
              optimistic: const <OptimisticMessage>[
                OptimisticMessage(
                  promptId: 'p-bubble',
                  text: '乐观消息气泡',
                  createdAtMs: 1,
                  deliveryState: OptimisticDeliveryState.queuedLocal,
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 10);

      for (final text in const <String>['正式消息气泡', '乐观消息气泡']) {
        final textFinder = find.text(text);
        expect(textFinder, findsOneWidget);
        final container = tester.widget<Container>(
          find.ancestor(of: textFinder, matching: find.byType(Container)).first,
        );
        final decoration = container.decoration as ShapeDecoration;
        expect(decoration.color, const Color(0xFFFFFFFF));
        expect(decoration.shadows, isNull);
        final shape = decoration.shape as RoundedSuperellipseBorder;
        final radius = shape.borderRadius.resolve(TextDirection.ltr).topLeft.x;
        expect(radius, greaterThanOrEqualTo(24));

        final align = tester.widget<Align>(
          find.ancestor(of: textFinder, matching: find.byType(Align)).first,
        );
        expect(align.alignment, Alignment.centerRight);
      }
    });
  });
}
