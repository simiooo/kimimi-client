import '../../../core/api/exceptions.dart';
import '../../../l10n/l10n.dart';

/// 会话 ACL 可见性取值（与 Gateway `session_acl.mode` 对齐）。
abstract final class SessionAclVisibilities {
  static const String inherited = 'inherited';
  static const String members = 'members';
}

/// 会话 ACL 角色取值。`owner` 仅可能出现在服务端返回中（只读保护）。
abstract final class SessionAclRoles {
  static const String owner = 'owner';
  static const String viewer = 'viewer';
  static const String editor = 'editor';

  static const List<String> editableRoles = <String>[viewer, editor];
}

/// 候选成员搜索源：输入 query 返回候选用户列表。
typedef UserSearchLoader = Future<List<SessionAclMemberModel>> Function(
  String query,
);

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return const <String, dynamic>{};
}

String _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

/// 归一化可见性：仅 `members` 保留，其余容错为 `inherited`。
String normalizeSessionAclVisibility(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  return value == SessionAclVisibilities.members
      ? SessionAclVisibilities.members
      : SessionAclVisibilities.inherited;
}

/// 归一化角色：识别 `owner` / `editor` / `viewer`，未知值回退 `viewer`。
String normalizeSessionAclRole(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  if (value == SessionAclRoles.owner) return SessionAclRoles.owner;
  if (value == SessionAclRoles.editor) return SessionAclRoles.editor;
  return SessionAclRoles.viewer;
}

/// 会话 ACL 成员（服务端模型）。
class SessionAclMemberModel {
  const SessionAclMemberModel({
    required this.userId,
    this.username,
    this.displayName,
    required this.role,
  });

  factory SessionAclMemberModel.fromJson(Map<String, dynamic> json) {
    final userId = _asString(json['user_id'] ?? json['userId']).trim();
    final username = _asString(json['username']).trim();
    final displayName = _asString(json['display_name'] ?? json['displayName'])
        .trim();
    return SessionAclMemberModel(
      userId: userId,
      username: username.isEmpty ? null : username,
      displayName: displayName.isEmpty ? null : displayName,
      role: normalizeSessionAclRole(_asString(json['role'])),
    );
  }

  final String userId;
  final String? username;
  final String? displayName;
  final String role;

  bool get isOwner => role == SessionAclRoles.owner;

  String get displayLabel {
    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final user = username?.trim() ?? '';
    if (user.isNotEmpty) return user;
    return userId;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'user_id': userId,
      'role': role,
      if (username != null && username!.isNotEmpty) 'username': username,
      if (displayName != null && displayName!.isNotEmpty)
        'display_name': displayName,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is SessionAclMemberModel &&
        other.userId == userId &&
        other.username == username &&
        other.displayName == displayName &&
        other.role == role;
  }

  @override
  int get hashCode => Object.hash(userId, username, displayName, role);

  @override
  String toString() => 'SessionAclMemberModel(userId: $userId, role: $role)';
}

/// 会话 ACL 完整状态（GET/PUT 返回）。
class SessionAclModel {
  const SessionAclModel({
    required this.sessionId,
    required this.visibility,
    required this.members,
    required this.updatedAtMs,
  });

  factory SessionAclModel.fromJson(
    Map<String, dynamic> json, {
    String? sessionIdFallback,
  }) {
    final rawMembers = json['members'];
    final members = <SessionAclMemberModel>[];
    if (rawMembers is List) {
      for (final entry in rawMembers) {
        if (entry is Map) {
          final map = _asMap(entry);
          final member = SessionAclMemberModel.fromJson(map);
          if (member.userId.isNotEmpty) members.add(member);
        }
      }
    }
    final sessionId = _asString(json['session_id'] ?? json['sessionId']).trim();
    return SessionAclModel(
      sessionId: sessionId.isEmpty ? (sessionIdFallback ?? '') : sessionId,
      visibility: normalizeSessionAclVisibility(_asString(json['visibility'])),
      members: List<SessionAclMemberModel>.unmodifiable(members),
      updatedAtMs: _asInt(json['updated_at_ms'] ?? json['updatedAtMs']),
    );
  }

  static const SessionAclModel empty = SessionAclModel(
    sessionId: '',
    visibility: SessionAclVisibilities.inherited,
    members: <SessionAclMemberModel>[],
    updatedAtMs: 0,
  );

  final String sessionId;
  final String visibility;
  final List<SessionAclMemberModel> members;
  final int updatedAtMs;

  bool get isMembers => visibility == SessionAclVisibilities.members;
  bool get isInherited => !isMembers;

  @override
  bool operator ==(Object other) {
    if (other is! SessionAclModel) return false;
    if (other.sessionId != sessionId ||
        other.visibility != visibility ||
        other.updatedAtMs != updatedAtMs ||
        other.members.length != members.length) {
      return false;
    }
    for (var i = 0; i < members.length; i++) {
      if (members[i] != other.members[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(sessionId, visibility, updatedAtMs, Object.hashAll(members));

  @override
  String toString() =>
      'SessionAclModel(sessionId: $sessionId, visibility: $visibility, '
      'members: ${members.length})';
}

/// PUT 请求里的成员输入。
class SessionAclMemberInput {
  const SessionAclMemberInput({
    required this.userId,
    required this.role,
    this.username,
    this.displayName,
  });

  final String userId;
  final String role;
  final String? username;
  final String? displayName;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'user_id': userId,
      'role': role,
      if (username != null && username!.trim().isNotEmpty)
        'username': username!.trim(),
      if (displayName != null && displayName!.trim().isNotEmpty)
        'display_name': displayName!.trim(),
    };
  }

  @override
  bool operator ==(Object other) {
    return other is SessionAclMemberInput &&
        other.userId == userId &&
        other.role == role &&
        other.username == username &&
        other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(userId, role, username, displayName);
}

/// 编辑态成员草稿（本地正在编辑的成员列表项）。
class SessionAclMemberDraft {
  const SessionAclMemberDraft({
    required this.userId,
    required this.label,
    required this.role,
  });

  factory SessionAclMemberDraft.fromModel(SessionAclMemberModel model) {
    return SessionAclMemberDraft(
      userId: model.userId,
      label: model.displayLabel,
      role: normalizeSessionAclRole(model.role),
    );
  }

  final String userId;
  final String label;
  final String role;

  bool get isOwner => role == SessionAclRoles.owner;

  SessionAclMemberDraft copyWith({String? label, String? role}) {
    return SessionAclMemberDraft(
      userId: userId,
      label: label ?? this.label,
      role: role ?? this.role,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SessionAclMemberDraft &&
        other.userId == userId &&
        other.label == label &&
        other.role == role;
  }

  @override
  int get hashCode => Object.hash(userId, label, role);

  @override
  String toString() =>
      'SessionAclMemberDraft(userId: $userId, label: $label, role: $role)';
}

/// 是否为权限不足（HTTP 403 / 42010 / 42007）。
bool isSessionAclForbidden(Object error) {
  if (error is GatewayApiException) {
    final code = error.code;
    final status = error.httpStatus;
    final reason = error.reason;
    return status == 403 ||
        code == 403 ||
        code == 42010 ||
        code == 42007 ||
        reason == 'TENANT_FORBIDDEN';
  }
  return false;
}

/// 是否为租约锁占用冲突（409 / 42001）。
bool isSessionAclLockConflict(Object error) {
  if (error is GatewayApiException) {
    return error.code == 42001 ||
        error.reason == 'LOCKED' ||
        error.reason == 'MUTATION_LOCKED';
  }
  return false;
}

/// 统一把异常转成可读错误文案。
String sessionAclErrorText(Object error, {bool duringLoad = false}) {
  final l10n = L10n.current;
  if (error is GatewayApiException) {
    if (isSessionAclForbidden(error)) {
      return duringLoad ? l10n.sessAclLoadForbidden : l10n.sessAclSaveForbidden;
    }
    if (isSessionAclLockConflict(error)) {
      final holder = error.details?['holder_name'];
      if (holder is String && holder.trim().isNotEmpty) {
        return l10n.sessAclLockedBy(holder.trim());
      }
      return l10n.sessAclLocked;
    }
    if (error.code == 42002 || error.reason == 'IDEMPOTENCY_KEY_REUSED') {
      return l10n.sessAclStalePayload;
    }
    final msg = error.msg.trim();
    if (msg.isNotEmpty) return msg;
    return l10n.sessAclRequestFailed(error.code);
  }
  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length);
  }
  return text.isEmpty ? l10n.sessAclRequestFailedPlain : text;
}
