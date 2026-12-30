// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:kimi_client/core/db/daos.dart' show AttachmentUploadStates;
import 'package:kimi_client/l10n/l10n.dart';

import '../api/attachment_api.dart';
import '../domain/attachment_exceptions.dart';
import '../domain/attachment_models.dart';
import '../domain/attachment_state_sink.dart';

/// 单个上传任务的取消/进度控制句柄。
class AttachmentTaskControl {
  AttachmentTaskControl(this.request);

  final UploadTaskRequest request;
  final CancelToken cancelToken = CancelToken();
  final Completer<void> _cancelCompleter = Completer<void>();

  bool get isCancelled => cancelToken.isCancelled;

  Future<void> get whenCancelled => _cancelCompleter.future;

  void cancel([String reason = 'cancelled']) {
    if (!cancelToken.isCancelled) cancelToken.cancel(reason);
    if (!_cancelCompleter.isCompleted) _cancelCompleter.complete();
  }
}

/// 单附件流式分块上传引擎（无并发/单飞状态，由协调器调度）。
///
/// Gateway 模式核心流程：
/// 1. `GET` 查询服务端现状（可用 `alwaysQueryFirst` 关闭）→ 秒恢复已 `ready` 行；
/// 2. 从服务端 `upload_offset` 起逐块 `PUT`（`Upload-Offset` + `Upload-Length`），
///    整文件单块才附带 `X-Content-SHA256`；
/// 3. 409/42014 对齐服务端权威偏移续传（连续超阈值熔断）；
/// 4. 瞬时网络错误退避（Full Jitter），重试前先 `GET` 对账避免重复拼接；
/// 5. 字节完成且非 `ready` 时有界轮询转存直至 `ready && upstream_file_id`。
class AttachmentUploadService {
  AttachmentUploadService({
    required AttachmentApi api,
    AttachmentUploadConfig config = const AttachmentUploadConfig(),
    math.Random? random,
    Future<void> Function(Duration delay)? delay,
  }) : _api = api,
       _config = config,
       _random = random ?? math.Random(),
       _delay = delay;

  final AttachmentApi _api;
  final AttachmentUploadConfig _config;
  final math.Random _random;
  final Future<void> Function(Duration delay)? _delay;

  Future<AttachmentUploadResult> upload(
    UploadTaskRequest request, {
    AttachmentStateSink? sink,
    AttachmentTaskControl? control,
    void Function(String attId, double progress)? onProgress,
    void Function()? onAuthRequired,
  }) async {
    final task = control ?? AttachmentTaskControl(request);
    if (task.isCancelled) {
      return AttachmentUploadResult.cancelled(
        attId: request.attId,
        clientFileId: request.clientFileId,
      );
    }
    final int totalSize;
    try {
      totalSize =
          request.totalSizeBytes ?? await File(request.filePath).length();
    } catch (error) {
      await _safeEmit(
        sink,
        request,
        state: AttachmentUploadStates.uploading,
        progress: 0,
      );
      await _safeEmit(
        sink,
        request,
        state: AttachmentUploadStates.failed,
        progress: 0,
        errorMessage: L10n.current.attReadLocalFileFailed('$error'),
      );
      return AttachmentUploadResult.failure(
        attId: request.attId,
        clientFileId: request.clientFileId,
        errorMessage: L10n.current.attReadLocalFileFailed('$error'),
      );
    }
    if (request.mode == AttachmentUploadMode.direct) {
      return _uploadDirect(
        request,
        totalSize,
        sink: sink,
        control: task,
        onProgress: onProgress,
        onAuthRequired: onAuthRequired,
      );
    }
    try {
      return await _uploadGateway(
        request,
        totalSize,
        sink: sink,
        control: task,
        onProgress: onProgress,
        onAuthRequired: onAuthRequired,
      );
    } on AttachmentUploadException catch (error) {
      return AttachmentUploadResult.failure(
        attId: request.attId,
        clientFileId: request.clientFileId,
        errorMessage: error.message,
        state: AttachmentUploadStates.failed,
        errorCode: error.code,
        httpStatus: error.httpStatus,
        retryable: error.retryable,
        totalBytes: totalSize,
      );
    } catch (error) {
      return AttachmentUploadResult.failure(
        attId: request.attId,
        clientFileId: request.clientFileId,
        errorMessage: L10n.current.attUploadException('$error'),
        totalBytes: totalSize,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Gateway 模式
  // ---------------------------------------------------------------------------

  Future<AttachmentUploadResult> _uploadGateway(
    UploadTaskRequest request,
    int totalSize, {
    AttachmentStateSink? sink,
    required AttachmentTaskControl control,
    void Function(String attId, double progress)? onProgress,
    void Function()? onAuthRequired,
  }) async {
    var offset = 0;
    var resumedFrom = 0;
    var mismatches = 0;
    var shaEnabled = _config.sendFullFileSha256;
    String? cachedSha256;
    AttachmentServerStatus? lastStatus;
    var lastEmittedProgress = -1.0;
    var lastEmittedState = '';

    double progressFor(int value) {
      if (totalSize <= 0) return value >= totalSize ? 1.0 : 0.0;
      return (value / totalSize).clamp(0.0, 1.0).toDouble();
    }

    Future<void> emitState(
      String state,
      double progress, {
      String? upstreamFileId,
      String? errorMessage,
      bool dedupe = false,
    }) async {
      final clamped = progress.clamp(0.0, 1.0).toDouble();
      if (dedupe &&
          lastEmittedState == state &&
          (lastEmittedProgress - clamped).abs() < 0.0000001) {
        return;
      }
      lastEmittedState = state;
      lastEmittedProgress = clamped;
      await _safeEmit(
        sink,
        request,
        state: state,
        progress: clamped,
        upstreamFileId: upstreamFileId,
        errorMessage: errorMessage,
      );
      try {
        onProgress?.call(request.attId, clamped);
      } catch (_) {
        // 进度监听异常不影响上传。
      }
    }

    Future<AttachmentUploadResult> succeed(
      AttachmentServerStatus status,
    ) async {
      final upstreamId = status.effectiveUpstreamFileId;
      await emitState(
        AttachmentUploadStates.readyUpstream,
        1.0,
        upstreamFileId: upstreamId,
      );
      offset = totalSize;
      return AttachmentUploadResult.success(
        attId: request.attId,
        clientFileId: request.clientFileId,
        upstreamFileId: upstreamId,
        uploadedBytes: totalSize,
        totalBytes: totalSize,
        resumedFromOffset: resumedFrom,
      );
    }

    Future<AttachmentUploadResult> fail(
      String message, {
      int? code,
      int? httpStatus,
      bool retryable = false,
      bool unauthorized = false,
    }) async {
      if (unauthorized) {
        return AttachmentUploadResult.failure(
          attId: request.attId,
          clientFileId: request.clientFileId,
          errorMessage: message,
          state: AttachmentUploadStates.uploading,
          errorCode: code,
          httpStatus: httpStatus,
          unauthorized: true,
          uploadedBytes: offset,
          totalBytes: totalSize,
          resumedFromOffset: resumedFrom,
        );
      }
      await emitState(
        AttachmentUploadStates.failed,
        progressFor(offset),
        errorMessage: message,
      );
      return AttachmentUploadResult.failure(
        attId: request.attId,
        clientFileId: request.clientFileId,
        errorMessage: message,
        errorCode: code,
        httpStatus: httpStatus,
        retryable: retryable,
        uploadedBytes: offset,
        totalBytes: totalSize,
        resumedFromOffset: resumedFrom,
      );
    }

    AttachmentUploadResult cancelledResult() {
      return AttachmentUploadResult.cancelled(
        attId: request.attId,
        clientFileId: request.clientFileId,
        uploadedBytes: offset,
        totalBytes: totalSize,
        resumedFromOffset: resumedFrom,
      );
    }

    Future<void> emitUploading(int value) {
      return emitState(
        AttachmentUploadStates.uploading,
        progressFor(value),
        dedupe: true,
      );
    }

    // 1. 快速查询服务端现状（杀进程恢复/秒恢复/断点起点）。
    if (_config.alwaysQueryFirst) {
      try {
        final status = await _queryWithRetries(request, control);
        if (status != null) {
          lastStatus = status;
          if (status.isReady) {
            await emitUploading(totalSize);
            return await succeed(status);
          }
          offset = status.uploadOffset.clamp(0, totalSize);
          resumedFrom = offset;
        }
      } on AttachmentUploadException catch (error) {
        if (error.cancelled || control.isCancelled) return cancelledResult();
        if (error.unauthorized) {
          try {
            onAuthRequired?.call();
          } catch (_) {}
          return fail(
            error.message,
            code: error.code,
            httpStatus: error.httpStatus,
            unauthorized: true,
          );
        }
        return fail(
          error.message,
          code: error.code,
          httpStatus: error.httpStatus,
          retryable: error.retryable,
        );
      }
    }

    if (control.isCancelled) return cancelledResult();
    final queried = lastStatus;
    if (queried != null && queried.isReady) {
      await emitUploading(totalSize);
      return await succeed(queried);
    }
    await emitUploading(offset);

    // 2. 逐块上传（空文件或服务端 failed 且字节已齐时发 0 字节 PUT 触发）。
    var needsFinalize =
        totalSize == 0 ||
        (offset >= totalSize && (lastStatus?.isFailed ?? false));

    uploadLoop:
    while (offset < totalSize || needsFinalize) {
      if (control.isCancelled) return cancelledResult();
      final isFinalize = offset >= totalSize;
      final Uint8List bytes;
      if (isFinalize) {
        bytes = Uint8List(0);
      } else {
        final chunkLen = math.min(_config.chunkSize, totalSize - offset);
        try {
          bytes = await _readRange(request.filePath, offset, chunkLen);
        } catch (error) {
          return fail(
            L10n.current.attReadLocalFileChunkFailed('$error'),
            retryable: true,
          );
        }
        if (bytes.length != chunkLen) {
          return fail(L10n.current.attLocalLengthMismatch, retryable: true);
        }
      }
      var chunkRetries = 0;

      retryLoop:
      while (true) {
        if (control.isCancelled) return cancelledResult();
        final sendSha =
            shaEnabled &&
            !isFinalize &&
            offset == 0 &&
            bytes.length == totalSize;
        String? shaHex;
        if (sendSha) {
          cachedSha256 ??= await _sha256OfFile(request.filePath);
          shaHex = cachedSha256;
        }
        try {
          final response = await _api.putChunk(
            request.clientFileId,
            bytes: bytes,
            offset: offset,
            totalSize: totalSize,
            fileName: request.fileName,
            mimeType: request.mimeType,
            kind: request.kind,
            customName: request.customName,
            sessionId: request.sessionId,
            scopeKey: request.scopeKey,
            contentSha256: shaHex,
            cancelToken: control.cancelToken,
            timeout: _config.chunkTimeout,
          );
          lastStatus = response;
          if (response.isReady) {
            await emitUploading(totalSize);
            return await succeed(response);
          }
          final serverOffset = response.uploadOffset.clamp(0, totalSize);
          if (isFinalize) {
            needsFinalize = false;
            if (response.isFailed) {
              return await fail(
                response.error?.message ?? L10n.current.attTransferFailed,
                code: response.error?.code,
                retryable: false,
              );
            }
            if (serverOffset < totalSize) {
              offset = serverOffset;
            }
          } else {
            if (response.isLocalComplete) {
              offset = totalSize;
            } else {
              if (serverOffset <= offset) {
                throw AttachmentUploadException.transient(
                  L10n.current.attOffsetNotAdvanced(offset),
                );
              }
              offset = serverOffset;
            }
          }
          await emitUploading(offset);
          break retryLoop;
        } on AttachmentUploadException catch (error) {
          if (error.cancelled || control.isCancelled) {
            return cancelledResult();
          }
          if (error.unauthorized) {
            try {
              onAuthRequired?.call();
            } catch (_) {}
            return fail(
              error.message,
              code: error.code,
              httpStatus: error.httpStatus,
              unauthorized: true,
            );
          }
          if (error.checksumMismatch) {
            if (sendSha && shaEnabled) {
              shaEnabled = false;
              offset = 0;
              needsFinalize = false;
              await emitUploading(0);
              continue uploadLoop;
            }
            return fail(
              error.message,
              code: error.code,
              httpStatus: error.httpStatus,
            );
          }
          if (error.offsetMismatch) {
            mismatches++;
            if (mismatches > _config.maxOffsetMismatchCount) {
              return fail(
                L10n.current.attOffsetMismatchAborted,
                code: error.code,
                httpStatus: error.httpStatus,
                retryable: true,
              );
            }
            var serverOffset = error.serverOffset;
            if (serverOffset == null) {
              final reconciled = await _tryReconcile(request, control);
              if (control.isCancelled) return cancelledResult();
              if (reconciled != null) {
                lastStatus = reconciled;
                if (reconciled.isReady) {
                  await emitUploading(totalSize);
                  return succeed(reconciled);
                }
                serverOffset = reconciled.uploadOffset;
              }
            }
            if (serverOffset == null) {
              chunkRetries++;
              if (chunkRetries > _config.maxChunkRetries) {
                return fail(
                  L10n.current.attAlignOffsetFailed,
                  code: error.code,
                  httpStatus: error.httpStatus,
                  retryable: true,
                );
              }
              await _sleepBackoff(chunkRetries - 1, control);
              continue;
            }
            offset = serverOffset.clamp(0, totalSize);
            if (offset >= totalSize) {
              needsFinalize =
                  (needsFinalize && lastStatus?.isFailed == true) ||
                  (totalSize == 0 && offset == 0);
            } else {
              needsFinalize = false;
            }
            await emitUploading(offset);
            continue uploadLoop;
          }
          if (error.permanent || !error.retryable) {
            return fail(
              error.message,
              code: error.code,
              httpStatus: error.httpStatus,
            );
          }
          // 瞬时网络/5xx 错误：退避后重试，可重试前先 GET 对账。
          chunkRetries++;
          if (chunkRetries > _config.maxChunkRetries) {
            return fail(
              L10n.current.attNetworkUnstableUploadFailed(error.message),
              code: error.code,
              httpStatus: error.httpStatus,
              retryable: true,
            );
          }
          await _sleepBackoff(chunkRetries - 1, control);
          if (control.isCancelled) return cancelledResult();
          if (_config.queryBeforeRetry) {
            final reconciled = await _tryReconcile(request, control);
            if (control.isCancelled) return cancelledResult();
            if (reconciled != null) {
              lastStatus = reconciled;
              if (reconciled.isReady) {
                await emitUploading(totalSize);
                return succeed(reconciled);
              }
              final serverOffset = reconciled.uploadOffset.clamp(0, totalSize);
              if (serverOffset != offset) {
                // 上次请求其实已落盘：从服务端权威偏移继续，绝不重复拼接。
                offset = serverOffset;
                if (offset >= totalSize) {
                  needsFinalize = reconciled.isFailed;
                } else {
                  needsFinalize = false;
                }
                await emitUploading(offset);
                continue uploadLoop;
              }
            }
          }
          continue;
        } catch (error) {
          return fail(L10n.current.attUploadException('$error'));
        }
      }
    }

    if (control.isCancelled) return cancelledResult();
    await emitUploading(totalSize);

    // 3. 转存状态有界轮询：等待 `ready` 且 `upstream_file_id` 非空。
    final beforePoll = lastStatus;
    if (beforePoll != null && beforePoll.isReady) {
      return await succeed(beforePoll);
    }
    var pollInterval = _config.transferPollInterval;
    var retriggers = 0;
    final startedAt = DateTime.now();
    while (true) {
      if (control.isCancelled) return cancelledResult();
      if (DateTime.now().difference(startedAt) > _config.transferPollTimeout) {
        return fail(L10n.current.attTransferTimeout, retryable: true);
      }
      AttachmentServerStatus? status;
      try {
        status = await _api.getAttachment(
          request.clientFileId,
          cancelToken: control.cancelToken,
          timeout: _config.queryTimeout,
        );
      } on AttachmentUploadException catch (error) {
        if (error.cancelled || control.isCancelled) {
          return cancelledResult();
        }
        if (error.unauthorized) {
          try {
            onAuthRequired?.call();
          } catch (_) {}
          return fail(
            error.message,
            code: error.code,
            httpStatus: error.httpStatus,
            unauthorized: true,
          );
        }
        if (error.permanent || !error.retryable) {
          return fail(
            error.message,
            code: error.code,
            httpStatus: error.httpStatus,
          );
        }
        status = null; // 瞬时错误：继续轮询直到总超时。
      }
      if (status != null) {
        lastStatus = status;
        if (status.isReady) {
          return succeed(status);
        }
        if (status.isFailed || status.isExpired) {
          final serverRetryable =
              status.isFailed && (status.error?.retryable ?? false);
          if (serverRetryable &&
              retriggers < _config.maxTransferFailedRetriggers) {
            retriggers++;
            try {
              final response = await _api.putChunk(
                request.clientFileId,
                bytes: Uint8List(0),
                offset: totalSize,
                totalSize: totalSize,
                fileName: request.fileName,
                mimeType: request.mimeType,
                kind: request.kind,
                customName: request.customName,
                sessionId: request.sessionId,
                scopeKey: request.scopeKey,
                cancelToken: control.cancelToken,
                timeout: _config.chunkTimeout,
              );
              lastStatus = response;
              if (response.isReady) return await succeed(response);
              if (response.isFailed) {
                final msg =
                    response.error?.message ??
                    status.error?.message ??
                    L10n.current.attTransferFailed;
                return await fail(
                  msg,
                  code: response.error?.code ?? status.error?.code,
                  retryable: response.error?.retryable ?? false,
                );
              }
              // 已重新入队转存：立即继续轮询。
              pollInterval = _config.transferPollInterval;
              continue;
            } on AttachmentUploadException catch (error) {
              if (error.cancelled || control.isCancelled) {
                return cancelledResult();
              }
              if (error.unauthorized) {
                try {
                  onAuthRequired?.call();
                } catch (_) {}
                return fail(
                  error.message,
                  code: error.code,
                  httpStatus: error.httpStatus,
                  unauthorized: true,
                );
              }
              return fail(
                status.error?.message.isNotEmpty == true
                    ? status.error!.message
                    : L10n.current.attTransferFailed,
                code: status.error?.code,
                retryable: serverRetryable,
              );
            }
          }
          final message = status.isExpired
              ? L10n.current.attExpiredReupload
              : (status.error?.message.isNotEmpty == true
                    ? status.error!.message
                    : L10n.current.attTransferFailed);
          return fail(
            message,
            code: status.error?.code,
            retryable: serverRetryable,
          );
        }
      }
      if (control.isCancelled) return cancelledResult();
      await _sleep(pollInterval, control);
      final nextMicros = pollInterval.inMicroseconds * 2;
      final maxMicros = _config.transferPollMaxInterval.inMicroseconds;
      pollInterval = Duration(microseconds: math.min(nextMicros, maxMicros));
    }
  }

  // ---------------------------------------------------------------------------
  // Direct 模式（上游 /files multipart）
  // ---------------------------------------------------------------------------

  Future<AttachmentUploadResult> _uploadDirect(
    UploadTaskRequest request,
    int totalSize, {
    AttachmentStateSink? sink,
    required AttachmentTaskControl control,
    void Function(String attId, double progress)? onProgress,
    void Function()? onAuthRequired,
  }) async {
    Future<void> emit(
      String state,
      double progress, {
      String? upstreamId,
      String? error,
    }) async {
      await _safeEmit(
        sink,
        request,
        state: state,
        progress: progress,
        upstreamFileId: upstreamId,
        errorMessage: error,
      );
      try {
        onProgress?.call(request.attId, progress);
      } catch (_) {}
    }

    await emit(AttachmentUploadStates.uploading, 0);
    var attempt = 0;
    while (true) {
      if (control.isCancelled) {
        return AttachmentUploadResult.cancelled(
          attId: request.attId,
          clientFileId: request.clientFileId,
          totalBytes: totalSize,
        );
      }
      try {
        final fileId = await _api.uploadDirectMultipart(
          filePath: request.filePath,
          fileName: request.fileName,
          mimeType: request.mimeType,
          name: request.customName,
          expiresInSec: request.expiresInSec ?? 86400,
          cancelToken: control.cancelToken,
          timeout: _config.chunkTimeout,
        );
        await emit(
          AttachmentUploadStates.readyUpstream,
          1.0,
          upstreamId: fileId,
        );
        return AttachmentUploadResult.success(
          attId: request.attId,
          clientFileId: request.clientFileId,
          upstreamFileId: fileId,
          uploadedBytes: totalSize,
          totalBytes: totalSize,
        );
      } on AttachmentUploadException catch (error) {
        if (error.cancelled || control.isCancelled) {
          return AttachmentUploadResult.cancelled(
            attId: request.attId,
            clientFileId: request.clientFileId,
            totalBytes: totalSize,
          );
        }
        if (error.unauthorized) {
          try {
            onAuthRequired?.call();
          } catch (_) {}
          return AttachmentUploadResult.failure(
            attId: request.attId,
            clientFileId: request.clientFileId,
            errorMessage: error.message,
            state: AttachmentUploadStates.uploading,
            errorCode: error.code,
            httpStatus: error.httpStatus,
            unauthorized: true,
            totalBytes: totalSize,
          );
        }
        if (error.permanent || !error.retryable) {
          await emit(AttachmentUploadStates.failed, 0, error: error.message);
          return AttachmentUploadResult.failure(
            attId: request.attId,
            clientFileId: request.clientFileId,
            errorMessage: error.message,
            errorCode: error.code,
            httpStatus: error.httpStatus,
            totalBytes: totalSize,
          );
        }
        attempt++;
        if (attempt > _config.maxChunkRetries) {
          await emit(
            AttachmentUploadStates.failed,
            0,
            error: L10n.current.attDirectNetworkFailed(error.message),
          );
          return AttachmentUploadResult.failure(
            attId: request.attId,
            clientFileId: request.clientFileId,
            errorMessage: L10n.current.attDirectNetworkFailed(error.message),
            errorCode: error.code,
            httpStatus: error.httpStatus,
            retryable: true,
            totalBytes: totalSize,
          );
        }
        await _sleepBackoff(attempt - 1, control);
      } catch (error) {
        await emit(
          AttachmentUploadStates.failed,
          0,
          error: L10n.current.attDirectUploadException('$error'),
        );
        return AttachmentUploadResult.failure(
          attId: request.attId,
          clientFileId: request.clientFileId,
          errorMessage: L10n.current.attDirectUploadException('$error'),
          totalBytes: totalSize,
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 内部工具
  // ---------------------------------------------------------------------------

  Future<void> _safeEmit(
    AttachmentStateSink? sink,
    UploadTaskRequest request, {
    required String state,
    required double progress,
    String? upstreamFileId,
    String? errorMessage,
  }) async {
    if (sink == null) return;
    try {
      await sink.onUploadStateChanged(
        hostId: request.hostId,
        scopeKey: request.scopeKey,
        attId: request.attId,
        state: state,
        progress: progress,
        upstreamFileId: upstreamFileId,
        errorMessage: errorMessage,
      );
    } catch (_) {
      // 状态回调失败不影响字节上传主流程。
    }
  }

  Future<AttachmentServerStatus?> _queryWithRetries(
    UploadTaskRequest request,
    AttachmentTaskControl control,
  ) async {
    var attempt = 0;
    while (true) {
      if (control.isCancelled) {
        throw AttachmentUploadException.cancelled();
      }
      try {
        return await _api.getAttachment(
          request.clientFileId,
          cancelToken: control.cancelToken,
          timeout: _config.queryTimeout,
        );
      } on AttachmentUploadException catch (error) {
        if (error.cancelled || control.isCancelled) {
          throw AttachmentUploadException.cancelled();
        }
        if (error.unauthorized || error.permanent || !error.retryable) {
          rethrow;
        }
        attempt++;
        if (attempt > _config.maxChunkRetries) rethrow;
        await _sleepBackoff(attempt - 1, control);
      }
    }
  }

  /// 重试前对账：查询当前服务端偏移；瞬时失败返回 null（后续靠 42014 兜底）。
  Future<AttachmentServerStatus?> _tryReconcile(
    UploadTaskRequest request,
    AttachmentTaskControl control,
  ) async {
    try {
      return await _api.getAttachment(
        request.clientFileId,
        cancelToken: control.cancelToken,
        timeout: _config.queryTimeout,
      );
    } on AttachmentUploadException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> _readRange(String path, int offset, int length) async {
    final raf = await File(path).open();
    try {
      await raf.setPosition(offset);
      return await raf.read(length);
    } finally {
      await raf.close();
    }
  }

  Future<String> _sha256OfFile(String path) async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  }

  Future<void> _sleepBackoff(
    int attemptIndex,
    AttachmentTaskControl control,
  ) async {
    final baseMs = math.max(1, _config.retryBaseDelay.inMilliseconds);
    final maxMs = math.max(baseMs, _config.retryMaxDelay.inMilliseconds);
    final exp = baseMs * math.pow(2, attemptIndex).toDouble();
    final capped = math.min(exp, maxMs.toDouble()).toInt();
    final jitterMs = capped <= 0 ? 0 : _random.nextInt(capped + 1);
    await _sleep(Duration(milliseconds: jitterMs), control);
  }

  Future<void> _sleep(Duration delay, AttachmentTaskControl control) async {
    if (delay <= Duration.zero || control.isCancelled) return;
    final wait = _delay != null ? _delay(delay) : Future<void>.delayed(delay);
    await Future.any<void>(<Future<void>>[wait, control.whenCancelled]);
  }
}
