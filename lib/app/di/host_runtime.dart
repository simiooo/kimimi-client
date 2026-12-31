import 'dart:async';

import 'package:kimi_protocol/kimi_protocol.dart';

import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/gateway_socket.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/local_outbox_replayer.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/app/di/host_session_hub.dart';

/// 把用户配置的 Host `baseUrl`（http/https/ws/wss）归一化为 Gateway WSS `/api/v1/ws` 地址。
Uri buildGatewayWsUri(String baseUrl) {
  final trimmed = baseUrl.trim();
  final uri = Uri.parse(trimmed);
  final scheme = switch (uri.scheme.toLowerCase()) {
    'https' || 'wss' => 'wss',
    _ => 'ws',
  };
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path.endsWith('/ws')) {
    // already explicit ws path
  } else if (path.endsWith('/api/v1')) {
    path = '$path/ws';
  } else {
    path = '$path/api/v1/ws';
  }
  return Uri(
    scheme: scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: path,
  );
}

class HostRuntimeConfig {
  const HostRuntimeConfig({
    required this.hostId,
    required this.mode,
    required this.baseUrl,
    required this.ownerUserKey,
  });

  final String hostId;
  final String mode;
  final String baseUrl;
  final String ownerUserKey;

  bool get isGateway => mode != 'direct';

  String get signature => '$hostId|$mode|$baseUrl|$ownerUserKey';
}

/// 单个 Host 的完整运行单元：聚合 `HostApiClient`、`SessionCommandPort`、
/// 链路质量监控、WSS `GatewaySocket`、`SyncEngine` 与本地 Outbox 重投器。
///
/// - Gateway 模式：完整启用 `GatewaySocket` + `SyncEngine` 增量同步 + `LocalOutboxReplayer`，
///   上线时自动回放本地未发消息并拉取列表增量。
/// - Direct 直连模式：提供直连 `HostApiClient` 与 `DirectKapCommandAdapter`，不启动 Gateway
///   专有 `SyncEngine`（直连原生上游 WS 无 Gateway 外层信封与 sync journal）。
class HostRuntime {
  HostRuntime({
    required this.config,
    required HostSessionHub hub,
    required this.db,
    this.tokenProvider,
    this.onAuthRefresh,
    this.onAuthFailed,
    this.socketFactory,
  }) {
    final refreshCallback = onAuthRefresh;
    TokenRefreshFn? refreshToken;
    if (refreshCallback != null) {
      refreshToken = () async {
        final ok = await refreshCallback();
        if (!ok) throw hardAuthRefreshError('auth refresh failed');
        final token = tokenProvider?.call();
        if (token == null || token.isEmpty) {
          throw StateError('empty token after refresh');
        }
        return token;
      };
    }
    final hubClient = hub.configureHost(
      hostId: config.hostId,
      mode: config.mode,
      baseUrl: config.baseUrl,
      tokenProvider: tokenProvider,
      refreshToken: refreshToken,
      onAuthFailed: onAuthFailed,
    );
    _apiClient = hubClient;
    _commandPort = hub.commandPortFor(config.hostId);
    _qualityMonitor = hub.qualityMonitorFor(config.hostId);

    if (config.isGateway) {
      final socket = socketFactory != null
          ? socketFactory!(config.baseUrl)
          : GatewaySocket(
              urlBuilder: () => buildGatewayWsUri(config.baseUrl),
              tokenProvider: () => tokenProvider?.call(),
              authMode: WsAuthMode.header,
              onAuthRequired: _handleAuthRequired,
            );
      _socket = socket;
      final engine = SyncEngine(
        hostId: config.hostId,
        ownerUserKey: config.ownerUserKey,
        db: db,
        transport: socket,
        apiClient: _apiClient,
      );
      _syncEngine = engine;
      socket.updateDigestPayloadProvider(engine.buildDigestPayload);
      _outboxReplayer = LocalOutboxReplayer(
        hostId: config.hostId,
        outboxRepository: LocalOutboxRepository(db),
        apiClient: _apiClient,
      );
    }
  }

  final HostRuntimeConfig config;
  final AppDatabase db;
  final String Function()? tokenProvider;
  final Future<bool> Function()? onAuthRefresh;
  final void Function()? onAuthFailed;
  final GatewaySocket Function(String baseUrl)? socketFactory;

  late final HostApiClient _apiClient;
  late final SessionCommandPort _commandPort;
  late final LinkQualityMonitor _qualityMonitor;
  GatewaySocket? _socket;
  SyncEngine? _syncEngine;
  LocalOutboxReplayer? _outboxReplayer;

  final StreamController<void> _onlineController =
      StreamController<void>.broadcast();
  StreamSubscription<ConnectionSnapshot>? _connSub;
  StreamSubscription<GatewayEvent>? _gwEventSub;
  bool _wasOnline = false;
  bool _started = false;
  bool _disposed = false;

  HostApiClient get apiClient => _apiClient;
  SessionCommandPort get commandPort => _commandPort;
  LinkQualityMonitor get qualityMonitor => _qualityMonitor;
  GatewaySocket? get socket => _socket;
  SyncEngine? get syncEngine => _syncEngine;
  LocalOutboxReplayer? get outboxReplayer => _outboxReplayer;

  bool get isGateway => config.isGateway;

  Stream<void> get onConnected => _onlineController.stream;

  Stream<ConnectionSnapshot> get connectionSnapshots =>
      _socket?.connectionSnapshots ?? const Stream<ConnectionSnapshot>.empty();

  ConnectionSnapshot? get currentConnection => _socket?.current;

  Future<bool> _handleAuthRequired() async {
    final cb = onAuthRefresh;
    if (cb == null) return false;
    try {
      return await cb();
    } on TransientAuthRefreshException {
      rethrow;
    } catch (_) {
      return false;
    }
  }

  /// 启动同步引擎与 socket（幂等）。不阻塞等待永久在线，connect 内部自退避重连。
  Future<void> start() async {
    if (_disposed || _started) return;
    _started = true;
    final socket = _socket;
    final engine = _syncEngine;
    final replayer = _outboxReplayer;
    if (socket != null && engine != null) {
      await engine.initialize();
      if (_disposed) return;
      _connSub = socket.connectionSnapshots.listen((snap) {
        if (_disposed) return;
        final online = snap.phase == ConnectionPhase.online;
        if (online && !_wasOnline) {
          _wasOnline = true;
          if (!_onlineController.isClosed) _onlineController.add(null);
          unawaited(_safeRefreshAfterOnline());
        } else if (!online) {
          _wasOnline = false;
        }
      });
      if (replayer != null) {
        _gwEventSub = engine.gatewayEvents.listen((ev) {
          if (_disposed) return;
          if (ev is PromptDeliveryEvent) {
            unawaited(replayer.applyPromptDelivery(ev).catchError((_) {}));
          }
        }, onError: (Object _, StackTrace _) {});
      }
      await socket.connect();
    }
  }

  Future<void> _safeRefreshAfterOnline() async {
    final replayer = _outboxReplayer;
    final engine = _syncEngine;
    try {
      await replayer?.replayPending();
    } catch (_) {}
    try {
      await engine?.refreshList(forceFull: false);
    } catch (_) {}
  }

  Future<void> refresh({bool forceFull = false}) async {
    if (_disposed) return;
    await _outboxReplayer?.replayPending();
    await _syncEngine?.refreshList(forceFull: forceFull);
  }

  /// 通知应用回到前台（立即校验活性/重连）。
  void onAppResumed() {
    _socket?.onAppResumed();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _connSub?.cancel();
    _connSub = null;
    await _gwEventSub?.cancel();
    _gwEventSub = null;
    _outboxReplayer?.dispose();
    final engine = _syncEngine;
    if (engine != null) {
      await engine.dispose();
    }
    _socket?.dispose();
    if (!_onlineController.isClosed) {
      await _onlineController.close();
    }
  }
}

/// 多 Host 运行时池：按 `hostId` 隔离各自的连接与同步状态。
class HostRuntimeManager {
  HostRuntimeManager({
    required this.db,
    HostSessionHub? hub,
    this.socketFactory,
  }) : _hub = hub ?? HostSessionHub(db: db);

  final AppDatabase db;
  final HostSessionHub _hub;
  final GatewaySocket Function(String baseUrl)? socketFactory;
  final Map<String, HostRuntime> _runtimes = <String, HostRuntime>{};
  bool _disposed = false;

  List<HostRuntime> get activeRuntimes =>
      List<HostRuntime>.unmodifiable(_runtimes.values);

  HostRuntime? runtimeFor(String hostId) => _runtimes[hostId];

  /// 获取或创建指定 Host 的运行单元；`ownerUserKey` 变化时（切换登录用户）
  /// 销毁旧 runtime 重建以隔离游标/Outbox 归属，但底层草稿表 A 类数据不删除。
  Future<HostRuntime> acquire({
    required HostRuntimeConfig config,
    String Function()? tokenProvider,
    Future<bool> Function()? onAuthRefresh,
    void Function()? onAuthFailed,
  }) async {
    if (_disposed) throw StateError('HostRuntimeManager is disposed');
    final existing = _runtimes[config.hostId];
    if (existing != null) {
      if (existing.config.ownerUserKey == config.ownerUserKey &&
          existing.config.baseUrl == config.baseUrl &&
          existing.config.mode == config.mode) {
        return existing;
      }
      await existing.dispose();
      _runtimes.remove(config.hostId);
    }
    final rt = HostRuntime(
      config: config,
      hub: _hub,
      db: db,
      tokenProvider: tokenProvider,
      onAuthRefresh: onAuthRefresh,
      onAuthFailed: onAuthFailed,
      socketFactory: socketFactory,
    );
    _runtimes[config.hostId] = rt;
    return rt;
  }

  Future<void> remove(String hostId) async {
    final rt = _runtimes.remove(hostId);
    if (rt != null) await rt.dispose();
    _hub.removeHost(hostId);
  }

  Future<void> onAppResumed() async {
    for (final rt in _runtimes.values) {
      rt.onAppResumed();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final all = _runtimes.values.toList(growable: false);
    _runtimes.clear();
    for (final rt in all) {
      await rt.dispose();
    }
    _hub.dispose();
  }
}
