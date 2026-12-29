/// 聚合收件箱会话数据源（兼容上游 `kap-server` 与 Gateway 列表结构）。
library;

import '../../../core/api/host_api_client.dart';
import '../domain/inbox_models.dart';

/// 拉取单台主机的候选会话原始 map 列表。
typedef InboxFetchHost = Future<List<Map<String, dynamic>>> Function(
  InboxHostDescriptor host,
);

/// 按主机解析已建好（复用、不泄漏）的 [HostApiClient]。
typedef InboxApiClientResolver = HostApiClient Function(
  InboxHostDescriptor host,
);

Map<String, dynamic>? _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    try {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    } catch (_) {
      return null;
    }
  }
  return null;
}

void _injectWorkspace(
  Map<String, dynamic> session,
  String? workspaceId,
  String? workspaceName,
) {
  if (workspaceId != null && workspaceId.trim().isNotEmpty) {
    session.putIfAbsent('workspace_id', () => workspaceId.trim());
  }
  if (workspaceName != null && workspaceName.trim().isNotEmpty) {
    session.putIfAbsent('workspace_name', () => workspaceName.trim());
  }
}

List<Map<String, dynamic>> _collectSessionList(
  List<dynamic> rawList, {
  String? workspaceId,
  String? workspaceName,
}) {
  final result = <Map<String, dynamic>>[];
  for (final raw in rawList) {
    final map = _asMap(raw);
    if (map == null) continue;
    final copy = Map<String, dynamic>.from(map);
    _injectWorkspace(copy, workspaceId, workspaceName);
    result.add(copy);
  }
  return result;
}

List<Map<String, dynamic>> _collectGroupedList(
  List<dynamic> groups, {
  bool allowWorkspaceList = false,
}) {
  final result = <Map<String, dynamic>>[];
  for (final rawGroup in groups) {
    final group = _asMap(rawGroup);
    if (group == null) continue;
    final wsIdRaw =
        group['workspace_id'] ?? group['workspaceId'] ?? group['id'];
    final wsNameRaw =
        group['workspace_name'] ??
        group['workspaceName'] ??
        group['project_name'] ??
        group['name'];
    final wsId = wsIdRaw is String ? wsIdRaw : null;
    final wsName = wsNameRaw is String ? wsNameRaw : null;
    if (allowWorkspaceList) {
      final nested = group['sessions'] ?? group['items'];
      if (nested is List) {
        result.addAll(
          _collectSessionList(nested, workspaceId: wsId, workspaceName: wsName),
        );
      }
      continue;
    }
    final nested = group['sessions'] ?? group['items'];
    if (nested is List) {
      result.addAll(
        _collectSessionList(nested, workspaceId: wsId, workspaceName: wsName),
      );
    }
  }
  return result;
}

/// 解析 `GET /api/v1/sessions` 返回的 `data`：
/// - 裸 List；
/// - `{items: [...]}` / `{sessions: [...]}`；
/// - `{groups: [{workspace_id, sessions: [...]}]}`；
/// - `{by_workspace: {<wsId>: {sessions: [...]} | [...]}}`（含 List 形式）。
List<Map<String, dynamic>> parseInboxSessionsPayload(Object? data) {
  if (data is List) {
    return _collectSessionList(data);
  }
  final map = _asMap(data);
  if (map == null) return const <Map<String, dynamic>>[];

  final result = <Map<String, dynamic>>[];
  final items = map['items'] ?? map['sessions'];
  if (items is List) {
    result.addAll(_collectSessionList(items));
  }

  final groups = map['groups'];
  if (groups is List) {
    result.addAll(_collectGroupedList(groups));
  }

  final byWorkspace = map['by_workspace'] ?? map['byWorkspace'];
  if (byWorkspace is List) {
    result.addAll(_collectGroupedList(byWorkspace, allowWorkspaceList: true));
  } else if (byWorkspace is Map) {
    byWorkspace.forEach((rawKey, rawValue) {
      final wsId = rawKey is String ? rawKey : null;
      if (rawValue is List) {
        result.addAll(_collectSessionList(rawValue, workspaceId: wsId));
        return;
      }
      final entry = _asMap(rawValue);
      if (entry == null) return;
      final wsNameRaw =
          entry['workspace_name'] ??
          entry['workspaceName'] ??
          entry['project_name'] ??
          entry['name'];
      final wsName = wsNameRaw is String ? wsNameRaw : null;
      final nested = entry['sessions'] ?? entry['items'];
      if (nested is List) {
        result.addAll(
          _collectSessionList(nested, workspaceId: wsId, workspaceName: wsName),
        );
      }
    });
  }
  return result;
}

/// 生产 HTTP 实现：按 host 复用注入的 [HostApiClient] 请求会话列表。
class HttpInboxSessionFetcher {
  HttpInboxSessionFetcher({
    required this.clientResolver,
    this.apiPrefix = '/api/v1',
    this.pageSize = 100,
  });

  final InboxApiClientResolver clientResolver;
  final String apiPrefix;
  final int pageSize;

  Future<List<Map<String, dynamic>>> fetch(InboxHostDescriptor host) async {
    final client = clientResolver(host);
    final response = await client.get(
      '$apiPrefix/sessions',
      queryParameters: <String, dynamic>{'page_size': '$pageSize'},
    );
    return parseInboxSessionsPayload(response.data);
  }
}
