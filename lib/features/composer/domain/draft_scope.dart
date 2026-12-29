import '../../../core/db/daos.dart';

/// 输入框草稿作用域键拼装工具（PLAN §6.4(A)）。
abstract final class DraftScopeKeys {
  /// 正式会话主输入框：`s:{session_id}:a:{agent_id}`。
  static String session(String sessionId, String agentId) {
    final agent = agentId.isEmpty ? 'main' : agentId;
    return 's:$sessionId:a:$agent';
  }

  /// 新建会话草稿：`n:{workspace_id}:{draft_ulid}`。
  static String newDraft(String workspaceId, String draftUlid) {
    return 'n:$workspaceId:$draftUlid';
  }

  /// 个人/共享模式对应的 Gateway 房间键。
  static String roomKey({
    required String mode,
    required String ownerUserKey,
    required String scopeKey,
  }) {
    if (mode == DraftModes.shared) return 'shared:$scopeKey';
    return 'personal:$ownerUserKey:$scopeKey';
  }
}

/// 一个输入框草稿实例的完整租户身份。
///
/// 本地持久化主键三元组为 `(hostId, ownerUserKey, scopeKey)`；同时携带
/// `draftUlid` / `sessionId` / `agentId` / `workspaceId` 供新建会话绑定迁移与
/// 云端房间订阅使用。
class DraftScope {
  const DraftScope({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    this.draftUlid,
    this.sessionId,
    this.agentId = 'main',
    this.workspaceId = '',
    this.mode = DraftModes.personal,
  });

  /// 正式会话输入框作用域。
  factory DraftScope.session({
    required String hostId,
    required String ownerUserKey,
    required String sessionId,
    String agentId = 'main',
    String workspaceId = '',
    String mode = DraftModes.personal,
  }) {
    final agent = agentId.isEmpty ? 'main' : agentId;
    final scopeKey = DraftScopeKeys.session(sessionId, agent);
    return DraftScope(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
      sessionId: sessionId,
      agentId: agent,
      workspaceId: workspaceId,
      mode: mode,
    );
  }

  /// 新建会话草稿作用域（尚未创建 server session）。
  factory DraftScope.newDraft({
    required String hostId,
    required String ownerUserKey,
    required String workspaceId,
    required String draftUlid,
    String agentId = 'main',
    String mode = DraftModes.personal,
  }) {
    final agent = agentId.isEmpty ? 'main' : agentId;
    return DraftScope(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: DraftScopeKeys.newDraft(workspaceId, draftUlid),
      draftUlid: draftUlid,
      sessionId: null,
      agentId: agent,
      workspaceId: workspaceId,
      mode: mode,
    );
  }

  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String? draftUlid;
  final String? sessionId;
  final String agentId;
  final String workspaceId;

  /// `personal` 或 `shared`（见 [DraftModes]）。
  final String mode;

  bool get isNewDraft => scopeKey.startsWith('n:');
  bool get isShared => mode == DraftModes.shared;

  /// 根据当前 owner 与模式计算房间键。
  String get roomKey => DraftScopeKeys.roomKey(
    mode: mode,
    ownerUserKey: ownerUserKey,
    scopeKey: scopeKey,
  );

  /// 租户持久化键（用于 Registry Map 键与比较）。
  String get tenantKey => '$hostId\u0000$ownerUserKey\u0000$scopeKey';

  DraftScope copyWith({
    String? hostId,
    String? ownerUserKey,
    String? scopeKey,
    Object? draftUlid = _unset,
    Object? sessionId = _unset,
    String? agentId,
    String? workspaceId,
    String? mode,
  }) {
    return DraftScope(
      hostId: hostId ?? this.hostId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      scopeKey: scopeKey ?? this.scopeKey,
      draftUlid: identical(draftUlid, _unset)
          ? this.draftUlid
          : draftUlid as String?,
      sessionId: identical(sessionId, _unset)
          ? this.sessionId
          : sessionId as String?,
      agentId: agentId ?? this.agentId,
      workspaceId: workspaceId ?? this.workspaceId,
      mode: mode ?? this.mode,
    );
  }

  /// 切换个人/共享模式（同步更新 roomKey 推导）。
  DraftScope withMode(String newMode) => copyWith(mode: newMode);

  /// 新建草稿绑定到正式会话：保留 `draftUlid` 关联，切换到 `s:...` 作用域键。
  DraftScope withBoundSession(String newSessionId) {
    return DraftScope(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: DraftScopeKeys.session(newSessionId, agentId),
      draftUlid: draftUlid,
      sessionId: newSessionId,
      agentId: agentId,
      workspaceId: workspaceId,
      mode: mode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DraftScope &&
        other.hostId == hostId &&
        other.ownerUserKey == ownerUserKey &&
        other.scopeKey == scopeKey &&
        other.draftUlid == draftUlid &&
        other.sessionId == sessionId &&
        other.agentId == agentId &&
        other.workspaceId == workspaceId &&
        other.mode == mode;
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    ownerUserKey,
    scopeKey,
    draftUlid,
    sessionId,
    agentId,
    workspaceId,
    mode,
  );

  @override
  String toString() =>
      'DraftScope(host: $hostId, owner: $ownerUserKey, scope: $scopeKey, '
      'mode: $mode)';
}

const Object _unset = Object();
