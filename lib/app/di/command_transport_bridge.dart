import 'package:dio/dio.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';

/// 把 [HostApiClient] 适配成 `SessionCommandPort` 所需的 [TransportSender]。
///
/// 关键兼容点：
/// - 成功时返回完整包络 Map `{code, msg, data, request_id, details}`，由
///   `kimi_protocol` 的 `unwrapEnvelope` 解包一次（不会二次解包）。
/// - `HostApiClient` 遇到业务码非 0（如 40402 / 40902 / 42006）会直接抛
///   [GatewayApiException]。本桥把**服务端真实业务错误（code > 0）**转换回带
///   对应 HTTP 状态码与包络的 [TransportResponse]，让 `unwrapEnvelope` 抛出
///   `CommandException(code, httpStatus, details)`，适配器才能识别 40402→false、
///   42006→冲突详情等分支。
/// - 本地网络/超时/取消错误（httpStatus 为空或 code <= 0）原样向上抛
///   [GatewayApiException]，保留 `isTransientNetworkFailure` 等网络特征，绝不
///   伪装成业务码。
/// - 默认不传 `idempotent_write: true`，因此不会在适配器无感知的情况下自动重放
///   非幂等写请求；幂等键只通过调用方传入的 `Idempotency-Key` Header 传递。
class CommandTransportBridge {
  CommandTransportBridge({
    required this.client,
    required this.baseUrl,
    this.accessTokenProvider,
    Dio? rawDio,
  }) : _rawDio =
           rawDio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 8),
               receiveTimeout: const Duration(seconds: 30),
             ),
           );

  final HostApiClient client;
  final String baseUrl;
  final String? Function()? accessTokenProvider;
  final Dio _rawDio;

  Future<TransportResponse> call(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    final extra = <String, dynamic>{};
    final cleanedHeaders = <String, String>{};
    String? bearer;
    headers?.forEach((key, value) {
      if (key.toLowerCase() == 'authorization') {
        final trimmed = value.trim();
        bearer = trimmed.toLowerCase().startsWith('bearer ')
            ? trimmed.substring(7).trim()
            : trimmed;
      } else {
        cleanedHeaders[key] = value;
      }
    });
    if (bearer != null && bearer!.isNotEmpty) {
      extra[HostApiClient.extraAuthTokenOverride] = bearer;
    } else if (_isPublicAuthPath(path)) {
      extra[HostApiClient.extraSkipAuth] = true;
    }

    try {
      final EnvelopeResponse resp;
      final upper = method.toUpperCase();
      switch (upper) {
        case 'GET':
          {
            final getFuture = client.get(
              path,
              queryParameters: queryParameters,
              extra: extra,
            );
            resp = timeout != null
                ? await getFuture.timeout(timeout)
                : await getFuture;
          }
        case 'POST':
          resp = await client.post(
            path,
            data: body,
            queryParameters: queryParameters,
            headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
            extra: extra,
            receiveTimeout: timeout,
          );
        case 'PUT':
          resp = await client.put(
            path,
            data: body,
            queryParameters: queryParameters,
            headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
            extra: extra,
            receiveTimeout: timeout,
          );
        case 'PATCH':
          resp = await client.patch(
            path,
            data: body,
            queryParameters: queryParameters,
            headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
            extra: extra,
            receiveTimeout: timeout,
          );
        case 'DELETE':
          resp = await client.delete(
            path,
            data: body,
            queryParameters: queryParameters,
            headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
            extra: extra,
            receiveTimeout: timeout,
          );
        default:
          throw ArgumentError('Unsupported HTTP method: $method');
      }
      return TransportResponse(
        statusCode: resp.httpStatus ?? 200,
        headers: const <String, dynamic>{},
        body: <String, dynamic>{
          'code': resp.code,
          'msg': resp.msg,
          if (resp.data != null) 'data': resp.data,
          if (resp.requestId != null) 'request_id': resp.requestId,
          if (resp.details != null) 'details': resp.details,
        },
      );
    } on GatewayApiException catch (e) {
      if (e.code > 0) {
        return TransportResponse(
          statusCode: e.httpStatus ?? 400,
          headers: const <String, dynamic>{},
          body: <String, dynamic>{
            'code': e.code,
            'msg': e.msg,
            'data': null,
            if (e.details != null) 'details': e.details,
            if (e.requestId != null) 'request_id': e.requestId,
          },
        );
      }
      rethrow;
    }
  }

  /// 带 Bearer 鉴权下载二进制资源（如管理诊断 ZIP、会话导出包）。
  /// 若传入完整 http(s) URL 直接使用，否则拼到 [baseUrl] 后（去掉 baseUrl 多余尾斜杠）。
  Future<List<int>> downloadBytes(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? queryParameters,
  }) async {
    final token = accessTokenProvider?.call();
    final resolvedUrl =
        path.startsWith('http://') || path.startsWith('https://')
        ? path
        : '${baseUrl.replaceAll(RegExp(r'/+$'), '')}${path.startsWith('/') ? path : '/$path'}';
    final resp = await _rawDio.request<List<int>>(
      resolvedUrl,
      data: null,
      queryParameters: queryParameters,
      options: Options(
        method: method.toUpperCase(),
        responseType: ResponseType.bytes,
        headers: {
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
    final data = resp.data;
    if (data is List<int>) return data;
    throw StateError(
      'Download did not return bytes (status=${resp.statusCode})',
    );
  }
}

bool _isPublicAuthPath(String path) {
  final uriPath = Uri.tryParse(path)?.path ?? path;
  const publicSuffixes = <String>[
    '/auth/login',
    '/auth/bootstrap',
    '/auth/refresh',
    '/auth/register',
    '/auth/pair',
    '/auth/pairing',
  ];
  for (final suffix in publicSuffixes) {
    if (uriPath.endsWith(suffix) || uriPath.contains('$suffix/')) return true;
  }
  return false;
}
