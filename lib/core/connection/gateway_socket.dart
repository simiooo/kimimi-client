import '../api/auth_refresh.dart';

import 'dart:async';
// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:kimi_client/core/api/models.dart' show fullJitterBackoff;
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 可注入的 WebSocket 通道工厂（默认 [IOWebSocketChannel.connect]）。
typedef WebSocketChannelFactory = WebSocketChannel Function(
  Uri uri, {
  Map<String, dynamic>? headers,
  Iterable<String>? protocols,
});

typedef WebSocketUrlBuilder = FutureOr<Uri> Function();
typedef WebSocketTokenProvider = FutureOr<String?> Function();

/// WS 鉴权方式：`Authorization: Bearer <token>` 请求头或
/// `kimi-code.bearer.<token>` 子协议。
enum WsAuthMode { header, subprotocol }

WebSocketChannel defaultWebSocketChannelFactory(
  Uri uri, {
  Map<String, dynamic>? headers,
  Iterable<String>? protocols,
}) {
  return IOWebSocketChannel.connect(
    uri,
    headers: headers,
    protocols: protocols,
  );
}

/// 单个 `/api/v1/ws` 连接生命周期监督器：
/// - 幂等 connect/dispose，无孤儿 socket / Timer；
/// - 15s ping 心跳、25s 无入站帧 stale 主动重连；
/// - 30s `sync.digest` 对账 + 5s ack 超时判定半开假连接并强制重连；
/// - Full Jitter 断线重连退避（0.5s → 30s），成功后 attempt 清零；
/// - 401/4401 鉴权关闭触发单飞 onAuthRequired；
/// - connectivity_plus 与前台回调立即重连/校验活性；
/// - 42901 上游冷却通知不影响本 WS 连接。
class GatewaySocket implements SyncTransport {
  GatewaySocket({
    required WebSocketUrlBuilder urlBuilder,
    WebSocketTokenProvider? tokenProvider,
    WsAuthMode authMode = WsAuthMode.header,
    WebSocketChannelFactory? channelFactory,
    Duration pingInterval = const Duration(seconds: 15),
    Duration staleTimeout = const Duration(seconds: 25),
    Duration digestInterval = const Duration(seconds: 30),
    Duration digestAckTimeout = const Duration(seconds: 5),
    Duration connectTimeout = const Duration(seconds: 15),
    bool autoReconnect = true,
    Duration backoffBase = const Duration(milliseconds: 500),
    Duration backoffCap = const Duration(seconds: 30),
    int maxAuthRefreshAttempts = 2,
    math.Random? random,
    int? randomSeed,
    FutureOr<bool> Function()? onAuthRequired,
    FutureOr<Map<String, dynamic>> Function()? digestPayloadProvider,
    Stream<List<ConnectivityResult>>? connectivityStream,
    bool listenConnectivity = true,
    void Function()? onNetworkChanged,
    int Function()? nowMs,
  }) : _urlBuilder = urlBuilder,
       _tokenProvider = tokenProvider,
       _authMode = authMode,
       _channelFactory = channelFactory ?? defaultWebSocketChannelFactory,
       _pingInterval = pingInterval,
       _staleTimeout = staleTimeout,
       _digestInterval = digestInterval,
       _digestAckTimeout = digestAckTimeout,
       _connectTimeout = connectTimeout,
       _autoReconnect = autoReconnect,
       _backoffBase = backoffBase,
       _backoffCap = backoffCap,
       _maxAuthRefreshAttempts = maxAuthRefreshAttempts,
       _random = random ?? math.Random(randomSeed),
       _onAuthRequired = onAuthRequired,
       _digestPayloadProvider =
           digestPayloadProvider ??
           (() => <String, dynamic>{'items': <dynamic>[], 'list_rev': 0}),
       _connectivityStream = connectivityStream,
       _listenConnectivity = listenConnectivity,
       _onNetworkChanged = onNetworkChanged,
       _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _initConnectivity();
  }

  static const Set<int> authCloseCodes = <int>{401, 4401, 4403};
  static const int weakRttThresholdMs = 800;

  final WebSocketUrlBuilder _urlBuilder;
  final WebSocketTokenProvider? _tokenProvider;
  final WsAuthMode _authMode;
  final WebSocketChannelFactory _channelFactory;
  final Duration _pingInterval;
  final Duration _staleTimeout;
  final Duration _digestInterval;
  final Duration _digestAckTimeout;
  final Duration _connectTimeout;
  final bool _autoReconnect;
  final Duration _backoffBase;
  final Duration _backoffCap;
  final int _maxAuthRefreshAttempts;
  final math.Random _random;
  final FutureOr<bool> Function()? _onAuthRequired;
  FutureOr<Map<String, dynamic>> Function() _digestPayloadProvider;
  final Stream<List<ConnectivityResult>>? _connectivityStream;
  final bool _listenConnectivity;
  final void Function()? _onNetworkChanged;
  final int Function() _nowMs;

  final ConnectionState _state = ConnectionState();
  final StreamController<Map<String, dynamic>> _framesController =
      StreamController<Map<String, dynamic>>.broadcast();
  final Completer<void> _disposeCompleter = Completer<void>();

  WebSocketChannel? _channel;
  WebSocketChannel? _pendingChannel;
  StreamSubscription<dynamic>? _streamSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  int _channelGeneration = 0;

  Future<void>? _connectingFuture;
  Future<void>? _authRefreshFuture;
  Timer? _pingTimer;
  Timer? _staleTimer;
  Timer? _digestTimer;
  Timer? _digestAckTimer;
  Timer? _reconnectTimer;
  Timer? _connectTimeoutTimer;
  Completer<void>? _pendingReadyCompleter;

  bool _disposed = false;
  bool _manualDisconnect = false;
  bool _authRequired = false;
  bool _upstreamDegraded = false;
  int _authFailures = 0;
  int _attempt = 0;
  int _digestRequestSeq = 0;
  String? _lastError;
  int? _nextRetryAtMs;
  int? _lastConnectedAtMs;
  int? _lastSeenMs;
  int? _connectedSinceMs;
  int? _rttMs;
  int? _pendingPingSentAtMs;
  ConnectionPhase _phase = ConnectionPhase.disconnected;

  ConnectionSnapshot get current => _state.current;

  Stream<ConnectionSnapshot> get snapshots => _state.stream;

  @override
  Stream<ConnectionSnapshot> get connectionSnapshots => _state.stream;

  @override
  Stream<Map<String, dynamic>> get frames => _framesController.stream;

  @override
  bool get isConnected =>
      !_disposed && _phase == ConnectionPhase.online && _channel != null;

  bool get isDisposed => _disposed;

  int get attempt => _attempt;

  /// 替换 `sync.digest` 载荷提供者（SyncEngine 组装后回填）。
  void updateDigestPayloadProvider(
    FutureOr<Map<String, dynamic>> Function() provider,
  ) {
    _digestPayloadProvider = provider;
  }

  /// 建立连接；幂等：并发调用共享同一 Future，已在线直接返回。
  /// 单次连接失败不会抛异常，而是进入退避重连（或鉴权回调）。
  Future<void> connect() {
    if (_disposed) {
      return Future<void>.error(StateError('GatewaySocket is disposed'));
    }
    final inFlight = _connectingFuture;
    if (inFlight != null) return inFlight;
    if (_phase == ConnectionPhase.online && _channel != null) {
      return Future<void>.value();
    }
    _manualDisconnect = false;
    return _startConnect(reconnecting: _phase == ConnectionPhase.reconnecting);
  }

  Future<void> _startConnect({required bool reconnecting}) {
    if (_disposed || _manualDisconnect) return Future<void>.value();
    final inFlight = _connectingFuture;
    if (inFlight != null) return inFlight;
    if (_phase == ConnectionPhase.online && _channel != null) {
      return Future<void>.value();
    }
    _cancelReconnectTimer();
    late final Future<void> tracked;
    tracked = _connectOnce(reconnecting: reconnecting).whenComplete(() {
      if (identical(_connectingFuture, tracked)) _connectingFuture = null;
    });
    _connectingFuture = tracked;
    return tracked;
  }

  Future<void> _connectOnce({required bool reconnecting}) async {
    _cancelReconnectTimer();
    _phase = reconnecting
        ? ConnectionPhase.reconnecting
        : ConnectionPhase.connecting;
    _nextRetryAtMs = null;
    _publish();

    Uri uri;
    String? token;
    try {
      uri = await _urlBuilder();
      token = _tokenProvider == null ? null : await _tokenProvider();
    } catch (error) {
      if (_disposed) return;
      _scheduleReconnectAfterFailure(error);
      return;
    }
    if (_disposed || _manualDisconnect) return;

    final headers = <String, dynamic>{};
    final protocols = <String>[];
    if (token != null && token.trim().isNotEmpty) {
      if (_authMode == WsAuthMode.header) {
        headers['Authorization'] = 'Bearer $token';
      } else {
        protocols.add('kimi-code.bearer.$token');
      }
    }

    WebSocketChannel channel;
    try {
      channel = _channelFactory(
        uri,
        headers: headers.isEmpty ? null : headers,
        protocols: protocols.isEmpty ? null : protocols,
      );
    } catch (error) {
      if (_disposed) return;
      _scheduleReconnectAfterFailure(error);
      return;
    }

    _pendingChannel = channel;
    final readyCompleter = Completer<void>();
    _pendingReadyCompleter = readyCompleter;
    Timer? readyTimeoutTimer;
    unawaited(
      channel.ready.then<void>(
        (_) {
          if (!readyCompleter.isCompleted) readyCompleter.complete();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(error, stackTrace);
          }
        },
      ),
    );
    readyTimeoutTimer = Timer(_connectTimeout, () {
      if (!readyCompleter.isCompleted) {
        readyCompleter.completeError(
          TimeoutException('WebSocket connect timed out', _connectTimeout),
        );
      }
    });
    _connectTimeoutTimer = readyTimeoutTimer;
    try {
      await Future.any<void>([readyCompleter.future, _disposeCompleter.future]);
    } catch (error) {
      readyTimeoutTimer.cancel();
      if (identical(_pendingReadyCompleter, readyCompleter)) {
        _pendingReadyCompleter = null;
      }
      if (identical(_connectTimeoutTimer, readyTimeoutTimer)) {
        _connectTimeoutTimer = null;
      }
      if (identical(_pendingChannel, channel)) _pendingChannel = null;
      _safeCloseChannel(channel);
      if (_disposed) return;
      final closeCode = channel.closeCode;
      if (_isAuthError(error, closeCode)) {
        await _handleAuthRequired(error: error, closeCode: closeCode);
      } else {
        _scheduleReconnectAfterFailure(error, closeCode: closeCode);
      }
      return;
    }
    readyTimeoutTimer.cancel();
    if (identical(_pendingReadyCompleter, readyCompleter)) {
      _pendingReadyCompleter = null;
    }
    if (identical(_connectTimeoutTimer, readyTimeoutTimer)) {
      _connectTimeoutTimer = null;
    }

    if (_disposed || _manualDisconnect) {
      if (identical(_pendingChannel, channel)) _pendingChannel = null;
      _safeCloseChannel(channel);
      if (!_disposed && _manualDisconnect) {
        _phase = ConnectionPhase.disconnected;
        _publish();
      }
      return;
    }
    if (identical(_pendingChannel, channel)) _pendingChannel = null;
    _attachChannel(channel);
  }

  void _attachChannel(WebSocketChannel channel) {
    _channelGeneration++;
    final gen = _channelGeneration;
    _channel = channel;
    final now = _nowMs();
    _lastSeenMs = now;
    _lastConnectedAtMs = now;
    _connectedSinceMs = now;
    _rttMs = null;
    _pendingPingSentAtMs = null;
    _attempt = 0;
    _authFailures = 0;
    _authRequired = false;
    _lastError = null;
    _nextRetryAtMs = null;
    _phase = ConnectionPhase.online;

    _streamSub = channel.stream.listen(
      (dynamic data) {
        if (_disposed || gen != _channelGeneration) return;
        _handleIncoming(data, gen);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_disposed || gen != _channelGeneration) return;
        _handleSocketClosed(gen, error: error, closeCode: channel.closeCode);
      },
      onDone: () {
        if (_disposed || gen != _channelGeneration) return;
        _handleSocketClosed(gen, closeCode: channel.closeCode);
      },
      cancelOnError: false,
    );

    _startHeartbeatTimers();
    _publish();
  }

  void _startHeartbeatTimers() {
    _cancelHeartbeatTimers();
    if (_disposed) return;
    _pingTimer = Timer.periodic(_pingInterval, (_) => _sendPing());
    _resetStaleTimer();
    _digestTimer = Timer.periodic(_digestInterval, (_) => requestDigest());
  }

  void _resetStaleTimer() {
    _staleTimer?.cancel();
    _staleTimer = null;
    if (_disposed || _phase != ConnectionPhase.online) return;
    _staleTimer = Timer(_staleTimeout, () {
      if (_disposed || _phase != ConnectionPhase.online) return;
      _forceReconnect('stale_connection');
    });
  }

  void _cancelHeartbeatTimers() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _staleTimer?.cancel();
    _staleTimer = null;
    _digestTimer?.cancel();
    _digestTimer = null;
    _digestAckTimer?.cancel();
    _digestAckTimer = null;
  }

  void _cancelReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _handleIncoming(dynamic data, int gen) {
    _lastSeenMs = _nowMs();
    _resetStaleTimer();
    Map<String, dynamic>? frame;
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) frame = Map<String, dynamic>.from(decoded);
      } catch (_) {
        return;
      }
    } else if (data is List<int>) {
      try {
        final decoded = jsonDecode(utf8.decode(data));
        if (decoded is Map) frame = Map<String, dynamic>.from(decoded);
      } catch (_) {
        return;
      }
    } else if (data is Map) {
      try {
        frame = Map<String, dynamic>.from(data);
      } catch (_) {
        return;
      }
    }
    if (frame == null) return;
    final type = frame['type'];
    if (type == 'pong') {
      _handlePong(frame['payload']);
    } else if (type == 'digest_ack') {
      _digestAckTimer?.cancel();
      _digestAckTimer = null;
    } else if (type == 'gateway.notice') {
      _handleGatewayNotice(frame['payload']);
    }
    if (!_disposed &&
        gen == _channelGeneration &&
        !_framesController.isClosed) {
      _framesController.add(frame);
    }
  }

  void _handlePong(dynamic payload) {
    final now = _nowMs();
    final payloadMap = payload is Map ? payload : const <dynamic, dynamic>{};
    final rawTs = payloadMap['ts_ms'];
    final sentAt = _pendingPingSentAtMs ?? (rawTs is int ? rawTs : null);
    if (sentAt != null && now >= sentAt) {
      _rttMs = now - sentAt;
    }
    _pendingPingSentAtMs = null;
    _publish();
  }

  void _handleGatewayNotice(dynamic payload) {
    if (payload is! Map) return;
    final code = payload['code'];
    if (code == 42901) {
      // 上游冷却只影响上游链路，不影响本 WS 重连。
      _upstreamDegraded = true;
      _publish();
      return;
    }
    final upstream = payload['upstream_status'];
    if (upstream == 'degraded') {
      _upstreamDegraded = true;
      _publish();
    } else if (upstream == 'ok') {
      _upstreamDegraded = false;
      _publish();
    }
  }

  void _handleSocketClosed(int gen, {Object? error, int? closeCode}) {
    if (_disposed || gen != _channelGeneration) return;
    _teardownActiveConnection();
    if (_isAuthError(error, closeCode)) {
      unawaited(_handleAuthRequired(error: error, closeCode: closeCode));
    } else {
      _scheduleReconnectAfterFailure(
        error ??
            'socket closed${closeCode != null ? ' (code $closeCode)' : ''}',
        closeCode: closeCode,
      );
    }
  }

  bool _isAuthError(Object? error, int? closeCode) {
    if (closeCode != null && authCloseCodes.contains(closeCode)) return true;
    if (error == null) return false;
    final text = error.toString();
    return text.contains('401') || text.contains('4401');
  }

  Future<void> _handleAuthRequired({Object? error, int? closeCode}) async {
    if (_disposed) return;
    _teardownActiveConnection();
    _cancelReconnectTimer();
    _authRequired = true;
    _lastError =
        'auth_required${closeCode != null ? ' (code $closeCode)' : ''}';
    final handler = _onAuthRequired;
    if (handler == null || _authFailures >= _maxAuthRefreshAttempts) {
      _authFailures++;
      _phase = ConnectionPhase.offline;
      _nextRetryAtMs = null;
      _publish();
      return;
    }
    final inFlight = _authRefreshFuture;
    if (inFlight != null) {
      // 单飞：已有刷新在进行中，直接返回避免重入与循环等待。
      return;
    }
    _phase = ConnectionPhase.reconnecting;
    _nextRetryAtMs = null;
    _publish();
    final future = Future<void>.sync(() async {
      bool refreshed = false;
      try {
        refreshed = await handler();
      } on TransientAuthRefreshException {
        // 网络抖动 / 服务重启导致的临时刷新失败：不累计鉴权失败次数、
        // 不进入永久停连锁，按短退避自动重试。
        if (_disposed) return;
        _authRequired = false;
        _lastError = 'auth_refresh_retry';
        _scheduleTransientRetry();
        return;
      } catch (_) {
        refreshed = false;
      }
      if (_disposed) return;
      _authFailures++;
      if (refreshed) {
        _authRequired = false;
        // 等当前连接尝试的 Future 清理后再发起重连，避免自等待死锁或
        // 复用到失败的 _connectingFuture。
        unawaited(
          Future<void>.delayed(Duration.zero).then((_) {
            if (_disposed || _manualDisconnect) return Future<void>.value();
            return _startConnect(reconnecting: true);
          }),
        );
      } else {
        _authRequired = true;
        _phase = ConnectionPhase.offline;
        _lastError = 'auth_required';
        _nextRetryAtMs = null;
        _publish();
      }
    });
    late final Future<void> tracked;
    tracked = future.whenComplete(() {
      if (identical(_authRefreshFuture, tracked)) _authRefreshFuture = null;
    });
    _authRefreshFuture = tracked;
    await tracked;
  }

  void _scheduleTransientRetry() {
    if (_disposed || _manualDisconnect) return;
    final retryIndex = _attempt;
    _attempt++;
    final delay = fullJitterBackoff(
      attempt: retryIndex,
      base: _backoffBase,
      cap: const Duration(seconds: 5),
      random: _random,
    );
    _phase = ConnectionPhase.reconnecting;
    _nextRetryAtMs = _nowMs() + delay.inMilliseconds;
    _publish();
    _cancelReconnectTimer();
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (_disposed || _manualDisconnect) return;
      unawaited(_startConnect(reconnecting: true));
    });
  }

  void _scheduleReconnectAfterFailure(Object? error, {int? closeCode}) {
    if (_disposed) return;
    _teardownActiveConnection();
    _lastError = error?.toString() ?? 'connection_failed';
    if (!_autoReconnect || _manualDisconnect) {
      _phase = ConnectionPhase.disconnected;
      _attempt = 0;
      _nextRetryAtMs = null;
      _publish();
      return;
    }
    final retryIndex = _attempt;
    _attempt++;
    final delay = fullJitterBackoff(
      attempt: retryIndex,
      base: _backoffBase,
      cap: _backoffCap,
      random: _random,
    );
    _phase = ConnectionPhase.reconnecting;
    _nextRetryAtMs = _nowMs() + delay.inMilliseconds;
    _publish();
    _cancelReconnectTimer();
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (_disposed || _manualDisconnect) return;
      unawaited(_startConnect(reconnecting: true));
    });
  }

  /// stale / digest ack 超时：主动断开并立即重连（不走退避等待）。
  void _forceReconnect(String reason) {
    if (_disposed || _manualDisconnect) return;
    _teardownActiveConnection();
    _lastError = reason;
    _phase = ConnectionPhase.reconnecting;
    _nextRetryAtMs = null;
    _publish();
    unawaited(_startConnect(reconnecting: true));
  }

  void _teardownActiveConnection() {
    _channelGeneration++;
    _cancelHeartbeatTimers();
    final sub = _streamSub;
    _streamSub = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((_) {}));
    }
    final channel = _channel;
    _channel = null;
    if (channel != null) _safeCloseChannel(channel);
    _pendingPingSentAtMs = null;
  }

  void _safeCloseChannel(WebSocketChannel channel) {
    try {
      unawaited(channel.sink.close().catchError((_) {}));
    } catch (_) {
      // 忽略已关闭 channel 的重复关闭异常。
    }
  }

  void _sendPing() {
    if (!isConnected || _disposed) return;
    final now = _nowMs();
    _pendingPingSentAtMs = now;
    _writeFrame(<String, dynamic>{
      'type': 'ping',
      'channel': 'system',
      'payload': <String, dynamic>{'ts_ms': now},
    });
  }

  @override
  void requestDigest() {
    if (!isConnected || _disposed) return;
    unawaited(_sendDigestNow());
  }

  Future<void> _sendDigestNow() async {
    if (!isConnected || _disposed) return;
    final gen = _channelGeneration;
    final seq = ++_digestRequestSeq;
    Map<String, dynamic> payload;
    try {
      final result = _digestPayloadProvider();
      payload = result is Future ? await result : result;
    } catch (_) {
      return;
    }
    if (_disposed ||
        gen != _channelGeneration ||
        !isConnected ||
        seq != _digestRequestSeq) {
      return;
    }
    _digestAckTimer?.cancel();
    final sent = _writeFrame(<String, dynamic>{
      'type': 'sync.digest',
      'channel': 'sync',
      'payload': payload,
    });
    if (!sent) return;
    _digestAckTimer = Timer(_digestAckTimeout, () {
      _digestAckTimer = null;
      if (_disposed || gen != _channelGeneration || !isConnected) return;
      _forceReconnect('digest_ack_timeout');
    });
  }

  @override
  bool sendFrame(Map<String, dynamic> frame) => _writeFrame(frame);

  bool _writeFrame(Map<String, dynamic> frame) {
    final channel = _channel;
    if (_disposed ||
        channel == null ||
        _phase != ConnectionPhase.online ||
        _connectivityBlocked) {
      return false;
    }
    try {
      channel.sink.add(jsonEncode(frame));
      return true;
    } catch (_) {
      return false;
    }
  }

  bool _connectivityBlocked = false;

  void _initConnectivity() {
    if (!_listenConnectivity && _connectivityStream == null) return;
    Stream<List<ConnectivityResult>>? stream = _connectivityStream;
    if (stream == null) {
      if (!_listenConnectivity) return;
      try {
        stream = Connectivity().onConnectivityChanged;
      } catch (_) {
        return;
      }
    }
    try {
      _connectivitySub = stream.listen(
        _handleConnectivityChanged,
        onError: (Object error, StackTrace stackTrace) {},
      );
    } catch (_) {
      // 测试环境或平台插件不可用时静默降级。
    }
  }

  void _handleConnectivityChanged(List<ConnectivityResult> results) {
    if (_disposed) return;
    _onNetworkChanged?.call();
    final available = results.any((r) => r != ConnectivityResult.none);
    if (!available) {
      _connectivityBlocked = true;
      if (_phase == ConnectionPhase.reconnecting) {
        _cancelReconnectTimer();
        _phase = ConnectionPhase.offline;
        _lastError = 'network_unavailable';
        _nextRetryAtMs = null;
        _publish();
      }
      return;
    }
    _connectivityBlocked = false;
    if (_manualDisconnect || _disposed) return;
    if (_phase == ConnectionPhase.online && _channel != null) {
      _sendPing();
      requestDigest();
      return;
    }
    if (_authRequired && _authFailures >= _maxAuthRefreshAttempts) return;
    _cancelReconnectTimer();
    unawaited(_startConnect(reconnecting: true));
  }

  /// 由上层 App 生命周期监听在 `resumed` 时调用：
  /// 离线立即重连并取消退避计时器；在线立即发 ping/digest 校验活性。
  void onAppResumed() {
    if (_disposed || _manualDisconnect) return;
    if (_phase == ConnectionPhase.online && _channel != null) {
      _sendPing();
      requestDigest();
      return;
    }
    if (_authRequired && _authFailures >= _maxAuthRefreshAttempts) return;
    _cancelReconnectTimer();
    unawaited(_startConnect(reconnecting: true));
  }

  /// 用户手动点击「立即重连」：清除手动断开与鉴权冷却锁，立即发起一次连接尝试。
  ///
  /// 与 [onAppResumed] 不同，该方法用于明确用户手势，会重置 `_authFailures`
  /// 和 `_authRequired` 门禁以突破鉴权失败后的停连状态；若新尝试仍鉴权失败，
  /// 会由 `_handleAuthRequired` 再次如实置回 `authRequired`。
  void reconnectNow() {
    if (_disposed) return;
    _manualDisconnect = false;
    _cancelReconnectTimer();
    _authFailures = 0;
    _authRequired = false;
    unawaited(
      _startConnect(reconnecting: _phase == ConnectionPhase.reconnecting),
    );
  }

  /// 主动断开（不触发自动重连）。
  void disconnect() {
    if (_disposed) return;
    _manualDisconnect = true;
    _cancelReconnectTimer();
    _teardownActiveConnection();
    _phase = ConnectionPhase.disconnected;
    _nextRetryAtMs = null;
    _publish();
  }

  void _publish() {
    if (_disposed || _state.isDisposed) return;
    final weak =
        (_rttMs != null && _rttMs! >= weakRttThresholdMs) ||
        _phase == ConnectionPhase.reconnecting ||
        _attempt > 0;
    _state.emit(
      ConnectionSnapshot(
        phase: _phase,
        isWeakNetwork: weak,
        lastError: _lastError,
        attempt: _attempt,
        nextRetryAtMs: _nextRetryAtMs,
        lastConnectedAtMs: _lastConnectedAtMs,
        rttMs: _rttMs,
        lastSeenAtMs: _lastSeenMs,
        connectedSinceMs: _connectedSinceMs,
        authRequired: _authRequired,
        upstreamDegraded: _upstreamDegraded,
      ),
    );
  }

  /// 释放全部资源；幂等。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _manualDisconnect = true;
    _cancelReconnectTimer();
    _cancelHeartbeatTimers();
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = null;
    final pendingReady = _pendingReadyCompleter;
    _pendingReadyCompleter = null;
    if (pendingReady != null && !pendingReady.isCompleted) {
      pendingReady.complete();
    }
    final connectivitySub = _connectivitySub;
    _connectivitySub = null;
    if (connectivitySub != null) {
      unawaited(connectivitySub.cancel().catchError((_) {}));
    }
    if (!_disposeCompleter.isCompleted) {
      _disposeCompleter.complete();
    }
    _channelGeneration++;
    final sub = _streamSub;
    _streamSub = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((_) {}));
    }
    final active = _channel;
    _channel = null;
    if (active != null) _safeCloseChannel(active);
    final pending = _pendingChannel;
    _pendingChannel = null;
    if (pending != null) _safeCloseChannel(pending);
    if (!_framesController.isClosed) {
      _framesController.close();
    }
    _state.dispose();
  }
}
