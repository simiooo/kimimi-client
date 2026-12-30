import '../../../core/api/host_api_client.dart';
import '../../../core/api/retry_policy.dart';

/// 轻量探测某个已规范化地址是否可达（生产自动校验用）：
/// 优先 `GET /healthz`，失败再试 `GET /api/v1/gateway/info`，超时约 4s；
/// HTTP 2xx 且包络成功视为可达，任何异常/超时都安全返回 false。
Future<bool> probeGatewayAddressReachable(
  String normalizedBaseUrl, {
  Duration timeout = const Duration(seconds: 4),
}) async {
  final HostApiClient client;
  try {
    client = HostApiClient(
      baseUrl: normalizedBaseUrl,
      retryConfig: const RetryConfig(maxAttempts: 1),
      connectTimeout: timeout,
      receiveTimeout: timeout,
    );
  } catch (_) {
    return false;
  }
  try {
    const skipAuth = <String, dynamic>{HostApiClient.extraSkipAuth: true};
    try {
      final response = await client
          .get('/healthz', extra: skipAuth)
          .timeout(timeout);
      if (response.code == 0) return true;
    } catch (_) {
      // 继续回退到 gateway/info。
    }
    try {
      final response = await client
          .get('/api/v1/gateway/info', extra: skipAuth)
          .timeout(timeout);
      return response.code == 0;
    } catch (_) {
      return false;
    }
  } finally {
    client.close();
  }
}
