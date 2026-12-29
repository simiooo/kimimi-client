import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:material_ui/material_ui.dart';

Widget wrapTestApp(Widget home) {
  return MaterialApp(theme: KimiTheme.light(), home: home);
}

Widget wrapScaffold(Widget child) {
  return wrapTestApp(Scaffold(body: child));
}

Future<void> setTestSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 3,
  Duration step = const Duration(milliseconds: 16),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

ChatTurn makeTurn({
  String turnId = 'turn-1',
  int ordinal = 0,
  String status = 'ended',
  String? outcome = 'completed',
  String? endReason,
  Map<String, dynamic>? error,
  RetryInfo? retry,
  List<ChatItem> items = const <ChatItem>[],
  List<String> promptIds = const <String>[],
}) {
  return ChatTurn(
    turnId: turnId,
    ordinal: ordinal,
    status: status,
    outcome: outcome,
    endReason: endReason,
    error: error,
    retry: retry,
    promptIds: promptIds,
    items: items,
  );
}

UserMessageItem userItem({
  String itemId = 'u1',
  String text = 'Hello from user',
  String status = 'ended',
  String placement = 'opener',
  List<Map<String, dynamic>> attachments = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> skills = const <Map<String, dynamic>>[],
  Map<String, dynamic>? metadata,
  List<String> promptIds = const <String>[],
}) {
  return UserMessageItem(
    itemId: itemId,
    status: status,
    text: text,
    placement: placement,
    attachments: attachments,
    skills: skills,
    metadata: metadata,
    promptIds: promptIds,
  );
}

AssistantMessageItem assistantItem({
  String itemId = 'a1',
  String text = 'Assistant reply',
  String status = 'ended',
}) {
  return AssistantMessageItem(itemId: itemId, status: status, text: text);
}

ReasoningItem reasoningItem({
  String itemId = 'r1',
  String text = 'SECRET_THINKING_CONTENT',
  String status = 'ended',
  int? durationMs = 3200,
}) {
  return ReasoningItem(
    itemId: itemId,
    status: status,
    text: text,
    durationMs: durationMs,
    startedAt: '2026-12-29T10:00:00.000Z',
  );
}

ToolCallItem toolItem({
  String itemId = 't1',
  String name = 'Bash',
  String status = 'running',
  String? stage = 'executing',
  Object? input,
  String inputText = '',
  String output = '',
  String? error,
  Map<String, dynamic>? fields,
  String? interactionId,
}) {
  return ToolCallItem(
    itemId: itemId,
    status: status,
    name: name,
    stage: stage,
    input: input,
    inputText: inputText,
    output: output,
    error: error,
    fields: fields,
    interactionId: interactionId,
    startedAt: '2026-12-29T10:00:00.000Z',
  );
}

SystemItem compactionItem({
  String itemId = 'c1',
  String summary = 'COMPACTION_SUMMARY_SECRET',
}) {
  return SystemItem(
    itemId: itemId,
    status: 'ended',
    kind: 'compaction',
    trigger: 'auto',
    tokensBefore: 180000,
    tokensAfter: 32000,
    compactedCount: 12,
    summary: summary,
  );
}

NotificationItem notificationItem({
  String itemId = 'n1',
  String notificationId = 'notice-n1',
  String title = 'Notification Title',
  String body = 'Notification body',
  String severity = 'info',
}) {
  return NotificationItem(
    itemId: itemId,
    status: 'ended',
    notificationId: notificationId,
    title: title,
    body: body,
    severity: severity,
  );
}

Map<String, dynamic> approvalInteraction({
  String interactionId = 'int-1',
  String toolName = 'Bash',
  String action = '执行命令 echo hi',
  Object? toolInputDisplay,
  String? expiresAt,
  String status = 'pending',
}) {
  return <String, dynamic>{
    'type': 'interaction',
    'interaction_id': interactionId,
    'kind': 'approval',
    'status': status,
    'request': <String, dynamic>{
      'tool_name': toolName,
      'action': action,
      'tool_input_display': ?toolInputDisplay,
      'expires_at': expiresAt ?? '2026-12-29T12:00:00.000Z',
    },
  };
}

Map<String, dynamic> questionInteraction({
  String interactionId = 'int-q1',
  List<Map<String, dynamic>>? questions,
  String status = 'pending',
}) {
  return <String, dynamic>{
    'type': 'interaction',
    'interaction_id': interactionId,
    'kind': 'question',
    'status': status,
    'request': <String, dynamic>{
      'questions':
          questions ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'q1',
              'question': '选择语言',
              'options': <Map<String, dynamic>>[
                <String, dynamic>{'id': 'dart', 'label': 'Dart'},
                <String, dynamic>{'id': 'go', 'label': 'Go'},
              ],
              'allow_other': true,
            },
          ],
    },
  };
}
