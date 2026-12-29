// ignore_for_file: prefer_initializing_formals
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/controller/composer_draft_controller.dart';

/// 上传状态落点抽象：上传服务通过它把状态/进度/上游 file_id 写回
/// Composer 控制器与本地 A 类表，测试可注入记录型 fake 断言状态序列。
abstract class AttachmentStateSink {
  Future<void> onUploadStateChanged({
    required String hostId,
    required String scopeKey,
    required String attId,
    required String state,
    required double progress,
    String? upstreamFileId,
    String? errorMessage,
  });
}

/// 生产适配器：驱动 `ComposerDraftController.updateAttachmentUploadState`
///（控制器内部同时更新内存视图与本地 `draft_attachment_files` 行）。
class ComposerAttachmentStateSink implements AttachmentStateSink {
  ComposerAttachmentStateSink(this.controller);

  final ComposerDraftController controller;

  @override
  Future<void> onUploadStateChanged({
    required String hostId,
    required String scopeKey,
    required String attId,
    required String state,
    required double progress,
    String? upstreamFileId,
    String? errorMessage,
  }) async {
    if (controller.isDisposed) return;
    await controller.updateAttachmentUploadState(
      attId: attId,
      state: state,
      progress: progress,
      upstreamFileId: upstreamFileId,
      errorMessage: errorMessage,
    );
  }
}

/// 无 Composer 控制器（后台恢复/总装外）时的本地 A 类表状态写回器。
///
/// 只更新 `upload_state` / `upstream_file_id` / `updated_at_ms`，其余列原样保留。
class DatabaseAttachmentStateSink implements AttachmentStateSink {
  DatabaseAttachmentStateSink({
    required DraftAttachmentRepository repository,
    required String ownerUserKey,
    DateTime Function()? now,
  }) : _repository = repository,
       _ownerUserKey = ownerUserKey,
       _now = now ?? DateTime.now;

  final DraftAttachmentRepository _repository;
  final String _ownerUserKey;
  final DateTime Function() _now;

  @override
  Future<void> onUploadStateChanged({
    required String hostId,
    required String scopeKey,
    required String attId,
    required String state,
    required double progress,
    String? upstreamFileId,
    String? errorMessage,
  }) async {
    final row = await _repository.getAttachment(
      hostId: hostId,
      ownerUserKey: _ownerUserKey,
      scopeKey: scopeKey,
      attId: attId,
    );
    if (row == null) return;
    final canonicalState = state == 'ready'
        ? AttachmentUploadStates.readyUpstream
        : state;
    final upstream = (upstreamFileId != null && upstreamFileId.isNotEmpty)
        ? upstreamFileId
        : row.upstreamFileId;
    final updated = DraftAttachmentFileRow(
      hostId: row.hostId,
      ownerUserKey: row.ownerUserKey,
      scopeKey: row.scopeKey,
      attId: row.attId,
      originalLocalPath: row.originalLocalPath,
      editedLocalPath: row.editedLocalPath,
      thumbLocalPath: row.thumbLocalPath,
      kind: row.kind,
      name: row.name,
      customName: row.customName,
      mimeType: row.mimeType,
      size: row.size,
      width: row.width,
      height: row.height,
      exifOriented: row.exifOriented,
      compressed: row.compressed,
      clientFileId: row.clientFileId,
      uploadState: canonicalState,
      upstreamFileId: upstream,
      expiresAtMs: row.expiresAtMs,
      updatedAtMs: _now().millisecondsSinceEpoch,
    );
    await _repository.upsertAttachment(updated.toCompanion(false));
  }
}
