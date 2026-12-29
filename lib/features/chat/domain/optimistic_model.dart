import 'json_read.dart';

const Object _unset = Object();

/// 乐观消息投递状态（§20.3(D) 状态机）。
enum OptimisticDeliveryState {
  queuedLocal('queued_local'),
  sendingToGateway('sending_to_gateway'),
  dispatching('dispatching'),
  submitted('submitted'),
  failed('failed'),
  withdrawn('withdrawn'),
  expiredToDraft('expired_to_draft');

  const OptimisticDeliveryState(this.wireValue);

  final String wireValue;

  static OptimisticDeliveryState? fromWire(Object? value) {
    final text = readString(value);
    if (text == null) return null;
    for (final state in values) {
      if (state.wireValue == text) return state;
    }
    return null;
  }
}

/// 客户端 Layer 3 乐观消息模型（不进模型上下文，§20.2 三象限表）。
class OptimisticMessage {
  const OptimisticMessage({
    required this.promptId,
    required this.text,
    required this.createdAtMs,
    this.deliveryState = OptimisticDeliveryState.queuedLocal,
    this.attachmentsPreview = const <Map<String, dynamic>>[],
    this.acceptedAs,
    this.queuePosition,
    this.attempt = 1,
    this.maxAttempts = 1,
    this.errorCode,
    this.errorMessage,
    this.gatewayJobId,
    this.lateDelivered = false,
    this.intentTtlMs = 120000,
    this.reconcileAttempts = 0,
    this.lastReconcileAtMs,
    this.updatedAtMs,
    this.stopped = false,
  });

  /// 幂等键 `prompt_id`（重试永不改变）。
  final String promptId;
  final String text;
  final List<Map<String, dynamic>> attachmentsPreview;
  final int createdAtMs;
  final OptimisticDeliveryState deliveryState;

  /// 上游 `promptSubmitResult.accepted_as`：`turn` | `steer` | `queue`。
  final String? acceptedAs;

  /// `acceptedAs == 'queue'` 时在队列中的 1-based 位置。
  final int? queuePosition;
  final int attempt;
  final int maxAttempts;
  final int? errorCode;
  final String? errorMessage;
  final String? gatewayJobId;

  /// 迟到送达（取消前已送达）：展示「取消前已送达」标签。
  final bool lateDelivered;

  /// 发送意图 TTL（毫秒），供上层决定清理时机。
  final int intentTtlMs;
  final int reconcileAttempts;
  final int? lastReconcileAtMs;

  /// 最近一次状态迁移时间（用于 60s 对账基准）；缺省用 [createdAtMs]。
  final int? updatedAtMs;

  /// 因用户停止而撤回（展示「已停止」而非「已撤回」）。
  final bool stopped;

  /// 终态：不再参与 60s 兜底对账。
  bool get isTerminal =>
      deliveryState == OptimisticDeliveryState.submitted ||
      deliveryState == OptimisticDeliveryState.failed ||
      deliveryState == OptimisticDeliveryState.withdrawn ||
      deliveryState == OptimisticDeliveryState.expiredToDraft;

  OptimisticMessage copyWith({
    String? promptId,
    String? text,
    List<Map<String, dynamic>>? attachmentsPreview,
    int? createdAtMs,
    OptimisticDeliveryState? deliveryState,
    Object? acceptedAs = _unset,
    Object? queuePosition = _unset,
    int? attempt,
    int? maxAttempts,
    Object? errorCode = _unset,
    Object? errorMessage = _unset,
    Object? gatewayJobId = _unset,
    bool? lateDelivered,
    int? intentTtlMs,
    int? reconcileAttempts,
    Object? lastReconcileAtMs = _unset,
    Object? updatedAtMs = _unset,
    bool? stopped,
  }) {
    return OptimisticMessage(
      promptId: promptId ?? this.promptId,
      text: text ?? this.text,
      attachmentsPreview: attachmentsPreview ?? this.attachmentsPreview,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      deliveryState: deliveryState ?? this.deliveryState,
      acceptedAs: identical(acceptedAs, _unset)
          ? this.acceptedAs
          : acceptedAs as String?,
      queuePosition: identical(queuePosition, _unset)
          ? this.queuePosition
          : queuePosition as int?,
      attempt: attempt ?? this.attempt,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      errorCode: identical(errorCode, _unset)
          ? this.errorCode
          : errorCode as int?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      gatewayJobId: identical(gatewayJobId, _unset)
          ? this.gatewayJobId
          : gatewayJobId as String?,
      lateDelivered: lateDelivered ?? this.lateDelivered,
      intentTtlMs: intentTtlMs ?? this.intentTtlMs,
      reconcileAttempts: reconcileAttempts ?? this.reconcileAttempts,
      lastReconcileAtMs: identical(lastReconcileAtMs, _unset)
          ? this.lastReconcileAtMs
          : lastReconcileAtMs as int?,
      updatedAtMs: identical(updatedAtMs, _unset)
          ? this.updatedAtMs
          : updatedAtMs as int?,
      stopped: stopped ?? this.stopped,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'prompt_id': promptId,
      'text': text,
      'attachments_preview': attachmentsPreview,
      'created_at_ms': createdAtMs,
      'delivery_state': deliveryState.wireValue,
      if (acceptedAs != null) 'accepted_as': acceptedAs,
      if (queuePosition != null) 'queue_position': queuePosition,
      'attempt': attempt,
      'max_attempts': maxAttempts,
      if (errorCode != null) 'error_code': errorCode,
      if (errorMessage != null) 'error_message': errorMessage,
      if (gatewayJobId != null) 'gateway_job_id': gatewayJobId,
      'late_delivered': lateDelivered,
      'intent_ttl_ms': intentTtlMs,
      'reconcile_attempts': reconcileAttempts,
      if (lastReconcileAtMs != null) 'last_reconcile_at_ms': lastReconcileAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      'stopped': stopped,
    };
  }
}

/// HTTP/Gateway commit ack 的轻量数据载体（避免领域层依赖命令层 DTO）。
///
/// 对应上游 `promptSubmitResult` / Gateway `prompts:commit` ack：
/// `{prompt_id, accepted_as, status, submitted, aborted, job_id, error?}`。
class PromptCommitAck {
  const PromptCommitAck({
    required this.promptId,
    this.acceptedAs,
    this.jobId,
    this.status,
    this.submitted,
    this.aborted,
    this.errorCode,
    this.errorMessage,
    this.deliveryState,
  });

  final String promptId;

  /// `turn` | `steer` | `queue`。
  final String? acceptedAs;
  final String? jobId;

  /// 上游 `status`：如 `queued` / `dispatching` / `failed` / `submitted`。
  final String? status;

  /// 上游 `submitted`：false 表示 intake 中止未投递。
  final bool? submitted;

  /// 上游 `aborted`：true 表示已中止。
  final bool? aborted;
  final int? errorCode;
  final String? errorMessage;
  final OptimisticDeliveryState? deliveryState;

  factory PromptCommitAck.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final error = readMap(raw['error']);
    return PromptCommitAck(
      promptId:
          readString(raw['prompt_id']) ?? readString(raw['promptId']) ?? '',
      acceptedAs: readString(raw['accepted_as'] ?? raw['acceptedAs']),
      jobId: readString(raw['job_id'] ?? raw['jobId']),
      status: readString(raw['status']),
      submitted: readBool(raw['submitted']),
      aborted: readBool(raw['aborted']),
      errorCode: readInt(raw['error_code']) ?? readInt(error?['code']),
      errorMessage:
          readString(raw['error_message']) ?? readString(error?['message']),
      deliveryState: OptimisticDeliveryState.fromWire(
        raw['delivery_state'] ?? raw['deliveryState'] ?? raw['state'],
      ),
    );
  }
}
