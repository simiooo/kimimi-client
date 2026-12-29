import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

const String kIso = '2026-12-29T10:00:00.000Z';

Map<String, dynamic> userMessageJson({
  String itemId = 'item-u1',
  String status = 'ended',
  List<String> promptIds = const <String>['prompt-1'],
  String placement = 'opener',
  String text = 'Hello',
  Map<String, dynamic>? origin,
  List<Map<String, dynamic>> attachments = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> skills = const <Map<String, dynamic>>[],
  Map<String, dynamic>? metadata,
}) {
  return <String, dynamic>{
    'type': 'user_message',
    'item_id': itemId,
    'status': status,
    'created_at': kIso,
    'prompt_ids': promptIds,
    'placement': placement,
    'origin': origin ?? <String, dynamic>{'kind': 'user'},
    'text': text,
    'attachments': attachments,
    'skills': skills,
    'metadata': ?metadata,
  };
}

Map<String, dynamic> assistantMessageJson({
  String itemId = 'item-a1',
  String status = 'running',
  String text = '',
}) {
  return <String, dynamic>{
    'type': 'assistant_message',
    'item_id': itemId,
    'status': status,
    'created_at': kIso,
    'text': text,
  };
}

Map<String, dynamic> reasoningJson({
  String itemId = 'item-r1',
  String status = 'running',
  String text = '',
  int? durationMs,
}) {
  return <String, dynamic>{
    'type': 'reasoning',
    'item_id': itemId,
    'status': status,
    'created_at': kIso,
    'text': text,
    'started_at': kIso,
    'duration_ms': ?durationMs,
  };
}

Map<String, dynamic> toolCallJson({
  String itemId = 'item-t1',
  String status = 'running',
  String name = 'Bash',
  String? stage,
  Object? input,
  String inputText = '',
  Object? display,
  String output = '',
  String? error,
  Map<String, dynamic>? fields,
  String? taskId,
  String? interactionId,
  List<Map<String, dynamic>> agentRefs = const <Map<String, dynamic>>[],
  String startedAt = kIso,
  String? endedAt,
}) {
  return <String, dynamic>{
    'type': 'tool_call',
    'item_id': itemId,
    'status': status,
    'created_at': kIso,
    'name': name,
    'stage': ?stage,
    'input': ?input,
    if (inputText.isNotEmpty) 'input_text': inputText,
    'display': ?display,
    if (output.isNotEmpty) 'output': output,
    'error': ?error,
    'fields': ?fields,
    'task_id': ?taskId,
    'interaction_id': ?interactionId,
    if (agentRefs.isNotEmpty) 'agent_refs': agentRefs,
    'started_at': startedAt,
    'ended_at': ?endedAt,
  };
}

Map<String, dynamic> compactionSystemJson({
  String itemId = 'item-c1',
  String status = 'ended',
  String trigger = 'auto',
  String? instruction,
  int? tokensBefore = 180000,
  int? tokensAfter = 32000,
  int? compactedCount = 12,
  String? summary = 'Summary of earlier conversation',
  Map<String, dynamic>? error,
}) {
  return <String, dynamic>{
    'type': 'system',
    'kind': 'compaction',
    'item_id': itemId,
    'status': status,
    'created_at': kIso,
    'trigger': trigger,
    'instruction': ?instruction,
    'tokens_before': ?tokensBefore,
    'tokens_after': ?tokensAfter,
    'compacted_count': ?compactedCount,
    'summary': ?summary,
    'error': ?error,
  };
}

Map<String, dynamic> turnJson({
  String turnId = 'turn-1',
  int ordinal = 0,
  String kind = 'agent',
  String status = 'ended',
  String? outcome = 'completed',
  String? endReason,
  Map<String, dynamic>? error,
  Map<String, dynamic>? retry,
  int? turnNumber,
  List<String>? promptIds,
  String startedAt = kIso,
  String? endedAt,
  int? durationMs,
  List<Map<String, dynamic>> steps = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> items = const <Map<String, dynamic>>[],
}) {
  return <String, dynamic>{
    'turn_id': turnId,
    'ordinal': ordinal,
    'kind': kind,
    'status': status,
    'outcome': ?outcome,
    'end_reason': ?endReason,
    'error': ?error,
    'retry': ?retry,
    'turn_number': ?turnNumber,
    'prompt_ids': ?promptIds,
    'started_at': startedAt,
    'ended_at': ?endedAt,
    'duration_ms': ?durationMs,
    'steps': steps,
    'items': items,
  };
}

ConversationState stateWithTurns(
  List<Map<String, dynamic>> turns, {
  bool hasMore = false,
}) {
  return ConversationReducer.applyUpstreamFrame(
    const ConversationState(),
    'turns',
    <String, dynamic>{'turns': turns, 'has_more': hasMore},
  );
}
