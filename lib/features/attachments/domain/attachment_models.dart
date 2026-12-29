import 'package:kimi_client/core/db/daos.dart' show AttachmentUploadStates;

/// Gateway 附件状态契约枚举（`upload_state`）。
abstract final class AttachmentWireStates {
  /// 接收中（对应内部 `receiving`）。
  static const String uploading = 'uploading';

  /// Gateway 本地原件已收齐（对应内部 `ready_local`）。
  static const String stored = 'stored';

  /// 正在转存上游 `/files`。
  static const String transferring = 'transferring';

  /// 已转存上游且 `upstream_file_id` 非空。
  static const String ready = 'ready';
  static const String failed = 'failed';
  static const String expired = 'expired';
}

/// 转存/校验失败信息（`data.error`）。
class AttachmentServerError {
  const AttachmentServerError({
    this.code,
    this.message = '',
    this.retryable = false,
  });

  final int? code;
  final String message;
  final bool retryable;

  factory AttachmentServerError.fromJson(Map<String, dynamic> json) {
    return AttachmentServerError(
      code: _asInt(json['code']),
      message: _asString(json['message']) ?? '',
      retryable: json['retryable'] == true,
    );
  }

  @override
  String toString() =>
      'AttachmentServerError(code: $code, message: $message, '
      'retryable: $retryable)';
}

/// Gateway `GET/PUT /api/v1/attachments/{client_file_id}` 响应 `data`。
class AttachmentServerStatus {
  const AttachmentServerStatus({
    required this.clientFileId,
    this.size = 0,
    this.bytesReceived = 0,
    this.uploadOffset = 0,
    required this.uploadState,
    this.fileId,
    this.upstreamFileId,
    this.name,
    this.mediaType,
    this.kind,
    this.expiresAtMs,
    this.uploadProgress,
    this.error,
  });

  final String clientFileId;
  final int size;
  final int bytesReceived;

  /// 服务端当前已提交偏移（权威断点）。
  final int uploadOffset;
  final String uploadState;
  final String? fileId;
  final String? upstreamFileId;
  final String? name;
  final String? mediaType;
  final String? kind;
  final int? expiresAtMs;
  final double? uploadProgress;
  final AttachmentServerError? error;

  bool get isUploading => uploadState == AttachmentWireStates.uploading;
  bool get isStored => uploadState == AttachmentWireStates.stored;
  bool get isTransferring => uploadState == AttachmentWireStates.transferring;
  bool get isFailed => uploadState == AttachmentWireStates.failed;
  bool get isExpired => uploadState == AttachmentWireStates.expired;

  /// 本地字节已收齐（stored/transferring/ready）。
  bool get isLocalComplete =>
      isStored || isTransferring || uploadState == AttachmentWireStates.ready;

  /// 最终成功：`upload_state == 'ready'` 且 `upstream_file_id` 非空。
  bool get isReady {
    final id = upstreamFileId;
    return uploadState == AttachmentWireStates.ready &&
        id != null &&
        id.trim().isNotEmpty;
  }

  String? get effectiveUpstreamFileId {
    final upstream = upstreamFileId?.trim() ?? '';
    if (upstream.isNotEmpty) return upstream;
    final fallback = fileId?.trim() ?? '';
    return fallback.isEmpty ? null : fallback;
  }

  factory AttachmentServerStatus.fromJson(Map<String, dynamic> json) {
    final errorRaw = json['error'];
    return AttachmentServerStatus(
      clientFileId:
          _asString(json['client_file_id']) ??
          _asString(json['clientFileId']) ??
          '',
      size: _asInt(json['size']) ?? 0,
      bytesReceived:
          _asInt(json['bytes_received']) ?? _asInt(json['bytesReceived']) ?? 0,
      uploadOffset:
          _asInt(json['upload_offset']) ?? _asInt(json['uploadOffset']) ?? 0,
      uploadState: _asString(json['upload_state']) ?? '',
      fileId: _asString(json['file_id']),
      upstreamFileId: _asString(json['upstream_file_id']),
      name: _asString(json['name']),
      mediaType: _asString(json['media_type']),
      kind: _asString(json['kind']),
      expiresAtMs: _asInt(json['expires_at_ms']),
      uploadProgress: _asDouble(json['upload_progress']),
      error: errorRaw is Map
          ? AttachmentServerError.fromJson(Map<String, dynamic>.from(errorRaw))
          : null,
    );
  }

  @override
  String toString() {
    return 'AttachmentServerStatus(clientFileId: $clientFileId, '
        'offset: $uploadOffset/$size, state: $uploadState, '
        'upstreamFileId: $upstreamFileId, error: $error)';
  }
}

/// 上传传输模式：Gateway 分块断点续传 或 上游 `/files` Direct multipart。
enum AttachmentUploadMode { gateway, direct }

/// 附件上传配置（chunk 大小、重试退避、转存轮询与并发上限）。
class AttachmentUploadConfig {
  const AttachmentUploadConfig({
    this.chunkSize = 1024 * 1024,
    this.alwaysQueryFirst = true,
    this.queryBeforeRetry = true,
    this.sendFullFileSha256 = true,
    this.maxChunkRetries = 5,
    this.retryBaseDelay = const Duration(milliseconds: 500),
    this.retryMaxDelay = const Duration(seconds: 5),
    this.chunkTimeout = const Duration(seconds: 30),
    this.queryTimeout = const Duration(seconds: 15),
    this.transferPollInterval = const Duration(milliseconds: 500),
    this.transferPollMaxInterval = const Duration(seconds: 2),
    this.transferPollTimeout = const Duration(seconds: 120),
    this.maxOffsetMismatchCount = 5,
    this.maxTransferFailedRetriggers = 1,
    this.maxConcurrent = 3,
    this.thumbCacheCapacity = 40,
  });

  /// 单块字节上限（默认 1MiB）。
  final int chunkSize;

  /// 上传前先 GET 查询服务端现状（秒恢复 / 断点续传）。
  final bool alwaysQueryFirst;

  /// 瞬时错误重试前先 GET 对账服务端偏移（弱网「响应丢失但已落盘」）。
  final bool queryBeforeRetry;

  /// 仅整文件单块上传时携带全文件 sha256（分块上传一律不带）。
  final bool sendFullFileSha256;

  final int maxChunkRetries;
  final Duration retryBaseDelay;
  final Duration retryMaxDelay;
  final Duration chunkTimeout;
  final Duration queryTimeout;

  /// 转存状态轮询：起始间隔 / 指数封顶 / 总超时。
  final Duration transferPollInterval;
  final Duration transferPollMaxInterval;
  final Duration transferPollTimeout;

  /// 连续 42014 偏移冲突熔断阈值。
  final int maxOffsetMismatchCount;

  /// 转存 `failed && retryable` 时 0 字节重触发次数上限。
  final int maxTransferFailedRetriggers;

  /// 全局并发上传附件数默认上限。
  final int maxConcurrent;

  /// 内存缩略图 LRU 缓存容量。
  final int thumbCacheCapacity;
}

/// 单个附件的上传任务请求。
class UploadTaskRequest {
  const UploadTaskRequest({
    required this.clientFileId,
    required this.attId,
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    this.sessionId,
    required this.filePath,
    required this.fileName,
    this.mimeType = 'application/octet-stream',
    this.kind = 'file',
    this.totalSizeBytes,
    this.customName,
    this.sourcePathOnHost,
    this.mode = AttachmentUploadMode.gateway,
    this.expiresInSec,
  });

  /// 上传幂等键，杀进程重传保持不变。
  final String clientFileId;
  final String attId;
  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String? sessionId;

  /// 本地母本/编辑图的绝对路径。
  final String filePath;
  final String fileName;
  final String mimeType;

  /// `image` / `video` / `file`。
  final String kind;

  /// 缺省由文件 stat 长度决定。
  final int? totalSizeBytes;
  final String? customName;

  /// 远端宿主上的源文件路径：非空时免上传字节直接标记就绪。
  final String? sourcePathOnHost;

  final AttachmentUploadMode mode;

  /// Direct 模式上游 `/files` 的 `expires_in_sec`（缺省 86400）。
  final int? expiresInSec;

  bool get hasHostSourcePath =>
      sourcePathOnHost != null && sourcePathOnHost!.trim().isNotEmpty;

  UploadTaskRequest copyWith({int? totalSizeBytes}) {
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
      totalSizeBytes: totalSizeBytes ?? this.totalSizeBytes,
      customName: customName,
      sourcePathOnHost: sourcePathOnHost,
      mode: mode,
      expiresInSec: expiresInSec,
    );
  }

  @override
  String toString() {
    return 'UploadTaskRequest(attId: $attId, clientFileId: $clientFileId, '
        'size: $totalSizeBytes, mode: ${mode.name})';
  }
}

/// 单个附件上传的最终结果。
class AttachmentUploadResult {
  const AttachmentUploadResult({
    required this.attId,
    required this.clientFileId,
    required this.success,
    this.cancelled = false,
    this.upstreamFileId,
    this.state,
    this.errorMessage,
    this.errorCode,
    this.httpStatus,
    this.retryable = false,
    this.unauthorized = false,
    this.usedSourcePathOnHost = false,
    this.uploadedBytes = 0,
    this.totalBytes = 0,
    this.resumedFromOffset = 0,
  });

  final String attId;
  final String clientFileId;
  final bool success;
  final bool cancelled;
  final String? upstreamFileId;

  /// 本地规范化状态（`AttachmentUploadStates` 取值）。
  final String? state;
  final String? errorMessage;
  final int? errorCode;
  final int? httpStatus;
  final bool retryable;
  final bool unauthorized;
  final bool usedSourcePathOnHost;
  final int uploadedBytes;
  final int totalBytes;
  final int resumedFromOffset;

  double get progress {
    if (totalBytes <= 0) return success ? 1.0 : 0.0;
    return (uploadedBytes / totalBytes).clamp(0.0, 1.0).toDouble();
  }

  factory AttachmentUploadResult.success({
    required String attId,
    required String clientFileId,
    String? upstreamFileId,
    bool usedSourcePathOnHost = false,
    int uploadedBytes = 0,
    int totalBytes = 0,
    int resumedFromOffset = 0,
  }) {
    return AttachmentUploadResult(
      attId: attId,
      clientFileId: clientFileId,
      success: true,
      upstreamFileId: upstreamFileId,
      state: AttachmentUploadStates.readyUpstream,
      usedSourcePathOnHost: usedSourcePathOnHost,
      uploadedBytes: totalBytes > 0 ? totalBytes : uploadedBytes,
      totalBytes: totalBytes,
      resumedFromOffset: resumedFromOffset,
    );
  }

  factory AttachmentUploadResult.failure({
    required String attId,
    required String clientFileId,
    required String errorMessage,
    String? state = AttachmentUploadStates.failed,
    int? errorCode,
    int? httpStatus,
    bool retryable = false,
    bool unauthorized = false,
    int uploadedBytes = 0,
    int totalBytes = 0,
    int resumedFromOffset = 0,
  }) {
    return AttachmentUploadResult(
      attId: attId,
      clientFileId: clientFileId,
      success: false,
      state: state,
      errorMessage: errorMessage,
      errorCode: errorCode,
      httpStatus: httpStatus,
      retryable: retryable,
      unauthorized: unauthorized,
      uploadedBytes: uploadedBytes,
      totalBytes: totalBytes,
      resumedFromOffset: resumedFromOffset,
    );
  }

  factory AttachmentUploadResult.cancelled({
    required String attId,
    required String clientFileId,
    int uploadedBytes = 0,
    int totalBytes = 0,
    int resumedFromOffset = 0,
  }) {
    return AttachmentUploadResult(
      attId: attId,
      clientFileId: clientFileId,
      success: false,
      cancelled: true,
      state: AttachmentUploadStates.uploading,
      uploadedBytes: uploadedBytes,
      totalBytes: totalBytes,
      resumedFromOffset: resumedFromOffset,
    );
  }

  @override
  String toString() {
    return 'AttachmentUploadResult(attId: $attId, success: $success, '
        'cancelled: $cancelled, upstreamFileId: $upstreamFileId, '
        'state: $state, error: $errorMessage)';
  }
}

int? _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

double? _asDouble(Object? raw) {
  if (raw is double) return raw;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

String? _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return null;
  return raw.toString();
}
