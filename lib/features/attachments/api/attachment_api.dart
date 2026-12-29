import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../domain/attachment_models.dart';

/// Gateway / 上游附件 HTTP 契约抽象。
///
/// 生产实现见 [GatewayAttachmentApi]；测试注入 fake 或使用真实字节级
/// `HttpClientAdapter` 模拟服务端。
abstract class AttachmentApi {
  /// `GET /api/v1/attachments/{client_file_id}`；不存在（404）返回 `null`。
  Future<AttachmentServerStatus?> getAttachment(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  });

  /// `PUT /api/v1/attachments/{client_file_id}`：发送原始字节块（非 multipart），
  /// 始终携带 `Upload-Offset` 走断点续传语义；`bytes` 为空表示只做偏移确认/重触发。
  Future<AttachmentServerStatus> putChunk(
    String clientFileId, {
    required Uint8List bytes,
    required int offset,
    required int totalSize,
    required String fileName,
    required String mimeType,
    required String kind,
    String? customName,
    String? sessionId,
    String? scopeKey,
    String? contentSha256,
    CancelToken? cancelToken,
    Duration? timeout,
  });

  /// Direct 模式：上游 `POST /api/v1/files` multipart（文件字段固定 `file`），
  /// 成功返回上游 file `id`。
  Future<String> uploadDirectMultipart({
    required String filePath,
    required String fileName,
    required String mimeType,
    String? name,
    int? expiresInSec,
    CancelToken? cancelToken,
    Duration? timeout,
  });

  /// `GET /api/v1/attachments/{client_file_id}/thumb`。
  Future<Uint8List> fetchThumb(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  });

  /// `GET /api/v1/attachments/{client_file_id}/raw`。
  Future<Uint8List> fetchRaw(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  });
}
