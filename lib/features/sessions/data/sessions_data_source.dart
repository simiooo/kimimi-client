import 'package:kimi_protocol/kimi_protocol.dart';

import '../domain/session_models.dart';

/// 会话列表一页结果。
class SessionsFetchResult {
  const SessionsFetchResult({
    required this.items,
    this.hasMore = false,
    this.nextPageToken,
  });

  final List<SessionListItem> items;
  final bool hasMore;
  final String? nextPageToken;
}

/// 会话列表与已读状态数据源抽象。
abstract class SessionsListDataSource {
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  });

  /// 标记会话已读（Gateway `POST /sessions/{sid}:markRead`）。
  Future<void> markRead(String sessionId);
}

/// 基于注入 [TransportSender] 的会话列表生产实现。
///
/// 同时兼容上游 `kap-server` 扁平分页响应（`items` / `has_more` /
/// `next_page_token`）、按项目分组响应（`groups[].sessions`）与裸数组。
class HttpSessionsListDataSource implements SessionsListDataSource {
  HttpSessionsListDataSource(this._transport, {this.apiPrefix = '/api/v1'});

  /// 会话列表 GET 的硬超时上限，避免离线设备会话面板无限转圈。
  static const Duration listFetchTimeout = Duration(seconds: 10);

  final TransportSender _transport;
  final String apiPrefix;

  @override
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  }) async {
    final trimmedWs = workspaceId.trim();
    final trimmedQuery = query?.trim() ?? '';
    final params = <String, String>{
      if (trimmedWs.isNotEmpty) 'workspace_id': trimmedWs,
      'archived': includeArchived ? 'true' : 'false',
      if (trimmedQuery.isNotEmpty) 'query': trimmedQuery,
      if (pageToken != null && pageToken.trim().isNotEmpty)
        'page_token': pageToken.trim(),
      'page_size': '${pageSize ?? 50}',
      'sort': 'updated_at_desc',
    };
    final response = await _transport(
      'GET',
      '$apiPrefix/sessions',
      queryParameters: params,
      timeout: listFetchTimeout,
    );
    final data = unwrapEnvelope(response, operation: 'listSessions');
    return _parseResult(data, fallbackWorkspaceId: workspaceId);
  }

  @override
  Future<void> markRead(String sessionId) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/${Uri.encodeComponent(sessionId)}:markRead',
      body: const <String, dynamic>{},
    );
    unwrapEnvelope(response, operation: 'markRead');
  }

  SessionsFetchResult _parseResult(
    Object? data, {
    required String fallbackWorkspaceId,
  }) {
    if (data is List) {
      return SessionsFetchResult(items: _parseItems(data, fallbackWorkspaceId));
    }
    final map = asStringKeyedMap(data);
    if (map == null) return const SessionsFetchResult(items: []);
    final items = <SessionListItem>[];
    final rawItems = map['items'] ?? map['sessions'];
    if (rawItems is List) {
      items.addAll(_parseItems(rawItems, fallbackWorkspaceId));
    } else if (map['groups'] is List) {
      for (final group in map['groups'] as List) {
        final groupMap = asStringKeyedMap(group);
        if (groupMap == null) continue;
        final groupWs = groupMap['workspace_id'];
        final sessions = groupMap['sessions'];
        if (sessions is List) {
          items.addAll(
            _parseItems(
              sessions,
              groupWs is String && groupWs.isNotEmpty
                  ? groupWs
                  : fallbackWorkspaceId,
            ),
          );
        }
      }
    }
    final hasMore = map['has_more'] == true;
    final nextTokenRaw = map['next_page_token'] ?? map['page_token'];
    final nextToken = nextTokenRaw is String && nextTokenRaw.trim().isNotEmpty
        ? nextTokenRaw.trim()
        : null;
    return SessionsFetchResult(
      items: items,
      hasMore: hasMore,
      nextPageToken: nextToken,
    );
  }

  List<SessionListItem> _parseItems(
    List<dynamic> rawItems,
    String fallbackWorkspaceId,
  ) {
    final result = <SessionListItem>[];
    for (final raw in rawItems) {
      final map = asStringKeyedMap(raw);
      if (map == null) continue;
      final item = SessionListItem.fromJson(
        map,
        fallbackWorkspaceId: fallbackWorkspaceId,
      );
      if (item.id.trim().isEmpty) continue;
      result.add(item);
    }
    return result;
  }
}
