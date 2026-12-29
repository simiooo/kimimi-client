import 'json_read.dart';

/// 对话 item 的不可变判别联合（对齐上游 `kap/protocol/conversation.ts`
/// `conversationItemSchema` 与桌面端 `core/conversation/types.ts` 的
/// `ConversationItem`）。
///
/// 字段名与上游 JSON 一一对应；所有 [fromJson] 对缺失/类型不符字段做安全解析，
/// 未知 `type` 落到 [UnknownItem] 并完整保留原始 JSON，绝不丢数据。
sealed class ChatItem {
  const ChatItem({
    required this.itemId,
    required this.status,
    this.outcome,
    this.createdAt,
    this.stepIndex,
    this.debug,
    this.raw = const <String, dynamic>{},
  });

  /// 上游字段 `item_id`。
  final String itemId;

  /// 上游字段 `status`：`running` | `ended`。
  final String status;

  /// 上游字段 `outcome`：`completed` | `interrupted` | `failed`。
  final String? outcome;
  final String? createdAt;
  final int? stepIndex;
  final Map<String, dynamic>? debug;

  /// 原始 JSON 快照，用于无损往返与未知字段保留。
  final Map<String, dynamic> raw;

  String get id => itemId;

  /// 上游判别字段 `type`。
  String get type;

  bool get isRunning => status == 'running';
  bool get isEnded => status == 'ended';

  Map<String, dynamic> toJson();

  /// 按上游 `item.delta` 语义向对应字符串缓冲字段追加增量。
  ///
  /// 仅支持 `text` / `input_text` / `output` 且仅作用于该 item 类型真实存在的
  /// 缓冲字段（上游对 `tool_call` 也只流式写 `input_text`/`output`，不会写
  /// 不存在的 `text`）；不支持的组合返回自身，不抛异常。
  ChatItem appendDelta(String field, String delta) => this;

  /// 把上游 `item.updated` 的 `set` 浅合并进本 item 并重新解析模型。
  ///
  /// 先基于 [toJson] 保留原始未知字段，再叠加 `set`；`type` / `item_id`
  /// 保持不变（上游 `set` schema 本就不含这两个字段）。
  ChatItem mergeSet(Map<String, dynamic> set) {
    final merged = Map<String, dynamic>.from(toJson())..addAll(set);
    merged['type'] = type;
    merged['item_id'] = itemId;
    return ChatItem.fromJson(merged);
  }

  /// 按上游判别字段 `type` 分派。
  ///
  /// `system` 项由 `kind` 再细分（`compaction` / `fork_boundary` / 其他保留在
  /// [SystemItem] 中）。未知 `type` 落到 [UnknownItem]。
  static ChatItem fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    switch (readString(raw['type'])) {
      case 'user_message':
        return UserMessageItem.fromJson(raw);
      case 'assistant_message':
        return AssistantMessageItem.fromJson(raw);
      case 'reasoning':
        return ReasoningItem.fromJson(raw);
      case 'tool_call':
        return ToolCallItem.fromJson(raw);
      case 'notification':
        return NotificationItem.fromJson(raw);
      case 'system':
        return SystemItem.fromJson(raw);
      case 'model_context':
        return ModelContextItem.fromJson(raw);
      default:
        return UnknownItem.fromJson(raw);
    }
  }
}

String _readItemId(Map<String, dynamic> json) {
  // 上游 `item_id` 为必填；缺失时兼容 `id` 别名，仍缺失则回落空串，避免
  // 解析崩溃（该 item 仍会进入 turns，但无法被 delta/updated 定位）。
  return readString(json['item_id']) ?? readString(json['id']) ?? '';
}

String _readStatus(Map<String, dynamic> json) {
  return readString(json['status']) ?? 'ended';
}

Map<String, dynamic> _baseJson(
  String type,
  String itemId, {
  required String status,
  String? outcome,
  String? createdAt,
  int? stepIndex,
  Map<String, dynamic>? debug,
}) {
  return <String, dynamic>{
    'type': type,
    'item_id': itemId,
    'status': status,
    'outcome': ?outcome,
    'created_at': ?createdAt,
    'step_index': ?stepIndex,
    'debug': ?debug,
  };
}

/// 上游 `UserMessageItem`（`type: 'user_message'`）。
class UserMessageItem extends ChatItem {
  const UserMessageItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.promptIds = const <String>[],
    this.placement = 'opener',
    this.origin = const <String, dynamic>{},
    this.originKind = 'user',
    this.text = '',
    this.attachments = const <Map<String, dynamic>>[],
    this.skills = const <Map<String, dynamic>>[],
    this.metadata,
  });

  /// 上游字段 `prompt_ids`（Gateway 幂等键，用于吸收乐观气泡）。
  final List<String> promptIds;

  /// `opener`（轮首）| `steer`（插队引导）。
  final String placement;
  final Map<String, dynamic> origin;

  /// 冗余自 `origin.kind`（`user` / `skill` / `plugin_command` / ...）。
  final String originKind;
  final String text;
  final List<Map<String, dynamic>> attachments;
  final List<Map<String, dynamic>> skills;
  final Map<String, dynamic>? metadata;

  /// §18.4：Gateway 恢复反馈注入的 prompt 以 user_message 到达，但不能画成
  /// 普通用户发言气泡，而应渲染为默认折叠的系统运行时提示卡。
  bool get isRecoveryFeedback =>
      readString(metadata?['gateway_event']) == 'recovery_feedback';

  bool get isSteer => placement == 'steer';

  @override
  String get type => 'user_message';

  factory UserMessageItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final origin = readMapOrEmpty(raw['origin']);
    return UserMessageItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      promptIds: readStringList(raw['prompt_ids']),
      placement: readString(raw['placement']) ?? 'opener',
      origin: origin,
      originKind: readString(origin['kind']) ?? 'user',
      text: readString(raw['text']) ?? '',
      attachments: readMapList(raw['attachments']),
      skills: readMapList(raw['skills']),
      metadata: readMap(raw['metadata']),
    );
  }

  UserMessageItem copyWith({
    String? itemId,
    String? status,
    String? outcome,
    String? text,
    Map<String, dynamic>? metadata,
  }) {
    return UserMessageItem(
      itemId: itemId ?? this.itemId,
      status: status ?? this.status,
      outcome: outcome ?? this.outcome,
      createdAt: createdAt,
      stepIndex: stepIndex,
      debug: debug,
      raw: raw,
      promptIds: promptIds,
      placement: placement,
      origin: origin,
      originKind: originKind,
      text: text ?? this.text,
      attachments: attachments,
      skills: skills,
      metadata: metadata ?? this.metadata,
    );
  }

  @override
  ChatItem appendDelta(String field, String delta) {
    if (field != 'text') return this;
    return copyWith(text: text + delta);
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'prompt_ids': promptIds,
      'placement': placement,
      'origin': origin,
      'text': text,
      'attachments': attachments,
      'skills': skills,
      if (metadata != null) 'metadata': metadata,
    };
  }
}

/// 上游 `AssistantMessageItem`（`type: 'assistant_message'`）。
class AssistantMessageItem extends ChatItem {
  const AssistantMessageItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.text = '',
  });

  final String text;

  @override
  String get type => 'assistant_message';

  factory AssistantMessageItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return AssistantMessageItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      text: readString(raw['text']) ?? '',
    );
  }

  AssistantMessageItem copyWith({
    String? status,
    String? outcome,
    String? text,
  }) {
    return AssistantMessageItem(
      itemId: itemId,
      status: status ?? this.status,
      outcome: outcome ?? this.outcome,
      createdAt: createdAt,
      stepIndex: stepIndex,
      debug: debug,
      raw: raw,
      text: text ?? this.text,
    );
  }

  @override
  ChatItem appendDelta(String field, String delta) {
    if (field != 'text') return this;
    return copyWith(text: text + delta);
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'text': text,
    };
  }
}

/// 上游 `ReasoningItem`（`type: 'reasoning'`）。
class ReasoningItem extends ChatItem {
  const ReasoningItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.text = '',
    this.startedAt,
    this.durationMs,
  });

  final String text;
  final String? startedAt;
  final int? durationMs;

  @override
  String get type => 'reasoning';

  factory ReasoningItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return ReasoningItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      text: readString(raw['text']) ?? '',
      startedAt: readString(raw['started_at']),
      durationMs: readInt(raw['duration_ms']),
    );
  }

  ReasoningItem copyWith({String? status, String? text, int? durationMs}) {
    return ReasoningItem(
      itemId: itemId,
      status: status ?? this.status,
      outcome: outcome,
      createdAt: createdAt,
      stepIndex: stepIndex,
      debug: debug,
      raw: raw,
      text: text ?? this.text,
      startedAt: startedAt,
      durationMs: durationMs ?? this.durationMs,
    );
  }

  @override
  ChatItem appendDelta(String field, String delta) {
    if (field != 'text') return this;
    return copyWith(text: text + delta);
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'text': text,
      if (startedAt != null) 'started_at': startedAt,
      if (durationMs != null) 'duration_ms': durationMs,
    };
  }
}

/// 上游 `ToolCallItem`（`type: 'tool_call'`）。
class ToolCallItem extends ChatItem {
  const ToolCallItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.name = '',
    this.stage,
    this.input,
    this.inputText = '',
    this.display,
    this.output = '',
    this.media = const <Map<String, dynamic>>[],
    this.error,
    this.note,
    this.progress,
    this.fields,
    this.taskId,
    this.interactionId,
    this.agentRefs = const <Map<String, dynamic>>[],
    this.startedAt,
    this.endedAt,
  });

  final String name;

  /// `input`（参数流式生成中）| `awaiting_approval` | `executing`。
  final String? stage;
  final Object? input;

  /// 流式参数原文（`item.delta` `field: 'input_text'` 追加）。
  final String inputText;

  /// 结构化展示数据（如 `kind: 'plan_review'`）。
  final Object? display;

  /// 流式结果缓冲（`item.delta` `field: 'output'` 追加）。
  final String output;
  final List<Map<String, dynamic>> media;
  final String? error;
  final String? note;
  final Map<String, dynamic>? progress;
  final Map<String, dynamic>? fields;
  final String? taskId;
  final String? interactionId;
  final List<Map<String, dynamic>> agentRefs;
  final String? startedAt;
  final String? endedAt;

  /// 上游 tool_call 的稳定调用标识即 `item_id`；提供别名便于工具卡/交互联动。
  String get callId => itemId;
  String get toolCallId => itemId;

  bool get isError => error != null && error!.isNotEmpty;
  bool get isAwaitingApproval => stage == 'awaiting_approval';
  bool get isExecuting => stage == 'executing';
  bool get isInputStage => stage == 'input';

  /// 优先取显式 `task_id`，否则从 `fields['task_id']` 兜底提取。
  String? get effectiveTaskId =>
      taskId ?? readString(fields?['task_id']) ?? readString(fields?['taskId']);

  /// 耗时：优先 `fields['duration_ms']`，否则由 `started_at`/`ended_at` 计算。
  int? get durationMs {
    final fromFields = readInt(fields?['duration_ms']);
    if (fromFields != null) return fromFields;
    final start = readTimestampMs(startedAt);
    final end = readTimestampMs(endedAt);
    if (start == null || end == null) return null;
    final diff = end - start;
    return diff >= 0 ? diff : null;
  }

  @override
  String get type => 'tool_call';

  factory ToolCallItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return ToolCallItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      name: readString(raw['name']) ?? '',
      stage: readString(raw['stage']),
      input: readAny(raw['input']),
      inputText: readString(raw['input_text']) ?? '',
      display: readAny(raw['display']),
      output: readString(raw['output']) ?? '',
      media: readMapList(raw['media']),
      error: readString(raw['error']),
      note: readString(raw['note']),
      progress: readMap(raw['progress']),
      fields: readMap(raw['fields']),
      taskId: readString(raw['task_id']),
      interactionId: readString(raw['interaction_id']),
      agentRefs: readMapList(raw['agent_refs']),
      startedAt: readString(raw['started_at']),
      endedAt: readString(raw['ended_at']),
    );
  }

  ToolCallItem copyWith({
    String? status,
    String? outcome,
    String? name,
    String? stage,
    Object? input,
    String? inputText,
    Object? display,
    String? output,
    List<Map<String, dynamic>>? media,
    String? error,
    String? note,
    Map<String, dynamic>? progress,
    Map<String, dynamic>? fields,
    String? taskId,
    String? interactionId,
    List<Map<String, dynamic>>? agentRefs,
    String? startedAt,
    String? endedAt,
  }) {
    return ToolCallItem(
      itemId: itemId,
      status: status ?? this.status,
      outcome: outcome ?? this.outcome,
      createdAt: createdAt,
      stepIndex: stepIndex,
      debug: debug,
      raw: raw,
      name: name ?? this.name,
      stage: stage ?? this.stage,
      input: input ?? this.input,
      inputText: inputText ?? this.inputText,
      display: display ?? this.display,
      output: output ?? this.output,
      media: media ?? this.media,
      error: error ?? this.error,
      note: note ?? this.note,
      progress: progress ?? this.progress,
      fields: fields ?? this.fields,
      taskId: taskId ?? this.taskId,
      interactionId: interactionId ?? this.interactionId,
      agentRefs: agentRefs ?? this.agentRefs,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
    );
  }

  @override
  ChatItem appendDelta(String field, String delta) {
    switch (field) {
      case 'input_text':
        return copyWith(inputText: inputText + delta);
      case 'output':
        return copyWith(output: output + delta);
      default:
        return this;
    }
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'name': name,
      if (stage != null) 'stage': stage,
      if (input != null) 'input': input,
      if (inputText.isNotEmpty) 'input_text': inputText,
      if (display != null) 'display': display,
      if (output.isNotEmpty) 'output': output,
      if (media.isNotEmpty) 'media': media,
      if (error != null) 'error': error,
      if (note != null) 'note': note,
      if (progress != null) 'progress': progress,
      if (fields != null) 'fields': fields,
      if (taskId != null) 'task_id': taskId,
      if (interactionId != null) 'interaction_id': interactionId,
      if (agentRefs.isNotEmpty) 'agent_refs': agentRefs,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
    };
  }
}

/// 上游 `NotificationItem`（`type: 'notification'`）。
class NotificationItem extends ChatItem {
  const NotificationItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.notificationId = '',
    this.title = '',
    this.body = '',
    this.severity = 'info',
    this.notificationType = '',
    this.source = const <String, dynamic>{},
    this.taskId,
    this.agentId,
    this.output,
    this.answer,
  });

  final String notificationId;
  final String title;
  final String body;
  final String severity;
  final String notificationType;
  final Map<String, dynamic> source;
  final String? taskId;
  final String? agentId;
  final Map<String, dynamic>? output;
  final Map<String, dynamic>? answer;

  @override
  String get type => 'notification';

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return NotificationItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      notificationId: readString(raw['notification_id']) ?? '',
      title: readString(raw['title']) ?? '',
      body: readString(raw['body']) ?? '',
      severity: readString(raw['severity']) ?? 'info',
      notificationType: readString(raw['notification_type']) ?? '',
      source: readMapOrEmpty(raw['source']),
      taskId: readString(raw['task_id']),
      agentId: readString(raw['agent_id']),
      output: readMap(raw['output']),
      answer: readMap(raw['answer']),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'notification_id': notificationId,
      'title': title,
      'body': body,
      'severity': severity,
      'notification_type': notificationType,
      'source': source,
      if (taskId != null) 'task_id': taskId,
      if (agentId != null) 'agent_id': agentId,
      if (output != null) 'output': output,
      if (answer != null) 'answer': answer,
    };
  }
}

/// 上游 `SystemItem`（`type: 'system'`），含 `kind: 'compaction'` /
/// `kind: 'fork_boundary'` 以及未来未知 system kind（保留原字段在 `raw`）。
class SystemItem extends ChatItem {
  const SystemItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.kind = '',
    this.trigger,
    this.instruction,
    this.tokensBefore,
    this.tokensAfter,
    this.compactedCount,
    this.summary,
    this.error,
    this.source,
    this.forkedFrom,
  });

  /// 上游 `kind`：`compaction` | `fork_boundary`。
  final String kind;

  /// compaction：`manual` | `auto`。
  final String? trigger;
  final String? instruction;
  final int? tokensBefore;
  final int? tokensAfter;
  final int? compactedCount;
  final String? summary;

  /// compaction 失败时的 `errorInfoSchema`。
  final Map<String, dynamic>? error;

  /// fork_boundary：`btw` | `fork`。
  final String? source;
  final Map<String, dynamic>? forkedFrom;

  bool get isCompaction => kind == 'compaction';
  bool get isForkBoundary => kind == 'fork_boundary';

  @override
  String get type => 'system';

  factory SystemItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final kind = readString(raw['kind']) ?? '';
    // 上游 compaction 字段位于 item 顶层（`type:'system', kind:'compaction',
    // trigger, tokens_before, tokens_after, compacted_count, summary, error`）。
    // 兼容个别网关把 compaction 细节包在 `compaction` 子对象中的写法。
    final nested = readMap(raw['compaction']) ?? const <String, dynamic>{};
    Map<String, dynamic>? pick(String key) =>
        readMap(raw[key]) ?? readMap(nested[key]);
    return SystemItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      kind: kind,
      trigger: readString(raw['trigger']) ?? readString(nested['trigger']),
      instruction:
          readString(raw['instruction']) ?? readString(nested['instruction']),
      tokensBefore:
          readInt(raw['tokens_before']) ?? readInt(nested['tokens_before']),
      tokensAfter:
          readInt(raw['tokens_after']) ?? readInt(nested['tokens_after']),
      compactedCount:
          readInt(raw['compacted_count']) ?? readInt(nested['compacted_count']),
      summary: readString(raw['summary']) ?? readString(nested['summary']),
      error: pick('error'),
      source: readString(raw['source']),
      forkedFrom: pick('forked_from'),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'kind': kind,
      if (trigger != null) 'trigger': trigger,
      if (instruction != null) 'instruction': instruction,
      if (tokensBefore != null) 'tokens_before': tokensBefore,
      if (tokensAfter != null) 'tokens_after': tokensAfter,
      if (compactedCount != null) 'compacted_count': compactedCount,
      if (summary != null) 'summary': summary,
      if (error != null) 'error': error,
      if (source != null) 'source': source,
      if (forkedFrom != null) 'forked_from': forkedFrom,
    };
  }
}

/// 上游 `ModelContextItem`（`type: 'model_context'`）：模型可见上下文项，
/// 不属于可见对话流（投影时跳过）。
class ModelContextItem extends ChatItem {
  const ModelContextItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.source = '',
    this.name,
    this.path,
    this.text = '',
    this.tools = const <Map<String, dynamic>>[],
  });

  /// `reminder` | `skill` | `hook` | `trigger` | `tool_schema`。
  final String source;
  final String? name;
  final String? path;
  final String text;
  final List<Map<String, dynamic>> tools;

  @override
  String get type => 'model_context';

  factory ModelContextItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return ModelContextItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      source: readString(raw['source']) ?? '',
      name: readString(raw['name']),
      path: readString(raw['path']),
      text: readString(raw['text']) ?? '',
      tools: readMapList(raw['tools']),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      ..._baseJson(
        type,
        itemId,
        status: status,
        outcome: outcome,
        createdAt: createdAt,
        stepIndex: stepIndex,
        debug: debug,
      ),
      'source': source,
      if (name != null) 'name': name,
      if (path != null) 'path': path,
      'text': text,
      if (tools.isNotEmpty) 'tools': tools,
    };
  }
}

/// 未识别的 item 类型兜底：完整保留原始 JSON，不丢数据。
class UnknownItem extends ChatItem {
  const UnknownItem({
    required super.itemId,
    required super.status,
    super.outcome,
    super.createdAt,
    super.stepIndex,
    super.debug,
    super.raw = const <String, dynamic>{},
    this.unknownType = 'unknown',
  });

  final String unknownType;

  @override
  String get type => unknownType;

  factory UnknownItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return UnknownItem(
      itemId: _readItemId(raw),
      status: _readStatus(raw),
      outcome: readString(raw['outcome']),
      createdAt: readString(raw['created_at']),
      stepIndex: readInt(raw['step_index']),
      debug: readMap(raw['debug']),
      raw: raw,
      unknownType: readString(raw['type']) ?? 'unknown',
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(raw);
  }
}
