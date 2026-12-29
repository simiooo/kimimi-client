import 'dart:async';

import 'package:drift/drift.dart';

import 'database.dart';

/// `host_profiles.mode` 取值。
abstract final class HostModes {
  static const String gateway = 'gateway';
  static const String direct = 'direct';
}

/// `composer_states.mode` 取值。
abstract final class DraftModes {
  static const String personal = 'personal';
  static const String shared = 'shared';
}

/// `draft_attachment_files.upload_state` 取值（PLAN §6.5(B)）。
abstract final class AttachmentUploadStates {
  static const String localOnly = 'local_only';
  static const String uploading = 'uploading';
  static const String readyUpstream = 'ready_upstream';
  static const String failed = 'failed';
  static const String missingLocal = 'missing_local';
}

/// `local_outbox.delivery_state` 取值（PLAN §22.17(F)）。
abstract final class OutboxDeliveryStates {
  static const String queuedLocal = 'queued_local';
  static const String sendingToGateway = 'sending_to_gateway';
  static const String acceptedByGateway = 'accepted_by_gateway';
  static const String submitted = 'submitted';
  static const String failed = 'failed';
  static const String withdrawn = 'withdrawn';

  /// 尚未进入终态、仍需要重启恢复/对账的状态。
  static const List<String> nonTerminal = [
    queuedLocal,
    sendingToGateway,
    acceptedByGateway,
  ];

  /// 重启恢复时需要用 `fixed_payload` 重投的状态（结果未知）。
  static const List<String> recovery = [queuedLocal, sendingToGateway];
}

/// `local_outbox.first_payload_source` 取值。
abstract final class OutboxPayloadSources {
  static const String consumeRoom = 'consume_room';
  static const String fixedPayload = 'fixed_payload';
}

/// 一条按 `seq` 升序的本地 Yjs 增量日志。
class LocalUpdateEntry {
  const LocalUpdateEntry({
    required this.seq,
    required this.updateBlob,
    required this.createdAtMs,
  });

  final int seq;
  final Uint8List updateBlob;
  final int createdAtMs;
}

/// 草稿箱列表使用的草稿元数据视图（不含大字段 `snapshot_blob`）。
class StoredDraftMeta {
  const StoredDraftMeta({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.roomKey,
    required this.plainTextPreview,
    required this.selectionBase,
    required this.selectionExtent,
    required this.stagedAttachmentsJson,
    required this.stagedConfigJson,
    required this.mode,
    required this.pendingRemote,
    required this.archivedBoundSessionId,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.localRev,
  });

  factory StoredDraftMeta.fromRow(ComposerStateRow row) {
    return StoredDraftMeta(
      hostId: row.hostId,
      ownerUserKey: row.ownerUserKey,
      scopeKey: row.scopeKey,
      roomKey: row.roomKey,
      plainTextPreview: row.plainTextPreview,
      selectionBase: row.selectionBase,
      selectionExtent: row.selectionExtent,
      stagedAttachmentsJson: row.stagedAttachmentsJson,
      stagedConfigJson: row.stagedConfigJson,
      mode: row.mode,
      pendingRemote: row.pendingRemote,
      archivedBoundSessionId: row.archivedBoundSessionId,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
      localRev: row.localRev,
    );
  }

  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String roomKey;
  final String plainTextPreview;
  final int? selectionBase;
  final int? selectionExtent;
  final String? stagedAttachmentsJson;
  final String? stagedConfigJson;
  final String mode;
  final bool pendingRemote;
  final String? archivedBoundSessionId;
  final int createdAtMs;
  final int updatedAtMs;
  final int localRev;
}

/// 草稿（`composer_states` + `composer_local_updates`）持久化仓库。
class DraftRepository {
  DraftRepository(this._db);

  final AppDatabase _db;

  /// 查询草稿元数据行（含 `snapshot_blob`，供冷启动恢复使用）。
  Future<ComposerStateRow?> getDraftState({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
  }) {
    return (_db.select(_db.composerStates)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.scopeKey.equals(scopeKey),
        ))
        .getSingleOrNull();
  }

  /// 写入/更新草稿元数据与预览。`snapshotBlob` 为 null 时保留已有快照；
  /// 其余可空参数为 null 时保留已有值（需清空 `stagedAttachmentsJson` 可传 `'[]'`）。
  /// 此方法不会触碰 `composer_local_updates`。
  Future<void> saveDraftSnapshot({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String roomKey,
    required String plainTextPreview,
    required int nowMs,
    Uint8List? snapshotBlob,
    int? selectionBase,
    int? selectionExtent,
    String? stagedAttachmentsJson,
    String? stagedConfigJson,
    String? mode,
    bool? pendingRemote,
    String? archivedBoundSessionId,
  }) async {
    await _db.transaction(() async {
      final existing = await getDraftState(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        scopeKey: scopeKey,
      );
      await _db
          .into(_db.composerStates)
          .insertOnConflictUpdate(
            ComposerStatesCompanion(
              hostId: Value(hostId),
              ownerUserKey: Value(ownerUserKey),
              scopeKey: Value(scopeKey),
              roomKey: Value(roomKey),
              snapshotBlob: Value(
                snapshotBlob ?? existing?.snapshotBlob ?? Uint8List(0),
              ),
              plainTextPreview: Value(plainTextPreview),
              selectionBase: Value(selectionBase ?? existing?.selectionBase),
              selectionExtent: Value(
                selectionExtent ?? existing?.selectionExtent,
              ),
              stagedAttachmentsJson: Value(
                stagedAttachmentsJson ?? existing?.stagedAttachmentsJson,
              ),
              stagedConfigJson: Value(
                stagedConfigJson ?? existing?.stagedConfigJson,
              ),
              mode: Value(mode ?? existing?.mode ?? DraftModes.personal),
              pendingRemote: Value(
                pendingRemote ?? existing?.pendingRemote ?? false,
              ),
              archivedBoundSessionId: Value(
                archivedBoundSessionId ?? existing?.archivedBoundSessionId,
              ),
              createdAtMs: Value(existing?.createdAtMs ?? nowMs),
              updatedAtMs: Value(nowMs),
              localRev: Value((existing?.localRev ?? 0) + 1),
            ),
          );
    });
  }

  /// 在单个事务内把一批 Yjs 增量 update 逐行追加到 `composer_local_updates`，
  /// 返回本次写入的最大 `seq`（空列表返回 0）。
  ///
  /// 绝不在这里全量覆盖 `snapshot_blob`；只更新 `composer_states` 的
  /// `updated_at_ms` / `local_rev` / `pending_remote`（若元数据行已存在）。
  Future<int> appendLocalUpdates({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required List<List<int>> updates,
    required int nowMs,
  }) async {
    if (updates.isEmpty) return 0;
    return _db.transaction(() async {
      var maxSeq = 0;
      for (final bytes in updates) {
        final seq = await _db
            .into(_db.composerLocalUpdates)
            .insert(
              ComposerLocalUpdatesCompanion.insert(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                updateBlob: Uint8List.fromList(bytes),
                createdAtMs: nowMs,
              ),
            );
        if (seq > maxSeq) maxSeq = seq;
      }
      await _db.customUpdate(
        'UPDATE composer_states '
        'SET updated_at_ms = ?, pending_remote = 1, local_rev = local_rev + 1 '
        'WHERE host_id = ? AND owner_user_key = ? AND scope_key = ?',
        variables: [
          Variable.withInt(nowMs),
          Variable.withString(hostId),
          Variable.withString(ownerUserKey),
          Variable.withString(scopeKey),
        ],
        updates: {_db.composerStates},
      );
      return maxSeq;
    });
  }

  /// 按 `seq` 升序读取某草稿的全部未压缩增量日志。
  Future<List<LocalUpdateEntry>> loadLocalUpdates({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
  }) async {
    final rows =
        await (_db.select(_db.composerLocalUpdates)
              ..where(
                (t) =>
                    t.hostId.equals(hostId) &
                    t.ownerUserKey.equals(ownerUserKey) &
                    t.scopeKey.equals(scopeKey),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    return [
      for (final row in rows)
        LocalUpdateEntry(
          seq: row.seq,
          updateBlob: row.updateBlob,
          createdAtMs: row.createdAtMs,
        ),
    ];
  }

  /// 安全 compact（PLAN §6.4(C) 水位保护铁律）。
  ///
  /// 在同一个 drift 写事务内：
  /// 1. 先查出当前该草稿的 `maxSeq`（同时取出元数据行所需字段）；
  /// 2. 调用 [exportSnapshot] 取调用方已导出的快照字节（与当前 DB 日志同步）；
  /// 3. upsert `composer_states.snapshot_blob` / 预览，并执行
  ///    `DELETE ... WHERE host_id=? AND owner_user_key=? AND scope_key=? AND seq <= maxSeq`。
  ///
  /// 任何在本次事务提交后追加的 update（`seq > maxSeq`）都会保留在日志表中。
  /// 返回 `maxSeq`（没有增量时为 0）。
  Future<int> compactDraftWithSnapshot({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required FutureOr<Uint8List> Function() exportSnapshot,
    required String plainTextPreview,
    required int nowMs,
    String? roomKey,
    int? selectionBase,
    int? selectionExtent,
    String? stagedAttachmentsJson,
    String? stagedConfigJson,
    String? mode,
    bool? pendingRemote,
    String? archivedBoundSessionId,
  }) {
    return _db.transaction(() async {
      final maxSeqRow =
          await (_db.selectOnly(_db.composerLocalUpdates)
                ..addColumns([_db.composerLocalUpdates.seq.max()])
                ..where(
                  _db.composerLocalUpdates.hostId.equals(hostId) &
                      _db.composerLocalUpdates.ownerUserKey.equals(
                        ownerUserKey,
                      ) &
                      _db.composerLocalUpdates.scopeKey.equals(scopeKey),
                ))
              .getSingle();
      final maxSeq = maxSeqRow.read(_db.composerLocalUpdates.seq.max()) ?? 0;

      final existing = await getDraftState(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        scopeKey: scopeKey,
      );

      final snapshot = await exportSnapshot();

      await _db
          .into(_db.composerStates)
          .insertOnConflictUpdate(
            ComposerStatesCompanion(
              hostId: Value(hostId),
              ownerUserKey: Value(ownerUserKey),
              scopeKey: Value(scopeKey),
              roomKey: Value(roomKey ?? existing?.roomKey ?? ''),
              snapshotBlob: Value(snapshot),
              plainTextPreview: Value(plainTextPreview),
              selectionBase: Value(selectionBase ?? existing?.selectionBase),
              selectionExtent: Value(
                selectionExtent ?? existing?.selectionExtent,
              ),
              stagedAttachmentsJson: Value(
                stagedAttachmentsJson ?? existing?.stagedAttachmentsJson,
              ),
              stagedConfigJson: Value(
                stagedConfigJson ?? existing?.stagedConfigJson,
              ),
              mode: Value(mode ?? existing?.mode ?? DraftModes.personal),
              pendingRemote: Value(
                pendingRemote ?? existing?.pendingRemote ?? false,
              ),
              archivedBoundSessionId: Value(
                archivedBoundSessionId ?? existing?.archivedBoundSessionId,
              ),
              createdAtMs: Value(existing?.createdAtMs ?? nowMs),
              updatedAtMs: Value(nowMs),
              localRev: Value((existing?.localRev ?? 0) + 1),
            ),
          );

      if (maxSeq > 0) {
        await (_db.delete(_db.composerLocalUpdates)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.scopeKey.equals(scopeKey) &
                  t.seq.isSmallerOrEqualValue(maxSeq),
            ))
            .go();
      }
      return maxSeq;
    });
  }

  /// 草稿箱列表：列出某用户（某主机下）的草稿元数据，按最近编辑时间倒序。
  /// 默认排除已归档绑定正式会话的 `n:...` 草稿行（PLAN §6.4(G)(4)）。
  Future<List<StoredDraftMeta>> listDraftsForUser({
    required String hostId,
    required String ownerUserKey,
    bool includeArchived = false,
  }) async {
    final query = _db.select(_db.composerStates)
      ..where(
        (t) => t.hostId.equals(hostId) & t.ownerUserKey.equals(ownerUserKey),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAtMs)]);
    if (!includeArchived) {
      query.where((t) => t.archivedBoundSessionId.isNull());
    }
    final rows = await query.get();
    return [for (final row in rows) StoredDraftMeta.fromRow(row)];
  }

  /// 标记某新建会话草稿已在异地发送并绑定到正式会话：
  /// 只写 `archived_bound_session_id` 与更新时间，不物理删除行。
  Future<void> markDraftBound({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String sessionId,
    required int nowMs,
  }) async {
    await _db.transaction(() async {
      await _db.customUpdate(
        'UPDATE composer_states '
        'SET archived_bound_session_id = ?, updated_at_ms = ?, '
        'local_rev = local_rev + 1 '
        'WHERE host_id = ? AND owner_user_key = ? AND scope_key = ?',
        variables: [
          Variable.withString(sessionId),
          Variable.withInt(nowMs),
          Variable.withString(hostId),
          Variable.withString(ownerUserKey),
          Variable.withString(scopeKey),
        ],
        updates: {_db.composerStates},
      );
    });
  }

  /// 删除某条草稿（草稿箱左滑删除/发送后清理），同时删除其增量日志与
  /// 本地附件私有状态。属于用户显式操作，非自动清理。
  Future<void> deleteDraft({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    bool deleteAttachments = true,
  }) async {
    await _db.transaction(() async {
      await (_db.delete(_db.composerLocalUpdates)..where(
            (t) =>
                t.hostId.equals(hostId) &
                t.ownerUserKey.equals(ownerUserKey) &
                t.scopeKey.equals(scopeKey),
          ))
          .go();
      if (deleteAttachments) {
        await (_db.delete(_db.draftAttachmentFiles)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.scopeKey.equals(scopeKey),
            ))
            .go();
      }
      await (_db.delete(_db.composerStates)..where(
            (t) =>
                t.hostId.equals(hostId) &
                t.ownerUserKey.equals(ownerUserKey) &
                t.scopeKey.equals(scopeKey),
          ))
          .go();
    });
  }
}

/// 草稿附件本机私有状态仓库（`draft_attachment_files`）。
class DraftAttachmentRepository {
  DraftAttachmentRepository(this._db);

  final AppDatabase _db;

  Future<void> upsertAttachment(DraftAttachmentFilesCompanion row) async {
    await _db.into(_db.draftAttachmentFiles).insertOnConflictUpdate(row);
  }

  Future<void> upsertAttachments(
    List<DraftAttachmentFilesCompanion> rows,
  ) async {
    if (rows.isEmpty) return;
    await _db.transaction(() async {
      for (final row in rows) {
        await _db.into(_db.draftAttachmentFiles).insertOnConflictUpdate(row);
      }
    });
  }

  Future<DraftAttachmentFileRow?> getAttachment({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
  }) {
    return (_db.select(_db.draftAttachmentFiles)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.scopeKey.equals(scopeKey) &
              t.attId.equals(attId),
        ))
        .getSingleOrNull();
  }

  /// 批量读取某草稿下全部附件私有状态，返回 `attId -> row` Map，
  /// 便于按 Y.Doc 的 `attachment_order` 顺序组装横滑条。
  Future<Map<String, DraftAttachmentFileRow>> listForScope({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
  }) async {
    final rows =
        await (_db.select(_db.draftAttachmentFiles)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.scopeKey.equals(scopeKey),
            ))
            .get();
    return {for (final row in rows) row.attId: row};
  }

  /// 只读取指定 `attId` 集合的附件私有状态（按需批量 JOIN）。
  Future<Map<String, DraftAttachmentFileRow>> listByAttIds({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required Iterable<String> attIds,
  }) async {
    final ids = attIds.toSet().toList();
    if (ids.isEmpty) return const {};
    final rows =
        await (_db.select(_db.draftAttachmentFiles)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.scopeKey.equals(scopeKey) &
                  t.attId.isIn(ids),
            ))
            .get();
    return {for (final row in rows) row.attId: row};
  }

  Future<void> deleteAttachment({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
  }) async {
    await (_db.delete(_db.draftAttachmentFiles)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.scopeKey.equals(scopeKey) &
              t.attId.equals(attId),
        ))
        .go();
  }

  Future<int> deleteForScope({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
  }) {
    return (_db.delete(_db.draftAttachmentFiles)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.scopeKey.equals(scopeKey),
        ))
        .go();
  }
}

/// 本地发送 outbox 仓库（`local_outbox`，PLAN §22.17(F)）。
class LocalOutboxRepository {
  LocalOutboxRepository(this._db);

  final AppDatabase _db;

  /// 写入一条本地发送记录。同 `(host_id, prompt_id)` 已存在时幂等忽略
  /// （`INSERT OR IGNORE`），返回是否真正插入了新行。
  Future<bool> enqueue({
    required String hostId,
    required String promptId,
    required String ownerUserKey,
    required String scopeKey,
    required String firstPayloadSource,
    required String frozenPayloadJson,
    required int nowMs,
    String? delivery,
    String deliveryState = OutboxDeliveryStates.queuedLocal,
    String? jobId,
    int? lastErrorCode,
  }) {
    return _db.transaction(() async {
      await _db
          .into(_db.localOutbox)
          .insert(
            LocalOutboxCompanion.insert(
              hostId: hostId,
              promptId: promptId,
              ownerUserKey: ownerUserKey,
              scopeKey: scopeKey,
              firstPayloadSource: firstPayloadSource,
              frozenPayloadJson: frozenPayloadJson,
              delivery: Value(delivery),
              deliveryState: deliveryState,
              lastErrorCode: Value(lastErrorCode),
              jobId: Value(jobId),
              createdAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
            mode: InsertMode.insertOrIgnore,
          );
      final changed = await _db
          .customSelect('SELECT changes() AS changed')
          .getSingle();
      return changed.read<int>('changed') > 0;
    });
  }

  Future<LocalOutboxRow?> getByPromptId({
    required String hostId,
    required String promptId,
  }) {
    return (_db.select(_db.localOutbox)
          ..where((t) => t.hostId.equals(hostId) & t.promptId.equals(promptId)))
        .getSingleOrNull();
  }

  /// 重启/网络恢复时扫描需要以 `fixed_payload` 重投的行：
  /// `queued_local` 或 `sending_to_gateway`，按 `created_at_ms` 升序。
  Future<List<LocalOutboxRow>> listPendingForRecovery({
    required String hostId,
  }) {
    return (_db.select(_db.localOutbox)
          ..where(
            (t) =>
                t.hostId.equals(hostId) &
                t.deliveryState.isIn(OutboxDeliveryStates.recovery),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAtMs),
            (t) => OrderingTerm.asc(t.promptId),
          ]))
        .get();
  }

  /// CAS 条件状态迁移：仅当当前状态等于 [fromState] 时更新为 [toState]。
  /// 返回是否成功（旧状态不匹配时返回 false 且不覆盖）。
  Future<bool> transitionState({
    required String hostId,
    required String promptId,
    required String fromState,
    required String toState,
    required int nowMs,
    String? jobId,
    int? lastErrorCode,
  }) async {
    final updated =
        await (_db.update(_db.localOutbox)..where(
              (t) =>
                  t.hostId.equals(hostId) &
                  t.promptId.equals(promptId) &
                  t.deliveryState.equals(fromState),
            ))
            .write(
              LocalOutboxCompanion(
                deliveryState: Value(toState),
                updatedAtMs: Value(nowMs),
                jobId: jobId != null ? Value(jobId) : const Value.absent(),
                lastErrorCode: lastErrorCode != null
                    ? Value(lastErrorCode)
                    : const Value.absent(),
              ),
            );
    return updated > 0;
  }

  /// 统计某用户尚未进入终态的 outbox 行数（重置/登出提示用）。
  Future<int> countUnsyncedForUser({
    required String hostId,
    required String ownerUserKey,
  }) async {
    final count = _db.localOutbox.promptId.count();
    final row =
        await (_db.selectOnly(_db.localOutbox)
              ..addColumns([count])
              ..where(
                _db.localOutbox.hostId.equals(hostId) &
                    _db.localOutbox.ownerUserKey.equals(ownerUserKey) &
                    _db.localOutbox.deliveryState.isIn(
                      OutboxDeliveryStates.nonTerminal,
                    ),
              ))
            .getSingle();
    return row.read(count) ?? 0;
  }
}

/// 主机配置档案仓库（`host_profiles`）。
class HostProfileRepository {
  HostProfileRepository(this._db);

  final AppDatabase _db;

  Future<void> upsertHost({
    required String hostId,
    required String name,
    required String mode,
    required int nowMs,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? activeBaseUrl,
    String? gatewayInstanceId,
    String? serverId,
    bool pinned = false,
    bool enabled = true,
  }) async {
    await _db.transaction(() async {
      final existing = await getHost(hostId);
      await _db
          .into(_db.hostProfiles)
          .insertOnConflictUpdate(
            HostProfilesCompanion(
              hostId: Value(hostId),
              name: Value(name),
              mode: Value(mode),
              lanBaseUrl: Value(lanBaseUrl ?? existing?.lanBaseUrl),
              publicBaseUrl: Value(publicBaseUrl ?? existing?.publicBaseUrl),
              activeBaseUrl: Value(activeBaseUrl ?? existing?.activeBaseUrl),
              gatewayInstanceId: Value(
                gatewayInstanceId ?? existing?.gatewayInstanceId,
              ),
              serverId: Value(serverId ?? existing?.serverId),
              pinned: Value(pinned),
              enabled: Value(enabled),
              createdAtMs: Value(existing?.createdAtMs ?? nowMs),
              updatedAtMs: Value(nowMs),
            ),
          );
    });
  }

  Future<HostProfileRow?> getHost(String hostId) {
    return (_db.select(
      _db.hostProfiles,
    )..where((t) => t.hostId.equals(hostId))).getSingleOrNull();
  }

  Future<List<HostProfileRow>> listHosts() {
    return (_db.select(_db.hostProfiles)..orderBy([
          (t) => OrderingTerm.desc(t.pinned),
          (t) => OrderingTerm.asc(t.createdAtMs),
        ]))
        .get();
  }

  /// 删除主机配置。默认只删除 `host_profiles` 行与该主机的 B 类缓存，
  /// 绝不删除该用户的草稿/附件/outbox 等 A 类资产；仅当显式传
  /// `purgeDrafts: true` 时才一并向用户确认后清除该主机的草稿类 A 表。
  Future<bool> deleteHostProfile(
    String hostId, {
    bool purgeDrafts = false,
  }) async {
    return _db.transaction(() async {
      await (_db.delete(
        _db.cachedProjects,
      )..where((t) => t.hostId.equals(hostId))).go();
      await (_db.delete(
        _db.cachedSessions,
      )..where((t) => t.hostId.equals(hostId))).go();
      await (_db.delete(
        _db.cachedTurns,
      )..where((t) => t.hostId.equals(hostId))).go();

      if (purgeDrafts) {
        await (_db.delete(
          _db.composerLocalUpdates,
        )..where((t) => t.hostId.equals(hostId))).go();
        await (_db.delete(
          _db.draftAttachmentFiles,
        )..where((t) => t.hostId.equals(hostId))).go();
        await (_db.delete(
          _db.composerStates,
        )..where((t) => t.hostId.equals(hostId))).go();
        await (_db.delete(
          _db.localOutbox,
        )..where((t) => t.hostId.equals(hostId))).go();
      }

      final deleted = await (_db.delete(
        _db.hostProfiles,
      )..where((t) => t.hostId.equals(hostId))).go();
      return deleted > 0;
    });
  }
}

/// 本机个人偏好 KV 仓库（`user_local_settings`）。
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  /// `hostId` 为空字符串表示跨主机全局设置。
  Future<void> upsertSetting({
    required String key,
    required String ownerUserKey,
    String hostId = '',
    required String value,
    required int nowMs,
  }) async {
    await _db
        .into(_db.userLocalSettings)
        .insertOnConflictUpdate(
          UserLocalSettingsCompanion(
            key: Value(key),
            ownerUserKey: Value(ownerUserKey),
            hostId: Value(hostId),
            value: Value(value),
            updatedAtMs: Value(nowMs),
          ),
        );
  }

  Future<String?> getSetting({
    required String key,
    required String ownerUserKey,
    String hostId = '',
  }) async {
    final row =
        await (_db.select(_db.userLocalSettings)..where(
              (t) =>
                  t.key.equals(key) &
                  t.ownerUserKey.equals(ownerUserKey) &
                  t.hostId.equals(hostId),
            ))
            .getSingleOrNull();
    return row?.value;
  }

  Future<void> deleteSetting({
    required String key,
    required String ownerUserKey,
    String hostId = '',
  }) async {
    await (_db.delete(_db.userLocalSettings)..where(
          (t) =>
              t.key.equals(key) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.hostId.equals(hostId),
        ))
        .go();
  }
}

/// 增量同步游标仓库（`local_read_cursors`）。
class LocalReadCursorRepository {
  LocalReadCursorRepository(this._db);

  final AppDatabase _db;

  Future<void> upsertCursor({
    required String hostId,
    required String ownerUserKey,
    required String sessionId,
    required String agentId,
    required String cursor,
    required int nowMs,
    String? headMarkerJson,
  }) async {
    await _db
        .into(_db.localReadCursors)
        .insertOnConflictUpdate(
          LocalReadCursorsCompanion(
            hostId: Value(hostId),
            ownerUserKey: Value(ownerUserKey),
            sessionId: Value(sessionId),
            agentId: Value(agentId),
            cursor: Value(cursor),
            headMarkerJson: Value(headMarkerJson),
            updatedAtMs: Value(nowMs),
          ),
        );
  }

  Future<LocalReadCursorRow?> getCursor({
    required String hostId,
    required String ownerUserKey,
    required String sessionId,
    required String agentId,
  }) {
    return (_db.select(_db.localReadCursors)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.sessionId.equals(sessionId) &
              t.agentId.equals(agentId),
        ))
        .getSingleOrNull();
  }

  Future<void> deleteCursor({
    required String hostId,
    required String ownerUserKey,
    required String sessionId,
    required String agentId,
  }) async {
    await (_db.delete(_db.localReadCursors)..where(
          (t) =>
              t.hostId.equals(hostId) &
              t.ownerUserKey.equals(ownerUserKey) &
              t.sessionId.equals(sessionId) &
              t.agentId.equals(agentId),
        ))
        .go();
  }
}

/// B 类缓存与重置前统计（PLAN §22.7）。
class MaintenanceRepository {
  MaintenanceRepository(this._db);

  final AppDatabase _db;

  /// 只清理 B 类可重建缓存表（项目/会话/turn 投影缓存），
  /// **绝不触碰任何 A 类用户资产表**。传 [hostId] 时只清该主机缓存。
  Future<void> clearRebuildableCache({String? hostId}) async {
    await _db.transaction(() async {
      if (hostId == null) {
        await _db.delete(_db.cachedTurns).go();
        await _db.delete(_db.cachedSessions).go();
        await _db.delete(_db.cachedProjects).go();
      } else {
        await (_db.delete(
          _db.cachedTurns,
        )..where((t) => t.hostId.equals(hostId))).go();
        await (_db.delete(
          _db.cachedSessions,
        )..where((t) => t.hostId.equals(hostId))).go();
        await (_db.delete(
          _db.cachedProjects,
        )..where((t) => t.hostId.equals(hostId))).go();
      }
    });
  }

  /// 为「重置本机全部数据」危险确认框统计本机未同步资产：
  /// - `unsyncedDrafts`：未归档（`archived_bound_session_id IS NULL`）的草稿数；
  /// - `pendingOutbox`：`local_outbox` 中尚未进入终态的行数。
  Future<({int unsyncedDrafts, int pendingOutbox})>
  countUnsyncedAssets() async {
    final draftCount = _db.composerStates.scopeKey.count();
    final draftRow =
        await (_db.selectOnly(_db.composerStates)
              ..addColumns([draftCount])
              ..where(_db.composerStates.archivedBoundSessionId.isNull()))
            .getSingle();
    final outboxCount = _db.localOutbox.promptId.count();
    final outboxRow =
        await (_db.selectOnly(_db.localOutbox)
              ..addColumns([outboxCount])
              ..where(
                _db.localOutbox.deliveryState.isIn(
                  OutboxDeliveryStates.nonTerminal,
                ),
              ))
            .getSingle();
    return (
      unsyncedDrafts: draftRow.read(draftCount) ?? 0,
      pendingOutbox: outboxRow.read(outboxCount) ?? 0,
    );
  }
}
