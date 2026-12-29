import 'dart:async';
// ignore_for_file: prefer_initializing_formals

import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/db/database.dart';

/// 轻量探活：成功返回探测延迟，不可达返回 null 或抛异常（两者都视为失败）。
typedef EndpointProbe = Future<Duration?> Function(String baseUrl);

enum EndpointKind { lan, public }

class EndpointCandidate {
  const EndpointCandidate({
    required this.baseUrl,
    required this.kind,
    required this.timeout,
  });

  final String baseUrl;
  final EndpointKind kind;
  final Duration timeout;

  int get priority => kind == EndpointKind.lan ? 0 : 1;
}

class EndpointProbeFailure {
  const EndpointProbeFailure(this.baseUrl, this.kind, this.reason);

  final String baseUrl;
  final EndpointKind kind;
  final String reason;

  @override
  String toString() => '${kind.name}($baseUrl): $reason';
}

/// 所有候选地址均不可达时抛出的明确错误。
class EndpointSelectionException implements Exception {
  EndpointSelectionException(this.failures)
    : message =
          'No reachable endpoint: ${failures.map((f) => f.toString()).join('; ')}';

  final List<EndpointProbeFailure> failures;
  final String message;

  @override
  String toString() => 'EndpointSelectionException($message)';
}

/// 双地址（LAN / 公网）择优器：
/// - 并发探活，LAN 优先（在 LAN 超时内成功即选 LAN），LAN 失败时选公网；
/// - 单飞：并发 [select] 共享同一轮探测；
/// - 缓存 TTL，网络切换 / 失败上报时清缓存重探；
/// - 胜出后忽略其余迟到的探测结果与异常。
class HostEndpointSelector {
  HostEndpointSelector({
    required List<EndpointCandidate> candidates,
    required EndpointProbe probe,
    this.cacheTtl = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : assert(candidates.isNotEmpty, 'at least one candidate is required'),
       _candidates = List<EndpointCandidate>.unmodifiable(candidates),
       _probe = probe,
       _clock = clock ?? DateTime.now;

  factory HostEndpointSelector.fromUrls({
    String? lanBaseUrl,
    String? publicBaseUrl,
    EndpointProbe? probe,
    HostApiClient? apiClient,
    String probePath = '/healthz',
    Duration lanTimeout = const Duration(milliseconds: 1500),
    Duration publicTimeout = const Duration(seconds: 4),
    Duration cacheTtl = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) {
    final effectiveProbe = probe ?? _defaultProbe(apiClient, probePath);
    final candidates = <EndpointCandidate>[];
    if (lanBaseUrl != null && lanBaseUrl.isNotEmpty) {
      candidates.add(
        EndpointCandidate(
          baseUrl: lanBaseUrl,
          kind: EndpointKind.lan,
          timeout: lanTimeout,
        ),
      );
    }
    if (publicBaseUrl != null && publicBaseUrl.isNotEmpty) {
      candidates.add(
        EndpointCandidate(
          baseUrl: publicBaseUrl,
          kind: EndpointKind.public,
          timeout: publicTimeout,
        ),
      );
    }
    if (candidates.isEmpty) {
      throw ArgumentError('lanBaseUrl or publicBaseUrl is required');
    }
    return HostEndpointSelector(
      candidates: candidates,
      probe: effectiveProbe,
      cacheTtl: cacheTtl,
      clock: clock,
    );
  }

  factory HostEndpointSelector.fromProfile(
    HostProfileRow profile, {
    EndpointProbe? probe,
    HostApiClient? apiClient,
    String probePath = '/healthz',
    Duration lanTimeout = const Duration(milliseconds: 1500),
    Duration publicTimeout = const Duration(seconds: 4),
    Duration cacheTtl = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) {
    return HostEndpointSelector.fromUrls(
      lanBaseUrl: profile.lanBaseUrl,
      publicBaseUrl: profile.publicBaseUrl,
      probe: probe,
      apiClient: apiClient,
      probePath: probePath,
      lanTimeout: lanTimeout,
      publicTimeout: publicTimeout,
      cacheTtl: cacheTtl,
      clock: clock,
    );
  }

  static EndpointProbe _defaultProbe(
    HostApiClient? apiClient,
    String probePath,
  ) {
    if (apiClient == null) {
      throw ArgumentError('Either probe or apiClient must be provided');
    }
    return (String baseUrl) async {
      final ownsClient = baseUrl != apiClient.baseUrl;
      final client = ownsClient ? HostApiClient(baseUrl: baseUrl) : apiClient;
      final watch = Stopwatch()..start();
      try {
        final EnvelopeResponse response = await client.get(probePath);
        watch.stop();
        if (response.code != 0) return null;
        return watch.elapsed;
      } catch (_) {
        return null;
      } finally {
        if (ownsClient) client.close();
      }
    };
  }

  final List<EndpointCandidate> _candidates;
  final EndpointProbe _probe;
  final Duration cacheTtl;
  final DateTime Function() _clock;

  String? _cachedUrl;
  DateTime? _cachedAt;
  Future<String>? _inFlight;
  bool _disposed = false;

  String? get current => _cachedUrl;

  bool get hasFreshCache {
    final url = _cachedUrl;
    final at = _cachedAt;
    if (url == null || at == null) return false;
    final age = _clock().difference(at);
    return age < cacheTtl;
  }

  List<EndpointCandidate> get candidates => _candidates;

  /// 选择当前可用地址。失败抛 [EndpointSelectionException]。
  Future<String> select() {
    if (_disposed) {
      return Future<String>.error(
        StateError('HostEndpointSelector has been disposed'),
      );
    }
    if (hasFreshCache) return Future<String>.value(_cachedUrl!);
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _selectOnce();
    late final Future<String> tracked;
    tracked = future.then<String>(
      (value) {
        if (identical(_inFlight, tracked)) _inFlight = null;
        return value;
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_inFlight, tracked)) _inFlight = null;
        return Future<String>.error(error, stackTrace);
      },
    );
    _inFlight = tracked;
    return tracked;
  }

  /// 清缓存（网络切换时调用）。
  void invalidate() {
    _cachedUrl = null;
    _cachedAt = null;
  }

  void onNetworkChanged() => invalidate();

  /// 当前线路失败（如连续重连失败）时上报，清缓存并触发下次重探。
  void reportFailure(String baseUrl) {
    if (_cachedUrl == baseUrl) {
      invalidate();
    }
  }

  Future<String> _selectOnce() async {
    final count = _candidates.length;
    final settled = <int, bool>{};
    final failures = <EndpointProbeFailure>[];
    final decision = Completer<int?>();

    void evaluate() {
      if (decision.isCompleted) return;
      for (var i = 0; i < count; i++) {
        if (settled[i] != true) continue;
        var higherAllSettled = true;
        for (var j = 0; j < i; j++) {
          if (!settled.containsKey(j)) {
            higherAllSettled = false;
            break;
          }
        }
        if (higherAllSettled) {
          decision.complete(i);
          return;
        }
      }
      if (settled.length == count) {
        decision.complete(null);
      }
    }

    for (var i = 0; i < count; i++) {
      final index = i;
      final candidate = _candidates[index];
      unawaited(
        _probeWithTimeout(candidate).then(
          (latency) {
            if (_disposed) {
              if (!decision.isCompleted) decision.complete(null);
              return;
            }
            if (latency == null) {
              settled[index] = false;
              failures.add(
                EndpointProbeFailure(
                  candidate.baseUrl,
                  candidate.kind,
                  'unreachable',
                ),
              );
            } else {
              settled[index] = true;
            }
            evaluate();
          },
          onError: (Object error, StackTrace stackTrace) {
            if (_disposed) {
              if (!decision.isCompleted) decision.complete(null);
              return;
            }
            settled[index] = false;
            failures.add(
              EndpointProbeFailure(candidate.baseUrl, candidate.kind, '$error'),
            );
            evaluate();
          },
        ),
      );
    }

    final winnerIndex = await decision.future;
    if (_disposed) {
      throw StateError('HostEndpointSelector has been disposed');
    }
    if (winnerIndex == null) {
      throw EndpointSelectionException(
        List<EndpointProbeFailure>.unmodifiable(failures),
      );
    }
    final winner = _candidates[winnerIndex];
    _cachedUrl = winner.baseUrl;
    _cachedAt = _clock();
    return winner.baseUrl;
  }

  Future<Duration?> _probeWithTimeout(EndpointCandidate candidate) async {
    try {
      return await _probe(candidate.baseUrl).timeout(candidate.timeout);
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _inFlight = null;
    invalidate();
  }
}
