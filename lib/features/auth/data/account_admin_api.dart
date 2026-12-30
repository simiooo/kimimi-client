import 'package:flutter/foundation.dart';

import '../../../core/api/envelope.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/host_api_client.dart';
import '../../../core/api/models.dart';
import '../../../l10n/l10n.dart';

/// 管理员视角的成员账号。
@immutable
class AdminUserAccount {
  const AdminUserAccount({
    required this.userId,
    required this.username,
    required this.systemRole,
    required this.disabled,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String userId;
  final String username;
  final String systemRole;
  final bool disabled;
  final int createdAtMs;
  final int updatedAtMs;

  bool get isAdmin => systemRole == 'admin';

  factory AdminUserAccount.fromJson(Map<String, dynamic> json) {
    return AdminUserAccount(
      userId: _stringValue(json['user_id']),
      username: _stringValue(json['username']),
      systemRole: _roleValue(json['system_role']),
      disabled: _boolValue(json['disabled']),
      createdAtMs: _intValue(json['created_at_ms']),
      updatedAtMs: _intValue(json['updated_at_ms']),
    );
  }
}

/// 管理员视角的邀请码条目。
@immutable
class AdminInviteItem {
  const AdminInviteItem({
    required this.inviteId,
    this.code,
    this.inviteLink,
    required this.systemRole,
    this.projectGrants = const <String>[],
    required this.maxUses,
    required this.usedCount,
    required this.expiresAtMs,
    this.createdBy = '',
    required this.revoked,
    required this.createdAtMs,
  });

  final String inviteId;
  final String? code;
  final String? inviteLink;
  final String systemRole;
  final List<String> projectGrants;
  final int maxUses;
  final int usedCount;
  final int expiresAtMs;
  final String createdBy;
  final bool revoked;
  final int createdAtMs;

  bool get isAdmin => systemRole == 'admin';

  bool get isRevoked => revoked;

  bool isExpiredAt(int nowMs) => expiresAtMs > 0 && nowMs >= expiresAtMs;

  bool get isExpired => isExpiredAt(DateTime.now().millisecondsSinceEpoch);

  bool get isUsable => !revoked && !isExpired;

  AdminInviteItem copyWith({bool? revoked}) {
    return AdminInviteItem(
      inviteId: inviteId,
      code: code,
      inviteLink: inviteLink,
      systemRole: systemRole,
      projectGrants: projectGrants,
      maxUses: maxUses,
      usedCount: usedCount,
      expiresAtMs: expiresAtMs,
      createdBy: createdBy,
      revoked: revoked ?? this.revoked,
      createdAtMs: createdAtMs,
    );
  }

  factory AdminInviteItem.fromJson(Map<String, dynamic> json) {
    final rawGrants = json['project_grants'];
    final grants = <String>[];
    if (rawGrants is List) {
      for (final grant in rawGrants) {
        if (grant is String && grant.isNotEmpty) grants.add(grant);
      }
    }
    final rawCode = json['code'];
    final rawLink = json['invite_link'];
    return AdminInviteItem(
      inviteId: _stringValue(json['invite_id']),
      code: rawCode is String && rawCode.isNotEmpty ? rawCode : null,
      inviteLink: rawLink is String && rawLink.isNotEmpty ? rawLink : null,
      systemRole: _roleValue(json['system_role']),
      projectGrants: List<String>.unmodifiable(grants),
      maxUses: _intValue(json['max_uses']),
      usedCount: _intValue(json['used_count']),
      expiresAtMs: _intValue(json['expires_at_ms']),
      createdBy: _stringValue(json['created_by']),
      revoked: _boolValue(json['revoked']),
      createdAtMs: _intValue(json['created_at_ms']),
    );
  }
}

String _stringValue(Object? raw, {String fallback = ''}) {
  if (raw is String) return raw;
  if (raw == null) return fallback;
  return raw.toString();
}

String _roleValue(Object? raw) {
  final value = _stringValue(raw, fallback: 'member').trim();
  return value.isEmpty ? 'member' : value;
}

int _intValue(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

bool _boolValue(Object? raw) {
  if (raw is bool) return raw;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    return lower == 'true' || lower == '1';
  }
  if (raw is num) return raw != 0;
  return false;
}

/// 成员账号、邀请码与自助改密接口。
abstract interface class AccountAdminApi {
  Future<List<AdminUserAccount>> listUsers();

  Future<AdminUserAccount> createUser({
    required String username,
    required String password,
    String systemRole = 'member',
  });

  Future<AdminUserAccount> updateUser({
    required String userId,
    String? systemRole,
    bool? disabled,
  });

  Future<AdminUserAccount> resetPassword({
    required String userId,
    required String newPassword,
  });

  Future<List<AdminInviteItem>> listInvites();

  Future<AdminInviteItem> createInvite({
    String systemRole = 'member',
    int maxUses = 1,
    int expiresInSec = 72 * 3600,
  });

  Future<void> revokeInvite(String inviteId);

  Future<void> changeOwnPassword({
    required String oldPassword,
    required String newPassword,
  });
}

/// 生产实现：包装 [HostApiClient] 的 JSON 包络接口。
class HttpAccountAdminApi implements AccountAdminApi {
  HttpAccountAdminApi({required this.client});

  final HostApiClient client;

  static Map<String, dynamic> _asMap(EnvelopeResponse response) {
    return response.dataMap ?? <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  @override
  Future<List<AdminUserAccount>> listUsers() async {
    final response = await client.get(
      '/api/v1/admin/users',
      queryParameters: <String, dynamic>{'limit': 200, 'offset': 0},
    );
    final dataMap = response.dataMap;
    final rawItems = dataMap?['items'] ?? response.data;
    return _asMapList(rawItems)
        .map(AdminUserAccount.fromJson)
        .toList(growable: false);
  }

  @override
  Future<AdminUserAccount> createUser({
    required String username,
    required String password,
    String systemRole = 'member',
  }) async {
    final response = await client.post(
      '/api/v1/admin/users',
      data: <String, dynamic>{
        'username': username,
        'password': password,
        'system_role': systemRole,
      },
    );
    return AdminUserAccount.fromJson(_asMap(response));
  }

  @override
  Future<AdminUserAccount> updateUser({
    required String userId,
    String? systemRole,
    bool? disabled,
  }) async {
    final body = <String, dynamic>{
      'system_role': ?systemRole,
      'disabled': ?disabled,
    };
    final response = await client.patch(
      '/api/v1/admin/users/${Uri.encodeComponent(userId)}',
      data: body,
    );
    return AdminUserAccount.fromJson(_asMap(response));
  }

  @override
  Future<AdminUserAccount> resetPassword({
    required String userId,
    required String newPassword,
  }) async {
    final response = await client.post(
      '/api/v1/admin/users/${Uri.encodeComponent(userId)}:reset-password',
      data: <String, dynamic>{'new_password': newPassword},
    );
    return AdminUserAccount.fromJson(_asMap(response));
  }

  @override
  Future<List<AdminInviteItem>> listInvites() async {
    final response = await client.get(
      '/api/v1/admin/invites',
      queryParameters: <String, dynamic>{'limit': 50, 'offset': 0},
    );
    final dataMap = response.dataMap;
    final rawItems = dataMap?['invites'] ?? dataMap?['items'] ?? response.data;
    return _asMapList(rawItems)
        .map(AdminInviteItem.fromJson)
        .toList(growable: false);
  }

  @override
  Future<AdminInviteItem> createInvite({
    String systemRole = 'member',
    int maxUses = 1,
    int expiresInSec = 72 * 3600,
  }) async {
    final response = await client.post(
      '/api/v1/admin/invites',
      data: <String, dynamic>{
        'system_role': systemRole,
        'max_uses': maxUses,
        'expires_in_sec': expiresInSec,
      },
    );
    return AdminInviteItem.fromJson(_asMap(response));
  }

  @override
  Future<void> revokeInvite(String inviteId) async {
    await client.delete(
      '/api/v1/admin/invites/${Uri.encodeComponent(inviteId)}',
    );
  }

  @override
  Future<void> changeOwnPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await client.post(
      '/api/v1/auth/change-password',
      data: <String, dynamic>{
        'old_password': oldPassword,
        'new_password': newPassword,
      },
    );
  }
}

/// 非管理员权限错误判定（业务码 42010 或 HTTP 403）。
bool isAccountAdminForbidden(Object error) {
  if (error is! GatewayApiException) return false;
  if (error.code == 42010) return true;
  if (error.httpStatus == 403) return true;
  if (error.kind == ApiErrorKind.forbidden) return true;
  return forbiddenPermissionCodes.contains(error.code);
}

/// 将接口异常映射为本地化友好文案，绝不暴露技术细节。
String accountAdminErrorText(Object error) {
  final l10n = L10n.current;
  if (error is! GatewayApiException) return l10n.accountErrorUnknown;
  final reason = (error.details?['reason'] ?? error.reason)?.toString() ?? '';
  final msg = error.msg.toLowerCase();

  if (error.isCancelled) return l10n.accountErrorNetwork;

  switch (error.code) {
    case 40001:
      if (reason == 'OLD_PASSWORD_MISMATCH' || msg.contains('old password')) {
        return l10n.accountErrorOldPasswordMismatch;
      }
      if (reason == 'WEAK_PASSWORD' ||
          msg.contains('at least 8') ||
          msg.contains('password')) {
        return l10n.accountErrorWeakPassword;
      }
      return l10n.accountErrorInvalidInput;
    case 40002:
      return l10n.accountErrorUsernameTaken;
    case 42010:
      return l10n.accountListForbidden;
    case 40101:
      return l10n.accountErrorUnauthorized;
    case 40105:
      return l10n.accountErrorUserNotFound;
    case 40106:
      return l10n.accountErrorLastAdmin;
    case 40107:
      return l10n.accountErrorCannotDisableSelf;
  }

  if (reason == 'OLD_PASSWORD_MISMATCH' || msg.contains('old password')) {
    return l10n.accountErrorOldPasswordMismatch;
  }
  if (reason == 'WEAK_PASSWORD') return l10n.accountErrorWeakPassword;
  if (isAccountAdminForbidden(error)) return l10n.accountListForbidden;
  if (error.httpStatus == 401 || error.kind == ApiErrorKind.unauthorized) {
    return l10n.accountErrorUnauthorized;
  }
  if (error.httpStatus == 404 || error.kind == ApiErrorKind.notFound) {
    return l10n.accountErrorUserNotFound;
  }
  if (error.httpStatus == 409 || error.kind == ApiErrorKind.conflict) {
    return l10n.accountErrorInvalidInput;
  }
  if (error.kind == ApiErrorKind.network ||
      error.kind == ApiErrorKind.timeout ||
      error.httpStatus == null ||
      (error.httpStatus != null && error.httpStatus! >= 500)) {
    return l10n.accountErrorNetwork;
  }
  if (error.kind == ApiErrorKind.validation) {
    return l10n.accountErrorInvalidInput;
  }
  final raw = error.msg.trim();
  if (raw.isNotEmpty) return raw;
  return l10n.accountErrorUnknown;
}
