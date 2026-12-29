import 'package:ulid/ulid.dart';

import '../domain/project_models.dart';
import 'projects_data_source.dart';

/// 生成一次性的幂等键（ULID 26 字符）。调用方必须在命令创建时生成一次并在重试中复用。
String newProjectIdempotencyKey() => Ulid().toString();

/// 项目命令仓库：包装 [ProjectsDataSource]，负责为创建/更新命令补上固定幂等键。
class ProjectsRepository {
  ProjectsRepository(this._dataSource);

  final ProjectsDataSource _dataSource;

  ProjectsDataSource get dataSource => _dataSource;

  String newIdempotencyKey() => newProjectIdempotencyKey();

  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) {
    return _dataSource.listProjects(
      includeArchived: includeArchived,
      query: query,
    );
  }

  /// 传入 [idempotencyKey] 时原样复用；未传时在本次命令创建时生成一个固定键，
  /// 重试时由调用方持有并再次传入同一个键。
  Future<ProjectItem> createProject({
    required String root,
    List<String> additionalDirs = const <String>[],
    String? name,
    String? idempotencyKey,
  }) {
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey
        : newProjectIdempotencyKey();
    return _dataSource.createProject(
      root: root,
      additionalDirs: additionalDirs,
      name: name,
      idempotencyKey: key,
    );
  }

  Future<ProjectItem> updateProject({
    required String workspaceId,
    String? name,
    List<String>? additionalDirs,
    int? expectedMetadataRev,
    String? idempotencyKey,
  }) {
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey
        : newProjectIdempotencyKey();
    return _dataSource.updateProject(
      workspaceId: workspaceId,
      name: name,
      additionalDirs: additionalDirs,
      expectedMetadataRev: expectedMetadataRev,
      idempotencyKey: key,
    );
  }

  Future<ProjectItem> setPrimaryDir(String workspaceId, String path) {
    return _dataSource.setPrimaryDir(workspaceId, path);
  }

  Future<void> archiveProject(String workspaceId) {
    return _dataSource.archiveProject(workspaceId);
  }

  Future<void> restoreProject(String workspaceId) {
    return _dataSource.restoreProject(workspaceId);
  }

  Future<void> claimProject(String workspaceId, {String? ownerUserId}) {
    return _dataSource.claimProject(workspaceId, ownerUserId: ownerUserId);
  }

  Future<List<ProjectMemberItem>> listMembers(String workspaceId) {
    return _dataSource.listMembers(workspaceId);
  }

  Future<ProjectMemberItem> putMember(
    String workspaceId,
    String userId,
    String role,
  ) {
    return _dataSource.putMember(workspaceId, userId, role);
  }

  Future<void> removeMember(String workspaceId, String userId) {
    return _dataSource.removeMember(workspaceId, userId);
  }

  Future<JoinRequestItem> createJoinRequest(
    String workspaceId, {
    String? requestedRole,
    String? message,
    String? idempotencyKey,
  }) {
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey
        : newProjectIdempotencyKey();
    return _dataSource.createJoinRequest(
      workspaceId,
      requestedRole: requestedRole,
      message: message,
      idempotencyKey: key,
    );
  }

  Future<List<JoinRequestItem>> listJoinRequests(
    String workspaceId, {
    String? status,
  }) {
    return _dataSource.listJoinRequests(workspaceId, status: status);
  }

  Future<JoinRequestItem> approveJoinRequest(String requestId) {
    return _dataSource.approveJoinRequest(requestId);
  }

  Future<JoinRequestItem> rejectJoinRequest(String requestId) {
    return _dataSource.rejectJoinRequest(requestId);
  }

  Future<DirectoryBrowseResult> browseDirectory(String? path) {
    return _dataSource.browseDirectory(path);
  }

  Future<FsDirectoryEntry> createDirectory(String parentPath, String name) {
    return _dataSource.createDirectory(parentPath, name);
  }

  Future<FsHomeResult> fetchHome() {
    return _dataSource.fetchHome();
  }
}
