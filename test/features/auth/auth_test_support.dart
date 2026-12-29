export 'package:kimi_client/features/auth/data/auth_credential_store.dart';

import 'dart:async';

import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/auth_api.dart';
import 'package:kimi_client/features/auth/domain/auth_models.dart';

AuthSessionData sampleSession({
  String userId = 'u_1',
  String username = 'alice',
  String systemRole = 'admin',
  String accessToken = 'access-1',
  String refreshToken = 'refresh-1',
  int? expiresIn = 3600,
}) {
  return AuthSessionData(
    accessToken: accessToken,
    refreshToken: refreshToken,
    userId: userId,
    username: username,
    systemRole: systemRole,
    expiresIn: expiresIn,
  );
}

GatewayApiException unauthorizedException({String msg = 'unauthorized'}) {
  return GatewayApiException(
    ApiError.fromEnvelope(code: 401, msg: msg, httpStatus: 401),
  );
}

GatewayApiException networkException({String msg = 'connection refused'}) {
  return GatewayApiException(ApiError.network(msg: msg));
}

GatewayApiException rateLimitException({
  int? remainingMs,
  Duration? retryAfter,
}) {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 429,
      msg: 'too many requests',
      httpStatus: 429,
      retryAfter: retryAfter,
      details: remainingMs == null
          ? null
          : <String, dynamic>{'remaining_ms': remainingMs},
    ),
  );
}

class FakeAuthApi implements AuthApi {
  Future<AuthSessionData> Function()? onLogin;
  Future<AuthSessionData> Function()? onBootstrap;
  Future<AuthSessionData> Function()? onRegister;
  Future<AuthUser> Function()? onMe;
  Future<AuthSessionData> Function()? onRefresh;
  Future<void> Function()? onLogout;

  int loginCalls = 0;
  int bootstrapCalls = 0;
  int registerCalls = 0;
  int meCalls = 0;
  int refreshCalls = 0;
  int logoutCalls = 0;

  String? lastUsername;
  String? lastPassword;
  String? lastInviteCode;
  String? lastBootstrapToken;
  String? lastMeToken;
  String? lastRefreshToken;
  String? lastLogoutAccessToken;
  String? lastLogoutRefreshToken;

  @override
  Future<AuthSessionData> login({
    required String username,
    required String password,
    String? deviceName,
  }) {
    loginCalls++;
    lastUsername = username;
    lastPassword = password;
    final handler = onLogin;
    if (handler != null) return handler();
    return Future.value(sampleSession());
  }

  @override
  Future<AuthSessionData> bootstrap({
    required String token,
    required String username,
    required String password,
    String? deviceName,
  }) {
    bootstrapCalls++;
    lastBootstrapToken = token;
    lastUsername = username;
    lastPassword = password;
    final handler = onBootstrap;
    if (handler != null) return handler();
    return Future.value(sampleSession());
  }

  @override
  Future<AuthSessionData> registerWithInvite({
    required String inviteCode,
    required String username,
    required String password,
    String? deviceName,
  }) {
    registerCalls++;
    lastInviteCode = inviteCode;
    lastUsername = username;
    lastPassword = password;
    final handler = onRegister;
    if (handler != null) return handler();
    return Future.value(sampleSession(systemRole: 'member'));
  }

  @override
  Future<AuthUser> me(String accessToken) {
    meCalls++;
    lastMeToken = accessToken;
    final handler = onMe;
    if (handler != null) return handler();
    return Future.value(
      const AuthUser(userId: 'u_1', username: 'alice', systemRole: 'admin'),
    );
  }

  @override
  Future<AuthSessionData> refresh({
    required String refreshToken,
    String? deviceName,
  }) {
    refreshCalls++;
    lastRefreshToken = refreshToken;
    final handler = onRefresh;
    if (handler != null) return handler();
    return Future.value(
      sampleSession(accessToken: 'access-2', refreshToken: 'refresh-2'),
    );
  }

  @override
  Future<void> logout({String? accessToken, String? refreshToken}) {
    logoutCalls++;
    lastLogoutAccessToken = accessToken;
    lastLogoutRefreshToken = refreshToken;
    final handler = onLogout;
    if (handler != null) return handler();
    return Future<void>.value();
  }
}
