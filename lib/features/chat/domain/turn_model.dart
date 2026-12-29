import 'item_model.dart';
import 'json_read.dart';

const Object _unset = Object();

/// 模型请求自动重试状态（对齐上游 `retryStateSchema`）。
///
/// 上游 `turn.updated.retry` 结构：
/// `{attempt, next_attempt, max_attempts, delay_ms, error:{name, message, status_code?}}`；
/// 同时兼容 `notice` 帧中的扁平重试字段（`retry_at_ms` / `retry_at` / `delay_ms`）。
class RetryInfo {
  const RetryInfo({
    required this.attempt,
    required this.maxAttempts,
    this.nextAttempt,
    this.delayMs,
    this.retryAtMs,
    this.reason,
    this.errorName,
    this.errorMessage,
    this.statusCode,
  });

  final int attempt;
  final int maxAttempts;
  final int? nextAttempt;
  final int? delayMs;

  /// 下一次重试的绝对 Unix 毫秒时间戳（用于 UI 倒计时）。
  final int? retryAtMs;

  /// 清洗前的原始错误摘要（UI 层可再按官方 `retryPresentation` 清洗前缀）。
  final String? reason;
  final String? errorName;
  final String? errorMessage;
  final int? statusCode;

  factory RetryInfo.fromJson(
    Map<String, dynamic> json, {
    String? eventCreatedAt,
  }) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final error = readMap(raw['error']) ?? const <String, dynamic>{};
    final attempt = readInt(raw['attempt']) ?? 1;
    final maxAttempts =
        readInt(raw['max_attempts'] ?? raw['maxAttempts']) ??
        (attempt > 0 ? attempt : 1);
    final nextAttempt = readInt(raw['next_attempt'] ?? raw['nextAttempt']);
    final delayMs = readInt(raw['delay_ms'] ?? raw['delayMs']);
    final explicitRetryAt =
        readInt(raw['retry_at_ms'] ?? raw['retryAtMs']) ??
        readTimestampMs(raw['retry_at'] ?? raw['retryAt']);
    final frameCreatedAtMs = readTimestampMs(eventCreatedAt);
    int? retryAtMs = explicitRetryAt;
    if (retryAtMs == null && delayMs != null && frameCreatedAtMs != null) {
      retryAtMs = frameCreatedAtMs + delayMs;
    }
    final errorName =
        readString(error['name']) ?? readString(raw['error_name']);
    final errorMessage =
        readString(error['message']) ?? readString(raw['error_message']);
    final statusCode =
        readInt(error['status_code']) ?? readInt(raw['status_code']);
    final reason =
        readString(raw['reason']) ??
        errorMessage ??
        errorName ??
        (statusCode != null ? 'HTTP $statusCode' : null) ??
        'Retry scheduled';
    return RetryInfo(
      attempt: attempt,
      maxAttempts: maxAttempts,
      nextAttempt: nextAttempt,
      delayMs: delayMs,
      retryAtMs: retryAtMs,
      reason: reason,
      errorName: errorName,
      errorMessage: errorMessage,
      statusCode: statusCode,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'attempt': attempt,
      'max_attempts': maxAttempts,
      if (nextAttempt != null) 'next_attempt': nextAttempt,
      if (delayMs != null) 'delay_ms': delayMs,
      if (retryAtMs != null) 'retry_at_ms': retryAtMs,
      if (reason != null) 'reason': reason,
      if (errorName != null || errorMessage != null || statusCode != null)
        'error': <String, dynamic>{
          if (errorName != null) 'name': errorName,
          if (errorMessage != null) 'message': errorMessage,
          if (statusCode != null) 'status_code': statusCode,
        },
    };
  }

  RetryInfo copyWith({
    int? attempt,
    int? maxAttempts,
    Object? nextAttempt = _unset,
    Object? delayMs = _unset,
    Object? retryAtMs = _unset,
    Object? reason = _unset,
  }) {
    return RetryInfo(
      attempt: attempt ?? this.attempt,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      nextAttempt: identical(nextAttempt, _unset)
          ? this.nextAttempt
          : nextAttempt as int?,
      delayMs: identical(delayMs, _unset) ? this.delayMs : delayMs as int?,
      retryAtMs: identical(retryAtMs, _unset)
          ? this.retryAtMs
          : retryAtMs as int?,
      reason: identical(reason, _unset) ? this.reason : reason as String?,
      errorName: errorName,
      errorMessage: errorMessage,
      statusCode: statusCode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RetryInfo &&
        other.attempt == attempt &&
        other.maxAttempts == maxAttempts &&
        other.nextAttempt == nextAttempt &&
        other.delayMs == delayMs &&
        other.retryAtMs == retryAtMs &&
        other.reason == reason &&
        other.errorName == errorName &&
        other.errorMessage == errorMessage &&
        other.statusCode == statusCode;
  }

  @override
  int get hashCode => Object.hash(
    attempt,
    maxAttempts,
    nextAttempt,
    delayMs,
    retryAtMs,
    reason,
    errorName,
    errorMessage,
    statusCode,
  );

  @override
  String toString() =>
      'RetryInfo(attempt: $attempt/$maxAttempts, retryAtMs: $retryAtMs, reason: $reason)';
}

/// 对话轮次（对齐上游 `conversationTurnSchema` / 桌面端 `ConversationTurn`）。
class ChatTurn {
  ChatTurn({
    required this.turnId,
    required this.ordinal,
    this.kind = 'agent',
    this.status = 'ended',
    this.outcome,
    this.endReason,
    this.continuation,
    this.error,
    this.retry,
    this.turnNumber,
    List<String> promptIds = const <String>[],
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.usage,
    List<Map<String, dynamic>> steps = const <Map<String, dynamic>>[],
    List<ChatItem> items = const <ChatItem>[],
    this.debug,
  }) : promptIds = List<String>.unmodifiable(promptIds),
       steps = List<Map<String, dynamic>>.unmodifiable(steps),
       items = List<ChatItem>.unmodifiable(items);

  /// 上游 `turn_id`（字符串稳定标识）。
  final String turnId;

  /// 前端连续序号，用于稳定排序。
  final int ordinal;

  /// `agent` | `system`。
  final String kind;

  /// `running` | `ended`。
  final String status;

  /// `completed` | `interrupted` | `failed`。
  final String? outcome;

  /// `user_cancelled` | `aborted` | `max_steps` | `error` | `filtered` | `blocked`。
  final String? endReason;

  /// `turn` | `background` | `none`。
  final String? continuation;

  /// 上游 `errorInfoSchema` 原始 Map。
  final Map<String, dynamic>? error;
  final RetryInfo? retry;

  /// 数值持久层 turn id（上游 `:fork` 的 `turn_index` 实际匹配它，§20.4）。
  final int? turnNumber;

  /// 该轮关联的 prompt id 列表（上游 `prompt_ids` 可选字段）。
  final List<String> promptIds;

  /// ISO-8601 字符串（上游字段 `started_at` / `ended_at`，§20.6 命名约定）。
  final String? startedAt;
  final String? endedAt;
  final int? durationMs;
  final Map<String, dynamic>? usage;

  /// 上游 `steps: StepSummary[]`，保留原始 Map；`turn.updated.step` 按 index upsert。
  final List<Map<String, dynamic>> steps;
  final List<ChatItem> items;
  final Map<String, dynamic>? debug;

  bool get isRunning => status == 'running';
  bool get isEnded => status == 'ended';
  bool get isFailed => outcome == 'failed';
  bool get isInterrupted => outcome == 'interrupted';
  bool get isCompleted => outcome == 'completed';

  /// `turn_id` 缺失时的确定性兜底（优先 `id` 别名，否则 `turn-<ordinal>`）；
  /// 上游要求 `turn_id` 必填，此处只为避免坏帧导致解析崩溃。
  factory ChatTurn.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final ordinal = readInt(raw['ordinal']) ?? 0;
    final turnId =
        readString(raw['turn_id']) ?? readString(raw['id']) ?? 'turn-$ordinal';
    final retryRaw = readMap(raw['retry']);
    final itemsRaw = readList(raw['items']);
    final items = <ChatItem>[];
    final seenItemIds = <String>{};
    for (final entry in itemsRaw) {
      final itemMap = readMap(entry);
      if (itemMap == null) continue;
      final item = ChatItem.fromJson(itemMap);
      if (item.itemId.isNotEmpty && seenItemIds.contains(item.itemId)) {
        final index = items.indexWhere(
          (candidate) => candidate.itemId == item.itemId,
        );
        if (index >= 0) items[index] = item;
        continue;
      }
      if (item.itemId.isNotEmpty) seenItemIds.add(item.itemId);
      items.add(item);
    }
    return ChatTurn(
      turnId: turnId,
      ordinal: ordinal,
      kind: readString(raw['kind']) ?? 'agent',
      status: readString(raw['status']) ?? 'ended',
      outcome: readString(raw['outcome']),
      endReason: readString(raw['end_reason']),
      continuation: readString(raw['continuation']),
      error: readMap(raw['error']),
      retry: retryRaw == null ? null : RetryInfo.fromJson(retryRaw),
      turnNumber: readInt(raw['turn_number']),
      promptIds: readStringList(raw['prompt_ids']),
      startedAt: readString(raw['started_at']),
      endedAt: readString(raw['ended_at']),
      durationMs: readInt(raw['duration_ms']),
      usage: readMap(raw['usage']),
      steps: readMapList(raw['steps']),
      items: List<ChatItem>.unmodifiable(items),
      debug: readMap(raw['debug']),
    );
  }

  /// 合并一个 turn header（`turn.started`/`turn.ended`/`turn` 帧，不含 items）。
  ///
  /// 保留本地已有 items；其余 header 字段整体替换（上游语义：header 替换 client copy）。
  ChatTurn withHeader(ChatTurn header, {List<ChatItem>? preserveItems}) {
    return ChatTurn(
      turnId: turnId,
      ordinal: header.ordinal,
      kind: header.kind,
      status: header.status,
      outcome: header.outcome,
      endReason: header.endReason,
      continuation: header.continuation,
      error: header.error,
      retry: header.retry,
      turnNumber: header.turnNumber,
      promptIds: header.promptIds.isNotEmpty ? header.promptIds : promptIds,
      startedAt: header.startedAt ?? startedAt,
      endedAt: header.endedAt,
      durationMs: header.durationMs,
      usage: header.usage,
      steps: header.steps.isNotEmpty ? header.steps : steps,
      items: List<ChatItem>.unmodifiable(preserveItems ?? items),
      debug: header.debug,
    );
  }

  ChatTurn copyWith({
    String? turnId,
    int? ordinal,
    String? kind,
    String? status,
    Object? outcome = _unset,
    Object? endReason = _unset,
    Object? continuation = _unset,
    Object? error = _unset,
    Object? retry = _unset,
    Object? turnNumber = _unset,
    List<String>? promptIds,
    Object? startedAt = _unset,
    Object? endedAt = _unset,
    Object? durationMs = _unset,
    Object? usage = _unset,
    List<Map<String, dynamic>>? steps,
    List<ChatItem>? items,
    Object? debug = _unset,
  }) {
    return ChatTurn(
      turnId: turnId ?? this.turnId,
      ordinal: ordinal ?? this.ordinal,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      outcome: identical(outcome, _unset) ? this.outcome : outcome as String?,
      endReason: identical(endReason, _unset)
          ? this.endReason
          : endReason as String?,
      continuation: identical(continuation, _unset)
          ? this.continuation
          : continuation as String?,
      error: identical(error, _unset)
          ? this.error
          : error as Map<String, dynamic>?,
      retry: identical(retry, _unset) ? this.retry : retry as RetryInfo?,
      turnNumber: identical(turnNumber, _unset)
          ? this.turnNumber
          : turnNumber as int?,
      promptIds: promptIds ?? this.promptIds,
      startedAt: identical(startedAt, _unset)
          ? this.startedAt
          : startedAt as String?,
      endedAt: identical(endedAt, _unset) ? this.endedAt : endedAt as String?,
      durationMs: identical(durationMs, _unset)
          ? this.durationMs
          : durationMs as int?,
      usage: identical(usage, _unset)
          ? this.usage
          : usage as Map<String, dynamic>?,
      steps: steps ?? this.steps,
      items: items ?? this.items,
      debug: identical(debug, _unset)
          ? this.debug
          : debug as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'turn_id': turnId,
      'ordinal': ordinal,
      'kind': kind,
      'status': status,
      if (outcome != null) 'outcome': outcome,
      if (endReason != null) 'end_reason': endReason,
      if (continuation != null) 'continuation': continuation,
      if (error != null) 'error': error,
      if (retry != null) 'retry': retry!.toJson(),
      if (turnNumber != null) 'turn_number': turnNumber,
      if (promptIds.isNotEmpty) 'prompt_ids': promptIds,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (usage != null) 'usage': usage,
      'steps': steps,
      'items': items.map((item) => item.toJson()).toList(growable: false),
      if (debug != null) 'debug': debug,
    };
  }
}
