// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/controller/composer_draft_controller.dart';
import 'package:kimi_client/features/composer/data/draft_file_store.dart';
import 'package:kimi_client/features/composer/domain/composer_models.dart';
import 'package:kimi_client/l10n/l10n.dart';

import '../api/attachment_api.dart';
import '../domain/attachment_exceptions.dart';
import '../domain/attachment_models.dart';
import '../domain/attachment_state_sink.dart';
import '../service/attachment_upload_service.dart';

/// 待恢复上传的附件记录（来自本地 A 类表或注入 provider）。
class PendingAttachmentRecord {
  const PendingAttachmentRecord({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.attId,
    required this.clientFileId,
    required this.filePath,
    required this.fileName,
    this.mimeType = 'application/octet-stream',
    this.kind = 'file',
    this.totalSizeBytes,
    this.sessionId,
    this.customName,
    this.sourcePathOnHost,
    this.uploadState = AttachmentUploadStates.localOnly,
    this.mode = AttachmentUploadMode.gateway,
    this.expiresInSec,
  });

  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String attId;
  final String clientFileId;

  /// 本地绝对路径。
  final String filePath;
  final String fileName;
  final String mimeType;
  final String kind;
  final int? totalSizeBytes;
  final String? sessionId;
  final String? customName;
  final String? sourcePathOnHost;
  final String uploadState;
  final AttachmentUploadMode mode;
  final int? expiresInSec;

  bool get isTerminal =>
      uploadState == AttachmentUploadStates.readyUpstream ||
      uploadState == AttachmentUploadStates.missingLocal;

  UploadTaskRequest toRequest() {
    return UploadTaskRequest(
      clientFileId: clientFileId,
      attId: attId,
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
      sessionId: sessionId,
      filePath: filePath,
      fileName: fileName,
      mimeType: mimeType,
      kind: kind,
      totalSizeBytes: totalSizeBytes,
      customName: customName,
      sourcePathOnHost: sourcePathOnHost,
      mode: mode,
      expiresInSec: expiresInSec,
    );
  }
}

typedef PendingUploadsProvider =
    Future<List<PendingAttachmentRecord>> Function({
      required String hostId,
      required String ownerUserKey,
      String? scopeKey,
    });

/// 待恢复上传来源抽象。
abstract class PendingAttachmentSource {
  Future<List<PendingAttachmentRecord>> pendingUploads({
    required String hostId,
    required String ownerUserKey,
    String? scopeKey,
  });
}

/// 从本地 drift A 类表 `draft_attachment_files` 查询非终态且本地文件仍存在的附件。
///
/// 只读查询 DB，不修改表结构。
class DatabasePendingUploadSource implements PendingAttachmentSource {
  DatabasePendingUploadSource({
    required AppDatabase database,
    required DraftFileStore fileStore,
  }) : _database = database,
       _fileStore = fileStore;

  final AppDatabase _database;
  final DraftFileStore _fileStore;

  @override
  Future<List<PendingAttachmentRecord>> pendingUploads({
    required String hostId,
    required String ownerUserKey,
    String? scopeKey,
  }) async {
    final rows =
        await (_database.select(_database.draftAttachmentFiles)..where((t) {
              final base =
                  t.hostId.equals(hostId) & t.ownerUserKey.equals(ownerUserKey);
              final scoped = scopeKey == null
                  ? base
                  : base & t.scopeKey.equals(scopeKey);
              return scoped &
                  t.uploadState.isNotIn(<String>[
                    AttachmentUploadStates.readyUpstream,
                    AttachmentUploadStates.missingLocal,
                  ]);
            }))
            .get();
    final records = <PendingAttachmentRecord>[];
    for (final row in rows) {
      final edited = row.editedLocalPath;
      final rel = (edited != null && edited.isNotEmpty)
          ? edited
          : row.originalLocalPath;
      if (rel.isEmpty) continue;
      final File file;
      try {
        file = await _fileStore.resolveFile(rel);
      } catch (_) {
        continue;
      }
      if (!await file.exists()) continue;
      records.add(
        PendingAttachmentRecord(
          hostId: row.hostId,
          ownerUserKey: row.ownerUserKey,
          scopeKey: row.scopeKey,
          attId: row.attId,
          clientFileId: row.clientFileId,
          filePath: file.path,
          fileName: row.name,
          mimeType: row.mimeType.isEmpty
              ? 'application/octet-stream'
              : row.mimeType,
          kind: row.kind,
          sessionId: _sessionIdFromScopeKey(row.scopeKey),
          customName: row.customName,
          uploadState: row.uploadState,
        ),
      );
    }
    return records;
  }

  String? _sessionIdFromScopeKey(String scopeKey) {
    if (!scopeKey.startsWith('s:')) return null;
    final parts = scopeKey.split(':');
    if (parts.length < 2 || parts[1].isEmpty) return null;
    return parts[1];
  }
}

class _ActiveTask {
  _ActiveTask({
    required this.attKey,
    required this.clientKey,
    required this.control,
    required this.future,
  });

  final String attKey;
  final String clientKey;
  final AttachmentTaskControl control;
  final Future<AttachmentUploadResult> future;
}

class _QueueEntry {
  _QueueEntry({
    required this.control,
    required this.completer,
    required this.action,
  });

  final AttachmentTaskControl control;
  final Completer<AttachmentUploadResult> completer;
  final Future<AttachmentUploadResult> Function() action;
}

/// 附件上传协调器：单飞去重、全局并发信号量队列、取消/重试、
/// 杀进程重启批量恢复、`source_path_on_host` 免上传快路径与缩略图/原图带鉴权获取。
class AttachmentUploadCoordinator {
  AttachmentUploadCoordinator({
    required AttachmentApi api,
    AttachmentStateSink? stateSink,
    AttachmentUploadConfig config = const AttachmentUploadConfig(),
    int Function()? maxConcurrentProvider,
    PendingAttachmentSource? pendingSource,
    PendingUploadsProvider? pendingProvider,
    void Function()? onAuthRequired,
    void Function(String attId, double progress)? onProgress,
    math.Random? random,
    Future<void> Function(Duration delay)? delay,
    AttachmentUploadService? service,
  }) : _api = api,
       _sink = stateSink,
       _config = config,
       _maxConcurrentProvider = maxConcurrentProvider,
       _pendingSource = pendingSource,
       _pendingProvider = pendingProvider,
       _onAuthRequired = onAuthRequired,
       _onProgress = onProgress,
       _service =
           service ??
           AttachmentUploadService(
             api: api,
             config: config,
             random: random,
             delay: delay,
           );

  final AttachmentApi _api;
  final AttachmentUploadConfig _config;
  final int Function()? _maxConcurrentProvider;
  final PendingAttachmentSource? _pendingSource;
  final PendingUploadsProvider? _pendingProvider;
  final void Function()? _onAuthRequired;
  final void Function(String attId, double progress)? _onProgress;
  final AttachmentUploadService _service;

  AttachmentStateSink? _sink;
  ComposerDraftController? _attachedController;

  final Map<String, _ActiveTask> _tasksByAtt = <String, _ActiveTask>{};
  final Map<String, _ActiveTask> _tasksByClient = <String, _ActiveTask>{};
  final List<_QueueEntry> _queue = <_QueueEntry>[];
  int _active = 0;

  final LinkedHashMap<String, Uint8List> _thumbCache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, Future<Uint8List>> _thumbInflight =
      <String, Future<Uint8List>>{};

  /// 当前活跃（已占并发槽）的上传任务数。
  int get activeCount => _active;

  /// 当前排队等待并发槽的任务数。
  int get queuedCount => _queue.length;

  /// 给 Composer 控制器挂上状态落点：之后上传状态/进度/upstream_file_id
  /// 会自动驱动 `ComposerDraftController.updateAttachmentUploadState`。
  void attachComposerController(ComposerDraftController controller) {
    _attachedController = controller;
    _sink = ComposerAttachmentStateSink(controller);
  }

  /// 显式替换状态落点（测试传入记录型 sink）。
  void setStateSink(AttachmentStateSink? sink) {
    _sink = sink;
  }

  /// 该附件当前是否正在上传（活跃或排队）。
  bool isUploading(String attId, {String? hostId}) {
    for (final task in _tasksByAtt.values) {
      if (task.control.request.attId != attId) continue;
      if (hostId != null && task.control.request.hostId != hostId) continue;
      return true;
    }
    return false;
  }

  int _effectiveLimit() {
    final dynamicLimit =
        _maxConcurrentProvider?.call() ?? _config.maxConcurrent;
    return dynamicLimit < 1 ? 1 : dynamicLimit;
  }

  /// 启动单个附件上传；同一 `(hostId, attId)` 或 `(hostId, clientFileId)`
  /// 并发调用返回同一个 `Future`（单飞去重）。
  Future<AttachmentUploadResult> startUpload(UploadTaskRequest request) {
    if (request.hasHostSourcePath) {
      return markLocalPathAttachmentReady(request);
    }
    final attKey = '${request.hostId}\u0000${request.attId}';
    final clientKey = '${request.hostId}\u0000${request.clientFileId}';
    final existing = _tasksByAtt[attKey] ?? _tasksByClient[clientKey];
    if (existing != null) return existing.future;

    final control = AttachmentTaskControl(request);
    final rawFuture = _enqueueAndRun(
      control,
      () => _service.upload(
        request,
        sink: _sink,
        control: control,
        onProgress: _onProgress,
        onAuthRequired: _onAuthRequired,
      ),
    );
    final task = _ActiveTask(
      attKey: attKey,
      clientKey: clientKey,
      control: control,
      future: rawFuture,
    );
    _tasksByAtt[attKey] = task;
    _tasksByClient[clientKey] = task;
    unawaited(
      rawFuture.then<void>(
        (_) => _removeTask(task),
        onError: (Object error, StackTrace stackTrace) => _removeTask(task),
      ),
    );
    return task.future;
  }

  /// 用户点击重传：重新走「先 GET 服务端现状 → 断点续传 / 0 字节重触发转存」。
  Future<AttachmentUploadResult> retryUpload(UploadTaskRequest request) {
    return startUpload(request);
  }

  /// Composer 附件便捷入口：自动解析本地相对路径为绝对路径并触发上传。
  final Set<String> _preparingKeys = <String>{};
  final Set<String> _preparingCancelled = <String>{};

  Future<AttachmentUploadResult> startUploadForComposerAttachment({
    required ComposerDraftController controller,
    required ComposerAttachment attachment,
    AttachmentUploadMode mode = AttachmentUploadMode.gateway,
    String? filePathOverride,
    int? expiresInSec,
  }) async {
    if (!identical(_attachedController, controller)) {
      attachComposerController(controller);
    }
    final prepKey = '${controller.scope.hostId}\u0000${attachment.attId}';
    _preparingKeys.add(prepKey);
    UploadTaskRequest request;
    try {
      request = await buildUploadTaskRequestFromAttachment(
        controller: controller,
        attachment: attachment,
        mode: mode,
        filePathOverride: filePathOverride,
        expiresInSec: expiresInSec,
      );
    } catch (error) {
      _preparingCancelled.remove(prepKey);
      return AttachmentUploadResult.failure(
        attId: attachment.attId,
        clientFileId: attachment.clientFileId,
        errorMessage: L10n.current.attUploadException('$error'),
      );
    } finally {
      _preparingKeys.remove(prepKey);
    }
    final cancelledPreparing = _preparingCancelled.remove(prepKey);
    if (cancelledPreparing || controller.isDisposed) {
      return AttachmentUploadResult.cancelled(
        attId: attachment.attId,
        clientFileId: attachment.clientFileId,
      );
    }
    // 准备异步窗口内附件可能已被删除或编辑另存（路径变化）：禁止幽灵上传旧文件。
    ComposerAttachment? current;
    for (final item in controller.attachments) {
      if (item.attId == attachment.attId) {
        current = item;
        break;
      }
    }
    if (current == null ||
        current.effectiveLocalRelPath.isEmpty ||
        current.effectiveLocalRelPath != attachment.effectiveLocalRelPath) {
      return AttachmentUploadResult.cancelled(
        attId: attachment.attId,
        clientFileId: attachment.clientFileId,
      );
    }
    if (current.isReadyForSend) {
      return AttachmentUploadResult.success(
        attId: attachment.attId,
        clientFileId: attachment.clientFileId,
        upstreamFileId: current.upstreamFileId,
        usedSourcePathOnHost: current.hasHostSourcePath,
      );
    }
    return startUpload(request);
  }

  /// `source_path_on_host` 免上传快路径：不发送任何字节，直接标记就绪。
  Future<AttachmentUploadResult> markLocalPathAttachmentReady(
    UploadTaskRequest request,
  ) async {
    try {
      await _sink?.onUploadStateChanged(
        hostId: request.hostId,
        scopeKey: request.scopeKey,
        attId: request.attId,
        state: AttachmentUploadStates.readyUpstream,
        progress: 1.0,
        upstreamFileId: null,
      );
    } catch (_) {
      // 状态回调失败不影响结果。
    }
    try {
      _onProgress?.call(request.attId, 1.0);
    } catch (_) {}
    final totalSize = request.totalSizeBytes ?? 0;
    return AttachmentUploadResult.success(
      attId: request.attId,
      clientFileId: request.clientFileId,
      usedSourcePathOnHost: true,
      uploadedBytes: totalSize,
      totalBytes: totalSize,
    );
  }

  /// 取消某附件的上传（进行中立即中断 / 排队中直接取消并返回 cancelled）。
  bool cancel(String attId, {String? hostId}) {
    var cancelledAny = false;
    for (final key in _preparingKeys.toList(growable: false)) {
      final sep = key.indexOf('\u0000');
      if (sep < 0) continue;
      final keyHost = key.substring(0, sep);
      final keyAtt = key.substring(sep + 1);
      if (keyAtt != attId) continue;
      if (hostId != null && keyHost != hostId) continue;
      _preparingCancelled.add(key);
      cancelledAny = true;
    }
    final tasks = _tasksByAtt.values.toList(growable: false);
    for (final task in tasks) {
      if (task.control.request.attId != attId) continue;
      if (hostId != null && task.control.request.hostId != hostId) continue;
      if (!task.control.isCancelled) {
        task.control.cancel(L10n.current.attCanceledByUser);
        cancelledAny = true;
      }
    }
    final queued = _queue.toList(growable: false);
    for (final entry in queued) {
      if (entry.control.request.attId != attId) continue;
      if (hostId != null && entry.control.request.hostId != hostId) continue;
      if (!entry.control.isCancelled) {
        entry.control.cancel(L10n.current.attCanceledByUser);
        cancelledAny = true;
      }
    }
    return cancelledAny;
  }

  /// 取消全部进行中与排队中的上传。
  void cancelAll() {
    for (final task in _tasksByAtt.values.toList(growable: false)) {
      task.control.cancel('cancelAll');
    }
    for (final entry in _queue.toList(growable: false)) {
      entry.control.cancel('cancelAll');
    }
  }

  /// 杀进程/重启批量恢复：从本地 A 类表或注入 provider 查非终态附件，
  /// 逐个经 `startUpload`（内部先 GET 对齐服务端偏移）断点续传。
  Future<List<AttachmentUploadResult>> resumePendingUploads({
    required String hostId,
    required String ownerUserKey,
    String? scopeKey,
  }) async {
    final List<PendingAttachmentRecord> records;
    final provider = _pendingProvider;
    final source = _pendingSource;
    if (provider != null) {
      records = await provider(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        scopeKey: scopeKey,
      );
    } else if (source != null) {
      records = await source.pendingUploads(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        scopeKey: scopeKey,
      );
    } else {
      throw StateError(
        'AttachmentUploadCoordinator: pendingProvider/pendingSource 未配置，'
        '无法恢复待上传附件',
      );
    }
    final futures = <Future<AttachmentUploadResult>>[];
    for (final record in records) {
      if (record.isTerminal) continue;
      final file = File(record.filePath);
      if (!await file.exists()) continue;
      futures.add(startUpload(record.toRequest()));
    }
    if (futures.isEmpty) return const <AttachmentUploadResult>[];
    return Future.wait(futures);
  }

  // ---------------------------------------------------------------------------
  // 缩略图 / 原图带鉴权获取 + 内存 LRU 缓存
  // ---------------------------------------------------------------------------

  /// 获取缩略图字节：内存 LRU 缓存命中直接返回；404 时降级拉 `/raw` 一次。
  Future<Uint8List> fetchThumbBytes(String clientFileId) {
    final cached = _thumbCache.remove(clientFileId);
    if (cached != null) {
      _thumbCache[clientFileId] = cached;
      return Future<Uint8List>.value(cached);
    }
    final inflight = _thumbInflight[clientFileId];
    if (inflight != null) return inflight;
    final future = _fetchThumbUncached(clientFileId);
    _thumbInflight[clientFileId] = future;
    unawaited(
      future.then<void>(
        (bytes) {
          _storeThumb(clientFileId, bytes);
          if (identical(_thumbInflight[clientFileId], future)) {
            _thumbInflight.remove(clientFileId);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_thumbInflight[clientFileId], future)) {
            _thumbInflight.remove(clientFileId);
          }
        },
      ),
    );
    return future;
  }

  Future<Uint8List> _fetchThumbUncached(String clientFileId) async {
    try {
      return await _api.fetchThumb(clientFileId);
    } on AttachmentUploadException catch (error) {
      if (error.notFound) {
        return _api.fetchRaw(clientFileId);
      }
      rethrow;
    }
  }

  void _storeThumb(String clientFileId, Uint8List bytes) {
    _thumbCache.remove(clientFileId);
    _thumbCache[clientFileId] = bytes;
    final capacity = _config.thumbCacheCapacity < 1
        ? 1
        : _config.thumbCacheCapacity;
    while (_thumbCache.length > capacity) {
      _thumbCache.remove(_thumbCache.keys.first);
    }
  }

  /// 获取原图/原件字节（带 Bearer 鉴权）。
  Future<Uint8List> fetchRawBytes(String clientFileId) {
    return _api.fetchRaw(clientFileId);
  }

  /// 清空缩略图内存缓存。
  void clearThumbCache() {
    _thumbCache.clear();
    _thumbInflight.clear();
  }

  /// 释放资源：取消全部上传并清空缓存。
  void dispose() {
    cancelAll();
    clearThumbCache();
  }

  // ---------------------------------------------------------------------------
  // 信号量队列调度
  // ---------------------------------------------------------------------------

  Future<AttachmentUploadResult> _enqueueAndRun(
    AttachmentTaskControl control,
    Future<AttachmentUploadResult> Function() action,
  ) {
    final completer = Completer<AttachmentUploadResult>();
    final entry = _QueueEntry(
      control: control,
      completer: completer,
      action: action,
    );
    if (_active < _effectiveLimit()) {
      _startEntry(entry);
    } else {
      _queue.add(entry);
      unawaited(
        control.whenCancelled.then((_) {
          if (_queue.remove(entry) && !completer.isCompleted) {
            completer.complete(
              AttachmentUploadResult.cancelled(
                attId: control.request.attId,
                clientFileId: control.request.clientFileId,
              ),
            );
          }
        }),
      );
    }
    return completer.future;
  }

  void _startEntry(_QueueEntry entry) {
    if (entry.control.isCancelled) {
      if (!entry.completer.isCompleted) {
        entry.completer.complete(
          AttachmentUploadResult.cancelled(
            attId: entry.control.request.attId,
            clientFileId: entry.control.request.clientFileId,
          ),
        );
      }
      _pump();
      return;
    }
    _active++;
    Future<AttachmentUploadResult> result;
    try {
      result = entry.action();
    } catch (error) {
      result = Future<AttachmentUploadResult>.value(
        AttachmentUploadResult.failure(
          attId: entry.control.request.attId,
          clientFileId: entry.control.request.clientFileId,
          errorMessage: L10n.current.attUploadSchedulingFailed('$error'),
        ),
      );
    }
    result
        .then(
          (value) {
            if (!entry.completer.isCompleted) entry.completer.complete(value);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!entry.completer.isCompleted) {
              entry.completer.complete(
                AttachmentUploadResult.failure(
                  attId: entry.control.request.attId,
                  clientFileId: entry.control.request.clientFileId,
                  errorMessage: L10n.current.attUploadException('$error'),
                ),
              );
            }
          },
        )
        .whenComplete(() {
          _active--;
          _pump();
        });
  }

  void _pump() {
    while (_active < _effectiveLimit() && _queue.isNotEmpty) {
      final entry = _queue.removeAt(0);
      if (entry.control.isCancelled) {
        if (!entry.completer.isCompleted) {
          entry.completer.complete(
            AttachmentUploadResult.cancelled(
              attId: entry.control.request.attId,
              clientFileId: entry.control.request.clientFileId,
            ),
          );
        }
        continue;
      }
      _startEntry(entry);
    }
  }

  void _removeTask(_ActiveTask task) {
    if (identical(_tasksByAtt[task.attKey], task)) {
      _tasksByAtt.remove(task.attKey);
    }
    if (identical(_tasksByClient[task.clientKey], task)) {
      _tasksByClient.remove(task.clientKey);
    }
  }
}

/// 从 Composer 附件视图构建上传请求（解析有效本地路径：编辑图优先）。
Future<UploadTaskRequest> buildUploadTaskRequestFromAttachment({
  required ComposerDraftController controller,
  required ComposerAttachment attachment,
  AttachmentUploadMode mode = AttachmentUploadMode.gateway,
  String? filePathOverride,
  int? expiresInSec,
}) async {
  final scope = controller.scope;
  var filePath = filePathOverride;
  if (filePath == null || filePath.isEmpty) {
    final rel = attachment.effectiveLocalRelPath;
    if (rel.isEmpty) {
      throw StateError('附件 ${attachment.attId} 缺少本地文件路径');
    }
    final file = await controller.fileStore.resolveFile(rel);
    filePath = file.path;
  }
  return UploadTaskRequest(
    clientFileId: attachment.clientFileId,
    attId: attachment.attId,
    hostId: scope.hostId,
    ownerUserKey: scope.ownerUserKey,
    scopeKey: scope.scopeKey,
    sessionId: scope.sessionId,
    filePath: filePath,
    fileName: attachment.name,
    mimeType: attachment.mimeType.isEmpty
        ? 'application/octet-stream'
        : attachment.mimeType,
    kind: attachment.kind,
    customName: attachment.customName,
    sourcePathOnHost: attachment.sourcePathOnHost,
    mode: mode,
    expiresInSec: expiresInSec,
  );
}

/// 把本地 drift 附件表行（`DraftAttachmentFileRow`）转换成待恢复记录的工具。
Future<List<PendingAttachmentRecord>> listPendingAttachmentsFromRepository({
  required DraftAttachmentRepository repository,
  required DraftFileStore fileStore,
  required String hostId,
  required String ownerUserKey,
  required String scopeKey,
}) async {
  final rows = await repository.listForScope(
    hostId: hostId,
    ownerUserKey: ownerUserKey,
    scopeKey: scopeKey,
  );
  final records = <PendingAttachmentRecord>[];
  for (final row in rows.values) {
    if (row.uploadState == AttachmentUploadStates.readyUpstream ||
        row.uploadState == AttachmentUploadStates.missingLocal) {
      continue;
    }
    final edited = row.editedLocalPath;
    final rel = (edited != null && edited.isNotEmpty)
        ? edited
        : row.originalLocalPath;
    if (rel.isEmpty) continue;
    final File file;
    try {
      file = await fileStore.resolveFile(rel);
    } catch (_) {
      continue;
    }
    if (!await file.exists()) continue;
    records.add(
      PendingAttachmentRecord(
        hostId: row.hostId,
        ownerUserKey: row.ownerUserKey,
        scopeKey: row.scopeKey,
        attId: row.attId,
        clientFileId: row.clientFileId,
        filePath: file.path,
        fileName: row.name,
        mimeType: row.mimeType.isEmpty
            ? 'application/octet-stream'
            : row.mimeType,
        kind: row.kind,
        customName: row.customName,
        uploadState: row.uploadState,
      ),
    );
  }
  return records;
}
