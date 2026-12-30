import 'package:kimi_client/app/di/host_runtime.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';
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
  });

  final SecureCredentialStore hostCredentials;
  final AuthCredentialStore authCredentials;
  final Map<String, String> baseUrlsByHost = <String, String>{};
  final Map<String, String?> tokensByHost = <String, String?>{};
  final Map<String, String> ownerKeysByHost = <String, String>{};
  final Map<String, HostApiClient> _authClients = <String, HostApiClient>{};
  final Map<String, AuthSessionManager> _managers =
      <String, AuthSessionManager>{};

  HostApiClient authClientForBaseUrl(String baseUrl) {
    final normalized = _normalizeBaseUrl(baseUrl);
    return _authClients.putIfAbsent(normalized, () {
      return HostApiClient(baseUrl: normalized);
    });
  }

  HttpAuthApi _httpAuthApiForBaseUrl(String baseUrl) {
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
    final key = '$hostId|$normalized';
    final existing = _managers[key];
    if (existing != null) {
      if (normalized.isNotEmpty) baseUrlsByHost[hostId] = normalized;
      return existing;
    }
    if (normalized.isNotEmpty) baseUrlsByHost[hostId] = normalized;
    final manager = AuthSessionManager(
      api: _httpAuthApiForBaseUrl(normalized),
      credentialStore: authCredentials,
      deviceName: 'kimi-client',
    );
    _managers[key] = manager;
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

  Future<String> refreshAccessTokenFor(String hostId) async {
    final baseUrl = baseUrlsByHost[hostId] ?? '';
    if (baseUrl.isEmpty) {
      throw StateError('host base url unknown');
    }
    final manager = managerFor(hostId: hostId, baseUrl: baseUrl);
    final token = await manager.refreshAccessToken(hostId: hostId);
    if (token == null || token.isEmpty) {
      tokensByHost[hostId] = null;
      throw StateError('refresh token failed');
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
  }) {
    final secure = secureCredentialStore ?? FlutterSecureCredentialStore();
    final auth = authCredentialStore ?? FlutterSecureAuthCredentialStore();
    final broker = AuthTokenBroker(
      hostCredentials: secure,
      authCredentials: auth,
    );
    final hub =
        hostHub ??
        HostSessionHub(
          db: db,
          apiClientFactory:
              ({
                required String baseUrl,
                required String? Function()? accessTokenProvider,
                required LinkQualityMonitor qualityMonitor,
                required String hostKey,
              }) {
                final hostId = hostKey.startsWith('host_')
                    ? hostKey.substring('host_'.length)
                    : hostKey;
                return HostApiClient(
                  baseUrl: baseUrl,
                  accessTokenProvider: accessTokenProvider,
                  linkQualityProvider: qualityMonitor,
                  hostKey: hostKey,
                  refreshToken: () => broker.refreshAccessTokenFor(hostId),
                  onAuthFailed: () => broker.tokensByHost[hostId] = null,
                );
              },
        );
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

  String? tokenFor(String hostId) => broker.tokenSync(hostId);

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
      tokenProvider: () => broker.tokensByHost[host.hostId],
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
    } catch (_) {
      return false;
    }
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
