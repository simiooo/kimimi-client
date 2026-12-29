import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

Widget _wrapCard(Widget card) {
  return wrapTestApp(
    Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: card,
      ),
    ),
  );
}

Map<String, dynamic> _approvalRequest({String? expiresAt, Object? display}) {
  return <String, dynamic>{
    'tool_name': 'Bash',
    'action': '执行命令 echo hi',
    'tool_input_display':
        display ?? <String, dynamic>{'command': 'echo hi ${'x' * 200}'},
    'expires_at': expiresAt ?? '2099-12-29T12:00:00.000Z',
    'approval_detail': const <String, dynamic>{
      'outcome': 'escalated',
      'risk': 'high',
      'reason': '需要确认是否执行高危命令',
    },
  };
}

void main() {
  group('审批卡', () {
    testWidgets('点击后乐观置灰显示正在提交，成功收敛并忽略重复点击', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final completer = Completer<InteractionReplyOutcome>();
      var calls = 0;
      InteractionReplyInput? captured;
      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            interactionId: 'int-1',
            request: _approvalRequest(),
            responder: (id, reply) {
              calls++;
              captured = reply;
              return completer.future;
            },
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('approval-card-int-1')), findsOneWidget);
      expect(find.text('Bash'), findsOneWidget);
      expect(find.text('执行命令 echo hi'), findsOneWidget);
      expect(find.textContaining('需要确认是否执行高危命令'), findsOneWidget);
      expect(find.text('剩余'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('approval-allow-once-int-1')));
      await pumpFrames(tester);
      expect(calls, 1);
      expect(captured?.kind, 'approval');
      expect(captured?.decision, 'approved');
      expect(
        find.byKey(const ValueKey('interaction-submitting-int-1')),
        findsOneWidget,
      );
      expect(find.text('正在提交…'), findsOneWidget);
      final allowButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allowButton.onPressed, isNull);
      final sessionButton = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('approval-allow-session-int-1')),
      );
      expect(sessionButton.onPressed, isNull);

      // 提交中再次点击不会重复发请求。
      await tester.tap(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
        warnIfMissed: false,
      );
      await pumpFrames(tester);
      expect(calls, 1);

      completer.complete(
        const InteractionReplyOutcome.success(outcome: 'approved'),
      );
      await pumpFrames(tester);
      expect(find.text('已提交'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('interaction-submitting-int-1')),
        findsNothing,
      );
      final allowAfter = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allowAfter.onPressed, isNull);
    });

    testWidgets('本次会话允许/拒绝/取消传入正确 decision 与 scope', (tester) async {
      final replies = <InteractionReplyInput>[];
      for (final mode in const ['session', 'reject', 'cancel']) {
        await tester.pumpWidget(
          _wrapCard(
            ApprovalCard(
              key: ValueKey('card-$mode'),
              interactionId: 'int-$mode',
              request: _approvalRequest(),
              responder: (id, reply) async {
                replies.add(reply);
                return const InteractionReplyOutcome.success();
              },
            ),
          ),
        );
        await pumpFrames(tester);
        final key = switch (mode) {
          'session' => ValueKey('approval-allow-session-int-$mode'),
          'reject' => ValueKey('approval-reject-int-$mode'),
          _ => ValueKey('approval-cancel-int-$mode'),
        };
        await tester.tap(find.byKey(key));
        await pumpFrames(tester);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(replies.length, 3);
      expect(replies[0].decision, 'approved');
      expect(replies[0].scope, 'session');
      expect(replies[1].decision, 'rejected');
      expect(replies[1].scope, isNull);
      expect(replies[2].decision, 'cancelled');
    });

    testWidgets('42006 同结果收敛为成功且不触发刷新', (tester) async {
      var refreshCalls = 0;
      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            interactionId: 'int-1',
            request: _approvalRequest(),
            onRefreshRequested: () => refreshCalls++,
            responder: (id, reply) async {
              throw const CommandException(
                code: 42006,
                message: 'already decided',
                details: <String, dynamic>{
                  'outcome': 'approved',
                  'decided_by': 'Bob',
                },
              );
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('approval-allow-once-int-1')));
      await pumpFrames(tester);
      expect(find.text('已提交'), findsOneWidget);
      expect(refreshCalls, 0);
      final allow = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allow.onPressed, isNull);
    });

    testWidgets('42006 不同结果提示他人已决定并刷新，绝不重复放开按钮', (tester) async {
      var calls = 0;
      var refreshCalls = 0;
      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            interactionId: 'int-1',
            request: _approvalRequest(),
            onRefreshRequested: () => refreshCalls++,
            responder: (id, reply) async {
              calls++;
              throw const CommandException(
                code: 42006,
                message: 'already decided',
                details: <String, dynamic>{
                  'outcome': 'rejected',
                  'decided_by': 'Bob',
                },
              );
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('approval-allow-once-int-1')));
      await pumpFrames(tester);
      expect(calls, 1);
      expect(refreshCalls, 1);
      expect(find.text('已由 Bob 处理为 拒绝'), findsOneWidget);
      final allow = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allow.onPressed, isNull);
      await tester.tap(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
        warnIfMissed: false,
      );
      await pumpFrames(tester);
      expect(calls, 1);
    });

    testWidgets('40902/41001 收敛为已结束/已过期', (tester) async {
      for (final entry in const <(int, String)>[
        (40902, '该审批已结束'),
        (41001, '该审批已过期'),
      ]) {
        await tester.pumpWidget(
          _wrapCard(
            ApprovalCard(
              key: ValueKey('card-${entry.$1}'),
              interactionId: 'int-${entry.$1}',
              request: _approvalRequest(),
              responder: (id, reply) async {
                throw CommandException(code: entry.$1, message: 'ended');
              },
            ),
          ),
        );
        await pumpFrames(tester);
        await tester.tap(
          find.byKey(ValueKey('approval-allow-once-int-${entry.$1}')),
        );
        await pumpFrames(tester);
        expect(find.text(entry.$2), findsOneWidget);
        final allow = tester.widget<FilledButton>(
          find.byKey(ValueKey('approval-allow-once-int-${entry.$1}')),
        );
        expect(allow.onPressed, isNull);
      }
    });

    testWidgets('网络错误恢复可点击、显示刷新提示且不自动重放', (tester) async {
      var calls = 0;
      var refreshCalls = 0;
      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            interactionId: 'int-1',
            request: _approvalRequest(),
            onRefreshRequested: () => refreshCalls++,
            responder: (id, reply) async {
              calls++;
              throw Exception('timeout');
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('approval-allow-once-int-1')));
      await pumpFrames(tester);
      expect(calls, 1);
      expect(
        find.byKey(const ValueKey('interaction-unknown-warning-int-1')),
        findsOneWidget,
      );
      expect(find.text('提交结果未知，请先刷新状态核对'), findsOneWidget);
      final allow = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allow.onPressed, isNotNull);
      // 不会自动重放。
      await pumpFrames(
        tester,
        frames: 10,
        step: const Duration(milliseconds: 50),
      );
      expect(calls, 1);
      await tester.tap(find.byKey(const ValueKey('interaction-refresh-int-1')));
      await pumpFrames(tester);
      expect(refreshCalls, 1);
      expect(calls, 1);
    });

    testWidgets('过期倒计时按注入 clock 显示 mm:ss，过期后置灰', (tester) async {
      final now = DateTime.utc(2026, 1, 1, 12);
      final expiresAt = now.add(const Duration(seconds: 90)).toIso8601String();
      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            key: const ValueKey('countdown-card'),
            interactionId: 'int-1',
            request: _approvalRequest(expiresAt: expiresAt),
            clock: () => now,
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('剩余 01:30'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        _wrapCard(
          ApprovalCard(
            key: const ValueKey('expired-card'),
            interactionId: 'int-1',
            request: _approvalRequest(expiresAt: expiresAt),
            clock: () => now.add(const Duration(seconds: 120)),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('已过期'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('approval-expired-int-1')),
        findsOneWidget,
      );
      final allow = tester.widget<FilledButton>(
        find.byKey(const ValueKey('approval-allow-once-int-1')),
      );
      expect(allow.onPressed, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });

  group('问答卡', () {
    Map<String, dynamic> questionRequest() {
      final interaction = questionInteraction(
        questions: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'q1',
            'question': '选择语言',
            'header': '语言',
            'options': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'dart', 'label': 'Dart'},
              <String, dynamic>{'id': 'go', 'label': 'Go'},
            ],
            'allow_other': true,
            'other_label': '其他语言',
          },
          <String, dynamic>{
            'id': 'q2',
            'question': '选择平台',
            'options': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'ios', 'label': 'iOS'},
              <String, dynamic>{'id': 'android', 'label': 'Android'},
            ],
            'multi_select': true,
          },
        ],
      );
      return interaction['request'] as Map<String, dynamic>;
    }

    testWidgets('单选/多选选项组装 answers 并提交，乐观禁用防连点', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final completer = Completer<InteractionReplyOutcome>();
      var calls = 0;
      InteractionReplyInput? captured;
      await tester.pumpWidget(
        _wrapCard(
          QuestionCard(
            interactionId: 'int-q1',
            request: questionRequest(),
            responder: (id, reply) {
              calls++;
              captured = reply;
              return completer.future;
            },
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byKey(const Key('question-card-int-q1')), findsOneWidget);
      expect(find.textContaining('选择语言'), findsOneWidget);
      expect(find.text('Dart'), findsOneWidget);
      expect(find.text('iOS'), findsOneWidget);

      // 未选择时提交按钮禁用。
      var submit = tester.widget<FilledButton>(
        find.byKey(const ValueKey('question-submit-int-q1')),
      );
      expect(submit.onPressed, isNull);

      await tester.tap(
        find.byKey(const ValueKey('question-option-int-q1-q1-dart')),
      );
      await tester.tap(
        find.byKey(const ValueKey('question-option-int-q1-q2-ios')),
      );
      await tester.tap(
        find.byKey(const ValueKey('question-option-int-q1-q2-android')),
      );
      await pumpFrames(tester);
      submit = tester.widget<FilledButton>(
        find.byKey(const ValueKey('question-submit-int-q1')),
      );
      expect(submit.onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('question-submit-int-q1')));
      await pumpFrames(tester);
      expect(calls, 1);
      expect(captured?.kind, 'question');
      expect(captured?.answers, <String, dynamic>{
        'q1': <String, dynamic>{'kind': 'single', 'option_id': 'dart'},
        'q2': <String, dynamic>{
          'kind': 'multi',
          'option_ids': <String>['ios', 'android'],
        },
      });
      expect(
        find.byKey(const ValueKey('interaction-submitting-int-q1')),
        findsOneWidget,
      );
      final dismiss = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('question-dismiss-int-q1')),
      );
      expect(dismiss.onPressed, isNull);
      await tester.tap(
        find.byKey(const ValueKey('question-submit-int-q1')),
        warnIfMissed: false,
      );
      await pumpFrames(tester);
      expect(calls, 1);
      completer.complete(
        const InteractionReplyOutcome.success(outcome: 'answered'),
      );
      await pumpFrames(tester);
      expect(find.text('已提交'), findsOneWidget);
    });

    testWidgets('自定义「其他」输入与多选组合答案', (tester) async {
      InteractionReplyInput? captured;
      await tester.pumpWidget(
        _wrapCard(
          QuestionCard(
            interactionId: 'int-q1',
            request: questionRequest(),
            responder: (id, reply) async {
              captured = reply;
              return const InteractionReplyOutcome.success();
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const ValueKey('question-other-int-q1-q1')),
        'Rust',
      );
      await tester.tap(
        find.byKey(const ValueKey('question-option-int-q1-q2-ios')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('question-other-int-q1-q2')),
        '鸿蒙',
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('question-submit-int-q1')));
      await pumpFrames(tester);
      expect(captured?.answers, <String, dynamic>{
        'q1': <String, dynamic>{'kind': 'other', 'text': 'Rust'},
        'q2': <String, dynamic>{
          'kind': 'multi_with_other',
          'option_ids': <String>['ios'],
          'other_text': '鸿蒙',
        },
      });
    });

    testWidgets('跳过/忽略发送 dismissed 并收敛；41002 提示已过期', (tester) async {
      InteractionReplyInput? captured;
      await tester.pumpWidget(
        _wrapCard(
          QuestionCard(
            interactionId: 'int-q1',
            request: questionRequest(),
            responder: (id, reply) async {
              captured = reply;
              return const InteractionReplyOutcome.success(
                outcome: 'dismissed',
              );
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('question-dismiss-int-q1')));
      await pumpFrames(tester);
      expect(captured?.kind, 'question');
      expect(captured?.dismissed, isTrue);
      expect(find.text('已提交'), findsOneWidget);

      await tester.pumpWidget(
        _wrapCard(
          QuestionCard(
            key: const ValueKey('q-expired'),
            interactionId: 'int-q2',
            request: questionRequest(),
            responder: (id, reply) async {
              throw const CommandException(code: 41002, message: 'expired');
            },
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('question-dismiss-int-q2')));
      await pumpFrames(tester);
      expect(find.text('该问题已过期'), findsOneWidget);
    });
  });
}
