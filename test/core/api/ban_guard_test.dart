import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/ban_guard.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';

void main() {
  group('HostBanGuard 42901 冷却', () {
    test('recordBan 设置 65s + 0..5s 抖动，checkAllowed 抛 rateLimitedBan', () {
      final clock = _MutableClock(5000000);
      final guard = HostBanGuard(clock: clock.call, random: math.Random(7));
      expect(guard.isBanned('host-a'), isFalse);
      expect(guard.remainingMs('host-a'), 0);

      guard.recordBan('host-a');
      final remaining = guard.remainingMs('host-a');
      expect(remaining, greaterThanOrEqualTo(65000));
      expect(remaining, lessThanOrEqualTo(70000));

      late GatewayApiException caught;
      try {
        guard.checkAllowed('host-a');
        fail('should throw');
      } on GatewayApiException catch (e) {
        caught = e;
      }
      expect(caught.kind, ApiErrorKind.rateLimitedBan);
      expect(caught.code, 42901);
      expect(caught.httpStatus, 429);
      expect(caught.remainingMs, remaining);
      expect(caught.details?['remaining_ms'], remaining);
      expect(caught.details?['cooldown_until_ms'], clock.nowMs + remaining);
    });

    test('假时钟前进 64s 仍封禁，前进 66s 自动放行（注入固定抖动）', () {
      final clock = _MutableClock(1000000);
      final guard = HostBanGuard(
        clock: clock.call,
        jitterMs: () => 0,
        banDurationMs: 65000,
      );
      guard.recordBan('host-a');
      expect(guard.remainingMs('host-a'), 65000);

      clock.advanceMs(64000);
      expect(guard.isBanned('host-a'), isTrue);
      expect(guard.remainingMs('host-a'), 1000);
      expect(
        () => guard.checkAllowed('host-a'),
        throwsA(isA<GatewayApiException>()),
      );

      clock.advanceMs(2000);
      expect(guard.isBanned('host-a'), isFalse);
      expect(guard.remainingMs('host-a'), 0);
      expect(() => guard.checkAllowed('host-a'), returnsNormally);
    });

    test('按 host 隔离：host-a 封禁不影响 host-b', () {
      final clock = _MutableClock(1000);
      final guard = HostBanGuard(clock: clock.call, jitterMs: () => 500);
      guard.recordBan('host-a');
      expect(guard.isBanned('host-a'), isTrue);
      expect(guard.isBanned('host-b'), isFalse);
      expect(() => guard.checkAllowed('host-b'), returnsNormally);
      expect(guard.bannedUntilMs('host-a'), 1000 + 65500);
      expect(guard.bannedUntilMs('host-b'), isNull);
    });

    test('clear 可清空单个或全部 host 冷却', () {
      final clock = _MutableClock(1000);
      final guard = HostBanGuard(clock: clock.call, jitterMs: () => 0);
      guard.recordBan('host-a');
      guard.recordBan('host-b');
      guard.clear('host-a');
      expect(guard.isBanned('host-a'), isFalse);
      expect(guard.isBanned('host-b'), isTrue);
      guard.clear();
      expect(guard.isBanned('host-b'), isFalse);
    });
  });
}

class _MutableClock {
  _MutableClock(this.nowMs);

  int nowMs;

  int call() => nowMs;

  void advanceMs(int delta) => nowMs += delta;
}
