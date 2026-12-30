import 'package:kimi_client/features/sessions/sessions_feature.dart';

/// 轻量会话列表数据源 fake：按 workspace 返回预置 `SessionListItem`。
class FakeInlineSessionsDataSource implements SessionsListDataSource {
  FakeInlineSessionsDataSource({List<SessionListItem>? items})
    : items = <SessionListItem>[...?items];

  List<SessionListItem> items;
  int fetchCalls = 0;
  int failFetchTimes = 0;
  Object fetchError = Exception('sessions load failed');
  final List<String> fetchWorkspaceIds = <String>[];
  final List<String> markReadIds = <String>[];

  @override
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  }) async {
    fetchCalls++;
    fetchWorkspaceIds.add(workspaceId);
    if (failFetchTimes > 0) {
      failFetchTimes--;
      throw fetchError;
    }
    return SessionsFetchResult(
      items: items
          .where((item) => includeArchived || !item.isArchived)
          .toList(growable: false),
    );
  }

  @override
  Future<void> markRead(String sessionId) async {
    markReadIds.add(sessionId);
  }
}
