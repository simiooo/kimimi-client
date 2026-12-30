import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/exceptions.dart';
import '../../../core/api/models.dart';
import '../domain/auth_models.dart';
import 'auth_api.dart';
import 'auth_credential_store.dart';

/// 认证会话管理器：凭据安全存储、登录 / 注册 / 引导初始化 / 静默恢复 / 登出。
///
/// 关键约束（PLAN §22.7）：
/// - token 只写安全存储，绝不写普通 SharedPreferences 明文；
/// - 401 刷新失败只清内存登录态与 token 存储项，**绝不删除任何本地草稿 /
///   outbox / 附件**（也不调用 `clearRebuildableCache`）；
/// - 登出只切换当前激活 `owner_user_key` 作用域并清除该 host 凭据，本机其他
///   用户的未发送草稿原样保留。
class AuthSessionManager extends ChangeNotifier {
  AuthSessionManager({
    required this.api,
    required this.credentialStore,
    this.deviceName = 'kimi-client',
  });

  final AuthApi api;
  final AuthCredentialStore credentialStore;
  final String deviceName;

  AuthSessionData? _session;
  String? _activeHostId;
  bool _busy = false;
  bool _disposed = false;
  final Map<String, Future<AuthSessionData?>> _refreshInFlight =
      <String, Future<AuthSessionData?>>{};
  final Map<String, Future<AuthSessionData?>> _restoreInFlight =
      <String, Future<AuthSessionData?>>{};

  AuthSessionData? get session => _session;
  String? get activeHostId => _activeHostId;
  bool get isAuthenticated => _session != null;
  bool get busy => _busy;

  /// 当前激活的用户作用域键（本地草稿 `owner_user_key`）。
  String? get activeOwnerUserKey => _session?.userId;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    _notify();
  }

  Future<AuthSessionData> login({
    required String hostId,
    required String baseUrl,
    required String username,
    required String password,
  }) {
    return _authenticate(
      hostId: hostId,
      baseUrl: baseUrl,
      action: () => api.login(
        username: username,
        password: password,
        deviceName: deviceName,
      ),
    );
  }

  Future<AuthSessionData> bootstrap({
    required String hostId,
    required String baseUrl,
    required String token,
    required String username,
    required String password,
  }) {
    return _authenticate(
      hostId: hostId,
      baseUrl: baseUrl,
      action: () => api.bootstrap(
        token: token,
        username: username,
        password: password,
        deviceName: deviceName,
      ),
    );
  }

  Future<AuthSessionData> registerWithInvite({
    required String hostId,
    required String baseUrl,
    required String inviteCode,
    required String username,
    required String password,
  }) {
    return _authenticate(
      hostId: hostId,
      baseUrl: baseUrl,
      action: () => api.registerWithInvite(
        inviteCode: inviteCode,
        username: username,
        password: password,
        deviceName: deviceName,
      ),
    );
  }

  Future<AuthSessionData> _authenticate({
    required String hostId,
    required String baseUrl,
    required Future<AuthSessionData> Function() action,
  }) async {
    _setBusy(true);
    try {
      final session = await action();
      await _persistSession(hostId: hostId, baseUrl: baseUrl, session: session);
      _session = session;
      _activeHostId = hostId;
      _notify();
      return session;
    } finally {
      _setBusy(false);
    }
  }

  /// 启动时恢复登录态：先用 access token 调 `me` 校验；401 时用 refresh
  /// token 静默刷新；只有明确 401 才清该 host 的 token 存储与内存态。
  ///
  /// 按 `hostId` 单飞：启动时多个入口并发恢复同一台主机只执行一次。
  Future<AuthSessionData?> restoreSession({
    required String hostId,
    required String baseUrl,
  }) {
    final existing = _restoreInFlight[hostId];
    if (existing != null) return existing;
    final completer = Completer<AuthSessionData?>();
    final future = completer.future;
    _restoreInFlight[hostId] = future;
    Future<AuthSessionData?>.sync(
      () => _doRestoreSession(hostId: hostId, baseUrl: baseUrl),
    ).then(
      (session) {
        if (identical(_restoreInFlight[hostId], future)) {
          _restoreInFlight.remove(hostId);
        }
        if (!completer.isCompleted) completer.complete(session);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_restoreInFlight[hostId], future)) {
          _restoreInFlight.remove(hostId);
        }
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      },
    );
    return future;
  }

  Future<AuthSessionData?> _doRestoreSession({
    required String hostId,
    required String baseUrl,
  }) async {
    _setBusy(true);
    try {
      final access = await credentialStore.read(
        AuthCredentialKeys.accessToken(hostId),
      );
      if (access != null && access.isNotEmpty) {
        try {
          final user = await api.me(access);
          final refresh =
              await credentialStore.read(
                AuthCredentialKeys.refreshToken(hostId),
              ) ??
              '';
          final session = AuthSessionData(
            accessToken: access,
            refreshToken: refresh,
            userId: user.userId,
            username: user.username,
            systemRole: user.systemRole,
          );
          await _persistSession(
            hostId: hostId,
            baseUrl: baseUrl,
            session: session,
          );
          _session = session;
          _activeHostId = hostId;
          _notify();
          return session;
        } on GatewayApiException catch (error) {
          if (!_isUnauthorized(error)) {
            return null;
          }
        } catch (_) {
          return null;
        }
      }
      return await _refreshInFlightFor(hostId);
    } finally {
      _setBusy(false);
    }
  }

  /// 401 刷新失败 / 会话失效：只清当前内存登录态与该 host 的 token 存储项。
  ///
  /// 本方法不接收数据库依赖，绝不删除草稿、附件或 outbox。
  Future<void> handleUnauthorized({required String hostId}) async {
    if (_activeHostId == hostId) {
      _session = null;
    }
    await _clearStoredForHost(hostId);
    _notify();
  }

  /// 刷新 access token；只有服务端明确返回 401 才按登出处理（只清内存与
  /// token 存储），弱网超时 / 断网 / 5xx / 解析失败保留本地 token 并返回 null。
  Future<String?> refreshAccessToken({required String hostId}) async {
    final session = await _refreshInFlightFor(hostId);
    return session?.accessToken;
  }

  /// 按 `hostId` 单飞：同一台主机并发刷新只执行一次底层 `api.refresh`，
  /// 避免 refresh token 轮换互相覆盖触发复用吊销。
  Future<AuthSessionData?> _refreshInFlightFor(String hostId) {
    final existing = _refreshInFlight[hostId];
    if (existing != null) return existing;
    final completer = Completer<AuthSessionData?>();
    final future = completer.future;
    _refreshInFlight[hostId] = future;
    Future<AuthSessionData?>.sync(() => _doRefresh(hostId)).then(
      (session) {
        if (identical(_refreshInFlight[hostId], future)) {
          _refreshInFlight.remove(hostId);
        }
        if (!completer.isCompleted) completer.complete(session);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_refreshInFlight[hostId], future)) {
          _refreshInFlight.remove(hostId);
        }
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      },
    );
    return future;
  }

  Future<AuthSessionData?> _doRefresh(String hostId) async {
    final refresh = await credentialStore.read(
      AuthCredentialKeys.refreshToken(hostId),
    );
    if (refresh == null || refresh.isEmpty) {
      await handleUnauthorized(hostId: hostId);
      return null;
    }
    try {
      final session = await api.refresh(
        refreshToken: refresh,
        deviceName: deviceName,
      );
      final baseUrl =
          await credentialStore.read(
            AuthCredentialKeys.gatewayBaseUrl(hostId),
          ) ??
          '';
      await _persistSession(hostId: hostId, baseUrl: baseUrl, session: session);
      _session = session;
      _activeHostId = hostId;
      _notify();
      return session;
    } on GatewayApiException catch (error) {
      if (_isUnauthorized(error)) {
        await handleUnauthorized(hostId: hostId);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 登出：调用服务端 `logout`（失败也本地登出），只清该 host 的 token 存储，
  /// 绝不触碰本地草稿 / outbox / 其他账号数据。
  Future<void> logout({required String hostId, String? baseUrl}) async {
    final access = await credentialStore.read(
      AuthCredentialKeys.accessToken(hostId),
    );
    final refresh = await credentialStore.read(
      AuthCredentialKeys.refreshToken(hostId),
    );
    try {
      await api.logout(accessToken: access, refreshToken: refresh);
    } catch (_) {
      // 服务端不可达或 token 已失效时仍然完成本地登出。
    }
    await _clearStoredForHost(hostId);
    if (_activeHostId == hostId || _activeHostId == null) {
      _session = null;
      _activeHostId = null;
    }
    _notify();
  }

  Future<String?> readAccessToken(String hostId) {
    return credentialStore.read(AuthCredentialKeys.accessToken(hostId));
  }

  Future<String?> readRefreshToken(String hostId) {
    return credentialStore.read(AuthCredentialKeys.refreshToken(hostId));
  }

  Future<void> _persistSession({
    required String hostId,
    required String baseUrl,
    required AuthSessionData session,
  }) async {
    // 先写 refresh token 再写 access token：若进程中途被杀，宁可保留旧的
    // access + 新的 refresh，也不能出现新 access + 旧 refresh（会触发
    // refresh token 复用吊销）。
    await credentialStore.write(
      AuthCredentialKeys.refreshToken(hostId),
      session.refreshToken,
    );
    await credentialStore.write(
      AuthCredentialKeys.accessToken(hostId),
      session.accessToken,
    );
    await credentialStore.write(
      AuthCredentialKeys.activeUserId(hostId),
      session.userId,
    );
    await credentialStore.write(
      AuthCredentialKeys.username(hostId),
      session.username,
    );
    await credentialStore.write(
      AuthCredentialKeys.systemRole(hostId),
      session.systemRole,
    );
    if (baseUrl.trim().isNotEmpty) {
      await credentialStore.write(
        AuthCredentialKeys.gatewayBaseUrl(hostId),
        baseUrl.trim(),
      );
    }
  }

  Future<void> _clearStoredForHost(String hostId) async {
    for (final key in AuthCredentialKeys.allForHost(hostId)) {
      await credentialStore.delete(key);
    }
    final activeHost = await credentialStore.read(
      AuthCredentialKeys.activeHostId,
    );
    if (activeHost == null || activeHost == hostId) {
      await credentialStore.delete(AuthCredentialKeys.activeHostId);
    }
  }

  static bool _isUnauthorized(GatewayApiException error) {
    if (error.kind == ApiErrorKind.network ||
        error.kind == ApiErrorKind.timeout ||
        error.kind == ApiErrorKind.cancelled) {
      return false;
    }
    return error.kind == ApiErrorKind.unauthorized ||
        error.httpStatus == 401 ||
        error.code == 401 ||
        (error.code >= 40100 && error.code < 40200);
  }
}
