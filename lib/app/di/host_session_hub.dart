import 'package:dio/dio.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'package:kimi_client/app/di/command_transport_bridge.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';
import 'package:kimi_client/core/db/database.dart';

// (No feature imports needed; remove accidental icon import below in clean step.)

class _HostClientEntry {
  _HostClientEntry({
    required this.hostId,
    required this.mode,
    required this.baseUrl,
    required this.apiClient,
    required this.bridge,
    required this.commandPort,
    required this.qualityMonitor,
    this.tokenProvider,
    this.refreshHandler,
    this.authFailedHandler,
  });

  final String hostId;
  final String mode;
  final String baseUrl;
  final HostApiClient apiClient;
  final CommandTransportBridge bridge;
  final SessionCommandPort commandPort;
  final LinkQualityMonitor qualityMonitor;

  /// 以下回调为可变引用：同 `baseUrl`/`mode` 复用 entry 时热更新，
  /// `apiClient` 内部闭包每次读取最新值，绝不重建已创建的 Dio。
  String? Function()? tokenProvider;
  TokenRefreshFn? refreshHandler;
  void Function()? authFailedHandler;
}

/// 按 `hostId` 复用与缓存网络客户端、`SessionCommandPort` 与链路质量评估器。
///
/// - 同一 `hostId` 且 `baseUrl`/`mode` 不变时复用同一个 `HostApiClient`（共享其
///   token 单飞刷新协调器、in-flight GET 合并与 42901 封禁冷却计时）。
/// - 地址或模式变更时关闭旧 `HostApiClient`（取消其挂起请求）并新建，绝不影响
///   全局 [AppDatabase]（本地草稿数据库随 App 存活，不随任何单个 Host 关闭）。
/// - 移除单个 Host（`removeHost`）只清理该 Host 的资源，其它 Host 继续正常工作。
class HostSessionHub {
  HostSessionHub({
    required this.db,
    HostApiClient Function({
      required String baseUrl,
      required String? Function()? accessTokenProvider,
      required LinkQualityMonitor qualityMonitor,
      required String hostKey,
    })?
    apiClientFactory,
    HttpClientAdapter Function()? adapterFactory,
    SessionCommandPort Function({
      required String mode,
      required CommandTransportBridge bridge,
    })?
    commandPortFactory,
  }) : _customApiClientFactory = apiClientFactory,
       _httpClientAdapterFactory = adapterFactory,
       _commandPortFactory = commandPortFactory ?? _defaultCommandPort;

  final AppDatabase db;
  final HostApiClient Function({
    required String baseUrl,
    required String? Function()? accessTokenProvider,
    required LinkQualityMonitor qualityMonitor,
    required String hostKey,
  })?
  _customApiClientFactory;
  final HttpClientAdapter Function()? _httpClientAdapterFactory;
  final SessionCommandPort Function({
    required String mode,
    required CommandTransportBridge bridge,
  })
  _commandPortFactory;

  final Map<String, _HostClientEntry> _entries = <String, _HostClientEntry>{};
  bool _disposed = false;

  static HostApiClient _defaultApiClient({
    required String baseUrl,
    required String? Function()? accessTokenProvider,
    required LinkQualityMonitor qualityMonitor,
    required String hostKey,
    TokenRefreshFn? refreshToken,
    void Function()? onAuthFailed,
    HttpClientAdapter? httpClientAdapter,
  }) {
    return HostApiClient(
      baseUrl: baseUrl,
      accessTokenProvider: accessTokenProvider,
      linkQualityProvider: qualityMonitor,
      hostKey: hostKey,
      refreshToken: refreshToken,
      onAuthFailed: onAuthFailed,
      httpClientAdapter: httpClientAdapter,
    );
  }

  static SessionCommandPort _defaultCommandPort({
    required String mode,
    required CommandTransportBridge bridge,
  }) {
    if (mode == 'direct') {
      return DirectKapCommandAdapter(bridge.call);
    }
    return GatewayCommandAdapter(bridge.call);
  }

  /// 获取或创建指定 Host 的客户端组；返回当前配置的 baseUrl。
  HostApiClient configureHost({
    required String hostId,
    required String mode,
    required String baseUrl,
    String? Function()? tokenProvider,
    TokenRefreshFn? refreshToken,
    void Function()? onAuthFailed,
  }) {
    if (_disposed) throw StateError('HostSessionHub is disposed');
    final normalizedMode = mode == 'direct' ? 'direct' : 'gateway';
    final existing = _entries[hostId];
    final canReuse =
        existing != null &&
        existing.baseUrl == baseUrl &&
        existing.mode == normalizedMode;
    if (existing != null && canReuse) {
      if (tokenProvider != null) existing.tokenProvider = tokenProvider;
      if (refreshToken != null) existing.refreshHandler = refreshToken;
      if (onAuthFailed != null) existing.authFailedHandler = onAuthFailed;
      existing.apiClient.resetAuthFailureLatch();
      return existing.apiClient;
    }
    if (existing != null) {
      _closeEntry(existing);
    }
    late _HostClientEntry entry;
    String? readToken() => entry.tokenProvider?.call();
    Future<String> readRefreshToken() {
      final handler = entry.refreshHandler;
      if (handler == null) {
        throw StateError('No refresh handler configured for host $hostId');
      }
      return handler();
    }

    void notifyAuthFailed() {
      entry.authFailedHandler?.call();
    }

    final quality = LinkQualityMonitor(hostId: hostId);
    final customFactory = _customApiClientFactory;
    final apiClient = customFactory != null
        ? customFactory(
            baseUrl: baseUrl,
            accessTokenProvider: readToken,
            qualityMonitor: quality,
            hostKey: 'host_$hostId',
          )
        : _defaultApiClient(
            baseUrl: baseUrl,
            accessTokenProvider: readToken,
            qualityMonitor: quality,
            hostKey: 'host_$hostId',
            refreshToken: readRefreshToken,
            onAuthFailed: notifyAuthFailed,
            httpClientAdapter: _httpClientAdapterFactory?.call(),
          );
    final bridge = CommandTransportBridge(
      client: apiClient,
      baseUrl: baseUrl,
      accessTokenProvider: readToken,
    );
    final commandPort = _commandPortFactory(
      mode: normalizedMode,
      bridge: bridge,
    );
    entry = _HostClientEntry(
      hostId: hostId,
      mode: normalizedMode,
      baseUrl: baseUrl,
      apiClient: apiClient,
      bridge: bridge,
      commandPort: commandPort,
      qualityMonitor: quality,
      tokenProvider: tokenProvider,
      refreshHandler: refreshToken,
      authFailedHandler: onAuthFailed,
    );
    _entries[hostId] = entry;
    return apiClient;
  }

  bool hasHost(String hostId) => _entries.containsKey(hostId);

  HostApiClient apiClientFor(String hostId) => _requireEntry(hostId).apiClient;
  CommandTransportBridge bridgeFor(String hostId) =>
      _requireEntry(hostId).bridge;
  SessionCommandPort commandPortFor(String hostId) =>
      _requireEntry(hostId).commandPort;
  LinkQualityMonitor qualityMonitorFor(String hostId) =>
      _requireEntry(hostId).qualityMonitor;

  List<String> get activeHostIds => List<String>.unmodifiable(_entries.keys);

  void updateToken(String hostId, String? token) {
    final entry = _requireEntry(hostId);
    entry.tokenProvider = token == null || token.isEmpty ? null : () => token;
  }

  void removeHost(String hostId) {
    final entry = _entries.remove(hostId);
    if (entry != null) _closeEntry(entry);
  }

  void _closeEntry(_HostClientEntry entry) {
    entry.apiClient.close(force: true);
    entry.qualityMonitor.dispose();
  }

  _HostClientEntry _requireEntry(String hostId) {
    final e = _entries[hostId];
    if (e == null) {
      throw StateError('Host $hostId is not configured in HostSessionHub');
    }
    return e;
  }

  /// 关闭所有 Host 客户端资源；**不关闭全局 [db]**。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final e in _entries.values) {
      _closeEntry(e);
    }
    _entries.clear();
  }
}
