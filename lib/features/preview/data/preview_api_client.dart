import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/api/host_api_client.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_models.dart';

/// 预览资源地址不安全（跨域 / 非 http(s) scheme / 非法 baseUrl）。
///
/// 预览流 URL 上带有短期 `ticket`（本身就是鉴权凭据），因此绝不能把
/// 任意 URL 交给网络层，必须与当前连接 Host 严格同源。
class PreviewUrlSecurityException implements Exception {
  const PreviewUrlSecurityException(this.message);

  final String message;

  @override
  String toString() => 'PreviewUrlSecurityException($message)';
}

/// 预览清单/资源元数据格式异常。
class PreviewFormatException implements Exception {
  const PreviewFormatException(this.message);

  final String message;

  @override
  String toString() => 'PreviewFormatException($message)';
}

/// 带票资源流请求失败（包含 401 票据过期、416 越界等）。
class PreviewStreamException implements Exception {
  const PreviewStreamException({
    required this.statusCode,
    required this.message,
    this.reason,
    this.code,
    this.totalSize,
  });

  final int statusCode;
  final String message;
  final String? reason;
  final int? code;
  final int? totalSize;

  bool get isTicketExpired =>
      statusCode == 401 &&
      (reason == 'ticket_expired' ||
          reason == 'ticket_invalid' ||
          reason == null);

  @override
  String toString() =>
      'PreviewStreamException(statusCode: $statusCode, reason: $reason, '
      'message: $message)';
}

class PreviewBytesResult {
  const PreviewBytesResult({
    required this.statusCode,
    required this.bytes,
    this.etag,
    this.contentRange,
    this.totalSize,
    this.contentType,
  });

  final int statusCode;
  final Uint8List bytes;
  final String? etag;
  final String? contentRange;
  final int? totalSize;
  final String? contentType;
}

abstract interface class PreviewApiClient {
  Future<PreviewManifestModel> createManifest(PreviewTargetModel target);

  Future<PreviewBytesResult> fetchBytes(
    String artifactUrl, {
    int? rangeStart,
    int? rangeEnd,
    String? ifNoneMatch,
  });
}

/// 解析 baseUrl 的 origin（scheme + host + port），兼容 baseUrl 带子路径前缀。
Uri previewOriginUri(String baseUrl) {
  final trimmed = baseUrl.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasScheme ||
      uri.host.isEmpty ||
      (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw PreviewUrlSecurityException(
      L10n.current.prevErrorInvalidBaseUrl(baseUrl),
    );
  }
  return Uri(
    scheme: uri.scheme.toLowerCase(),
    userInfo: uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  );
}

int _effectivePort(Uri uri) {
  if (uri.hasPort) return uri.port;
  return uri.scheme == 'https' ? 443 : 80;
}

bool _isSameOrigin(Uri a, Uri b) {
  return a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
      a.host.toLowerCase() == b.host.toLowerCase() &&
      _effectivePort(a) == _effectivePort(b);
}

/// 把 manifest 返回的相对 artifact URL 拼到当前 Host 的 origin 上，并对
/// 绝对 URL 执行同源校验：跨域 / 非 http(s) / 协议相对地址一律抛
/// [PreviewUrlSecurityException]，绝不发出请求。
String resolvePreviewArtifactUrl(String artifactUrl, String baseUrl) {
  final trimmed = artifactUrl.trim();
  if (trimmed.isEmpty) {
    throw PreviewUrlSecurityException(L10n.current.prevErrorResourceUrlEmpty);
  }
  final origin = previewOriginUri(baseUrl);
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null) {
    throw PreviewUrlSecurityException(
      L10n.current.prevErrorParseResourceUrl(artifactUrl),
    );
  }
  if (parsed.hasScheme) {
    final scheme = parsed.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw PreviewUrlSecurityException(
        L10n.current.prevErrorNonHttpResource(trimmed),
      );
    }
    if (!_isSameOrigin(origin, parsed)) {
      throw PreviewUrlSecurityException(L10n.current.prevErrorCrossOrigin);
    }
    return parsed.toString();
  }
  final resolved = origin.resolveUri(parsed);
  if (!_isSameOrigin(origin, resolved)) {
    throw PreviewUrlSecurityException(L10n.current.prevErrorCrossOrigin);
  }
  return resolved.toString();
}

/// 解析 `Content-Range` 中的总大小：`bytes 0-1023/2048`、`bytes */2048`。
int? parseContentRangeTotal(String? header) {
  if (header == null) return null;
  final match = RegExp(r'/(\d+)\s*$').firstMatch(header.trim());
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

String? _headerValue(Headers headers, String name) {
  final values = headers[name];
  if (values == null || values.isEmpty) return null;
  final first = values.first.trim();
  return first.isEmpty ? null : first;
}

Map<String, dynamic>? _decodeJsonBytes(Uint8List bytes) {
  if (bytes.isEmpty) return null;
  try {
    final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
  } catch (_) {
    // 非 JSON 错误体安全忽略。
  }
  return null;
}

/// 生产实现：
/// - `createManifest` 走 [HostApiClient] 的鉴权/重试/包络解包；
/// - `fetchBytes` 使用独立轻量 [Dio]（bytes 响应、不跟随重定向、不注入
///   Bearer token），因为 ticket 本身即鉴权凭据，避免把用户 Bearer 发给
///   不同源地址或泄漏到重定向目标。
class HttpPreviewApiClient implements PreviewApiClient {
  HttpPreviewApiClient({
    required this.hostApiClient,
    String? baseUrl,
    this.baseUrlProvider,
    HttpClientAdapter? httpClientAdapter,
    this.manifestPath = '/api/v1/preview/manifest',
    Duration connectTimeout = const Duration(seconds: 5),
    Duration receiveTimeout = const Duration(seconds: 15),
  }) : baseUrlOverride = baseUrl,
       _connectTimeout = connectTimeout,
       _receiveTimeout = receiveTimeout,
       _streamDio = Dio(
         BaseOptions(
           responseType: ResponseType.bytes,
           followRedirects: false,
           receiveDataWhenStatusError: true,
           validateStatus: (status) => status != null,
           connectTimeout: connectTimeout,
           receiveTimeout: receiveTimeout,
           headers: const <String, dynamic>{'Accept': '*/*'},
         ),
       ) {
    if (httpClientAdapter != null) {
      _streamDio.httpClientAdapter = httpClientAdapter;
    }
  }

  final HostApiClient hostApiClient;
  final String? baseUrlOverride;
  final String Function()? baseUrlProvider;
  final String manifestPath;
  final Duration _connectTimeout;
  final Duration _receiveTimeout;
  final Dio _streamDio;

  String get baseUrl =>
      baseUrlProvider?.call() ?? baseUrlOverride ?? hostApiClient.baseUrl;

  @override
  Future<PreviewManifestModel> createManifest(PreviewTargetModel target) async {
    final response = await hostApiClient.post(
      manifestPath,
      data: <String, dynamic>{'target': target.toJson()},
    );
    final data = response.dataMap;
    if (data == null) {
      throw PreviewFormatException(L10n.current.prevErrorInvalidManifestFormat);
    }
    return PreviewManifestModel.fromJson(data);
  }

  @override
  Future<PreviewBytesResult> fetchBytes(
    String artifactUrl, {
    int? rangeStart,
    int? rangeEnd,
    String? ifNoneMatch,
  }) async {
    // 先做同源校验，不安全地址在发出任何网络请求之前直接拒绝。
    final resolvedUrl = resolvePreviewArtifactUrl(artifactUrl, baseUrl);
    final headers = <String, dynamic>{};
    if (rangeStart != null && rangeEnd != null) {
      headers['Range'] = 'bytes=$rangeStart-$rangeEnd';
    } else if (rangeStart != null) {
      headers['Range'] = 'bytes=$rangeStart-';
    }
    if (ifNoneMatch != null && ifNoneMatch.trim().isNotEmpty) {
      headers['If-None-Match'] = ifNoneMatch.trim();
    }

    Response<dynamic> response;
    try {
      response = await _streamDio.getUri<dynamic>(
        Uri.parse(resolvedUrl),
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: false,
          receiveDataWhenStatusError: true,
          validateStatus: (status) => status != null,
          headers: headers,
          connectTimeout: _connectTimeout,
          receiveTimeout: _receiveTimeout,
          sendTimeout: _connectTimeout,
        ),
      );
    } on DioException catch (error) {
      throw PreviewStreamException(
        statusCode: error.response?.statusCode ?? 0,
        message: error.message ?? L10n.current.prevErrorNetworkRequestFailed,
      );
    }

    final status = response.statusCode ?? 0;
    final rawData = response.data;
    final bytes = rawData is Uint8List
        ? rawData
        : rawData is List<int>
        ? Uint8List.fromList(rawData)
        : Uint8List(0);
    final etag = _headerValue(response.headers, 'etag');
    final contentRange = _headerValue(response.headers, 'content-range');
    final contentType = _headerValue(response.headers, 'content-type');
    final rangeTotal = parseContentRangeTotal(contentRange);

    if (status == 200 || status == 206) {
      int? total = rangeTotal;
      if (total == null) {
        final contentLength = _headerValue(response.headers, 'content-length');
        final parsedLength = contentLength == null
            ? null
            : int.tryParse(contentLength);
        if (parsedLength != null && parsedLength >= 0) {
          total = parsedLength;
        } else if (status == 200) {
          total = bytes.length;
        }
      }
      return PreviewBytesResult(
        statusCode: status,
        bytes: bytes,
        etag: etag,
        contentRange: contentRange,
        totalSize: total,
        contentType: contentType,
      );
    }

    if (status == 304) {
      return PreviewBytesResult(
        statusCode: 304,
        bytes: Uint8List(0),
        etag: etag,
        contentRange: contentRange,
        totalSize: rangeTotal,
        contentType: contentType,
      );
    }

    if (status == 401) {
      final body = _decodeJsonBytes(bytes);
      final details = body?['details'];
      String? reason;
      if (details is Map && details['reason'] is String) {
        reason = details['reason'] as String;
      } else if (body?['reason'] is String) {
        reason = body!['reason'] as String;
      }
      final msg = body?['msg'] is String ? body!['msg'] as String : null;
      final code = body?['code'] is int ? body!['code'] as int : null;
      throw PreviewStreamException(
        statusCode: 401,
        reason: reason,
        code: code,
        message: (msg == null || msg.trim().isEmpty)
            ? L10n.current.prevErrorTicketInvalid
            : msg,
      );
    }

    if (status == 416) {
      final total = rangeTotal ?? parseContentRangeTotal(contentRange);
      final body = _decodeJsonBytes(bytes);
      final msg = body?['msg'] is String ? body!['msg'] as String : null;
      throw PreviewStreamException(
        statusCode: 416,
        reason: 'range_not_satisfiable',
        message: (msg == null || msg.trim().isEmpty)
            ? L10n.current.prevErrorRangeInvalid
            : msg,
        totalSize: total,
      );
    }

    final body = _decodeJsonBytes(bytes);
    final details = body?['details'];
    String? reason;
    if (details is Map && details['reason'] is String) {
      reason = details['reason'] as String;
    }
    final msg = body?['msg'] is String ? body!['msg'] as String : null;
    final code = body?['code'] is int ? body!['code'] as int : null;
    throw PreviewStreamException(
      statusCode: status,
      reason: reason,
      code: code,
      message: (msg == null || msg.trim().isEmpty)
          ? L10n.current.prevErrorLoadFileHttp('$status')
          : msg,
    );
  }

  void close() {
    _streamDio.close(force: true);
  }
}
