import 'package:flutter/foundation.dart';

/// 当前登录用户信息（`user: {user_id, username, system_role}`）。
@immutable
class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    required this.systemRole,
  });

  final String userId;
  final String username;
  final String systemRole;

  bool get isAdmin => systemRole == 'admin';

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.userId == userId &&
      other.username == username &&
      other.systemRole == systemRole;

  @override
  int get hashCode => Object.hash(userId, username, systemRole);

  @override
  String toString() =>
      'AuthUser(userId: $userId, username: $username, role: $systemRole)';
}

/// 登录 / 注册 / 刷新返回的会话数据。
///
/// `toString` 不包含任何 token 明文，避免意外打印到日志。
@immutable
class AuthSessionData {
  const AuthSessionData({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.username,
    required this.systemRole,
    this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;

  /// 兼容直接拍平 user 字段。
  final String userId;
  final String username;
  final String systemRole;

  /// access token 有效期（秒）；响应可能以 `expires_in` 或 `expires_at_ms` 给出。
  final int? expiresIn;

  AuthUser get user =>
      AuthUser(userId: userId, username: username, systemRole: systemRole);

  bool get isAdmin => systemRole == 'admin';

  AuthSessionData copyWith({
    String? accessToken,
    String? refreshToken,
    String? userId,
    String? username,
    String? systemRole,
    int? expiresIn,
  }) {
    return AuthSessionData(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      systemRole: systemRole ?? this.systemRole,
      expiresIn: expiresIn ?? this.expiresIn,
    );
  }

  @override
  String toString() =>
      'AuthSessionData(userId: $userId, username: $username, '
      'systemRole: $systemRole, expiresIn: $expiresIn)';
}
