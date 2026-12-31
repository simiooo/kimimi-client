import '../../../core/api/envelope.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/host_api_client.dart';
import '../../../core/api/models.dart';
import '../../../l10n/l10n.dart';

/// 诊断 ZIP 包保存/分享回调：由总装层注入系统分享或落盘实现。
typedef SaveDiagnosticBytesCallback = Future<void> Function(
  String fileName,
  List<int> bytes,
);

/// Gateway 管理控制面 API（PLAN §16.6）。
///
/// 所有方法返回解码后的 data Map / List，便于页面与测试直接使用；
/// 业务错误以 `GatewayApiException` 抛出（403/409/429 等由 UI 统一识别）。
abstract interface class AdminGatewayApi {
  Future<Map<String, dynamic>> overview();

  Future<Map<String, dynamic>> process();

  Future<Map<String, dynamic>> startProcess();

  Future<Map<String, dynamic>> stopProcess({int gracePeriodSec = 10});

  Future<Map<String, dynamic>> restartProcess({
    int? gracePeriodSec,
    bool allowInterruptRunning = false,
  });

  Future<List<Map<String, dynamic>>> processLogs({int tail = 200});

  Future<List<Map<String, dynamic>>> connections();

  Future<Map<String, dynamic>> disconnectConnection(
    String connId, {
    bool revokeRefreshTokens = false,
  });

  /// 返回 `{events: [...], next_before_id: int}`。
  Future<Map<String, dynamic>> events({int limit = 100, int? beforeId});

  /// 返回 `{id, download_url, expires_at_ms}`。
  Future<Map<String, dynamic>> diagnosticsExport();

  /// 拉取诊断 ZIP 二进制字节（响应不是 JSON 包络）。
  Future<List<int>> downloadDiagnostics(String downloadUrl);

  Future<Map<String, dynamic>> resubscribeSession(String sessionId);

  /// 返回 `{queues: [...], failed_jobs: [...]}`。
  Future<Map<String, dynamic>> queues();

  Future<Map<String, dynamic>> retryRiverJob(String riverJobId);

  Future<Map<String, dynamic>> selfUpdateStatus();

  Future<Map<String, dynamic>> checkSelfUpdate();

  Future<Map<String, dynamic>> applySelfUpdate({String version = 'latest'});
}

/// 生产实现：包装 [HostApiClient] 的 JSON 包络接口；
/// 诊断 ZIP 二进制流由总装层注入的 [downloadBytes]（带 Bearer 的 Dio
/// `responseType: bytes`）完成。
class HttpAdminGatewayApi implements AdminGatewayApi {
  HttpAdminGatewayApi({required this.client, required this.downloadBytes});

  final HostApiClient client;
  final Future<List<int>> Function(String path) downloadBytes;

  static Map<String, dynamic> _asMap(EnvelopeResponse response) {
    return response.dataMap ?? <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  @override
  Future<Map<String, dynamic>> overview() async {
    final response = await client.get('/api/v1/admin/overview');
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> process() async {
    final response = await client.get('/api/v1/admin/process');
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> startProcess() async {
    final response = await client.post(
      '/api/v1/admin/process:start',
      data: <String, dynamic>{},
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> stopProcess({int gracePeriodSec = 10}) async {
    final response = await client.post(
      '/api/v1/admin/process:stop',
      data: <String, dynamic>{'grace_period_sec': gracePeriodSec},
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> restartProcess({
    int? gracePeriodSec,
    bool allowInterruptRunning = false,
  }) async {
    final response = await client.post(
      '/api/v1/admin/process:restart',
      data: <String, dynamic>{
        'grace_period_sec': ?gracePeriodSec,
        'allow_interrupt_running': allowInterruptRunning,
      },
    );
    return _asMap(response);
  }

  @override
  Future<List<Map<String, dynamic>>> processLogs({int tail = 200}) async {
    final response = await client.get(
      '/api/v1/admin/process/logs',
      queryParameters: <String, dynamic>{'tail': tail},
    );
    return _asMapList(response.dataMap?['lines']);
  }

  @override
  Future<List<Map<String, dynamic>>> connections() async {
    final response = await client.get('/api/v1/admin/connections');
    return _asMapList(response.dataMap?['connections']);
  }

  @override
  Future<Map<String, dynamic>> disconnectConnection(
    String connId, {
    bool revokeRefreshTokens = false,
  }) async {
    final response = await client.post(
      '/api/v1/admin/connections/$connId:disconnect',
      data: <String, dynamic>{'revoke_refresh_tokens': revokeRefreshTokens},
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> events({int limit = 100, int? beforeId}) async {
    final response = await client.get(
      '/api/v1/admin/events',
      queryParameters: <String, dynamic>{
        'limit': limit,
        'before_id': ?beforeId,
      },
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> diagnosticsExport() async {
    final response = await client.post(
      '/api/v1/admin/diagnostics:export',
      data: <String, dynamic>{},
    );
    return _asMap(response);
  }

  @override
  Future<List<int>> downloadDiagnostics(String downloadUrl) {
    return downloadBytes(downloadUrl);
  }

  @override
  Future<Map<String, dynamic>> resubscribeSession(String sessionId) async {
    final response = await client.post(
      '/api/v1/admin/sessions/$sessionId:resubscribe',
      data: <String, dynamic>{},
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> queues() async {
    final response = await client.get('/api/v1/admin/queues');
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> retryRiverJob(String riverJobId) async {
    final response = await client.post(
      '/api/v1/admin/queues/$riverJobId:retry',
      data: <String, dynamic>{},
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> selfUpdateStatus() async {
    final response = await client.get('/api/v1/admin/update');
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> checkSelfUpdate() async {
    final response = await client.post(
      '/api/v1/admin/update:check',
      data: const <String, dynamic>{},
      receiveTimeout: const Duration(seconds: 35),
    );
    return _asMap(response);
  }

  @override
  Future<Map<String, dynamic>> applySelfUpdate({
    String version = 'latest',
  }) async {
    final response = await client.post(
      '/api/v1/admin/update',
      data: <String, dynamic>{'version': version},
    );
    return _asMap(response);
  }
}

bool isAdminForbiddenError(Object error) {
  if (error is! GatewayApiException) return false;
  if (error.httpStatus == 403) return true;
  if (error.kind == ApiErrorKind.forbidden) return true;
  return forbiddenPermissionCodes.contains(error.code);
}

bool isProcessBusyError(Object error) {
  if (error is! GatewayApiException) return false;
  final reason = error.details?['reason'] ?? error.reason;
  if (reason == 'PROCESS_BUSY') return true;
  return error.code == 40901 && reason == 'PROCESS_BUSY';
}

List<Map<String, String>> busySessionsFromError(Object error) {
  if (error is! GatewayApiException) return const <Map<String, String>>[];
  final raw = error.details?['busy_sessions'];
  if (raw is! List) return const <Map<String, String>>[];
  final result = <Map<String, String>>[];
  for (final item in raw) {
    if (item is String) {
      result.add(<String, String>{'id': item, 'title': ''});
      continue;
    }
    if (item is Map) {
      final map = Map<String, dynamic>.from(item);
      result.add(<String, String>{
        'id': (map['id'] ?? map['session_id'] ?? '').toString(),
        'title': (map['title'] ?? map['name'] ?? '').toString(),
      });
    }
  }
  return result;
}

bool isRateLimitedError(Object error) {
  if (error is! GatewayApiException) return false;
  if (error.httpStatus == 429) return true;
  if (error.code >= 42900 && error.code < 43000) return true;
  return error.kind == ApiErrorKind.rateLimited ||
      error.kind == ApiErrorKind.rateLimitedBan;
}

String describeAdminError(Object error) {
  final l10n = L10n.current;
  if (error is GatewayApiException) {
    if (isAdminForbiddenError(error)) return l10n.adminForbiddenTitle;
    final msg = error.msg.trim();
    if (msg.isNotEmpty) return msg;
    return l10n.adminRequestFailedWithCode(error.code);
  }
  return error.toString();
}
