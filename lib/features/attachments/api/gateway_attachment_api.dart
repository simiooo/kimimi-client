// ignore_for_file: prefer_initializing_formals
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:kimi_client/core/api/envelope.dart' show tryDecodeJsonMap;
import 'package:kimi_client/l10n/l10n.dart';

import '../domain/attachment_exceptions.dart';
import '../domain/attachment_models.dart';
import 'attachment_api.dart';

const int codeUploadOffsetMismatch = 42014;
const int codeUploadTooLarge = 42008;
const int codeAttachmentNotFound = 40404;
const int codeAttachmentMissing = 42009;
const int codeValidationFailed = 40001;
const int codeTenantForbidden = 42010;

/// 生产 HTTP 实现：独立 [Dio] + `validateStatus: (_) => true` 自行解包络，
/// 确保 409/42014 的 `data.upload_offset`（或 `details.upload_offset`）不会在
/// 异常解包路径中丢失；测试可注入 [HttpClientAdapter] 做真实字节级集成测试。
class GatewayAttachmentApi implements AttachmentApi {
  GatewayAttachmentApi({
    required String baseUrl,
    String? Function()? tokenProvider,
    Dio? dio,
    HttpClientAdapter? httpClientAdapter,
    Duration defaultTimeout = const Duration(seconds: 30),
    String attachmentsPrefix = '/api/v1/attachments',
    String filesPath = '/api/v1/files',
  }) : _tokenProvider = tokenProvider,
       _attachmentsPrefix = attachmentsPrefix,
       _filesPath = filesPath,
       _defaultTimeout = defaultTimeout,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               responseType: ResponseType.json,
               validateStatus: (_) => true,
               connectTimeout: defaultTimeout,
               sendTimeout: defaultTimeout,
               receiveTimeout: defaultTimeout,
             ),
           ) {
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }
  }

  final String? Function()? _tokenProvider;
  final String _attachmentsPrefix;
  final String _filesPath;
  final Duration _defaultTimeout;
  final Dio _dio;

  static const String octetStreamContentType = 'application/octet-stream';

  String _attachmentPath(String clientFileId) =>
      '$_attachmentsPrefix/${Uri.encodeComponent(clientFileId)}';

  Map<String, dynamic> _authHeaders() {
    final token = _tokenProvider?.call();
    if (token == null || token.isEmpty) return const <String, dynamic>{};
    return <String, dynamic>{'Authorization': 'Bearer $token'};
  }

  Future<Response<dynamic>> _send({
    required String method,
    required String path,
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    required ResponseType responseType,
    String? contentType,
    Duration? timeout,
    CancelToken? cancelToken,
  }) async {
    final effectiveTimeout = timeout ?? _defaultTimeout;
    try {
      return await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        options: Options(
          method: method,
          responseType: responseType,
          contentType: contentType,
          headers: <String, dynamic>{..._authHeaders(), ...?headers},
          sendTimeout: effectiveTimeout,
          receiveTimeout: effectiveTimeout,
          connectTimeout: effectiveTimeout,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (error) {
      throw _mapDioException(error);
    } on AttachmentUploadException {
      rethrow;
    } catch (error) {
      throw AttachmentUploadException.transient(
        L10n.current.attNetworkRequestFailed('$error'),
      );
    }
  }

  AttachmentUploadException _mapDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.cancel:
        return AttachmentUploadException.cancelled(
          error.message ?? L10n.current.attUploadCancelled,
        );
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return AttachmentUploadException.transient(
          L10n.current.attNetworkTimeout(error.message ?? ''),
        );
      case DioExceptionType.badResponse:
        final response = error.response;
        if (response != null) {
          final status = response.statusCode ?? 0;
          final classified = _classifyError(
            status,
            _envelopeMap(response.data),
          );
          if (classified != null) return classified;
          return AttachmentUploadException.transient(
            'HTTP $status',
            httpStatus: status,
          );
        }
        return AttachmentUploadException.transient(
          L10n.current.attNetworkError(error.message ?? ''),
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return AttachmentUploadException.transient(
          L10n.current.attNetworkConnectionError(
            '${error.error ?? error.message ?? ''}',
          ),
        );
    }
  }

  @override
  Future<AttachmentServerStatus?> getAttachment(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  }) async {
    final response = await _send(
      method: 'GET',
      path: _attachmentPath(clientFileId),
      responseType: ResponseType.json,
      timeout: timeout,
      cancelToken: cancelToken,
    );
    final status = response.statusCode ?? 0;
    final envelope = _envelopeMap(response.data);
    final code = _envelopeCode(envelope);
    if (status == 404 ||
        code == codeAttachmentNotFound ||
        code == codeAttachmentMissing) {
      return null;
    }
    final failure = _classifyError(status, envelope, httpStatus: status);
    if (failure != null) throw failure;
    final data = _dataMap(envelope);
    if (data == null) {
      throw AttachmentUploadException.transient(
        L10n.current.attStatusResponseInvalid,
        httpStatus: status,
      );
    }
    return AttachmentServerStatus.fromJson(data);
  }

  @override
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
  }) async {
    final headers = <String, String>{
      'Upload-Offset': '$offset',
      if (totalSize > 0) 'Upload-Length': '$totalSize',
      if (contentSha256 != null && contentSha256.isNotEmpty)
        'X-Content-SHA256': contentSha256,
      if (_isSafeHeaderValue(fileName) && fileName.isNotEmpty)
        'X-File-Name': fileName,
      if (_isSafeHeaderValue(mimeType) && mimeType.isNotEmpty)
        'X-Mime-Type': mimeType,
      if (_isSafeHeaderValue(kind) && kind.isNotEmpty) 'X-Kind': kind,
      if (customName != null &&
          customName.isNotEmpty &&
          _isSafeHeaderValue(customName))
        'X-Custom-Name': customName,
      if (sessionId != null &&
          sessionId.isNotEmpty &&
          _isSafeHeaderValue(sessionId))
        'X-Session-ID': sessionId,
      if (scopeKey != null &&
          scopeKey.isNotEmpty &&
          _isSafeHeaderValue(scopeKey))
        'X-Scope-Key': scopeKey,
    };
    // 文本元数据同时走 query，避免中文文件名等非 ASCII header 值在真实
    // HTTP 传输层被拒绝或乱码（Gateway query 与 header 均接受且等价）。
    final query = <String, dynamic>{
      if (fileName.isNotEmpty) 'name': fileName,
      if (mimeType.isNotEmpty) 'mime_type': mimeType,
      if (kind.isNotEmpty) 'kind': kind,
      if (customName != null && customName.isNotEmpty)
        'custom_name': customName,
      if (sessionId != null && sessionId.isNotEmpty) 'session_id': sessionId,
      if (scopeKey != null && scopeKey.isNotEmpty) 'scope_key': scopeKey,
    };
    final response = await _send(
      method: 'PUT',
      path: _attachmentPath(clientFileId),
      data: bytes,
      queryParameters: query.isEmpty ? null : query,
      headers: headers,
      contentType: octetStreamContentType,
      responseType: ResponseType.json,
      timeout: timeout,
      cancelToken: cancelToken,
    );
    final status = response.statusCode ?? 0;
    final envelope = _envelopeMap(response.data);
    final failure = _classifyError(status, envelope, httpStatus: status);
    if (failure != null) throw failure;
    final data = _dataMap(envelope);
    if (data == null) {
      throw AttachmentUploadException.transient(
        L10n.current.attUploadResponseInvalid,
        httpStatus: status,
      );
    }
    return AttachmentServerStatus.fromJson(data);
  }

  @override
  Future<String> uploadDirectMultipart({
    required String filePath,
    required String fileName,
    required String mimeType,
    String? name,
    int? expiresInSec,
    CancelToken? cancelToken,
    Duration? timeout,
  }) async {
    final trimmedMime = mimeType.trim();
    DioMediaType? mediaType;
    if (trimmedMime.isNotEmpty) {
      try {
        mediaType = DioMediaType.parse(trimmedMime);
      } catch (_) {
        mediaType = null;
      }
    }
    final form = FormData();
    final displayName = name?.trim() ?? '';
    if (displayName.isNotEmpty) {
      form.fields.add(MapEntry('name', displayName));
    }
    form.fields.add(MapEntry('expires_in_sec', '${expiresInSec ?? 86400}'));
    form.files.add(
      MapEntry(
        'file',
        await MultipartFile.fromFile(
          filePath,
          filename: fileName,
          contentType: mediaType,
        ),
      ),
    );
    final response = await _send(
      method: 'POST',
      path: _filesPath,
      data: form,
      responseType: ResponseType.json,
      timeout: timeout,
      cancelToken: cancelToken,
    );
    final status = response.statusCode ?? 0;
    final envelope = _envelopeMap(response.data);
    final failure = _classifyError(status, envelope, httpStatus: status);
    if (failure != null) throw failure;
    final data = _dataMap(envelope);
    final idRaw = data?['id'] ?? data?['file_id'];
    if (idRaw is! String || idRaw.trim().isEmpty) {
      throw AttachmentUploadException(
        message: L10n.current.attMissingFileId,
        httpStatus: status,
      );
    }
    return idRaw.trim();
  }

  @override
  Future<Uint8List> fetchThumb(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  }) {
    return _fetchBytes(
      '${_attachmentPath(clientFileId)}/thumb',
      cancelToken: cancelToken,
      timeout: timeout,
    );
  }

  @override
  Future<Uint8List> fetchRaw(
    String clientFileId, {
    CancelToken? cancelToken,
    Duration? timeout,
  }) {
    return _fetchBytes(
      '${_attachmentPath(clientFileId)}/raw',
      cancelToken: cancelToken,
      timeout: timeout,
    );
  }

  Future<Uint8List> _fetchBytes(
    String path, {
    CancelToken? cancelToken,
    Duration? timeout,
  }) async {
    final response = await _send(
      method: 'GET',
      path: path,
      responseType: ResponseType.bytes,
      timeout: timeout,
      cancelToken: cancelToken,
    );
    final status = response.statusCode ?? 0;
    if (status == 200) {
      final data = response.data;
      if (data is Uint8List) return data;
      if (data is List<int>) return Uint8List.fromList(data);
      return Uint8List(0);
    }
    final failure = _classifyError(
      status,
      _envelopeMap(response.data),
      httpStatus: status,
    );
    if (failure != null) throw failure;
    throw AttachmentUploadException.transient(
      'HTTP $status',
      httpStatus: status,
    );
  }

  // ---------------------------------------------------------------------------
  // 包络解析与错误分类
  // ---------------------------------------------------------------------------

  Map<String, dynamic>? _envelopeMap(dynamic raw) => tryDecodeJsonMap(raw);

  Map<String, dynamic>? _dataMap(Map<String, dynamic>? envelope) {
    final raw = envelope?['data'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  Map<String, dynamic>? _detailsMap(Map<String, dynamic>? envelope) {
    final raw = envelope?['details'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  int _envelopeCode(Map<String, dynamic>? envelope) {
    final raw = envelope?['code'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  String _envelopeMsg(Map<String, dynamic>? envelope) {
    final raw = envelope?['msg'];
    if (raw is String) return raw.trim();
    return '';
  }

  int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  /// 成功（2xx 且 code == 0）返回 `null`，否则映射成分类异常。
  AttachmentUploadException? _classifyError(
    int status,
    Map<String, dynamic>? envelope, {
    int? httpStatus,
  }) {
    final mapStatus = httpStatus ?? status;
    final code = _envelopeCode(envelope);
    final msg = _envelopeMsg(envelope);
    final details = _detailsMap(envelope);
    final data = _dataMap(envelope);
    final reason = details?['reason'] is String
        ? details!['reason'] as String
        : null;
    final is2xx = status >= 200 && status < 300;
    if (is2xx && (envelope == null || code == 0)) return null;

    if (code == codeUploadOffsetMismatch ||
        (status == 409 && reason == 'UPLOAD_OFFSET_MISMATCH')) {
      final serverOffset =
          _asInt(data?['upload_offset']) ??
          _asInt(details?['upload_offset']) ??
          _asInt(details?['current_offset']) ??
          _asInt(data?['current_offset']) ??
          _asInt(data?['offset']);
      return AttachmentUploadException(
        message: msg.isNotEmpty ? msg : L10n.current.attOffsetMismatch,
        httpStatus: mapStatus,
        code: code != 0 ? code : codeUploadOffsetMismatch,
        reason: reason,
        offsetMismatch: true,
        serverOffset: serverOffset,
      );
    }
    if (status == 401 || code == 401 || (code >= 40100 && code < 40200)) {
      return AttachmentUploadException.unauthorized(
        message: msg.isNotEmpty ? msg : L10n.current.attUnauthorized,
        httpStatus: mapStatus,
        code: code != 0 ? code : 401,
      );
    }
    if (status == 403 || code == 403 || code == codeTenantForbidden) {
      return AttachmentUploadException.permanentFailure(
        msg.isNotEmpty ? msg : L10n.current.attForbidden,
        httpStatus: mapStatus,
        code: code,
        reason: reason,
      );
    }
    if (status == 413 || code == codeUploadTooLarge || code == 41307) {
      return AttachmentUploadException.permanentFailure(
        msg.isNotEmpty ? msg : L10n.current.attFileTooLarge,
        httpStatus: mapStatus,
        code: code,
        reason: reason,
      );
    }
    if (status == 400 || status == 422 || code == codeValidationFailed) {
      if (reason == 'CHECKSUM_MISMATCH') {
        return AttachmentUploadException(
          message: msg.isNotEmpty ? msg : L10n.current.attChecksumMismatch,
          httpStatus: mapStatus,
          code: code,
          reason: reason,
          checksumMismatch: true,
          permanent: true,
        );
      }
      return AttachmentUploadException.permanentFailure(
        msg.isNotEmpty ? msg : L10n.current.attInvalidRequest,
        httpStatus: mapStatus,
        code: code,
        reason: reason,
      );
    }
    if (status == 408 || status == 429 || status >= 500) {
      return AttachmentUploadException.transient(
        msg.isNotEmpty ? msg : L10n.current.attServiceUnavailable(status),
        httpStatus: mapStatus,
        code: code,
      );
    }
    if (status == 404 || code == codeAttachmentNotFound) {
      return AttachmentUploadException(
        message: msg.isNotEmpty ? msg : L10n.current.attNotFound,
        httpStatus: mapStatus,
        code: code,
        reason: reason,
        notFound: true,
        permanent: true,
      );
    }
    if (is2xx) {
      return AttachmentUploadException.permanentFailure(
        msg.isNotEmpty ? msg : L10n.current.attBusinessError(code),
        httpStatus: mapStatus,
        code: code,
        reason: reason,
      );
    }
    return AttachmentUploadException.permanentFailure(
      msg.isNotEmpty ? msg : 'HTTP $status',
      httpStatus: mapStatus,
      code: code,
      reason: reason,
    );
  }

  bool _isSafeHeaderValue(String value) {
    for (final rune in value.runes) {
      if (rune < 0x20 || rune > 0x7E) return false;
    }
    return true;
  }
}
