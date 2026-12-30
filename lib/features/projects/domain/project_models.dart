/// 项目、成员、加入申请与宿主目录浏览的不可变 UI 数据模型。
library;

import '../../../l10n/l10n.dart';

int _asInt(Object? raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

bool _asBool(Object? raw, {bool fallback = false}) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

String _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

List<String> _asStringList(Object? raw) {
  if (raw is! List) return const <String>[];
  final result = <String>[];
  for (final item in raw) {
    final text = _asString(item).trim();
    if (text.isNotEmpty) result.add(text);
  }
  return result;
}

Map<String, dynamic>? asJsonMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

/// 去掉目录末尾多余的 `/`（保留根 `/`），用于重复目录比较。
String normalizeDirPath(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return value;
  value = value.replaceAll(RegExp(r'/+'), '/');
  while (value.length > 1 && value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  return value;
}

/// 成员角色展示短标签（wire 值保持原样）。
String roleLabel(String role, [AppLocalizations? l10n]) {
  final copy = l10n ?? L10n.current;
  switch (role.trim().toLowerCase()) {
    case 'owner':
      return copy.projRoleOwner;
    case 'editor':
      return copy.projRoleEditor;
    case 'viewer':
      return copy.projRoleViewer;
    case 'admin':
      return copy.projRoleAdmin;
    case 'none':
      return copy.projRoleNone;
    default:
      final trimmed = role.trim();
      return trimmed.isEmpty ? copy.projRoleMember : trimmed;
  }
}

/// 取目录 basename，用于项目未命名时的展示回退。
String directoryBasename(String raw) {
  final normalized = normalizeDirPath(raw);
  if (normalized.isEmpty) return '';
  if (normalized == '/') return '/';
  final index = normalized.lastIndexOf('/');
  if (index < 0) return normalized;
  final tail = normalized.substring(index + 1);
  return tail.isEmpty ? normalized : tail;
}

/// 项目聚合活动投影（对应 Gateway `ProjectActivity`）。
class ProjectActivity {
  const ProjectActivity({
    this.approvals = 0,
    this.questions = 0,
    this.running = 0,
    this.compacting = 0,
    this.background = 0,
    this.unread = 0,
    this.failed = 0,
  });

  factory ProjectActivity.fromJson(Map<String, dynamic> json) {
    return ProjectActivity(
      approvals: _asInt(json['approvals']),
      questions: _asInt(json['questions']),
      running: _asInt(json['running']),
      compacting: _asInt(json['compacting']),
      background: _asInt(json['background']),
      unread: _asInt(json['unread']),
      failed: _asInt(json['failed']),
    );
  }

  final int approvals;
  final int questions;
  final int running;
  final int compacting;
  final int background;
  final int unread;
  final int failed;

  bool get hasAnyActivity =>
      approvals > 0 ||
      questions > 0 ||
      running > 0 ||
      compacting > 0 ||
      background > 0 ||
      unread > 0 ||
      failed > 0;
}

/// 项目列表项（对齐 Gateway `ProjectSummary`）。
class ProjectItem {
  const ProjectItem({
    required this.workspaceId,
    this.hostId = '',
    this.projectId = '',
    this.name = '',
    this.customName = '',
    this.root = '',
    this.additionalDirs = const <String>[],
    this.archived = false,
    this.claimed = false,
    this.isMember = false,
    this.unclaimed = false,
    this.myRole = 'none',
    this.sessionCount = 0,
    this.busySessionCount = 0,
    this.pendingInteractionCount = 0,
    this.aggregateActivity,
    this.iconBadge = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
    this.hasDraft = false,
    this.existingSessionsCwdUnchanged = false,
  });

  factory ProjectItem.fromJson(Map<String, dynamic> json) {
    final activityMap = asJsonMap(json['aggregate_activity']);
    return ProjectItem(
      workspaceId: _asString(json['workspace_id']),
      hostId: _asString(json['host_id'] ?? json['hostId']),
      projectId: _asString(json['project_id']),
      name: _asString(json['name']),
      customName: _asString(json['custom_name']),
      root: _asString(json['root']),
      additionalDirs: _asStringList(json['additional_dirs']),
      archived: _asBool(json['archived']),
      claimed: _asBool(json['claimed']),
      isMember: _asBool(json['is_member']),
      unclaimed: _asBool(json['unclaimed']),
      myRole: _asString(json['my_role']).isEmpty
          ? 'none'
          : _asString(json['my_role']),
      sessionCount: _asInt(json['session_count']),
      busySessionCount: _asInt(
        json['busy_session_count'] ?? activityMap?['running'],
      ),
      pendingInteractionCount: _asInt(
        json['pending_interaction_count'] ??
            activityMap?['approvals'] ??
            activityMap?['questions'],
      ),
      aggregateActivity: activityMap == null
          ? null
          : ProjectActivity.fromJson(activityMap),
      iconBadge: _asString(json['icon_badge']),
      createdAtMs: _asInt(json['created_at_ms']),
      updatedAtMs: _asInt(json['updated_at_ms']),
      existingSessionsCwdUnchanged: _asBool(
        json['existing_sessions_cwd_unchanged'],
      ),
    );
  }

  final String workspaceId;

  /// 项目所属电脑（Host）的 hostId；为空表示旧单数据源回退模式。
  final String hostId;
  final String projectId;
  final String name;
  final String customName;
  final String root;
  final List<String> additionalDirs;
  final bool archived;
  final bool claimed;
  final bool isMember;
  final bool unclaimed;
  final String myRole;
  final int sessionCount;
  final int busySessionCount;
  final int pendingInteractionCount;
  final ProjectActivity? aggregateActivity;
  final String iconBadge;
  final int createdAtMs;
  final int updatedAtMs;

  /// 本地草稿摘要命中标记（由列表 provider 合并草稿查询结果写入）。
  final bool hasDraft;

  /// 仅 SetPrimaryDir 响应携带：老会话 cwd 锚点保持不变。
  final bool existingSessionsCwdUnchanged;

  /// 展示名：未命名时回退为 root 的目录 basename。
  String get displayName {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final base = directoryBasename(root);
    return base.isEmpty ? L10n.current.projUntitled : base;
  }

  bool get isOwnerOrAdmin => myRole == 'owner' || myRole == 'admin';

  bool get canEditMetadata =>
      myRole == 'owner' || myRole == 'editor' || myRole == 'admin';

  bool get canViewMembers =>
      myRole == 'owner' ||
      myRole == 'editor' ||
      myRole == 'viewer' ||
      myRole == 'admin';

  ProjectItem copyWith({
    String? workspaceId,
    String? hostId,
    String? projectId,
    String? name,
    String? customName,
    String? root,
    List<String>? additionalDirs,
    bool? archived,
    bool? claimed,
    bool? isMember,
    bool? unclaimed,
    String? myRole,
    int? sessionCount,
    int? busySessionCount,
    int? pendingInteractionCount,
    ProjectActivity? aggregateActivity,
    String? iconBadge,
    int? createdAtMs,
    int? updatedAtMs,
    bool? hasDraft,
    bool? existingSessionsCwdUnchanged,
  }) {
    return ProjectItem(
      workspaceId: workspaceId ?? this.workspaceId,
      hostId: hostId ?? this.hostId,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      customName: customName ?? this.customName,
      root: root ?? this.root,
      additionalDirs: additionalDirs ?? this.additionalDirs,
      archived: archived ?? this.archived,
      claimed: claimed ?? this.claimed,
      isMember: isMember ?? this.isMember,
      unclaimed: unclaimed ?? this.unclaimed,
      myRole: myRole ?? this.myRole,
      sessionCount: sessionCount ?? this.sessionCount,
      busySessionCount: busySessionCount ?? this.busySessionCount,
      pendingInteractionCount:
          pendingInteractionCount ?? this.pendingInteractionCount,
      aggregateActivity: aggregateActivity ?? this.aggregateActivity,
      iconBadge: iconBadge ?? this.iconBadge,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      hasDraft: hasDraft ?? this.hasDraft,
      existingSessionsCwdUnchanged:
          existingSessionsCwdUnchanged ?? this.existingSessionsCwdUnchanged,
    );
  }
}

/// 项目成员（对齐 Gateway `Member`）。
class ProjectMemberItem {
  const ProjectMemberItem({
    required this.workspaceId,
    required this.userId,
    this.username = '',
    this.displayName = '',
    this.role = 'viewer',
    this.addedAtMs = 0,
  });

  factory ProjectMemberItem.fromJson(Map<String, dynamic> json) {
    return ProjectMemberItem(
      workspaceId: _asString(json['workspace_id']),
      userId: _asString(json['user_id']),
      username: _asString(json['username']),
      displayName: _asString(json['display_name']),
      role: _asString(json['role']).isEmpty
          ? 'viewer'
          : _asString(json['role']),
      addedAtMs: _asInt(json['added_at_ms']),
    );
  }

  final String workspaceId;
  final String userId;
  final String username;
  final String displayName;
  final String role;
  final int addedAtMs;

  String get effectiveName {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return userId;
  }

  String get initial {
    final trimmed = effectiveName.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  ProjectMemberItem copyWith({
    String? workspaceId,
    String? userId,
    String? username,
    String? displayName,
    String? role,
    int? addedAtMs,
  }) {
    return ProjectMemberItem(
      workspaceId: workspaceId ?? this.workspaceId,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      addedAtMs: addedAtMs ?? this.addedAtMs,
    );
  }
}

/// 项目加入申请（对齐 Gateway `JoinRequest`，id 序列化为 `req_id`）。
class JoinRequestItem {
  const JoinRequestItem({
    required this.id,
    required this.workspaceId,
    this.requesterUserId = '',
    this.username = '',
    this.displayName = '',
    this.requestedRole = 'viewer',
    this.message = '',
    this.status = 'pending',
    this.decidedBy = '',
    this.decidedAtMs,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  factory JoinRequestItem.fromJson(Map<String, dynamic> json) {
    final id = _asString(json['req_id']);
    return JoinRequestItem(
      id: id.isEmpty ? _asString(json['id']) : id,
      workspaceId: _asString(json['workspace_id']),
      requesterUserId: _asString(json['requester_user_id']),
      username: _asString(json['username']),
      displayName: _asString(json['display_name']),
      requestedRole: _asString(json['requested_role']).isEmpty
          ? 'viewer'
          : _asString(json['requested_role']),
      message: _asString(json['message']),
      status: _asString(json['status']).isEmpty
          ? 'pending'
          : _asString(json['status']),
      decidedBy: _asString(json['decided_by']),
      decidedAtMs: json['decided_at_ms'] == null
          ? null
          : _asInt(json['decided_at_ms']),
      createdAtMs: _asInt(json['created_at_ms']),
      updatedAtMs: _asInt(json['updated_at_ms']),
    );
  }

  final String id;
  final String workspaceId;
  final String requesterUserId;
  final String username;
  final String displayName;
  final String requestedRole;
  final String message;
  final String status;
  final String decidedBy;
  final int? decidedAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  bool get isPending => status == 'pending';

  String get effectiveRequesterName {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return requesterUserId;
  }

  JoinRequestItem copyWith({
    String? id,
    String? workspaceId,
    String? requesterUserId,
    String? username,
    String? displayName,
    String? requestedRole,
    String? message,
    String? status,
    String? decidedBy,
    int? decidedAtMs,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return JoinRequestItem(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      requesterUserId: requesterUserId ?? this.requesterUserId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      requestedRole: requestedRole ?? this.requestedRole,
      message: message ?? this.message,
      status: status ?? this.status,
      decidedBy: decidedBy ?? this.decidedBy,
      decidedAtMs: decidedAtMs ?? this.decidedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// 宿主目录条目（对齐上游 `fs::browse` entries）。
class FsDirectoryEntry {
  const FsDirectoryEntry({
    required this.name,
    required this.path,
    required this.isDir,
  });

  factory FsDirectoryEntry.fromJson(Map<String, dynamic> json) {
    final path = _asString(json['path']);
    var name = _asString(json['name']);
    if (name.isEmpty) name = directoryBasename(path);
    final isDirRaw = json['is_dir'] ?? json['isDir'] ?? json['kind'];
    final isDir = isDirRaw is String
        ? (isDirRaw == 'dir' || isDirRaw == 'directory')
        : _asBool(isDirRaw, fallback: true);
    return FsDirectoryEntry(name: name, path: path, isDir: isDir);
  }

  final String name;
  final String path;
  final bool isDir;
}

/// `GET fs::browse` 响应。
class DirectoryBrowseResult {
  const DirectoryBrowseResult({
    required this.path,
    this.parent,
    this.entries = const <FsDirectoryEntry>[],
  });

  factory DirectoryBrowseResult.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] ?? json['items'];
    final entries = <FsDirectoryEntry>[];
    if (rawEntries is List) {
      for (final raw in rawEntries) {
        final map = asJsonMap(raw);
        if (map != null) entries.add(FsDirectoryEntry.fromJson(map));
      }
    }
    final parent = _asString(json['parent']);
    return DirectoryBrowseResult(
      path: _asString(json['path']),
      parent: parent.isEmpty ? null : parent,
      entries: entries,
    );
  }

  final String path;
  final String? parent;
  final List<FsDirectoryEntry> entries;
}

/// `GET fs::home` 响应（已由 Gateway 按白名单过滤）。
class FsHomeResult {
  const FsHomeResult({required this.home, this.recentRoots = const <String>[]});

  factory FsHomeResult.fromJson(Map<String, dynamic> json) {
    return FsHomeResult(
      home: _asString(json['home']),
      recentRoots: _asStringList(json['recent_roots']),
    );
  }

  final String home;
  final List<String> recentRoots;
}
