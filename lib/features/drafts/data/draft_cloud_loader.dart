import '../../../core/api/host_api_client.dart';

/// 云端草稿摘要加载器：返回 Gateway `GET /api/v1/drafts` 的 `data.drafts` 列表。
typedef DraftCloudLoader = Future<List<Map<String, dynamic>>> Function();

Map<String, dynamic>? _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

/// 生产实现：通过 [HostApiClient] 拉取云端草稿摘要。
///
/// 失败（网络错误、非 2xx、包络 code != 0）直接抛 [GatewayApiException]
/// 或格式异常，由 [DraftBoxController] 捕获降级为本地草稿展示。
class HttpDraftCloudLoader {
  HttpDraftCloudLoader(
    this._client, {
    this.scopeType,
    this.sessionId,
    String apiPrefix = '/api/v1',
  }) : _apiPrefix = apiPrefix.endsWith('/')
           ? apiPrefix.substring(0, apiPrefix.length - 1)
           : apiPrefix;

  final HostApiClient _client;
  final String? scopeType;
  final String? sessionId;
  final String _apiPrefix;

  Future<List<Map<String, dynamic>>> load() async {
    final query = <String, dynamic>{};
    if (scopeType != null && scopeType!.trim().isNotEmpty) {
      query['scope_type'] = scopeType!.trim();
    }
    if (sessionId != null && sessionId!.trim().isNotEmpty) {
      query['session_id'] = sessionId!.trim();
    }
    final response = await _client.get(
      '$_apiPrefix/drafts',
      queryParameters: query.isEmpty ? null : query,
    );
    final data = _asMap(response.data);
    final rawDrafts = data?['drafts'];
    if (rawDrafts is! List) return const <Map<String, dynamic>>[];
    final result = <Map<String, dynamic>>[];
    for (final entry in rawDrafts) {
      final map = _asMap(entry);
      if (map != null) result.add(map);
    }
    return result;
  }

  /// 适配 [DraftCloudLoader] 无参签名。
  Future<List<Map<String, dynamic>>> call() => load();
}
