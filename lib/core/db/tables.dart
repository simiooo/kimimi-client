import 'package:drift/drift.dart';

// ---------------------------------------------------------------------------
// A 类 · 用户资产表（永不自动清除，PLAN §22.7）
//
// 这些表保存用户未发送草稿、待发消息、主机配置与个人偏好。
// 「清理缓存」只允许清除 B 类表，绝不能触碰这里的任何一行。
// ---------------------------------------------------------------------------

/// 远程主机（CLI 实例）配置档案。`host_id` 是客户端生成的持久 UUID，
/// 不随上游重启变化（PLAN §6.4(A)、§15）。
@DataClassName('HostProfileRow')
class HostProfiles extends Table {
  TextColumn get hostId => text()();
  TextColumn get name => text()();

  /// `gateway` 或 `direct`。
  TextColumn get mode => text()();
  TextColumn get lanBaseUrl => text().nullable()();
  TextColumn get publicBaseUrl => text().nullable()();
  TextColumn get activeBaseUrl => text().nullable()();
  TextColumn get gatewayInstanceId => text().nullable()();
  TextColumn get serverId => text().nullable()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId};
}

/// 草稿元数据 + Yjs 状态快照。主键三元组 `(host_id, owner_user_key, scope_key)`
/// 完整编码租户路径（PLAN §6.4(A)(C)、§6.5(G)）。
///
/// `scope_key` 规范格式：
/// - 正式会话主输入框：`s:{session_id}:a:{agent_id}`（主 agent 为 `a:main`）
/// - Side Chat：`s:{session_id}:a:{btwAgentId}`
/// - 新建会话草稿：`n:{workspace_id}:{draft_ulid}`
/// - 预留项目级：`p:{workspace_id}`
///
/// `snapshot_blob` 是整个 `ComposerDoc`（text / attachment_order / attachments /
/// command_state / meta 五个共享类型）的 `Y.encodeStateAsUpdate` 字节。
/// `staged_attachments_json` 仅作列表页查询冗余缓存，真实数据以 Y.Doc 为准。
@DataClassName('ComposerStateRow')
class ComposerStates extends Table {
  TextColumn get hostId => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get scopeKey => text()();

  /// 对应 Gateway CRDT 房间键：`personal:{user_id}:{scope_key}` /
  /// `shared:{scope_key}`。
  TextColumn get roomKey => text().withDefault(const Constant(''))();
  BlobColumn get snapshotBlob => blob()();
  TextColumn get plainTextPreview => text().withDefault(const Constant(''))();
  IntColumn get selectionBase => integer().nullable()();
  IntColumn get selectionExtent => integer().nullable()();
  TextColumn get stagedAttachmentsJson => text().nullable()();
  TextColumn get stagedConfigJson => text().nullable()();

  /// `personal` 或 `shared`。
  TextColumn get mode => text().withDefault(const Constant('personal'))();

  /// 是否有尚未同步/确认到 Gateway 的本地增量 update。
  BoolColumn get pendingRemote =>
      boolean().withDefault(const Constant(false))();

  /// 异地发送绑定正式会话后的归档标记（PLAN §6.4(G)(4)）。
  /// 非空表示该 `n:{workspace_id}:{draft_ulid}` 草稿已被合并到该正式会话，
  /// 不再单独出现在草稿列表，但不物理删除行。
  TextColumn get archivedBoundSessionId => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  IntColumn get localRev => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {hostId, ownerUserKey, scopeKey};
}

/// 本地增量 Yjs update 追加日志（PLAN §6.4(C)）。
///
/// 每次输入产生的增量 update 独立追加一行，恢复时按 `seq` 升序 applyUpdate。
/// compact 时必须在同一事务内先查 `maxSeq`，再以
/// `DELETE ... WHERE ... AND seq <= maxSeq` 删除已并入快照的行，
/// 绝不无条件清空。
@DataClassName('ComposerLocalUpdateRow')
@TableIndex(
  name: 'idx_composer_local_updates_scope_seq',
  columns: {#hostId, #ownerUserKey, #scopeKey, #seq},
)
class ComposerLocalUpdates extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get hostId => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get scopeKey => text()();
  BlobColumn get updateBlob => blob()();
  IntColumn get createdAtMs => integer()();
}

/// 草稿附件的本机私有状态（PLAN §6.5(B)）。
///
/// 与共享 `Y.Doc` 的 `attachments` Map JSON 严格分离：跨设备字段留在 Y.Doc，
/// 本机路径/上传状态/过期时间等设备私有字段只存在这张表，绝不写进共享文档。
/// 路径列存**相对于 ApplicationSupportDirectory 的相对路径**，防 iOS 沙盒
/// UUID 变化导致绝对路径失效。
@DataClassName('DraftAttachmentFileRow')
class DraftAttachmentFiles extends Table {
  TextColumn get hostId => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get scopeKey => text()();
  TextColumn get attId => text()();

  TextColumn get originalLocalPath => text()();
  TextColumn get editedLocalPath => text().nullable()();
  TextColumn get thumbLocalPath => text().nullable()();

  /// `image` / `video` / `file`。
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get customName => text().nullable()();
  TextColumn get mimeType => text()();
  IntColumn get size => integer()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  BoolColumn get exifOriented => boolean().withDefault(const Constant(false))();
  BoolColumn get compressed => boolean().withDefault(const Constant(false))();

  /// 上传幂等键，杀进程重传保持不变。
  TextColumn get clientFileId => text()();

  /// `local_only` / `uploading` / `ready_upstream` / `failed` / `missing_local`。
  TextColumn get uploadState => text()();
  TextColumn get upstreamFileId => text().nullable()();
  IntColumn get expiresAtMs => integer().nullable()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, ownerUserKey, scopeKey, attId};
}

/// 本地发送 outbox（PLAN §22.17(F)）。
///
/// 在线 `consume_room` 与离线 `fixed_payload` 共用同一信封结构；
/// `prompt_id` 在点击发送瞬间生成一次并持久化，永不变。
@DataClassName('LocalOutboxRow')
@TableIndex(
  name: 'idx_local_outbox_host_state_created',
  columns: {#hostId, #deliveryState, #createdAtMs},
)
class LocalOutbox extends Table {
  TextColumn get hostId => text()();
  TextColumn get promptId => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get scopeKey => text()();

  /// `consume_room` 或 `fixed_payload`。
  TextColumn get firstPayloadSource => text()();

  /// 点击发送那一刻从本地 Y.Doc 计算出的固定 `{content, skills, delivery, agent_id}` 快照。
  TextColumn get frozenPayloadJson => text()();

  /// 发送方式偏好：`queue` / `steer`，可空。
  TextColumn get delivery => text().nullable()();

  /// `queued_local` / `sending_to_gateway` / `accepted_by_gateway` /
  /// `submitted` / `failed` / `withdrawn`。
  TextColumn get deliveryState => text()();
  IntColumn get lastErrorCode => integer().nullable()();
  TextColumn get jobId => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, promptId};
}

/// 本机个人偏好 KV（主题、`composer.running_send_mode` 等）。
///
/// 复合主键 `(key, owner_user_key, host_id)`：`host_id` 传空字符串表示
/// 跨主机的全局设置；`owner_user_key` 按用户隔离，避免换账号互相覆盖。
@DataClassName('UserLocalSettingRow')
class UserLocalSettings extends Table {
  TextColumn get key => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get hostId => text().withDefault(const Constant(''))();
  TextColumn get value => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {key, ownerUserKey, hostId};
}

/// 各会话/Agent 的增量同步游标（不透明字符串 + head_marker，PLAN §20）。
@DataClassName('LocalReadCursorRow')
class LocalReadCursors extends Table {
  TextColumn get hostId => text()();
  TextColumn get ownerUserKey => text()();
  TextColumn get sessionId => text()();
  TextColumn get agentId => text()();
  TextColumn get cursor => text()();
  TextColumn get headMarkerJson => text().nullable()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, ownerUserKey, sessionId, agentId};
}

// ---------------------------------------------------------------------------
// B 类 · 可重建缓存表（随时可清，PLAN §22.7）
//
// 这些表只是服务端数据的本地投影缓存，清除后可从 Gateway/上游重新拉取。
// 清理方法只允许删除本区块的表。
// ---------------------------------------------------------------------------

@DataClassName('CachedProjectRow')
class CachedProjects extends Table {
  TextColumn get hostId => text()();
  TextColumn get workspaceId => text()();
  TextColumn get payloadJson => text()();
  IntColumn get listRev => integer().withDefault(const Constant(0))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, workspaceId};
}

@DataClassName('CachedSessionRow')
@TableIndex(
  name: 'idx_cached_sessions_host_workspace',
  columns: {#hostId, #workspaceId},
)
class CachedSessions extends Table {
  TextColumn get hostId => text()();
  TextColumn get sessionId => text()();
  TextColumn get workspaceId => text().nullable()();
  TextColumn get title => text().nullable()();
  TextColumn get payloadJson => text()();
  IntColumn get listRev => integer().withDefault(const Constant(0))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, sessionId};
}

@DataClassName('CachedTurnRow')
class CachedTurns extends Table {
  TextColumn get hostId => text()();
  TextColumn get sessionId => text()();
  TextColumn get agentId => text()();
  TextColumn get turnId => text()();
  IntColumn get ordinal => integer()();
  IntColumn get turnNumber => integer().nullable()();
  TextColumn get payloadJson => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {hostId, sessionId, agentId, turnId};
}
