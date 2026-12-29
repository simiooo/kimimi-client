import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';

import 'models.dart';

/// 链路质量三档（PLAN §4.4(C)）。
enum LinkQuality { good, degraded, poor }

/// 轻量扩展点：由上层 LinkQualityMonitor 实现并传入 [HostApiClient]，
/// 按当前档位动态调整 dio 连接/接收超时。本工单不实现完整监控器。
abstract interface class LinkQualityProvider {
  LinkQuality get currentQuality;
}

class FixedLinkQualityProvider implements LinkQualityProvider {
  const FixedLinkQualityProvider(this.currentQuality);

  @override
  final LinkQuality currentQuality;
}

class TimeoutProfile {
  const TimeoutProfile({
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.sendTimeout,
  });

  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;
}

const TimeoutProfile _goodTimeoutProfile = TimeoutProfile(
  connectTimeout: Duration(seconds: 5),
  receiveTimeout: Duration(seconds: 15),
  sendTimeout: Duration(seconds: 5),
);

const TimeoutProfile _degradedTimeoutProfile = TimeoutProfile(
  connectTimeout: Duration(seconds: 8),
  receiveTimeout: Duration(seconds: 20),
  sendTimeout: Duration(seconds: 8),
);

const TimeoutProfile _poorTimeoutProfile = TimeoutProfile(
  connectTimeout: Duration(seconds: 12),
  receiveTimeout: Duration(seconds: 25),
  sendTimeout: Duration(seconds: 12),
);

/// 自适应超时档位：good 5s/15s、degraded 8s/20s、poor 12s/25s。
TimeoutProfile timeoutProfileFor(LinkQuality quality) {
  switch (quality) {
    case LinkQuality.good:
      return _goodTimeoutProfile;
    case LinkQuality.degraded:
      return _degradedTimeoutProfile;
    case LinkQuality.poor:
      return _poorTimeoutProfile;
  }
}

/// 可注入的退避延时执行器。生产默认 [TimerDelayScheduler]（真实 Timer，
/// 取消时同步 cancel Timer）；测试可注入即时返回或手动推进的实现，
/// 避免真的睡 4 秒/15 秒。
abstract class DelayScheduler {
  Future<void> wait(Duration duration, {CancelToken? cancelToken});
}

/// 生产延时实现：`Timer` + `CancelToken.whenCancel`，token 取消时同步
/// 取消 Timer 并完成 Future，避免留下孤儿 Timer。
class TimerDelayScheduler implements DelayScheduler {
  const TimerDelayScheduler();

  @override
  Future<void> wait(Duration duration, {CancelToken? cancelToken}) {
    return cancellableDelay(duration, cancelToken);
  }
}

/// 可取消延时：token 已取消或延时期间取消时立即结束并取消底层 Timer。
Future<void> cancellableDelay(Duration duration, CancelToken? cancelToken) {
  if (cancelToken?.isCancelled ?? false) return Future<void>.value();
  if (duration <= Duration.zero) return Future<void>.value();

  final completer = Completer<void>();
  Timer? timer;

  void finish() {
    timer?.cancel();
    timer = null;
    if (!completer.isCompleted) completer.complete();
  }

  timer = Timer(duration, finish);
  cancelToken?.whenCancel.then((_) => finish());
  return completer.future;
}

/// 重试预算配置。默认：总预算 15s 内最多 3 次尝试（首次 + 2 次重试），
/// GET 重试 base=0.5s、cap=6s 的 Full Jitter；普通 429 无 Retry-After 时
/// 按 5s/10s/20s 拉长。
class RetryConfig {
  const RetryConfig({
    this.maxAttempts = 3,
    this.totalBudget = const Duration(seconds: 15),
    this.readBaseDelay = const Duration(milliseconds: 500),
    this.readCapDelay = const Duration(seconds: 6),
    this.rateLimitDelays = const <Duration>[
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
    ],
    this.rateLimitJitterMax = const Duration(milliseconds: 250),
    this.retryAfterJitterMax = const Duration(milliseconds: 250),
  });

  final int maxAttempts;
  final Duration totalBudget;
  final Duration readBaseDelay;
  final Duration readCapDelay;
  final List<Duration> rateLimitDelays;
  final Duration rateLimitJitterMax;
  final Duration retryAfterJitterMax;

  RetryConfig copyWith({
    int? maxAttempts,
    Duration? totalBudget,
    Duration? readBaseDelay,
    Duration? readCapDelay,
    List<Duration>? rateLimitDelays,
    Duration? rateLimitJitterMax,
    Duration? retryAfterJitterMax,
  }) {
    return RetryConfig(
      maxAttempts: maxAttempts ?? this.maxAttempts,
      totalBudget: totalBudget ?? this.totalBudget,
      readBaseDelay: readBaseDelay ?? this.readBaseDelay,
      readCapDelay: readCapDelay ?? this.readCapDelay,
      rateLimitDelays: rateLimitDelays ?? this.rateLimitDelays,
      rateLimitJitterMax: rateLimitJitterMax ?? this.rateLimitJitterMax,
      retryAfterJitterMax: retryAfterJitterMax ?? this.retryAfterJitterMax,
    );
  }
}

/// 预算判定纯函数：若已耗时达到预算，或加上本次退避会超出总预算，
/// 则终止重试直接返回最后错误。
bool wouldExceedBudget({
  required int elapsedMs,
  required Duration delay,
  required Duration totalBudget,
}) {
  final budgetMs = totalBudget.inMilliseconds;
  if (elapsedMs >= budgetMs) return true;
  return elapsedMs + delay.inMilliseconds > budgetMs;
}

/// 纯策略类：请求幂等分类 + 错误可重试判定 + 退避计算。
class RetryPolicy {
  RetryPolicy({this.config = const RetryConfig(), math.Random? random})
    : _random = random ?? math.Random();

  final RetryConfig config;
  final math.Random _random;

  static const String idempotentWriteExtraKey = 'idempotent_write';

  static bool isIdempotentRead(RequestOptions options) {
    final method = options.method.toUpperCase();
    return method == 'GET' || method == 'HEAD';
  }

  /// 类别 A：纯幂等读 GET/HEAD。
  /// 类别 B：有强幂等键保护的写（`extra['idempotent_write'] == true`）。
  /// 普通非幂等 POST 等绝不自动重试。
  static bool isIdempotent(RequestOptions options) {
    if (isIdempotentRead(options)) return true;
    return options.extra[idempotentWriteExtraKey] == true;
  }

  /// 该错误是否属于可自动重试类别（不含幂等性与预算判断）。
  bool isRetryable(ApiError error) {
    if (error.kind == ApiErrorKind.cancelled) return false;
    if (error.kind == ApiErrorKind.rateLimitedBan) return false;
    if (error.kind == ApiErrorKind.unauthorized ||
        error.kind == ApiErrorKind.forbidden) {
      return false;
    }
    if (isNeverAutoRetryCode(error.code)) return false;
    if (error.httpStatus == 403) return false;
    if (error.kind == ApiErrorKind.rateLimited) return true;
    return isTransientNetworkFailure(error);
  }

  /// GET 重试的 Full Jitter 退避：`uniform(0, min(cap, base * 2^attempt))`。
  Duration computeBackoff(int retryAttempt) {
    return fullJitterBackoff(
      attempt: retryAttempt,
      base: config.readBaseDelay,
      cap: config.readCapDelay,
      random: _random,
    );
  }

  Duration _positiveJitter(Duration max) {
    if (max <= Duration.zero) return Duration.zero;
    final picked = _random.nextInt(max.inMicroseconds + 1);
    return Duration(microseconds: picked);
  }

  /// 计算第 [retryAttempt] 次重试（0-based）的等待时长：
  /// - 普通 429：有 `Retry-After` 按该秒数 + 少量正随机偏移；
  ///   无则按 5s/10s/20s 拉长 + 少量正随机偏移；
  /// - 其它瞬时错误：Full Jitter。
  Duration computeDelay(ApiError error, int retryAttempt) {
    if (error.kind == ApiErrorKind.rateLimited) {
      final retryAfter = error.retryAfter;
      if (retryAfter != null) {
        return retryAfter + _positiveJitter(config.retryAfterJitterMax);
      }
      final delays = config.rateLimitDelays;
      if (delays.isEmpty) return _positiveJitter(config.rateLimitJitterMax);
      final index = retryAttempt.clamp(0, delays.length - 1);
      return delays[index] + _positiveJitter(config.rateLimitJitterMax);
    }
    return computeBackoff(retryAttempt);
  }
}
