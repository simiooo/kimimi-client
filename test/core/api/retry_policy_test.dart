import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/api/retry_policy.dart';

RequestOptions _options(String method, {Map<String, dynamic>? extra}) {
  return RequestOptions(method: method, path: '/x', extra: extra ?? {});
}

void main() {
  group('RetryPolicy 分类', () {
    test('幂等类别：GET/HEAD 读幂等；写仅 idempotent_write=true 幂等', () {
      expect(RetryPolicy.isIdempotent(_options('GET')), isTrue);
      expect(RetryPolicy.isIdempotent(_options('HEAD')), isTrue);
      expect(RetryPolicy.isIdempotent(_options('get')), isTrue);
      expect(RetryPolicy.isIdempotent(_options('POST')), isFalse);
      expect(RetryPolicy.isIdempotent(_options('PUT')), isFalse);
      expect(RetryPolicy.isIdempotent(_options('PATCH')), isFalse);
      expect(RetryPolicy.isIdempotent(_options('DELETE')), isFalse);
      expect(
        RetryPolicy.isIdempotent(
          _options('POST', extra: {'idempotent_write': true}),
        ),
        isTrue,
      );
      expect(
        RetryPolicy.isIdempotent(
          _options('PUT', extra: {'idempotent_write': true}),
        ),
        isTrue,
      );
      expect(
        RetryPolicy.isIdempotent(
          _options('PUT', extra: {'idempotent_write': false}),
        ),
        isFalse,
      );
    });

    test('isRetryable：瞬时错误与普通 429 可重试，黑名单/401/403/42901 不可重试', () {
      final policy = RetryPolicy(random: math.Random(1));
      expect(policy.isRetryable(ApiError.network()), isTrue);
      expect(policy.isRetryable(ApiError.timeout()), isTrue);
      expect(
        policy.isRetryable(ApiError.httpFallback(httpStatus: 503)),
        isTrue,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 42910, httpStatus: 429)),
        isTrue,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 42901, httpStatus: 429)),
        isFalse,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 40001, httpStatus: 400)),
        isFalse,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 42010, httpStatus: 403)),
        isFalse,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 403, httpStatus: 403)),
        isFalse,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 40101, httpStatus: 401)),
        isFalse,
      );
      expect(
        policy.isRetryable(ApiError.fromEnvelope(code: 40901, httpStatus: 409)),
        isFalse,
      );
      expect(policy.isRetryable(ApiError.cancelled()), isFalse);
    });

    test('普通 429 有 Retry-After：按该秒数 + 少量正随机偏移', () {
      final policy = RetryPolicy(random: math.Random(42));
      final error = ApiError.fromEnvelope(
        code: 42910,
        httpStatus: 429,
        retryAfter: const Duration(seconds: 7),
      );
      final delay = policy.computeDelay(error, 0);
      expect(delay, greaterThanOrEqualTo(const Duration(seconds: 7)));
      expect(
        delay,
        lessThanOrEqualTo(
          const Duration(seconds: 7) + const Duration(milliseconds: 250),
        ),
      );
    });

    test('普通 429 无 Retry-After：按 5s/10s/20s 拉长', () {
      final policy = RetryPolicy(random: math.Random(3));
      final error = ApiError.fromEnvelope(code: 42910, httpStatus: 429);
      final d0 = policy.computeDelay(error, 0);
      final d1 = policy.computeDelay(error, 1);
      final d2 = policy.computeDelay(error, 2);
      expect(d0, greaterThanOrEqualTo(const Duration(seconds: 5)));
      expect(
        d0,
        lessThanOrEqualTo(const Duration(seconds: 5, milliseconds: 250)),
      );
      expect(d1, greaterThanOrEqualTo(const Duration(seconds: 10)));
      expect(
        d1,
        lessThanOrEqualTo(const Duration(seconds: 10, milliseconds: 250)),
      );
      expect(d2, greaterThanOrEqualTo(const Duration(seconds: 20)));
      expect(
        d2,
        lessThanOrEqualTo(const Duration(seconds: 20, milliseconds: 250)),
      );
    });

    test('wouldExceedBudget 预算判定', () {
      expect(
        wouldExceedBudget(
          elapsedMs: 0,
          delay: const Duration(seconds: 15),
          totalBudget: const Duration(seconds: 15),
        ),
        isFalse,
      );
      expect(
        wouldExceedBudget(
          elapsedMs: 0,
          delay: const Duration(seconds: 20),
          totalBudget: const Duration(seconds: 15),
        ),
        isTrue,
      );
      expect(
        wouldExceedBudget(
          elapsedMs: 5000,
          delay: const Duration(seconds: 10),
          totalBudget: const Duration(seconds: 15),
        ),
        isFalse,
      );
      expect(
        wouldExceedBudget(
          elapsedMs: 6000,
          delay: const Duration(seconds: 10),
          totalBudget: const Duration(seconds: 15),
        ),
        isTrue,
      );
      expect(
        wouldExceedBudget(
          elapsedMs: 15000,
          delay: Duration.zero,
          totalBudget: const Duration(seconds: 15),
        ),
        isTrue,
      );
    });

    test('自适应超时档位 good/degraded/poor 为 5/8/12s 与 15/20/25s', () {
      final good = timeoutProfileFor(LinkQuality.good);
      expect(good.connectTimeout, const Duration(seconds: 5));
      expect(good.receiveTimeout, const Duration(seconds: 15));

      final degraded = timeoutProfileFor(LinkQuality.degraded);
      expect(degraded.connectTimeout, const Duration(seconds: 8));
      expect(degraded.receiveTimeout, const Duration(seconds: 20));

      final poor = timeoutProfileFor(LinkQuality.poor);
      expect(poor.connectTimeout, const Duration(seconds: 12));
      expect(poor.receiveTimeout, const Duration(seconds: 25));
    });

    test('cancellableDelay 在 token 取消时立即完成并取消 Timer', () async {
      final token = CancelToken();
      final stopwatch = Stopwatch()..start();
      final future = cancellableDelay(const Duration(seconds: 30), token);
      token.cancel('test');
      await future;
      stopwatch.stop();
      expect(stopwatch.elapsedMilliseconds, lessThan(100));
    });
  });
}
