import 'dart:async';

/// 单条连接的生命周期阶段（供全局弱网黄条、连接状态点、诊断页展示）。
enum ConnectionPhase { disconnected, connecting, online, reconnecting, offline }

/// 不可变的连接状态快照。
class ConnectionSnapshot {
  const ConnectionSnapshot({
    this.phase = ConnectionPhase.disconnected,
    this.isWeakNetwork = false,
    this.lastError,
    this.attempt = 0,
    this.nextRetryAtMs,
    this.lastConnectedAtMs,
    this.rttMs,
    this.lastSeenAtMs,
    this.connectedSinceMs,
    this.authRequired = false,
    this.upstreamDegraded = false,
  });

  final ConnectionPhase phase;
  final bool isWeakNetwork;
  final String? lastError;

  /// 连续失败次数；重连成功后清零。
  final int attempt;

  /// 下一次退避重连的时间戳（毫秒）；无排期时为 null。
  final int? nextRetryAtMs;
  final int? lastConnectedAtMs;
  final int? rttMs;
  final int? lastSeenAtMs;
  final int? connectedSinceMs;

  /// 触发了鉴权失效且尚未恢复。
  final bool authRequired;

  /// 上游（宿主 CLI）处于 degraded 状态（gateway.notice 推送）。
  final bool upstreamDegraded;

  bool get isOnline => phase == ConnectionPhase.online;

  static const Object _unset = Object();

  ConnectionSnapshot copyWith({
    ConnectionPhase? phase,
    bool? isWeakNetwork,
    Object? lastError = _unset,
    int? attempt,
    Object? nextRetryAtMs = _unset,
    Object? lastConnectedAtMs = _unset,
    Object? rttMs = _unset,
    Object? lastSeenAtMs = _unset,
    Object? connectedSinceMs = _unset,
    bool? authRequired,
    bool? upstreamDegraded,
  }) {
    return ConnectionSnapshot(
      phase: phase ?? this.phase,
      isWeakNetwork: isWeakNetwork ?? this.isWeakNetwork,
      lastError: identical(lastError, _unset)
          ? this.lastError
          : lastError as String?,
      attempt: attempt ?? this.attempt,
      nextRetryAtMs: identical(nextRetryAtMs, _unset)
          ? this.nextRetryAtMs
          : nextRetryAtMs as int?,
      lastConnectedAtMs: identical(lastConnectedAtMs, _unset)
          ? this.lastConnectedAtMs
          : lastConnectedAtMs as int?,
      rttMs: identical(rttMs, _unset) ? this.rttMs : rttMs as int?,
      lastSeenAtMs: identical(lastSeenAtMs, _unset)
          ? this.lastSeenAtMs
          : lastSeenAtMs as int?,
      connectedSinceMs: identical(connectedSinceMs, _unset)
          ? this.connectedSinceMs
          : connectedSinceMs as int?,
      authRequired: authRequired ?? this.authRequired,
      upstreamDegraded: upstreamDegraded ?? this.upstreamDegraded,
    );
  }

  Map<String, dynamic> toDiagnosticsJson() {
    return <String, dynamic>{
      'phase': phase.name,
      'is_weak_network': isWeakNetwork,
      'last_error': lastError,
      'attempt': attempt,
      'next_retry_at_ms': nextRetryAtMs,
      'last_connected_at_ms': lastConnectedAtMs,
      'rtt_ms': rttMs,
      'last_seen_at_ms': lastSeenAtMs,
      'connected_since_ms': connectedSinceMs,
      'auth_required': authRequired,
      'upstream_degraded': upstreamDegraded,
    };
  }

  @override
  String toString() {
    return 'ConnectionSnapshot(phase: ${phase.name}, weak: $isWeakNetwork, '
        'attempt: $attempt, rttMs: $rttMs, error: $lastError)';
  }
}

/// 连接状态的可订阅持有者：暴露 [current] 快照与 [stream] 变化流。
class ConnectionState {
  ConnectionState({ConnectionSnapshot initial = const ConnectionSnapshot()})
    : _current = initial;

  final StreamController<ConnectionSnapshot> _controller =
      StreamController<ConnectionSnapshot>.broadcast();

  ConnectionSnapshot _current;

  ConnectionSnapshot get current => _current;

  Stream<ConnectionSnapshot> get stream => _controller.stream;

  bool get isDisposed => _controller.isClosed;

  void emit(ConnectionSnapshot next) {
    if (_controller.isClosed) return;
    _current = next;
    _controller.add(next);
  }

  void dispose() {
    if (!_controller.isClosed) {
      _controller.close();
    }
  }
}
