import 'errors.dart';
import 'transport.dart';

String? asNonEmptyString(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  return null;
}

int? asIntValue(Object? value) {
  if (value is int) return value;
  if (value is num && value == value.truncateToDouble()) return value.toInt();
  return null;
}

Map<String, String>? idempotencyHeaders(String? idempotencyKey) {
  if (idempotencyKey == null || idempotencyKey.isEmpty) return null;
  return <String, String>{'Idempotency-Key': idempotencyKey};
}

Map<String, dynamic> dataMapOf(TransportResponse response) {
  final data = unwrapEnvelope(response);
  return asStringKeyedMap(data) ?? <String, dynamic>{};
}

/// 从上游 `GET /sessions/{sid}/prompts` 的 `data` 中提取 `queued` 项快照。
///
/// 兼容每项以 `prompt_id` 或 `id` 表示主键。
List<Map<String, dynamic>> extractQueuedPromptItems(Object? promptsData) {
  final data = asStringKeyedMap(promptsData);
  if (data == null) return const <Map<String, dynamic>>[];
  return asMapList(data['queued']);
}

List<String> extractQueuedPromptIdsFromItems(
  List<Map<String, dynamic>> queuedItems,
) {
  final ids = <String>[];
  for (final item in queuedItems) {
    final id =
        asNonEmptyString(item['prompt_id']) ?? asNonEmptyString(item['id']);
    if (id != null) ids.add(id);
  }
  return ids;
}

List<String> extractQueuedPromptIds(Object? promptsData) =>
    extractQueuedPromptIdsFromItems(extractQueuedPromptItems(promptsData));

/// 从 Gateway `QueueOrderData.queue`（`AgentQueueSnapshot` 或原始列表）提取队列项。
List<Map<String, dynamic>> extractQueueSnapshotItems(Object? queue) {
  final map = asStringKeyedMap(queue);
  if (map != null) {
    return asMapList(map['inputs']);
  }
  return asMapList(queue);
}

String? extractSessionId(Object? data) {
  final map = asStringKeyedMap(data);
  if (map == null) return null;
  return asNonEmptyString(map['id']) ??
      asNonEmptyString(map['session_id']) ??
      asNonEmptyString(asStringKeyedMap(map['session'])?['id']);
}

List<String> extractRemovedTurnIds(Object? data) {
  final map = asStringKeyedMap(data);
  if (map == null) return const <String>[];
  final raw = map['removed_turn_ids'];
  if (raw is! List) return const <String>[];
  return raw.whereType<String>().toList(growable: false);
}

/// 从源 turn 的首个 `user_message` item 中类型安全提取 `text`。
String? extractFirstUserMessageText(Map<String, dynamic> turn) {
  final items = turn['items'];
  if (items is! List) return null;
  for (final entry in items) {
    final item = asStringKeyedMap(entry);
    if (item == null) continue;
    if (item['type'] != 'user_message') continue;
    final text = item['text'];
    if (text is String) return text;
  }
  return null;
}

bool turnMatchesPromptId(Map<String, dynamic> turn, String promptId) {
  final turnPromptIds = turn['prompt_ids'];
  if (turnPromptIds is List && turnPromptIds.contains(promptId)) return true;
  final items = turn['items'];
  if (items is List) {
    for (final entry in items) {
      final item = asStringKeyedMap(entry);
      if (item == null) continue;
      final itemPromptIds = item['prompt_ids'];
      if (itemPromptIds is List && itemPromptIds.contains(promptId)) {
        return true;
      }
      if (item['prompt_id'] == promptId) return true;
    }
  }
  return false;
}

bool promptItemMatchesId(Map<String, dynamic> item, String promptId) {
  return item['prompt_id'] == promptId || item['id'] == promptId;
}

/// 以最多 [maxConcurrency] 并发按批执行 [action]，并保持结果顺序。
Future<List<R>> mapBounded<T, R>(
  List<T> items,
  int maxConcurrency,
  Future<R> Function(T item) action,
) async {
  if (items.isEmpty) return <R>[];
  final results = <R>[];
  for (var start = 0; start < items.length; start += maxConcurrency) {
    final end = start + maxConcurrency > items.length
        ? items.length
        : start + maxConcurrency;
    final batch = items.sublist(start, end);
    final batchResults = await Future.wait(batch.map(action));
    results.addAll(batchResults);
  }
  return results;
}

/// 通用对账：查 `GET /sessions/{sid}/prompts` 的 active/queued 与最近 turns。
///
/// 找到 active/queued 项时返回该项的 Map 拷贝（保留 `prompt_id` 等原始字段）；
/// 仅在 turns 找到时返回摘要 `{turn_id, turn_number, ordinal, prompt_ids, turn}`；
/// 都不存在返回 null。
Future<Map<String, dynamic>?> reconcilePromptFromRest({
  required TransportSender transport,
  required String apiPrefix,
  required String sessionId,
  required String promptId,
  required String agentId,
}) async {
  final promptsResponse =
      await transport('GET', '$apiPrefix/sessions/$sessionId/prompts');
  final promptsData = dataMapOf(promptsResponse);

  final active = asStringKeyedMap(promptsData['active']);
  if (active != null && promptItemMatchesId(active, promptId)) {
    return Map<String, dynamic>.from(active);
  }
  for (final item in asMapList(promptsData['queued'])) {
    if (promptItemMatchesId(item, promptId)) {
      return Map<String, dynamic>.from(item);
    }
  }

  final turnsResponse = await transport(
    'GET',
    '$apiPrefix/sessions/$sessionId/agents/$agentId/turns',
    queryParameters: const <String, String>{'page_size': '20'},
  );
  final turnsData = dataMapOf(turnsResponse);
  for (final turn in asMapList(turnsData['turns'])) {
    if (!turnMatchesPromptId(turn, promptId)) continue;
    return <String, dynamic>{
      'turn_id': turn['turn_id'],
      'turn_number': turn['turn_number'],
      'ordinal': turn['ordinal'],
      'prompt_ids': turn['prompt_ids'],
      'turn': turn,
    };
  }
  return null;
}
