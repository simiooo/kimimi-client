import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/retry_policy.dart';
import 'package:kimi_client/core/connection/link_quality_monitor.dart';

void main() {
  group('LinkQualityMonitor', () {
    test(
      'classifies good / degraded / poor by median RTT and timeout rate',
      () {
        var now = 1000000;
        final m = LinkQualityMonitor(
          nowMs: () => now,
          recoveryDwell: Duration.zero,
        );
        // No samples -> good.
        expect(m.currentQuality, LinkQuality.good);

        for (var i = 0; i < 20; i++) {
          m.recordRtt(const Duration(milliseconds: 80));
        }
        expect(m.currentQuality, LinkQuality.good);
        expect(m.timeoutProfile.connectTimeout.inSeconds, 5);
        expect(m.mergeWindow.inMilliseconds, 24);

        // Median 300ms -> degraded.
        for (var i = 0; i < 30; i++) {
          m.recordRtt(const Duration(milliseconds: 300));
        }
        expect(medianOf(m), closeTo(300, 0.01));
        expect(m.currentQuality, LinkQuality.degraded);
        expect(m.timeoutProfile.connectTimeout.inSeconds, 8);
        expect(m.mergeWindow.inMilliseconds, 60);
        expect(m.mediaPolicy.autoLoadFullImage, isFalse);
        expect(m.mediaPolicy.autoLoadThumbnails, isTrue);

        // Median > 600ms -> poor immediately.
        for (var i = 0; i < 50; i++) {
          m.recordRtt(const Duration(milliseconds: 900));
        }
        expect(m.currentQuality, LinkQuality.poor);
        expect(m.timeoutProfile.connectTimeout.inSeconds, 12);
        expect(m.mergeWindow.inMilliseconds, 120);
        expect(m.mediaPolicy.maxConcurrentDownloads, 1);
        expect(
          m.mediaPolicy.shouldAutoLoadImage(
            isThumbnail: false,
            isExternal: false,
          ),
          isFalse,
        );
        m.dispose();
        m.dispose();
      },
    );

    test('timeout rate 2%-10% degraded, >10% poor', () {
      final m = LinkQualityMonitor(recoveryDwell: Duration.zero);
      for (var i = 0; i < 50; i++) {
        if (i % 10 == 0) {
          m.recordTimeout();
        } else {
          m.recordRtt(const Duration(milliseconds: 60));
        }
      }
      // 5% timeout -> degraded.
      expect(m.currentQuality, LinkQuality.degraded);

      // Raise timeouts above 10% (add 20 timeouts) -> >10% overall.
      for (var i = 0; i < 20; i++) {
        m.recordTimeout();
      }
      expect(m.timeoutRate, greaterThan(0.10));
      expect(m.currentQuality, LinkQuality.poor);
      m.dispose();
    });

    test('reconnect frequency triggers degraded and recovery dwell prevents flapping', () {
      var now = 1000000;
      final m = LinkQualityMonitor(
        nowMs: () => now,
        recoveryDwell: const Duration(seconds: 5),
      );
      final events = <LinkQuality>[];
      final sub = m.qualityStream.listen(events.add);
      m.recordRtt(const Duration(milliseconds: 50));
      m.recordReconnect();
      m.recordReconnect();
      m.recordReconnect();
      expect(m.currentQuality, LinkQuality.degraded);

      // Good samples arrive immediately after, but upgrade delayed by recoveryDwell.
      for (var i = 0; i < 60; i++) {
        m.recordRtt(const Duration(milliseconds: 40));
      }
      expect(m.currentQuality, LinkQuality.degraded);
      // Advance past 60s reconnect window and 5s recovery dwell.
      now += 61000;
      for (var i = 0; i < 50; i++) {
        now += 10;
        m.recordRtt(const Duration(milliseconds: 40));
      }
      now += 6000;
      m.recordRtt(const Duration(milliseconds: 40));
      expect(m.currentQuality, LinkQuality.good);
      expect(events, <LinkQuality>[LinkQuality.degraded, LinkQuality.good]);
      sub.cancel();
      m.dispose();
    });
  });

  group('DeltaFlushCoalescer', () {
    test(
      'first token immediate and subsequent dense deltas coalesce in window',
      () async {
        var now = 1000;
        final flushed = <String>[];
        final c = DeltaFlushCoalescer(
          nowMs: () => now,
          mergeWindow: const Duration(milliseconds: 30),
          onFlush: (id, text) => flushed.add('$id:$text'),
        );
        c.addDelta('i1', '第一');
        expect(flushed, <String>['i1:第一']);

        // Dense deltas within window coalesce into one callback.
        c.addDelta('i1', '第');
        now += 5;
        c.addDelta('i1', '二');
        expect(flushed, <String>['i1:第一']);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(flushed, <String>['i1:第一', 'i1:第二']);

        // After >150ms gap next delta flushes immediately again.
        now += 200;
        c.addDelta('i1', '三');
        expect(flushed, <String>['i1:第一', 'i1:第二', 'i1:三']);
        c.dispose();
      },
    );
  });
}

double medianOf(LinkQualityMonitor m) => m.medianRttMs;
