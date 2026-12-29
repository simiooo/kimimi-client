import 'dart:async';

import 'package:kimi_client/features/projects/projects_feature.dart';

class CreateProjectArgs {
  CreateProjectArgs({
    required this.root,
    required this.additionalDirs,
    required this.name,
    required this.idempotencyKey,
  });

  final String root;
  final List<String> additionalDirs;
  final String? name;
  final String? idempotencyKey;
}

class UpdateProjectArgs {
  UpdateProjectArgs({
    required this.workspaceId,
    required this.name,
    required this.additionalDirs,
    required this.expectedMetadataRev,
    required this.idempotencyKey,
  });

  final String workspaceId;
  final String? name;
  final List<String>? additionalDirs;
  final int? expectedMetadataRev;
  final String? idempotencyKey;
}

class FakeProjectsDataSource implements ProjectsDataSource {
  List<ProjectItem> projects = <ProjectItem>[];
  List<ProjectMemberItem> members = <ProjectMemberItem>[];
  List<JoinRequestItem> joinRequests = <JoinRequestItem>[];

  int listCalls = 0;
  final List<({bool includeArchived, String? query})> listArgs = [];
  final List<CreateProjectArgs> createArgs = <CreateProjectArgs>[];
  int createCalls = 0;
  final List<UpdateProjectArgs> updateArgs = <UpdateProjectArgs>[];
  int updateCalls = 0;
  final List<({String workspaceId, String path})> setPrimaryCalls = [];
  final List<String> archiveCalls = <String>[];
  final List<String> restoreCalls = <String>[];
  final List<({String workspaceId, String? ownerUserId})> claimCalls = [];
  final List<({String workspaceId, String userId, String role})>
  putMemberCalls = [];
  final List<({String workspaceId, String userId})> removeMemberCalls = [];
  final List<({String workspaceId, String? requestedRole, String? message})>
  createJoinRequestCalls = [];
  final List<({String workspaceId, String? status})> listJoinRequestsCalls = [];
  final List<String> approveCalls = <String>[];
  final List<String> rejectCalls = <String>[];
  final List<String?> browseCalls = <String?>[];
  final List<({String parentPath, String name})> createDirectoryCalls = [];

  int failListTimes = 0;
  Object listError = Exception('projects load failed');
  Object? createError;
  Object? updateError;
  Object? setPrimaryError;
  Object? archiveError;
  Object? restoreError;
  Object? claimError;
  Object? putMemberError;
  final Map<String, Object> putMemberErrors = <String, Object>{};
  Object? removeMemberError;
  Object? approveError;
  Object? rejectError;
  Object? browseError;
  int failBrowseTimes = 0;
  Object? createDirectoryError;
  Object? homeError;

  Completer<void>? createGate;
  Completer<void>? putMemberGate;
  Completer<void>? approveGate;

  ProjectItem? createdProjectResult;

  /// 目录浏览回调：允许测试按路径返回不同目录结构。
  Future<DirectoryBrowseResult> Function(String? path)? browseHandler;

  int homeCalls = 0;
  FsHomeResult homeResult = const FsHomeResult(
    home: '/home/user/projects',
    recentRoots: <String>['/home/user/projects'],
  );

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    listCalls++;
    listArgs.add((includeArchived: includeArchived, query: query));
    if (failListTimes > 0) {
      failListTimes--;
      throw listError;
    }
    final q = (query ?? '').trim().toLowerCase();
    return projects
        .where((p) => includeArchived || !p.archived)
        .where(
          (p) =>
              q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              p.root.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<ProjectItem> createProject({
    required String root,
    List<String> additionalDirs = const <String>[],
    String? name,
    String? idempotencyKey,
  }) async {
    createCalls++;
    createArgs.add(
      CreateProjectArgs(
        root: root,
        additionalDirs: List<String>.of(additionalDirs),
        name: name,
        idempotencyKey: idempotencyKey,
      ),
    );
    if (createGate != null) await createGate!.future;
    if (createError != null) throw createError!;
    final created =
        createdProjectResult ??
        ProjectItem(
          workspaceId: 'ws-created-$createCalls',
          projectId: 'ws-created-$createCalls',
          name: name ?? directoryBasename(root),
          root: root,
          additionalDirs: List<String>.of(additionalDirs),
          claimed: true,
          isMember: true,
          myRole: 'owner',
        );
    projects = <ProjectItem>[...projects, created];
    return created;
  }

  @override
  Future<ProjectItem> updateProject({
    required String workspaceId,
    String? name,
    List<String>? additionalDirs,
    int? expectedMetadataRev,
    String? idempotencyKey,
  }) async {
    updateCalls++;
    updateArgs.add(
      UpdateProjectArgs(
        workspaceId: workspaceId,
        name: name,
        additionalDirs: additionalDirs == null
            ? null
            : List<String>.of(additionalDirs),
        expectedMetadataRev: expectedMetadataRev,
        idempotencyKey: idempotencyKey,
      ),
    );
    if (updateError != null) throw updateError!;
    final index = projects.indexWhere((p) => p.workspaceId == workspaceId);
    final current = index >= 0
        ? projects[index]
        : ProjectItem(workspaceId: workspaceId);
    final updated = current.copyWith(
      name: name ?? current.name,
      additionalDirs: additionalDirs ?? current.additionalDirs,
    );
    if (index >= 0) {
      final next = List<ProjectItem>.of(projects)..[index] = updated;
      projects = next;
    }
    return updated;
  }

  @override
  Future<ProjectItem> setPrimaryDir(String workspaceId, String path) async {
    setPrimaryCalls.add((workspaceId: workspaceId, path: path));
    if (setPrimaryError != null) throw setPrimaryError!;
    final index = projects.indexWhere((p) => p.workspaceId == workspaceId);
    final current = index >= 0
        ? projects[index]
        : ProjectItem(workspaceId: workspaceId, root: path);
    final normPath = normalizeDirPath(path);
    final nextDirs = <String>[
      for (final dir in current.additionalDirs)
        if (normalizeDirPath(dir) != normPath) dir,
      if (current.root.isNotEmpty && normalizeDirPath(current.root) != normPath)
        current.root,
    ];
    final updated = current.copyWith(
      root: path,
      additionalDirs: nextDirs,
      existingSessionsCwdUnchanged: true,
    );
    if (index >= 0) {
      final next = List<ProjectItem>.of(projects)..[index] = updated;
      projects = next;
    }
    return updated;
  }

  @override
  Future<void> archiveProject(String workspaceId) async {
    archiveCalls.add(workspaceId);
    if (archiveError != null) throw archiveError!;
    projects = [
      for (final p in projects)
        if (p.workspaceId == workspaceId) p.copyWith(archived: true) else p,
    ];
  }

  @override
  Future<void> restoreProject(String workspaceId) async {
    restoreCalls.add(workspaceId);
    if (restoreError != null) throw restoreError!;
    projects = [
      for (final p in projects)
        if (p.workspaceId == workspaceId) p.copyWith(archived: false) else p,
    ];
  }

  @override
  Future<void> claimProject(String workspaceId, {String? ownerUserId}) async {
    claimCalls.add((workspaceId: workspaceId, ownerUserId: ownerUserId));
    if (claimError != null) throw claimError!;
    projects = [
      for (final p in projects)
        if (p.workspaceId == workspaceId)
          p.copyWith(
            claimed: true,
            unclaimed: false,
            isMember: true,
            myRole: 'owner',
          )
        else
          p,
    ];
  }

  @override
  Future<List<ProjectMemberItem>> listMembers(String workspaceId) async {
    return List<ProjectMemberItem>.of(members);
  }

  @override
  Future<ProjectMemberItem> putMember(
    String workspaceId,
    String userId,
    String role,
  ) async {
    putMemberCalls.add((workspaceId: workspaceId, userId: userId, role: role));
    if (putMemberGate != null) await putMemberGate!.future;
    final error = putMemberErrors[userId] ?? putMemberError;
    if (error != null) throw error;
    final index = members.indexWhere((m) => m.userId == userId);
    final updated = index >= 0
        ? members[index].copyWith(role: role)
        : ProjectMemberItem(
            workspaceId: workspaceId,
            userId: userId,
            username: userId,
            role: role,
          );
    if (index >= 0) {
      final next = List<ProjectMemberItem>.of(members)..[index] = updated;
      members = next;
    } else {
      members = <ProjectMemberItem>[...members, updated];
    }
    return updated;
  }

  @override
  Future<void> removeMember(String workspaceId, String userId) async {
    removeMemberCalls.add((workspaceId: workspaceId, userId: userId));
    if (removeMemberError != null) throw removeMemberError!;
    members = members.where((m) => m.userId != userId).toList();
  }

  @override
  Future<JoinRequestItem> createJoinRequest(
    String workspaceId, {
    String? requestedRole,
    String? message,
    String? idempotencyKey,
  }) async {
    createJoinRequestCalls.add((
      workspaceId: workspaceId,
      requestedRole: requestedRole,
      message: message,
    ));
    return JoinRequestItem(
      id: 'req-new',
      workspaceId: workspaceId,
      requesterUserId: 'me',
      requestedRole: requestedRole ?? 'viewer',
      message: message ?? '',
      status: 'pending',
      createdAtMs: 1000,
    );
  }

  @override
  Future<List<JoinRequestItem>> listJoinRequests(
    String workspaceId, {
    String? status,
  }) async {
    listJoinRequestsCalls.add((workspaceId: workspaceId, status: status));
    if (status == null || status.isEmpty) {
      return List<JoinRequestItem>.of(joinRequests);
    }
    return joinRequests.where((r) => r.status == status).toList();
  }

  @override
  Future<JoinRequestItem> approveJoinRequest(String requestId) async {
    approveCalls.add(requestId);
    if (approveGate != null) await approveGate!.future;
    if (approveError != null) throw approveError!;
    final index = joinRequests.indexWhere((r) => r.id == requestId);
    final current = index >= 0
        ? joinRequests[index]
        : JoinRequestItem(id: requestId, workspaceId: '', status: 'pending');
    final updated = current.copyWith(status: 'approved');
    if (index >= 0) {
      final next = List<JoinRequestItem>.of(joinRequests)..[index] = updated;
      joinRequests = next;
    }
    final existing = members.indexWhere(
      (m) => m.userId == current.requesterUserId,
    );
    if (existing < 0 && current.requesterUserId.isNotEmpty) {
      members = <ProjectMemberItem>[
        ...members,
        ProjectMemberItem(
          workspaceId: current.workspaceId,
          userId: current.requesterUserId,
          username: current.username,
          displayName: current.displayName,
          role: current.requestedRole,
        ),
      ];
    }
    return updated;
  }

  @override
  Future<JoinRequestItem> rejectJoinRequest(String requestId) async {
    rejectCalls.add(requestId);
    if (rejectError != null) throw rejectError!;
    final index = joinRequests.indexWhere((r) => r.id == requestId);
    final current = index >= 0
        ? joinRequests[index]
        : JoinRequestItem(id: requestId, workspaceId: '', status: 'pending');
    final updated = current.copyWith(status: 'rejected');
    if (index >= 0) {
      final next = List<JoinRequestItem>.of(joinRequests)..[index] = updated;
      joinRequests = next;
    }
    return updated;
  }

  @override
  Future<DirectoryBrowseResult> browseDirectory(String? path) async {
    browseCalls.add(path);
    if (failBrowseTimes > 0) {
      failBrowseTimes--;
      throw browseError ?? Exception('browse failed');
    }
    if (browseHandler != null) return browseHandler!(path);
    return DirectoryBrowseResult(path: path ?? '/home/user/projects');
  }

  @override
  Future<FsDirectoryEntry> createDirectory(
    String parentPath,
    String name,
  ) async {
    createDirectoryCalls.add((parentPath: parentPath, name: name));
    if (createDirectoryError != null) throw createDirectoryError!;
    final parent = normalizeDirPath(parentPath);
    return FsDirectoryEntry(
      name: name,
      path: parent.isEmpty ? name : '$parent/$name',
      isDir: true,
    );
  }

  @override
  Future<FsHomeResult> fetchHome() async {
    homeCalls++;
    if (homeError != null) throw homeError!;
    return homeResult;
  }
}
