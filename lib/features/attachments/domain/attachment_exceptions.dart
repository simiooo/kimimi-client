import '../../../l10n/l10n.dart';

/// 附件上传协调器统一异常。
///
/// 网络层（[GatewayAttachmentApi]）把 Dio/HTTP 响应统一映射成本异常，
/// 上传服务仅依据语义字段（可重试 / 取消 / 鉴权 / 偏移冲突 / 校验失败）
/// 决定对齐、重试或失败，不解析 msg 文案。
class AttachmentUploadException implements Exception {
  const AttachmentUploadException({
    required this.message,
    this.httpStatus,
    this.code,
    this.reason,
    this.retryable = false,
    this.cancelled = false,
    this.unauthorized = false,
    this.offsetMismatch = false,
    this.checksumMismatch = false,
    this.notFound = false,
    this.permanent = false,
    this.serverOffset,
  });

  /// 调用方主动取消（CancelToken / close），必须立即停止且不重试。
  factory AttachmentUploadException.cancelled([String? message]) {
    return AttachmentUploadException(
      message: message ?? L10n.current.attUploadCancelled,
      cancelled: true,
      permanent: true,
    );
  }

  factory AttachmentUploadException.unauthorized({
    String? message,
    int? httpStatus,
    int? code,
  }) {
    return AttachmentUploadException(
      message: message ?? L10n.current.attUnauthorized,
      httpStatus: httpStatus,
      code: code,
      unauthorized: true,
      permanent: true,
    );
  }

  factory AttachmentUploadException.transient(
    String message, {
    int? httpStatus,
    int? code,
  }) {
    return AttachmentUploadException(
      message: message,
      httpStatus: httpStatus,
      code: code,
      retryable: true,
    );
  }

  factory AttachmentUploadException.permanentFailure(
    String message, {
    int? httpStatus,
    int? code,
    String? reason,
  }) {
    return AttachmentUploadException(
      message: message,
      httpStatus: httpStatus,
      code: code,
      reason: reason,
      permanent: true,
    );
  }

  final String message;
  final int? httpStatus;
  final int? code;
  final String? reason;

  /// 瞬时网络/5xx 错误，可按退避重试。
  final bool retryable;
  final bool cancelled;
  final bool unauthorized;

  /// HTTP 409 + code 42014：`Upload-Offset` 与服务端已提交偏移不一致。
  final bool offsetMismatch;

  /// HTTP 400 + reason `CHECKSUM_MISMATCH`：整文件 sha256 校验失败。
  final bool checksumMismatch;
  final bool notFound;

  /// 413/42008、400 参数错误、403 等绝不可重试的错误。
  final bool permanent;

  /// 42014 冲突时携带的服务端权威已提交偏移（可能为空，需 GET 对账）。
  final int? serverOffset;

  @override
  String toString() {
    final parts = <String>[
      'AttachmentUploadException($message',
      if (code != null) 'code=$code',
      if (httpStatus != null) 'http=$httpStatus',
      if (reason != null) 'reason=$reason',
      if (retryable) 'retryable',
      if (cancelled) 'cancelled',
      if (unauthorized) 'unauthorized',
      if (offsetMismatch) 'offsetMismatch',
      if (checksumMismatch) 'checksumMismatch',
      if (notFound) 'notFound',
      if (permanent) 'permanent',
      if (serverOffset != null) 'serverOffset=$serverOffset',
      ')',
    ];
    return parts.join(' ');
  }
}
