import 'package:dio/dio.dart';

import '../../../core/api/exceptions.dart';
import '../../../core/api/host_api_client.dart';
import '../../../core/api/models.dart';
import '../../../core/api/retry_policy.dart';
import '../domain/host_import_parser.dart';
import '../domain/host_models.dart';

/// 主机地址探测抽象（测试注入 fake，生产实现见 [HttpHostProbeClient]）。
abstract interface class HostProbeClient {
  Future<HostProbeResult> probe(
    String baseUrl, {
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  });
}

/// 生产实现：内部使用 [HostApiClient] 请求 `/api/v1/gateway/info` 与
/// `/api/v1/meta`。
class HttpHostProbeClient implements HostProbeClient {
  const HttpHostProbeClient({this.httpClientAdapter});

  /// 测试可注入自定义 Dio 适配器；生产为 null 使用默认 adapter。
  final HttpClientAdapter? httpClientAdapter;

  @override
  Future<HostProbeResult> probe(
    String baseUrl, {
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final String normalized;
    try {
      normalized = normalizeBaseUrl(baseUrl);
    } on FormatException catch (error) {
      return HostProbeResult.unreachable(error.message);
    }

    final stopwatch = Stopwatch()..start();
    final client = HostApiClient(
      baseUrl: normalized,
      accessTokenProvider: bearerToken == null ? null : () => bearerToken,
      retryConfig: const RetryConfig(maxAttempts: 1),
      connectTimeout: timeout,
      receiveTimeout: timeout,
      httpClientAdapter: httpClientAdapter,
    );
    try {
      // 1) Gateway 自描述：200 且 data.gateway_instance_id 非空即判定为网关门面。
      try {
        final infoResponse = await client.get('/api/v1/gateway/info');
        final info = infoResponse.dataMap ?? const <String, dynamic>{};
        final gatewayInstanceId = _nonEmpty(info['gateway_instance_id']);
        if (gatewayInstanceId != null) {
          return HostProbeResult(
            reachable: true,
            isGateway: true,
            gatewayInstanceId: gatewayInstanceId,
            version: _nonEmpty(info['gateway_version']),
            latencyMs: stopwatch.elapsedMilliseconds,
          );
        }
      } on GatewayApiException catch (_) {
        // 未带 token 或直连裸 CLI 时 gateway/info 不可用，继续尝试 /meta。
      }

      // 2) 回退探测 /api/v1/meta（带 Bearer token；直连模式靠它判定在线）。
      try {
        final metaResponse = await client.get('/api/v1/meta');
        final meta = metaResponse.dataMap ?? const <String, dynamic>{};
        final capabilities = meta['capabilities'];
        final gatewayInstanceId = _nonEmpty(meta['gateway_instance_id']);
        return HostProbeResult(
          reachable: true,
          isGateway: gatewayInstanceId != null,
          gatewayInstanceId: gatewayInstanceId,
          serverId: _nonEmpty(meta['server_id']),
          version:
              _nonEmpty(meta['server_version']) ??
              _nonEmpty(meta['gateway_version']),
          latencyMs: stopwatch.elapsedMilliseconds,
          capabilities: capabilities is Map
              ? Map<String, dynamic>.from(capabilities)
              : const <String, dynamic>{},
        );
      } on GatewayApiException catch (metaError) {
        return HostProbeResult.unreachable(
          _friendlyProbeError(metaError),
          latencyMs: stopwatch.elapsedMilliseconds,
        );
      }
    } finally {
      stopwatch.stop();
      client.close();
    }
  }

  static String? _nonEmpty(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static String _friendlyProbeError(GatewayApiException error) {
    switch (error.kind) {
      case ApiErrorKind.timeout:
        return '连接超时（${error.msg}）';
      case ApiErrorKind.network:
        return '无法连接该地址，请检查网络与地址';
      case ApiErrorKind.unauthorized:
        return '鉴权失败（401），请检查访问令牌';
      case ApiErrorKind.forbidden:
        return '服务器拒绝访问（403）';
      case ApiErrorKind.notFound:
        return '该地址不是有效的 Kimi 服务（404）';
      case ApiErrorKind.gatewayOrTimeout5xx:
        return '服务器暂不可用（${error.httpStatus ?? '5xx'}）';
      case ApiErrorKind.cancelled:
        return '已取消';
      default:
        return error.msg.isNotEmpty ? error.msg : '连接失败';
    }
  }
}
