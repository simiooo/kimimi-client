import '../../../l10n/l10n.dart';

class PermGroupItem {
  const PermGroupItem({
    required this.groupId,
    required this.name,
    this.description = '',
    this.memberUserIds = const <String>[],
  });

  final String groupId;
  final String name;
  final String description;
  final List<String> memberUserIds;

  static PermGroupItem fromJson(Map<String, dynamic> raw) {
    final ids = <String>[];
    final rawIds = raw['member_user_ids'];
    if (rawIds is List) {
      for (final e in rawIds) {
        final s = e.toString();
        if (s.isNotEmpty) ids.add(s);
      }
    }
    return PermGroupItem(
      groupId: (raw['group_id'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      description: (raw['description'] ?? '').toString(),
      memberUserIds: List<String>.unmodifiable(ids),
    );
  }
}

class PermUserPolicy {
  const PermUserPolicy({
    this.accessMode = 'inherit',
    this.unclaimedPolicy = '',
  });

  final String accessMode;
  final String unclaimedPolicy;

  bool get hasCustomRule =>
      (accessMode.isNotEmpty && accessMode != 'inherit') ||
      unclaimedPolicy.isNotEmpty;

  static PermUserPolicy fromJson(Object? raw) {
    if (raw is! Map) return const PermUserPolicy();
    return PermUserPolicy(
      accessMode: (raw['access_mode'] ?? 'inherit').toString(),
      unclaimedPolicy: (raw['unclaimed_policy'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'access_mode': accessMode,
    'unclaimed_policy': unclaimedPolicy,
  };
}

class PermUserProjectRole {
  const PermUserProjectRole({
    required this.workspaceId,
    required this.userId,
    required this.role,
  });

  final String workspaceId;
  final String userId;
  final String role;

  static PermUserProjectRole fromJson(Map<String, dynamic> raw) {
    return PermUserProjectRole(
      workspaceId: (raw['workspace_id'] ?? '').toString(),
      userId: (raw['user_id'] ?? '').toString(),
      role: (raw['role'] ?? '').toString(),
    );
  }
}

class PermGroupProjectRole {
  const PermGroupProjectRole({
    required this.workspaceId,
    required this.groupId,
    required this.role,
  });

  final String workspaceId;
  final String groupId;
  final String role;

  static PermGroupProjectRole fromJson(Map<String, dynamic> raw) {
    return PermGroupProjectRole(
      workspaceId: (raw['workspace_id'] ?? '').toString(),
      groupId: (raw['group_id'] ?? '').toString(),
      role: (raw['role'] ?? '').toString(),
    );
  }
}

class PermissionOverviewData {
  const PermissionOverviewData({
    required this.unclaimedPolicy,
    required this.groups,
    required this.userPolicies,
    required this.userProjectRoles,
    required this.groupProjectRoles,
    required this.workspaceIds,
    required this.workspaceNames,
  });

  final String unclaimedPolicy;
  final List<PermGroupItem> groups;
  final Map<String, PermUserPolicy> userPolicies;
  final List<PermUserProjectRole> userProjectRoles;
  final List<PermGroupProjectRole> groupProjectRoles;
  final List<String> workspaceIds;
  final Map<String, String> workspaceNames;

  String userRoleInWorkspace(String userId, String workspaceId) {
    for (final r in userProjectRoles) {
      if (r.userId == userId && r.workspaceId == workspaceId) return r.role;
    }
    return '';
  }

  String groupRoleInWorkspace(String groupId, String workspaceId) {
    for (final r in groupProjectRoles) {
      if (r.groupId == groupId && r.workspaceId == workspaceId) return r.role;
    }
    return '';
  }

  PermUserPolicy policyForUser(String userId) =>
      userPolicies[userId] ?? const PermUserPolicy();

  static PermissionOverviewData fromJson(Map<String, dynamic> raw) {
    final policyMap = raw['policy'];
    final policy = policyMap is Map
        ? (policyMap['unclaimed_policy'] ?? 'admin_only').toString()
        : (raw['unclaimed_policy'] ?? 'admin_only').toString();

    List<T> parseList<T>(Object? v, T Function(Map<String, dynamic>) f) {
      if (v is! List) return <T>[];
      return <T>[
        for (final e in v)
          if (e is Map) f(Map<String, dynamic>.from(e)),
      ];
    }

    final upRaw = raw['user_policies'];
    final upMap = <String, PermUserPolicy>{};
    if (upRaw is Map) {
      for (final e in upRaw.entries) {
        upMap[e.key.toString()] = PermUserPolicy.fromJson(e.value);
      }
    }

    final wsIds = <String>[];
    final rawWs = raw['workspace_ids'];
    if (rawWs is List) {
      for (final w in rawWs) {
        final s = w.toString();
        if (s.isNotEmpty && !wsIds.contains(s)) wsIds.add(s);
      }
    }
    final wsNames = <String, String>{};
    final rawNames = raw['workspace_names'];
    if (rawNames is Map) {
      for (final e in rawNames.entries) {
        wsNames[e.key.toString()] = e.value.toString();
      }
    }
    return PermissionOverviewData(
      unclaimedPolicy: policy,
      groups: List<PermGroupItem>.unmodifiable(
        parseList(raw['groups'], PermGroupItem.fromJson),
      ),
      userPolicies: Map<String, PermUserPolicy>.unmodifiable(upMap),
      userProjectRoles: List<PermUserProjectRole>.unmodifiable(
        parseList(raw['user_project_roles'], PermUserProjectRole.fromJson),
      ),
      groupProjectRoles: List<PermGroupProjectRole>.unmodifiable(
        parseList(raw['group_project_roles'], PermGroupProjectRole.fromJson),
      ),
      workspaceIds: List<String>.unmodifiable(wsIds),
      workspaceNames: Map<String, String>.unmodifiable(wsNames),
    );
  }
}

class PermUserItem {
  const PermUserItem({
    required this.userId,
    required this.username,
    required this.systemRole,
    required this.disabled,
  });

  final String userId;
  final String username;
  final String systemRole;
  final bool disabled;

  bool get isAdmin => systemRole == 'admin';

  static PermUserItem fromJson(Map<String, dynamic> raw) {
    return PermUserItem(
      userId: (raw['user_id'] ?? raw['userId'] ?? '').toString(),
      username: (raw['username'] ?? '').toString(),
      systemRole: (raw['system_role'] ?? raw['systemRole'] ?? 'member')
          .toString(),
      disabled: raw['disabled'] == true,
    );
  }
}

class PermProjectItem {
  const PermProjectItem({required this.workspaceId, required this.name});

  final String workspaceId;
  final String name;

  static PermProjectItem fromJson(Map<String, dynamic> raw) {
    final id = (raw['workspace_id'] ?? raw['workspaceId'] ?? raw['id'] ?? '')
        .toString();
    final nameRaw =
        (raw['custom_name'] ??
                raw['name'] ??
                raw['display_name'] ??
                raw['root'] ??
                '')
            .toString();
    return PermProjectItem(
      workspaceId: id,
      name: nameRaw.isEmpty ? id : nameRaw,
    );
  }
}

String permRoleLabel(AppLocalizations l10n, String role) {
  switch (role) {
    case 'owner':
      return l10n.permProjectRoleOwner;
    case 'editor':
      return l10n.permProjectRoleEditor;
    case 'viewer':
      return l10n.permProjectRoleViewer;
    default:
      return l10n.permProjectRoleNone;
  }
}

String permPolicyLabel(AppLocalizations l10n, String policy) {
  switch (policy) {
    case 'viewer':
      return l10n.permPolicyViewer;
    case 'open':
    case 'editor':
      return l10n.permPolicyOpen;
    case 'admin_only':
      return l10n.permPolicyAdminOnly;
    default:
      return l10n.permFollowInstanceDefault;
  }
}
