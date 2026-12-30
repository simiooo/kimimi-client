import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';

/// 直连模式下的轻量项目数据源：只读上游 `/api/v1/workspaces` 列表。
///
/// 团队项目的创建、成员与目录管理由协同模式提供；直连模式调用写方法时
/// 抛出可展示的中文 [ProjectsApiException]，页面层会先展示引导提示。
class DirectProjectsDataSource implements ProjectsDataSource {
  DirectProjectsDataSource(this._client, {this.apiPrefix = '/api/v1'});

  final HostApiClient _client;
  final String apiPrefix;

  ProjectsApiException get _unsupported =>
      ProjectsApiException(code: -1, msg: L10n.current.shellProjectsCollabHint);

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    final response = await _client.get('$apiPrefix/workspaces');
    final data = response.data;
    var rawList = <dynamic>[];
    if (data is List) {
      rawList = data;
    } else {
      final map = _asMap(data);
      final items = map?['workspaces'] ?? map?['items'];
      if (items is List) rawList = items;
    }
    final trimmed = query?.trim().toLowerCase() ?? '';
    final result = <ProjectItem>[];
    for (final raw in rawList) {
      final map = _asMap(raw);
      if (map == null) continue;
      final id =
          (map['workspace_id'] ?? map['id'] ?? map['workspaceId'])
              ?.toString()
              .trim() ??
          '';
      if (id.isEmpty) continue;
      final name = (map['name'] ?? map['title'] ?? '').toString();
      final root = (map['root'] ?? map['path'] ?? '').toString();
      final archived = map['archived'] == true;
      if (archived && !includeArchived) continue;
      if (trimmed.isNotEmpty &&
          !'$name\n$root'.toLowerCase().contains(trimmed)) {
        continue;
      }
      result.add(
        ProjectItem(
          workspaceId: id,
          projectId: (map['project_id'] ?? id).toString(),
          name: name,
          root: root,
          archived: archived,
          claimed: true,
          isMember: true,
          myRole: 'owner',
        ),
      );
    }
    return result;
  }

  @override
  Future<ProjectItem> createProject({
    required String root,
    List<String> additionalDirs = const <String>[],
    String? name,
    String? idempotencyKey,
  }) => Future<ProjectItem>.error(_unsupported);

  @override
  Future<ProjectItem> updateProject({
    required String workspaceId,
    String? name,
    List<String>? additionalDirs,
    int? expectedMetadataRev,
    String? idempotencyKey,
  }) => Future<ProjectItem>.error(_unsupported);

  @override
  Future<ProjectItem> setPrimaryDir(String workspaceId, String path) =>
      Future<ProjectItem>.error(_unsupported);

  @override
  Future<void> archiveProject(String workspaceId) =>
      Future<void>.error(_unsupported);

  @override
  Future<void> restoreProject(String workspaceId) =>
      Future<void>.error(_unsupported);

  @override
  Future<void> claimProject(String workspaceId, {String? ownerUserId}) =>
      Future<void>.error(_unsupported);

  @override
  Future<List<ProjectMemberItem>> listMembers(String workspaceId) =>
      Future<List<ProjectMemberItem>>.error(_unsupported);

  @override
  Future<ProjectMemberItem> putMember(
    String workspaceId,
    String userId,
    String role,
  ) => Future<ProjectMemberItem>.error(_unsupported);

  @override
  Future<void> removeMember(String workspaceId, String userId) =>
      Future<void>.error(_unsupported);

  @override
  Future<JoinRequestItem> createJoinRequest(
    String workspaceId, {
    String? requestedRole,
    String? message,
    String? idempotencyKey,
  }) => Future<JoinRequestItem>.error(_unsupported);

  @override
  Future<List<JoinRequestItem>> listJoinRequests(
    String workspaceId, {
    String? status,
  }) => Future<List<JoinRequestItem>>.error(_unsupported);

  @override
  Future<JoinRequestItem> approveJoinRequest(String requestId) =>
      Future<JoinRequestItem>.error(_unsupported);

  @override
  Future<JoinRequestItem> rejectJoinRequest(String requestId) =>
      Future<JoinRequestItem>.error(_unsupported);

  @override
  Future<DirectoryBrowseResult> browseDirectory(String? path) =>
      Future<DirectoryBrowseResult>.error(_unsupported);

  @override
  Future<FsDirectoryEntry> createDirectory(String parentPath, String name) =>
      Future<FsDirectoryEntry>.error(_unsupported);

  @override
  Future<FsHomeResult> fetchHome() => Future<FsHomeResult>.error(_unsupported);
}
