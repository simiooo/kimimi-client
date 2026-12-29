/// 会话级事件基类（由 SyncEngine 的 `sessionEvents` 广播）。
sealed class SessionEvent {
  const SessionEvent({
    required this.hostId,
    required this.sessionId,
    required this.agentId,
  });

  final String hostId;
  final String sessionId;
  final String agentId;
}

/// 实时增量事件（来自 `ev` 帧或 `sync.catchup` 中的事件）。
///
/// [payload] 为原始上游帧 Map（含 `type` 字段，可供
/// `ConversationReducer.applyUpstreamFrame` 直接消费）。
class SessionStreamEvent extends SessionEvent {
  const SessionStreamEvent({
    required super.hostId,
    required super.sessionId,
    required super.agentId,
    required this.payload,
    this.channelSeq,
    this.cursor,
  });

  final Map<String, dynamic> payload;
  final int? channelSeq;
  final String? cursor;

  String? get frameType {
    final raw = payload['type'];
    return raw is String ? raw : null;
  }

  @override
  String toString() {
    return 'SessionStreamEvent($sessionId/$agentId seq=$channelSeq '
        'type=${payload['type']})';
  }
}

/// 快照事件（`sync.snapshot` 原子替换会话流基线）。
class SessionSnapshotEvent extends SessionEvent {
  const SessionSnapshotEvent({
    required super.hostId,
    required super.sessionId,
    required super.agentId,
    required this.epoch,
    required this.baseSeq,
    required this.cursor,
    required this.headMarker,
    required this.turns,
    required this.hasMore,
    required this.states,
  });

  final String epoch;
  final int baseSeq;
  final String cursor;
  final Map<String, dynamic> headMarker;
  final List<Map<String, dynamic>> turns;
  final bool hasMore;
  final Map<String, dynamic> states;

  @override
  String toString() {
    return 'SessionSnapshotEvent($sessionId/$agentId epoch=$epoch '
        'baseSeq=$baseSeq turns=${turns.length})';
  }
}

enum SyncRecoveryKind {
  resetRequired,
  resyncRequired,
  gapDetected,
  digestReset,
}

/// 游标重置 / 缺口恢复 / 全量刷新通知。
class SyncRecoveryNotice {
  const SyncRecoveryNotice({
    required this.sessionId,
    required this.agentId,
    required this.kind,
    this.reason,
  });

  final String sessionId;
  final String agentId;
  final SyncRecoveryKind kind;
  final String? reason;

  @override
  String toString() {
    return 'SyncRecoveryNotice($sessionId/$agentId ${kind.name}: $reason)';
  }
}

/// Gateway 推送的类型安全事件（`gatewayEvents` Stream）。
sealed class GatewayEvent {
  const GatewayEvent();
}

class SessionSummaryUpdatedEvent extends GatewayEvent {
  const SessionSummaryUpdatedEvent({
    required this.sessionId,
    required this.summary,
  });

  final String sessionId;
  final Map<String, dynamic> summary;
}

class ReadStateEvent extends GatewayEvent {
  const ReadStateEvent({
    required this.sessionId,
    this.lastReadAtMs,
    this.unread,
  });

  final String sessionId;
  final int? lastReadAtMs;
  final bool? unread;
}

enum AccessRevokedScope { gateway, project, session }

class AccessRevokedEvent extends GatewayEvent {
  const AccessRevokedEvent({
    required this.scope,
    this.workspaceId,
    this.sessionId,
    this.reason,
  });

  final AccessRevokedScope scope;
  final String? workspaceId;
  final String? sessionId;
  final String? reason;
}

class PromptDeliveryEvent extends GatewayEvent {
  const PromptDeliveryEvent({
    required this.promptId,
    required this.state,
    this.sessionId,
    this.agentId,
    this.acceptedAs,
    this.deliveryState,
    this.errorCode,
    this.errorMessage,
    this.retryable,
  });

  final String promptId;
  final String state;
  final String? sessionId;
  final String? agentId;
  final String? acceptedAs;
  final String? deliveryState;
  final int? errorCode;
  final String? errorMessage;
  final bool? retryable;
}

class InteractionDecidedEvent extends GatewayEvent {
  const InteractionDecidedEvent({
    required this.sessionId,
    required this.interactionId,
    required this.outcome,
    this.decidedBy,
    this.decidedAtMs,
  });

  final String sessionId;
  final String interactionId;
  final String outcome;
  final String? decidedBy;
  final int? decidedAtMs;
}

class DraftBoundEvent extends GatewayEvent {
  const DraftBoundEvent({required this.draftUlid, required this.sessionId});

  final String draftUlid;
  final String sessionId;
}

class DraftExpiredRestoredEvent extends GatewayEvent {
  const DraftExpiredRestoredEvent({
    required this.promptId,
    required this.sessionId,
    this.agentId,
    this.userId,
    this.reason,
    this.contentPreview,
    this.restoredAtMs,
  });

  final String promptId;
  final String sessionId;
  final String? agentId;
  final String? userId;
  final String? reason;
  final String? contentPreview;
  final int? restoredAtMs;
}

class StopCompletedEvent extends GatewayEvent {
  const StopCompletedEvent({
    required this.sessionId,
    required this.scope,
    this.withdrawnCount,
    this.withdrawnPromptIds = const <String>[],
    this.gatewayOutboxPendingCount,
  });

  final String sessionId;
  final String scope;
  final int? withdrawnCount;
  final List<String> withdrawnPromptIds;
  final int? gatewayOutboxPendingCount;
}

class SideChatAddedEvent extends GatewayEvent {
  const SideChatAddedEvent({
    required this.sessionId,
    required this.agentId,
    this.createdBy,
    this.title,
    this.createdAtMs,
  });

  final String sessionId;
  final String agentId;
  final String? createdBy;
  final String? title;
  final int? createdAtMs;
}

class QueueStaleFlag {
  const QueueStaleFlag({
    required this.promptId,
    required this.stale,
    this.waitedMs,
  });

  final String promptId;
  final bool stale;
  final int? waitedMs;
}

class QueueStaleFlagsEvent extends GatewayEvent {
  const QueueStaleFlagsEvent({
    required this.sessionId,
    required this.items,
    this.agentId,
  });

  final String sessionId;
  final String? agentId;
  final List<QueueStaleFlag> items;
}

class JobUpdatedEvent extends GatewayEvent {
  const JobUpdatedEvent({
    required this.jobId,
    required this.kind,
    required this.state,
    this.sessionId,
    this.progress,
    this.createdAt,
    this.updatedAt,
    this.error,
    this.result,
  });

  final String jobId;
  final String kind;
  final String state;
  final String? sessionId;
  final Map<String, dynamic>? progress;
  final String? createdAt;
  final String? updatedAt;
  final Map<String, dynamic>? error;
  final Map<String, dynamic>? result;
}

class GatewayNoticeEvent extends GatewayEvent {
  const GatewayNoticeEvent({
    required this.message,
    this.code,
    this.severity,
    this.action,
    this.upstreamStatus,
    this.atMs,
  });

  final String message;
  final int? code;
  final String? severity;
  final String? action;
  final String? upstreamStatus;
  final int? atMs;
}
