import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../l10n/l10n.dart';
import '../domain/project_models.dart';

/// 项目模块统一异常，携带业务 `code`、`msg` 与 `details`。
class ProjectsApiException implements Exception {
  const ProjectsApiException({
    required this.code,
    required this.msg,
    this.httpStatus,
    this.details,
  });

  final int code;
  final String msg;
  final int? httpStatus;
  final Map<String, dynamic>? details;

  String? get reason {
    final raw = details?['reason'];
    return raw is String ? raw : null;
  }

  /// 40006 WORKSPACE_DUPLICATE_DIR。
  bool get isDuplicateDir =>
      code == 40006 || reason == 'WORKSPACE_DUPLICATE_DIR';

  /// 42007 PATH_FORBIDDEN（目录不在允许访问范围内）。
  bool get isPathForbidden => code == 42007 || reason == 'PATH_FORBIDDEN';

  /// 最后一个 owner 不得降级/移除（Gateway: 42003 FIELD_CONFLICT + reason LAST_OWNER）。
  bool get isLastOwner =>
      reason == 'LAST_OWNER' ||
      (code == 42003 && msg.toLowerCase().contains('last project owner'));

  bool get isTenantForbidden => code == 42010 || reason == 'TENANT_FORBIDDEN';

  bool get isNotFound => code == 40409 || code == 40410 || code == 40401;

  @override
  String toString() =>
      'ProjectsApiException(code: $code, msg: $msg, '
      'httpStatus: $httpStatus, details: $details)';
}

/// 将任意异常转换为可直接展示的错误文案。
String projectsErrorText(Object error) {
  final l10n = L10n.current;
  if (error is ProjectsApiException) {
    if (error.isDuplicateDir) return l10n.projErrorDuplicateDir;
    if (error.isPathForbidden) return l10n.projErrorPathForbidden;
    if (error.isLastOwner) return l10n.projErrorLastOwner;
    final msg = error.msg.trim();
    if (msg.isNotEmpty) return msg;
    return l10n.projErrorRequestFailed(error.code);
  }
  if (error is CommandException) {
    final msg = error.message.trim();
    if (msg.isNotEmpty) return msg;
    return l10n.projErrorRequestFailed(error.code);
  }
  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length);
  }
  return text;
}

Map<String, dynamic>? _stringKeyedMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

String _textOf(Object? raw) => raw == null ? '' : raw.toString();

/// 解包 Gateway / 上游响应信封，成功返回 `data`，失败抛 [ProjectsApiException]。
Object? unwrapProjectsResponse(
  TransportResponse response, {
  String? operation,
}) {
  final map = _stringKeyedMap(response.body);
  if (map != null) {
    final rawCode = map['code'];
    if (rawCode is int) {
      if (rawCode != 0) {
        throw ProjectsApiException(
          code: rawCode,
          msg: _textOf(map['msg'] ?? map['message']).isEmpty
              ? 'request failed with code $rawCode'
              : _textOf(map['msg'] ?? map['message']),
          httpStatus: response.statusCode,
          details: _stringKeyedMap(map['details']),
        );
      }
      if (response.statusCode >= 400) {
        throw ProjectsApiException(
          code: rawCode,
          msg: _textOf(map['msg']).isEmpty
              ? 'HTTP ${response.statusCode}'
              : _textOf(map['msg']),
          httpStatus: response.statusCode,
          details: _stringKeyedMap(map['details']),
        );
      }
      return map.containsKey('data') ? map['data'] : map;
    }
    if (response.statusCode >= 400) {
      throw ProjectsApiException(
        code: rawCode is num ? rawCode.toInt() : -1,
        msg: _textOf(map['msg'] ?? map['message']).isEmpty
            ? 'HTTP ${response.statusCode}'
            : _textOf(map['msg'] ?? map['message']),
        httpStatus: response.statusCode,
        details: _stringKeyedMap(map['details']),
      );
    }
    return map;
  }
  if (response.statusCode >= 400) {
    final bodyText = _textOf(response.body).trim();
    throw ProjectsApiException(
      code: -1,
      msg: bodyText.isEmpty ? 'HTTP ${response.statusCode}' : bodyText,
      httpStatus: response.statusCode,
    );
  }
  return response.body;
}

/// 项目、成员、加入申请与目录浏览的数据源抽象（便于测试注入 fake）。
abstract class ProjectsDataSource {
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  });

  Future<ProjectItem> createProject({
    required String root,
    List<String> additionalDirs = const <String>[],
    String? name,
    String? idempotencyKey,
  });

  Future<ProjectItem> updateProject({
    required String workspaceId,
    String? name,
    List<String>? additionalDirs,
    int? expectedMetadataRev,
    String? idempotencyKey,
  });

  Future<ProjectItem> setPrimaryDir(String workspaceId, String path);

  Future<void> archiveProject(String workspaceId);

  Future<void> restoreProject(String workspaceId);

  Future<void> claimProject(String workspaceId, {String? ownerUserId});

  Future<List<ProjectMemberItem>> listMembers(String workspaceId);

  Future<ProjectMemberItem> putMember(
    String workspaceId,
    String userId,
    String role,
  );

  Future<void> removeMember(String workspaceId, String userId);

  Future<JoinRequestItem> createJoinRequest(
    String workspaceId, {
    String? requestedRole,
    String? message,
    String? idempotencyKey,
  });

  Future<List<JoinRequestItem>> listJoinRequests(
    String workspaceId, {
    String? status,
  });

  Future<JoinRequestItem> approveJoinRequest(String requestId);

  Future<JoinRequestItem> rejectJoinRequest(String requestId);

  Future<DirectoryBrowseResult> browseDirectory(String? path);

  Future<FsDirectoryEntry> createDirectory(String parentPath, String name);

  Future<FsHomeResult> fetchHome();
}

/// 基于注入 [TransportSender] 的生产 HTTP 实现。
///
/// 请求路径严格对齐 Gateway `internal/projects/handler.go` 注册的路由，
/// `Idempotency-Key` 头仅在调用方传入非空值时透传。
class HttpProjectsDataSource implements ProjectsDataSource {
  HttpProjectsDataSource(this._transport, {this.apiPrefix = '/api/v1'});

  final TransportSender _transport;
  final String apiPrefix;

  static String _enc(String value) => Uri.encodeComponent(value);

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    String? idempotencyKey,
    Map<String, String>? queryParameters,
  }) async {
    final headers = <String, String>{};
    if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey.trim();
    }
    final response = await _transport(
      method,
      path,
      body: body,
      headers: headers.isEmpty ? null : headers,
      queryParameters: queryParameters,
    );
    return unwrapProjectsResponse(response, operation: '$method $path');
  }

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    final trimmedQuery = query?.trim() ?? '';
    final data = await _send(
      'GET',
      '$apiPrefix/projects',
      queryParameters: <String, String>{
        'include_archived': includeArchived ? 'true' : 'false',
        if (trimmedQuery.isNotEmpty) 'query': trimmedQuery,
      },
    );
    final items = <ProjectItem>[];
    if (data is List) {
      for (final raw in data) {
        final map = _stringKeyedMap(raw);
        if (map != null) items.add(ProjectItem.fromJson(map));
      }
    } else {
      final map = _stringKeyedMap(data);
      final rawList = map?['projects'] ?? map?['items'];
      if (rawList is List) {
        for (final raw in rawList) {
          final itemMap = _stringKeyedMap(raw);
          if (itemMap != null) items.add(ProjectItem.fromJson(itemMap));
        }
      }
    }
    return items;
  }

  @override
  Future<ProjectItem> createProject({
    required String root,
    List<String> additionalDirs = const <String>[],
    String? name,
    String? idempotencyKey,
  }) async {
    final trimmedName = name?.trim() ?? '';
    final body = <String, dynamic>{
      'root': root,
      if (additionalDirs.isNotEmpty) 'additional_dirs': additionalDirs,
      if (trimmedName.isNotEmpty) 'name': trimmedName,
    };
    final data = await _send(
      'POST',
      '$apiPrefix/projects',
      body: body,
      idempotencyKey: idempotencyKey,
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidCreateResponse,
      );
    }
    return ProjectItem.fromJson(map);
  }

  @override
  Future<ProjectItem> updateProject({
    required String workspaceId,
    String? name,
    List<String>? additionalDirs,
    int? expectedMetadataRev,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      'additional_dirs': ?additionalDirs,
      'metadata_rev': ?expectedMetadataRev,
    };
    final data = await _send(
      'PATCH',
      '$apiPrefix/projects/${_enc(workspaceId)}',
      body: body,
      idempotencyKey: idempotencyKey,
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidUpdateResponse,
      );
    }
    return ProjectItem.fromJson(map);
  }

  @override
  Future<ProjectItem> setPrimaryDir(String workspaceId, String path) async {
    final data = await _send(
      'POST',
      '$apiPrefix/projects/${_enc(workspaceId)}:primary',
      body: <String, dynamic>{'path': path},
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidPrimaryDirResponse,
      );
    }
    return ProjectItem.fromJson(map);
  }

  @override
  Future<void> archiveProject(String workspaceId) async {
    await _send('POST', '$apiPrefix/projects/${_enc(workspaceId)}:archive');
  }

  @override
  Future<void> restoreProject(String workspaceId) async {
    await _send('POST', '$apiPrefix/projects/${_enc(workspaceId)}:restore');
  }

  @override
  Future<void> claimProject(String workspaceId, {String? ownerUserId}) async {
    await _send(
      'POST',
      '$apiPrefix/projects/${_enc(workspaceId)}:claim',
      body: <String, dynamic>{
        if (ownerUserId != null && ownerUserId.trim().isNotEmpty)
          'owner_user_id': ownerUserId.trim(),
      },
    );
  }

  @override
  Future<List<ProjectMemberItem>> listMembers(String workspaceId) async {
    final data = await _send(
      'GET',
      '$apiPrefix/projects/${_enc(workspaceId)}/members',
    );
    final map = _stringKeyedMap(data);
    final rawList = map?['members'];
    final members = <ProjectMemberItem>[];
    if (rawList is List) {
      for (final raw in rawList) {
        final itemMap = _stringKeyedMap(raw);
        if (itemMap != null) {
          members.add(ProjectMemberItem.fromJson(itemMap));
        }
      }
    }
    return members;
  }

  @override
  Future<ProjectMemberItem> putMember(
    String workspaceId,
    String userId,
    String role,
  ) async {
    final data = await _send(
      'PUT',
      '$apiPrefix/projects/${_enc(workspaceId)}/members/${_enc(userId)}',
      body: <String, dynamic>{'role': role},
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      return ProjectMemberItem(
        workspaceId: workspaceId,
        userId: userId,
        role: role,
      );
    }
    final parsed = ProjectMemberItem.fromJson(map);
    return parsed.copyWith(
      workspaceId: parsed.workspaceId.isEmpty
          ? workspaceId
          : parsed.workspaceId,
      userId: parsed.userId.isEmpty ? userId : parsed.userId,
      role: parsed.role.isEmpty ? role : parsed.role,
    );
  }

  @override
  Future<void> removeMember(String workspaceId, String userId) async {
    await _send(
      'DELETE',
      '$apiPrefix/projects/${_enc(workspaceId)}/members/${_enc(userId)}',
    );
  }

  @override
  Future<JoinRequestItem> createJoinRequest(
    String workspaceId, {
    String? requestedRole,
    String? message,
    String? idempotencyKey,
  }) async {
    final data = await _send(
      'POST',
      '$apiPrefix/projects/${_enc(workspaceId)}/join-requests',
      body: <String, dynamic>{
        if (requestedRole != null && requestedRole.trim().isNotEmpty)
          'requested_role': requestedRole.trim(),
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
      idempotencyKey: idempotencyKey,
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidJoinRequestResponse,
      );
    }
    return JoinRequestItem.fromJson(map);
  }

  @override
  Future<List<JoinRequestItem>> listJoinRequests(
    String workspaceId, {
    String? status,
  }) async {
    final trimmedStatus = status?.trim() ?? '';
    final data = await _send(
      'GET',
      '$apiPrefix/projects/${_enc(workspaceId)}/join-requests',
      queryParameters: <String, String>{
        if (trimmedStatus.isNotEmpty) 'status': trimmedStatus,
      },
    );
    final map = _stringKeyedMap(data);
    final rawList = map?['requests'] ?? map?['items'];
    final requests = <JoinRequestItem>[];
    if (rawList is List) {
      for (final raw in rawList) {
        final itemMap = _stringKeyedMap(raw);
        if (itemMap != null) {
          requests.add(JoinRequestItem.fromJson(itemMap));
        }
      }
    }
    return requests;
  }

  @override
  Future<JoinRequestItem> approveJoinRequest(String requestId) {
    return _resolveJoinRequest('approve', requestId);
  }

  @override
  Future<JoinRequestItem> rejectJoinRequest(String requestId) {
    return _resolveJoinRequest('reject', requestId);
  }

  Future<JoinRequestItem> _resolveJoinRequest(
    String action,
    String requestId,
  ) async {
    final data = await _send(
      'POST',
      '$apiPrefix/join-requests/${_enc(requestId)}:$action',
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidJoinRequestResponse,
      );
    }
    return JoinRequestItem.fromJson(map);
  }

  @override
  Future<DirectoryBrowseResult> browseDirectory(String? path) async {
    final trimmed = path?.trim() ?? '';
    final data = await _send(
      'GET',
      '$apiPrefix/fs::browse',
      queryParameters: <String, String>{
        if (trimmed.isNotEmpty) 'path': trimmed,
      },
    );
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidBrowseResponse,
      );
    }
    return DirectoryBrowseResult.fromJson(map);
  }

  @override
  Future<FsDirectoryEntry> createDirectory(
    String parentPath,
    String name,
  ) async {
    final parent = normalizeDirPath(parentPath);
    final trimmedName = name.trim();
    final fullPath = parent.isEmpty || parent == '/'
        ? '$parent$trimmedName'
        : '$parent/$trimmedName';
    final data = await _send(
      'POST',
      '$apiPrefix/fs::mkdir',
      body: <String, dynamic>{'path': fullPath},
    );
    final map = _stringKeyedMap(data);
    final returnedPath = map?['path']?.toString() ?? '';
    return FsDirectoryEntry(
      name: trimmedName,
      path: returnedPath.isEmpty ? fullPath : returnedPath,
      isDir: true,
    );
  }

  @override
  Future<FsHomeResult> fetchHome() async {
    final data = await _send('GET', '$apiPrefix/fs::home');
    final map = _stringKeyedMap(data);
    if (map == null) {
      throw ProjectsApiException(
        code: -1,
        msg: L10n.current.projInvalidHomeResponse,
      );
    }
    return FsHomeResult.fromJson(map);
  }
}
