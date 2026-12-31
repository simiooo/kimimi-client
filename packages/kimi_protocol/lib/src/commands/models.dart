const Object _kUnset = Object();

/// 运行中发送消息的投递模式（对齐上游 `RunningSendMode`）。
enum RunningSendMode {
  queue('queue'),
  steer('steer');

  const RunningSendMode(this.wireValue);

  final String wireValue;

  static RunningSendMode? fromWire(Object? value) {
    for (final mode in values) {
      if (mode.wireValue == value) return mode;
    }
    return null;
  }
}

/// Gateway `prompts:commit` 的 payload 来源判别字段（§22.15(A)）。
enum PayloadSource {
  /// 在线默认：Gateway 先合并 `client_yjs_update`，再从草稿房间消费文本/附件/技能。
  consumeRoom('consume_room'),

  /// 离线待发/失败重投：直接投递请求携带的固定 `content`/`skills` 快照。
  fixedPayload('fixed_payload');

  const PayloadSource(this.wireValue);

  final String wireValue;

  static PayloadSource? fromWire(Object? value) {
    for (final source in values) {
      if (source.wireValue == value) return source;
    }
    return null;
  }
}

/// 停止会话的范围（§20.3）。
enum StopScope {
  /// 全部停止：先撤回队列中尚未执行的 prompt，再取消当前活跃轮。
  allPending('all_pending'),

  /// 仅停止当前活跃轮，队列剩余项继续执行。
  active('active');

  const StopScope(this.wireValue);

  final String wireValue;

  static StopScope? fromWire(Object? value) {
    for (final scope in values) {
      if (scope.wireValue == value) return scope;
    }
    return null;
  }
}

/// 分叉模式（§20.4）。
enum ForkMode {
  /// 全量克隆当前进度（不传 turn_index）。
  clone('clone'),

  /// 保留到指定轮结束（含该轮回复）的新会话。
  forkAfter('fork_after'),

  /// 分叉后撤销新会话最后一轮并回填源用户消息原文。
  forkToEdit('fork_to_edit');

  const ForkMode(this.wireValue);

  final String wireValue;

  static ForkMode? fromWire(Object? value) {
    for (final mode in values) {
      if (mode.wireValue == value) return mode;
    }
    return null;
  }
}

/// 发送消息的投递状态（异步 outbox 语义）。
enum PromptDeliveryState {
  submitted('submitted'),
  dispatching('dispatching'),
  failed('failed');

  const PromptDeliveryState(this.wireValue);

  final String wireValue;

  static PromptDeliveryState? fromWire(Object? value) {
    for (final state in values) {
      if (state.wireValue == value) return state;
    }
    return null;
  }
}

/// 发送消息的领域输入。
///
/// [sessionId] 为目标会话；[promptId] 为调用方生成的业务 ULID，重试时永不改变。
/// [payloadSource] 仅在 Gateway 模式生效（`consume_room` 或 `fixed_payload`）；
/// Direct 模式会把它翻译成上游原生 `PUT /prompts/{promptId}`。
class SendPromptInput {
  const SendPromptInput({
    required this.sessionId,
    required this.promptId,
    this.agentId = 'main',
    this.payloadSource = PayloadSource.consumeRoom,
    this.delivery,
    this.content = const <Map<String, dynamic>>[],
    this.skills,
    this.clientYjsUpdateBase64,
    this.metadata,
  });

  final String sessionId;
  final String promptId;
  final String agentId;
  final PayloadSource payloadSource;

  /// null 表示不传，由服务端默认（上游默认 `steer`，本 App 多人默认 `queue` 由上层决定）。
  final RunningSendMode? delivery;

  /// 固定内容块快照；`fixed_payload` 时必填，`consume_room` 时可为空列表。
  final List<Map<String, dynamic>> content;

  /// 技能激活快照；非空时才发送。
  final List<Map<String, dynamic>>? skills;

  /// 本地 Y.Doc 的 Yjs update（base64）；仅 Gateway 路径携带。
  final String? clientYjsUpdateBase64;

  /// 客户端元数据；非空时才发送。
  final Map<String, dynamic>? metadata;

  SendPromptInput copyWith({
    String? sessionId,
    String? promptId,
    String? agentId,
    PayloadSource? payloadSource,
    Object? delivery = _kUnset,
    List<Map<String, dynamic>>? content,
    Object? skills = _kUnset,
    Object? clientYjsUpdateBase64 = _kUnset,
    Object? metadata = _kUnset,
  }) {
    return SendPromptInput(
      sessionId: sessionId ?? this.sessionId,
      promptId: promptId ?? this.promptId,
      agentId: agentId ?? this.agentId,
      payloadSource: payloadSource ?? this.payloadSource,
      delivery: identical(delivery, _kUnset)
          ? this.delivery
          : delivery as RunningSendMode?,
      content: content ?? this.content,
      skills: identical(skills, _kUnset)
          ? this.skills
          : skills as List<Map<String, dynamic>>?,
      clientYjsUpdateBase64: identical(clientYjsUpdateBase64, _kUnset)
          ? this.clientYjsUpdateBase64
          : clientYjsUpdateBase64 as String?,
      metadata: identical(metadata, _kUnset)
          ? this.metadata
          : metadata as Map<String, dynamic>?,
    );
  }

  /// 上游 `promptSubmissionSchema` 合法字段的固定 body 快照。
  ///
  /// 只包含 `content`、可选 `agent_id`（非 `'main'` 时）、`delivery`、`skills`、
  /// `metadata`；绝不含 Gateway 私有字段（`payload_source`、`client_yjs_update` 等）。
  Map<String, dynamic> toFixedBodyJson() {
    return <String, dynamic>{
      'content': content
          .map((block) => Map<String, dynamic>.from(block))
          .toList(growable: false),
      if (agentId.isNotEmpty && agentId != 'main') 'agent_id': agentId,
      if (delivery != null) 'delivery': delivery!.wireValue,
      if (skills != null && skills!.isNotEmpty)
        'skills': skills!
            .map((skill) => Map<String, dynamic>.from(skill))
            .toList(growable: false),
      if (metadata != null && metadata!.isNotEmpty)
        'metadata': Map<String, dynamic>.from(metadata!),
    };
  }
}

/// 发送消息结果。
class SendPromptResult {
  const SendPromptResult({
    required this.promptId,
    required this.state,
    this.acceptedAs,
    this.jobId,
    this.status,
    this.submitted = false,
  });

  final String promptId;
  final PromptDeliveryState state;

  /// `'turn' | 'steer' | 'queue' | null`。
  final String? acceptedAs;
  final String? jobId;
  final String? status;

  /// 按上游 / Gateway ack 如实记录；`submitted:false` 表示 intake 中止或尚未 ack。
  final bool submitted;
}

/// 停止会话输入。
class StopInput {
  const StopInput({
    required this.sessionId,
    required this.scope,
    this.includeBackground = false,
    this.includeGatewayOutbox = false,
  });

  final String sessionId;
  final StopScope scope;
  final bool includeBackground;

  /// 仅 Gateway 模式生效；Direct 模式忽略（裸上游无 Gateway outbox）。
  final bool includeGatewayOutbox;

  StopInput copyWith({
    String? sessionId,
    StopScope? scope,
    bool? includeBackground,
    bool? includeGatewayOutbox,
  }) {
    return StopInput(
      sessionId: sessionId ?? this.sessionId,
      scope: scope ?? this.scope,
      includeBackground: includeBackground ?? this.includeBackground,
      includeGatewayOutbox: includeGatewayOutbox ?? this.includeGatewayOutbox,
    );
  }
}

/// 停止会话结果。
class StopResult {
  const StopResult({
    required this.cancelled,
    this.withdrawnCount = 0,
    this.gatewayOutboxPendingCount = 0,
  });

  final bool cancelled;
  final int withdrawnCount;
  final int gatewayOutboxPendingCount;
}

/// 分叉输入。
class ForkInput {
  ForkInput({
    required this.sessionId,
    required this.mode,
    this.turnId,
    this.title,
    this.idempotencyKey,
  }) {
    if (mode != ForkMode.clone && (turnId == null || turnId!.isEmpty)) {
      throw ArgumentError(
        'turnId is required when mode is ForkMode.${mode.name}',
      );
    }
  }

  final String sessionId;
  final ForkMode mode;

  /// `forkAfter`/`forkToEdit` 必填，对应源会话 turns 的字符串 `turn_id`。
  final String? turnId;
  final String? title;

  /// 调用方传入的幂等键；null 或空字符串时不带 `Idempotency-Key` Header。
  final String? idempotencyKey;
}

/// 分叉结果。
class ForkResult {
  const ForkResult({
    required this.sessionId,
    required this.parentSessionId,
    this.draftSeedText,
    this.trimmed = false,
    this.jobId,
  });

  /// 新会话 id；异步 202 未返回新 session id 时为空字符串（见 [jobId]）。
  final String sessionId;

  /// 源会话 id。
  final String parentSessionId;

  /// `fork_to_edit` 时从源轮首个 `user_message` 提取的原文种子；上层写入本地 `Y.Doc` 草稿。
  final String? draftSeedText;

  /// `fork_to_edit` 中 `:undo` 成功为 true；遇 40911 降级为 false。
  final bool trimmed;
  final String? jobId;
}

/// 手动压缩受理结果。
class CompactAck {
  const CompactAck({required this.acceptedAs, required this.promptId});

  /// `'compact'` 或 `'queue'`。
  final String acceptedAs;
  final String promptId;
}

/// 队列排序输入（§21.1）。
class QueueOrderInput {
  QueueOrderInput({
    required this.sessionId,
    this.agentId = 'main',
    required this.mode,
    this.promptId,
    this.beforePromptId,
    this.orderedPromptIds,
    required this.baseQueueRev,
    this.idempotencyKey,
  }) {
    if (mode != 'relative' && mode != 'reorder') {
      throw ArgumentError.value(
        mode,
        'mode',
        "must be 'relative' or 'reorder'",
      );
    }
    if (mode == 'relative' && (promptId == null || promptId!.isEmpty)) {
      throw ArgumentError.value(
        promptId,
        'promptId',
        'is required when mode is relative',
      );
    }
    if (mode == 'reorder' && orderedPromptIds == null) {
      throw ArgumentError.value(
        orderedPromptIds,
        'orderedPromptIds',
        'is required when mode is reorder',
      );
    }
  }

  final String sessionId;
  final String agentId;

  /// `'relative'` 或 `'reorder'`。
  final String mode;
  final String? promptId;

  /// relative 模式锚点；null 或空字符串表示移到队尾。
  final String? beforePromptId;

  /// reorder 模式完整目标顺序（子集亦可，未列出的当前项保留在队尾）。
  final List<String>? orderedPromptIds;
  final int baseQueueRev;

  /// 调用方传入的幂等键；null 或空字符串时不带 Header。
  final String? idempotencyKey;
}

/// 队列排序结果。
class QueueOrderResult {
  const QueueOrderResult({
    required this.applied,
    this.reason,
    this.queue = const <Map<String, dynamic>>[],
    this.mergedWithConcurrent = false,
    this.movedCount = 0,
    this.skippedPromptIds = const <String>[],
  });

  final bool applied;
  final String? reason;

  /// 最新队列项快照（Gateway `AgentQueueSnapshot.inputs` 或上游 `queued` 列表）。
  final List<Map<String, dynamic>> queue;
  final bool mergedWithConcurrent;
  final int movedCount;
  final List<String> skippedPromptIds;
}

/// 会话 agent 配置补丁（模型/思考/权限/Plan/Swarm）。
class AgentConfigPatch {
  const AgentConfigPatch({
    this.model,
    this.thinking,
    this.permissionMode,
    this.planMode,
    this.swarmMode,
    this.towerMode,
    this.goalControl,
    this.goalObjective,
    this.expectedFieldRev,
  });

  final String? model;
  final String? thinking;

  /// `'manual' | 'yolo' | 'auto'`。
  final String? permissionMode;
  final bool? planMode;
  final bool? swarmMode;
  final bool? towerMode;

  /// `'pause' | 'resume' | 'cancel' | 'edit'`（上游 `goal_control`）。
  final String? goalControl;

  /// 目标文本（上游 `goal_objective`）。
  final String? goalObjective;

  /// 仅 Gateway 的 `POST /sessions/{session_id}/profile` 支持字段级期望版本。
  final Map<String, int>? expectedFieldRev;

  /// 组装上游 / Gateway 共用的 `agent_config` 对象（字段名查上游
  /// `sessionAgentConfigPartialSchema`：`model`/`thinking`/`permission_mode`/
  /// `plan_mode`/`swarm_mode`/`goal_control`/`goal_objective`）。
  Map<String, dynamic> toAgentConfigJson() {
    return <String, dynamic>{
      if (model != null) 'model': model,
      if (thinking != null) 'thinking': thinking,
      if (permissionMode != null) 'permission_mode': permissionMode,
      if (planMode != null) 'plan_mode': planMode,
      if (swarmMode != null) 'swarm_mode': swarmMode,
      if (towerMode != null) 'tower_mode': towerMode,
      if (goalControl != null) 'goal_control': goalControl,
      if (goalObjective != null) 'goal_objective': goalObjective,
    };
  }

  /// Gateway `ProfileUpdateRequest` body：`{agent_config?, expected_field_rev?}`。
  Map<String, dynamic> toGatewayBody() {
    final config = toAgentConfigJson();
    return <String, dynamic>{
      if (config.isNotEmpty) 'agent_config': config,
      if (expectedFieldRev != null && expectedFieldRev!.isNotEmpty)
        'expected_field_rev': Map<String, int>.from(expectedFieldRev!),
    };
  }

  AgentConfigPatch withExpectedFieldRev(Map<String, int>? expected) {
    return AgentConfigPatch(
      model: model,
      thinking: thinking,
      permissionMode: permissionMode,
      planMode: planMode,
      swarmMode: swarmMode,
      towerMode: towerMode,
      goalControl: goalControl,
      goalObjective: goalObjective,
      expectedFieldRev: expected,
    );
  }

  /// 上游 `POST /sessions/{session_id}/profile` body：`{agent_config?}`。
  ///
  /// 上游 `baseUpdateSessionProfileRequestSchema` 不接受 `expected_field_rev`，
  /// 因此此处绝不发送该字段。
  Map<String, dynamic> toUpstreamProfileBody() {
    final config = toAgentConfigJson();
    return <String, dynamic>{
      if (config.isNotEmpty) 'agent_config': config,
    };
  }
}
