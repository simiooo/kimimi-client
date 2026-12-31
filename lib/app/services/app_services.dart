import 'dart:async';

import 'package:kimi_client/app/di/host_runtime.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';

String _normalizeBaseUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  return trimmed.replaceAll(RegExp(r'/+$'), '');
}

/// 认证凭据与主机运行 token 的内存缓存 + 刷新桥。
///
/// `HostApiClient` 需要同步 `accessTokenProvider`，而凭据在安全存储中是异步
/// 读取的；本类启动时把 token 读入内存缓存，登录/刷新/登出后同步更新。
class AuthTokenBroker {
  AuthTokenBroker({
    required this.hostCredentials,
    required this.authCredentials,
    AuthApi Function(String normalizedBaseUrl)? authApiBuilder,
  }) : _authApiFactory = authApiBuilder;

  final SecureCredentialStore hostCredentials;
  final AuthCredentialStore authCredentials;
  final AuthApi Function(String normalizedBaseUrl)? _authApiFactory;
  final Map<String, String> baseUrlsByHost = <String, String>{};
  final Map<String, String?> tokensByHost = <String, String?>{};
  final Map<String, String> ownerKeysByHost = <String, String>{};
  final Map<String, HostApiClient> _authClients = <String, HostApiClient>{};
  final Map<String, AuthSessionManager> _managers =
      <String, AuthSessionManager>{};
  final Map<String, String> _managerBaseUrls = <String, String>{};
  final Map<String, Future<String>> _refreshInFlightByHost =
      <String, Future<String>>{};

  HostApiClient authClientForBaseUrl(String baseUrl) {
    final normalized = _normalizeBaseUrl(baseUrl);
    return _authClients.putIfAbsent(normalized, () {
      return HostApiClient(baseUrl: normalized);
    });
  }

  AuthApi _httpAuthApiForBaseUrl(String baseUrl) {
    final factory = _authApiFactory;
    if (factory != null) return factory(baseUrl);
    final client = authClientForBaseUrl(baseUrl);
    return HttpAuthApi(
      sender: hostApiTransportSender(client, apiPrefix: ''),
      apiPrefix: '/api/v1',
    );
  }

  AuthSessionManager managerFor({
    required String hostId,
    required String baseUrl,
  }) {
    final normalized = _normalizeBaseUrl(baseUrl);
    if (normalized.isNotEmpty) baseUrlsByHost[hostId] = normalized;
    final existing = _managers[hostId];
    if (existing != null) {
      final existingBaseUrl = _managerBaseUrls[hostId] ?? '';
      if (normalized.isEmpty || existingBaseUrl == normalized) {
        return existing;
      }
      // 同一 hostId 地址变更：重建 manager 绑定新地址，避免旧地址会话串台。
      existing.dispose();
      _managers.remove(hostId);
      _managerBaseUrls.remove(hostId);
    }
    final manager = AuthSessionManager(
      api: _httpAuthApiForBaseUrl(normalized),
      credentialStore: authCredentials,
      deviceName: 'kimi-client',
    );
    _managers[hostId] = manager;
    _managerBaseUrls[hostId] = normalized;
    return manager;
  }

  String? tokenSync(String hostId) => tokensByHost[hostId];

  String ownerKeyFor(String hostId) => ownerKeysByHost[hostId] ?? 'device';

  Future<String?> loadToken(String hostId) async {
    var token = await authCredentials.read(
      AuthCredentialKeys.accessToken(hostId),
    );
    if (token == null || token.isEmpty) {
      token = await hostCredentials.read(HostCredentialKeys.hostToken(hostId));
    }
    tokensByHost[hostId] = token;
    final uid = await authCredentials.read(
      AuthCredentialKeys.activeUserId(hostId),
    );
    if (uid != null && uid.trim().isNotEmpty) {
      ownerKeysByHost[hostId] = uid.trim();
    }
    return token;
  }

  void rememberSession({
    required String hostId,
    required String baseUrl,
    required AuthSessionData session,
  }) {
    if (baseUrl.trim().isNotEmpty) {
      baseUrlsByHost[hostId] = _normalizeBaseUrl(baseUrl);
    }
    tokensByHost[hostId] = session.accessToken;
    ownerKeysByHost[hostId] = session.userId;
  }

  void clearSession(String hostId) {
    tokensByHost[hostId] = null;
  }

  /// 按 `hostId` 单飞刷新：跨 HTTP 401 / WS `onAuthRequired` / 启动恢复等
  /// 所有入口共享同一 in-flight Future，manager 重建期间也不会并发 refresh。
  Future<String> refreshAccessTokenFor(String hostId) {
    final existing = _refreshInFlightByHost[hostId];
    if (existing != null) return existing;
    final completer = Completer<String>();
    final future = completer.future;
    _refreshInFlightByHost[hostId] = future;
    Future<String>.sync(() => _doRefreshAccessTokenFor(hostId)).then(
      (token) {
        if (identical(_refreshInFlightByHost[hostId], future)) {
          _refreshInFlightByHost.remove(hostId);
        }
        if (!completer.isCompleted) completer.complete(token);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_refreshInFlightByHost[hostId], future)) {
          _refreshInFlightByHost.remove(hostId);
        }
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      },
    );
    return future;
  }

  Future<String> _doRefreshAccessTokenFor(String hostId) async {
    final baseUrl = baseUrlsByHost[hostId] ?? '';
    if (baseUrl.isEmpty) {
      throw StateError('host base url unknown');
    }
    final manager = managerFor(hostId: hostId, baseUrl: baseUrl);
    final token = await manager.refreshAccessToken(hostId: hostId);
    if (token == null || token.isEmpty) {
      // 只有服务端明确 401（凭据已被清空）才清内存 token；弱网 / 5xx 保留
      // 本地 token，避免 UI 误判登出。
      final storedRefresh = await authCredentials.read(
        AuthCredentialKeys.refreshToken(hostId),
      );
      if (storedRefresh == null || storedRefresh.isEmpty) {
        tokensByHost[hostId] = null;
        throw hardAuthRefreshError();
      }
      // 存储里仍有 refresh token，说明只是网络/5xx 刷新未成功：抛临时异常。
      throw const TransientAuthRefreshException();
    }
    tokensByHost[hostId] = token;
    final session = manager.session;
    if (session != null) ownerKeysByHost[hostId] = session.userId;
    return token;
  }

  void dispose() {
    for (final manager in _managers.values) {
      manager.dispose();
    }
    _managers.clear();
    _managerBaseUrls.clear();
    _refreshInFlightByHost.clear();
    for (final client in _authClients.values) {
      client.close();
    }
    _authClients.clear();
  }
}

/// 应用级组合服务容器：集中持有数据库、主机客户端池、运行时池与凭据存储。
///
/// 全局 [AppDatabase] 随应用进程存活，绝不随单个页面或 Host 关闭。
class AppServices {
  AppServices._({
    required this.db,
    required this.hostHub,
    required this.runtimeManager,
    required this.secureCredentialStore,
    required this.authCredentialStore,
    required this.onboardingPrefs,
    required this.hostProbeClient,
    required this.broker,
    required this.enableNetworkIO,
  });

  factory AppServices.create({
    required AppDatabase db,
    SecureCredentialStore? secureCredentialStore,
    AuthCredentialStore? authCredentialStore,
    OnboardingPrefsStore? onboardingPrefs,
    HostProbeClient? hostProbeClient,
    HostSessionHub? hostHub,
    HostRuntimeManager? runtimeManager,
    bool enableNetworkIO = true,
    AuthApi Function(String normalizedBaseUrl)? authApiBuilder,
  }) {
    final secure = secureCredentialStore ?? FlutterSecureCredentialStore();
    final auth = authCredentialStore ?? FlutterSecureAuthCredentialStore();
    final broker = AuthTokenBroker(
      hostCredentials: secure,
      authCredentials: auth,
      authApiBuilder: authApiBuilder,
    );
    final hub = hostHub ?? HostSessionHub(db: db);
    final manager = runtimeManager ?? HostRuntimeManager(db: db, hub: hub);
    final prefs =
        onboardingPrefs ?? SettingsOnboardingPrefsStore(SettingsRepository(db));
    return AppServices._(
      db: db,
      hostHub: hub,
      runtimeManager: manager,
      secureCredentialStore: secure,
      authCredentialStore: auth,
      onboardingPrefs: prefs,
      hostProbeClient: hostProbeClient ?? const HttpHostProbeClient(),
      broker: broker,
      enableNetworkIO: enableNetworkIO,
    );
  }

  final AppDatabase db;
  final HostSessionHub hostHub;
  final HostRuntimeManager runtimeManager;
  final SecureCredentialStore secureCredentialStore;
  final AuthCredentialStore authCredentialStore;
  final OnboardingPrefsStore onboardingPrefs;
  final HostProbeClient hostProbeClient;
  final AuthTokenBroker broker;

  /// 测试注入关闭真实网络连接（WebSocket / 后台同步）的开关。
  final bool enableNetworkIO;

  Future<void> Function(String raw)? _deepLinkHandler;

  String? tokenFor(String hostId) {
    final cached = broker.tokenSync(hostId);
    if (cached != null && cached.isNotEmpty) return cached;
    // 内存 token 若被意外清空而存储仍在，后台异步回填；首请求若遇 401 由刷新重放兜底。
    unawaited(
      broker.loadToken(hostId).then<void>((_) {}, onError: (Object _) {}),
    );
    return cached;
  }

  String ownerUserKeyFor(String hostId) => broker.ownerKeyFor(hostId);

  Future<String?> readAccessToken(String hostId) => broker.loadToken(hostId);

  AuthSessionManager authManagerFor({
    required String hostId,
    required String baseUrl,
  }) {
    return broker.managerFor(hostId: hostId, baseUrl: baseUrl);
  }

  HostApiClient authClientForBaseUrl(String baseUrl) =>
      broker.authClientForBaseUrl(baseUrl);

  void rememberSession({
    required String hostId,
    required String baseUrl,
    required AuthSessionData session,
  }) {
    broker.rememberSession(hostId: hostId, baseUrl: baseUrl, session: session);
  }

  void clearSession(String hostId) {
    broker.clearSession(hostId);
  }

  /// 确保主机已经在 `HostSessionHub` 中配置（含刷新回调与 token 提供器）。
  HostApiClient configureHost(AppHostProfile host, {String? baseUrlOverride}) {
    final baseUrl = _normalizeBaseUrl(
      baseUrlOverride ?? host.preferredBaseUrl ?? '',
    );
    if (baseUrl.isEmpty) {
      throw StateError(L10n.current.routeHostNoAddress);
    }
    broker.baseUrlsByHost[host.hostId] = baseUrl;
    final isDirect = host.mode == HostMode.direct;
    return hostHub.configureHost(
      hostId: host.hostId,
      mode: isDirect ? 'direct' : 'gateway',
      baseUrl: baseUrl,
      tokenProvider: () => tokenFor(host.hostId),
      refreshToken: isDirect
          ? null
          : () => broker.refreshAccessTokenFor(host.hostId),
      onAuthFailed: () => broker.tokensByHost[host.hostId] = null,
    );
  }

  Future<bool> refreshHostToken(String hostId) async {
    try {
      await broker.refreshAccessTokenFor(hostId);
      return true;
    } on TransientAuthRefreshException {
      rethrow;
    } catch (error) {
      if (isHardAuthFailureError(error)) return false;
      // 服务端 401 清掉了存储 refresh token 时才算硬失效；其余保留凭证重试。
      try {
        final stored = await authCredentialStore.read(
          AuthCredentialKeys.refreshToken(hostId),
        );
        if (stored != null && stored.isNotEmpty) {
          throw const TransientAuthRefreshException();
        }
      } on TransientAuthRefreshException {
        rethrow;
      } catch (_) {}
      return false;
    }
  }

  Future<AppHostProfile?> _resolveHostProfile(String hostId) async {
    try {
      final row = await HostProfileRepository(db).getHost(hostId);
      if (row != null) return AppHostProfile.fromRow(row);
    } catch (_) {
      return null;
    }
    return null;
  }

  /// 幂等确保指定主机的运行时已创建并启动（Gateway 模式连接 WS 与同步引擎）。
  ///
  /// 重复调用安全：`HostRuntimeManager.acquire` 复用同配置 runtime，
  /// `HostRuntime.start` 由 `_started` 守卫幂等。
  Future<HostRuntime> ensureHostRuntimeStarted(AppHostProfile host) async {
    final baseUrl = _normalizeBaseUrl(host.preferredBaseUrl ?? '');
    if (baseUrl.isEmpty) {
      throw StateError(L10n.current.routeHostNoAddress);
    }
    configureHost(host, baseUrlOverride: baseUrl);
    final rt = await runtimeManager.acquire(
      config: HostRuntimeConfig(
        hostId: host.hostId,
        mode: host.mode.wireValue,
        baseUrl: baseUrl,
        ownerUserKey: ownerUserKeyFor(host.hostId),
      ),
      tokenProvider: () => tokenFor(host.hostId) ?? '',
      onAuthRefresh: host.mode == HostMode.gateway
          ? () => refreshHostToken(host.hostId)
          : null,
      onAuthFailed: () => clearSession(host.hostId),
    );
    if (enableNetworkIO) {
      await rt.start();
    }
    return rt;
  }

  /// 用户手势「立即重连」：runtime 或 socket 尚未创建时也会先创建并启动，
  /// 再触发 socket 立即重连与一次轻量鉴权探活。
  Future<void> reconnectHostNow(String hostId, {AppHostProfile? host}) async {
    final profile = host ?? await _resolveHostProfile(hostId);
    if (profile == null) {
      throw StateError(L10n.current.routeAddHostFirst);
    }
    if (!enableNetworkIO) return;
    final runtime = await ensureHostRuntimeStarted(profile);
    if (profile.mode == HostMode.gateway) {
      runtime.socket?.reconnectNow();
    }
    try {
      final client = hostHub.apiClientFor(hostId);
      await client.get(
        '/api/v1/meta',
        extra: const <String, dynamic>{HostApiClient.extraSkipAuth: false},
      );
    } catch (_) {
      // 探活失败由连接状态/登录态汇总如实呈现，不向调用方抛错。
    }
  }

  /// 启动所有启用中的 Gateway 主机运行时；单台失败不影响其它主机。
  Future<void> ensureAllHostsRuntimes(List<AppHostProfile> hosts) async {
    if (!enableNetworkIO) return;
    await Future.wait<void>([
      for (final host in hosts)
        if (host.enabled && host.mode == HostMode.gateway)
          () async {
            try {
              await ensureHostRuntimeStarted(host);
            } catch (_) {
              // 单台主机配置不完整或启动失败时不阻塞其它主机。
            }
          }(),
    ]);
  }

  void registerDeepLinkHandler(Future<void> Function(String raw) handler) {
    _deepLinkHandler = handler;
  }

  void unregisterDeepLinkHandler(Future<void> Function(String raw) handler) {
    if (_deepLinkHandler == handler) _deepLinkHandler = null;
  }

  /// 公开深链入口：平台插件或测试可直接调用。
  Future<void> handleDeepLink(String raw) async {
    final handler = _deepLinkHandler;
    if (handler != null) await handler(raw);
  }

  Future<void> dispose({bool closeDatabase = false}) async {
    await runtimeManager.dispose();
    hostHub.dispose();
    broker.dispose();
    if (closeDatabase) {
      await db.close();
    }
  }
}
