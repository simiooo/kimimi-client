import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/models.dart';

void main() {
  group('ApiError 映射（只依据 httpStatus 与整数 code）', () {
    test('42901 映射为 rateLimitedBan，普通 429 映射为 rateLimited', () {
      final ban = ApiError.fromEnvelope(
        code: 42901,
        msg: 'too many auth failures',
        httpStatus: 429,
        details: <String, dynamic>{'reason': 'banned'},
      );
      expect(ban.kind, ApiErrorKind.rateLimitedBan);
      expect(ban.isBanError, isTrue);
      expect(ban.reason, 'banned');

      final limited = ApiError.fromEnvelope(
        code: 42910,
        msg: 'slow down',
        httpStatus: 429,
      );
      expect(limited.kind, ApiErrorKind.rateLimited);
      expect(limited.isBanError, isFalse);
      expect(isNeverAutoRetryCode(limited.code), isFalse);
    });

    test('权限码与 HTTP 状态映射', () {
      expect(
        ApiError.fromEnvelope(code: 42010, httpStatus: 403).kind,
        ApiErrorKind.forbidden,
      );
      expect(
        ApiError.fromEnvelope(code: 42007, httpStatus: 403).kind,
        ApiErrorKind.forbidden,
      );
      expect(
        ApiError.fromEnvelope(code: 42012, httpStatus: 200).kind,
        ApiErrorKind.forbidden,
      );
      expect(
        ApiError.fromEnvelope(code: 40101, httpStatus: 401).kind,
        ApiErrorKind.unauthorized,
      );
      expect(
        ApiError.fromEnvelope(code: 40401, httpStatus: 404).kind,
        ApiErrorKind.notFound,
      );
      expect(
        ApiError.fromEnvelope(code: 40001, httpStatus: 400).kind,
        ApiErrorKind.validation,
      );
      expect(
        ApiError.fromEnvelope(code: 40901, httpStatus: 200).kind,
        ApiErrorKind.conflict,
      );
      expect(
        ApiError.fromEnvelope(code: 50399, httpStatus: 503).kind,
        ApiErrorKind.gatewayOrTimeout5xx,
      );
      expect(
        ApiError.fromEnvelope(code: 98765, httpStatus: 200).kind,
        ApiErrorKind.business,
      );
    });

    test('无标准包络的 HTTP 错误 code 为 -httpStatus；无状态码时为 -1', () {
      final forbidden = ApiError.httpFallback(
        httpStatus: 403,
        msg: 'Forbidden',
      );
      expect(forbidden.code, -403);
      expect(forbidden.kind, ApiErrorKind.forbidden);
      expect(forbidden.httpStatus, 403);

      final badGateway = ApiError.httpFallback(httpStatus: 502);
      expect(badGateway.code, -502);
      expect(badGateway.kind, ApiErrorKind.gatewayOrTimeout5xx);

      final noStatus = ApiError.network();
      expect(noStatus.code, -1);
      expect(noStatus.httpStatus, isNull);
      expect(noStatus.kind, ApiErrorKind.network);
    });

    test('details 不可变且 reason / remaining_ms 正确提取', () {
      final details = <String, dynamic>{
        'reason': 'insufficient',
        'remaining_ms': 1234,
      };
      final error = ApiError(
        code: 40911,
        msg: 'undo unavailable',
        details: details,
        httpStatus: 409,
        kind: ApiErrorKind.conflict,
      );
      details['reason'] = 'mutated';
      expect(error.reason, 'insufficient');
      expect(error.remainingMs, 1234);
      expect(() => error.details!['x'] = 1, throwsUnsupportedError);

      final banned = ApiError.hostBanned(
        remainingMs: 65000,
        cooldownUntilMs: 1065000,
      );
      expect(banned.kind, ApiErrorKind.rateLimitedBan);
      expect(banned.code, 42901);
      expect(banned.remainingMs, 65000);
      expect(banned.details?['cooldown_until_ms'], 1065000);
    });
  });

  group('重试分类纯函数谓词', () {
    test('isNeverAutoRetryCode 覆盖方案清单与文件过期/权限码', () {
      for (final code in <int>[
        40001,
        40006,
        403,
        40401,
        40402,
        40404,
        40407,
        40902,
        40922,
        40927,
        40932,
        41001,
        41002,
        41003,
        41307,
        42007,
        42010,
        42012,
        42901,
      ]) {
        expect(isNeverAutoRetryCode(code), isTrue, reason: 'code=$code');
      }
      for (final code in <int>[0, 40000, 40901, 40911, 42910, 503, -1]) {
        expect(isNeverAutoRetryCode(code), isFalse, reason: 'code=$code');
      }
    });

    test('isSpecialRecoverableCode 只标记 40922/40932', () {
      expect(isSpecialRecoverableCode(40922), isTrue);
      expect(isSpecialRecoverableCode(40932), isTrue);
      expect(isSpecialRecoverableCode(40901), isFalse);
    });

    test('isTransientNetworkFailure 判定网络/超时/408/502/503/504', () {
      expect(isTransientNetworkFailure(ApiError.network()), isTrue);
      expect(isTransientNetworkFailure(ApiError.timeout()), isTrue);
      for (final status in <int>[408, 502, 503, 504]) {
        expect(
          isTransientNetworkFailure(ApiError.httpFallback(httpStatus: status)),
          isTrue,
          reason: 'status=$status',
        );
      }
      expect(
        isTransientNetworkFailure(ApiError.httpFallback(httpStatus: 500)),
        isFalse,
      );
      expect(
        isTransientNetworkFailure(
          ApiError.fromEnvelope(code: 42910, httpStatus: 429),
        ),
        isFalse,
      );
      expect(
        isTransientNetworkFailure(
          ApiError.fromEnvelope(code: 40001, httpStatus: 400),
        ),
        isFalse,
      );
      expect(isTransientNetworkFailure(ApiError.cancelled()), isFalse);
    });

    test('fullJitterBackoff 落在 [0, min(cap, base*2^attempt)) 区间', () {
      final random = math.Random(20261229);
      for (var attempt = 0; attempt < 8; attempt++) {
        final upperMs = math.min(
          6000.0,
          500.0 * math.pow(2, attempt).toDouble(),
        );
        for (var i = 0; i < 50; i++) {
          final delay = fullJitterBackoff(
            attempt: attempt,
            base: const Duration(milliseconds: 500),
            cap: const Duration(seconds: 6),
            random: random,
          );
          expect(delay, greaterThanOrEqualTo(Duration.zero));
          expect(delay.inMicroseconds, lessThan((upperMs * 1000).round()));
        }
      }
      expect(
        fullJitterBackoff(
          attempt: 0,
          base: Duration.zero,
          cap: const Duration(seconds: 6),
          random: random,
        ),
        Duration.zero,
      );
    });
  });
}
