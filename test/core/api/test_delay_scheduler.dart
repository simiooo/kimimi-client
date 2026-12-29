import 'dart:async';

import 'package:dio/dio.dart';
import 'package:kimi_client/core/api/retry_policy.dart';

/// 测试用延时执行器：默认即时完成并记录每次等待时长；
/// [manual] 模式下等待手动完成或随 CancelToken 取消而完成。
class RecordingDelayScheduler implements DelayScheduler {
  RecordingDelayScheduler({this.manual = false});

  final bool manual;
  final List<Duration> waits = <Duration>[];
  final List<CancelToken?> tokens = <CancelToken?>[];
  final List<Completer<void>> _pending = <Completer<void>>[];

  int get waitCount => waits.length;

  Duration get totalDelay =>
      waits.fold(Duration.zero, (sum, item) => sum + item);

  int get pendingCount => _pending.length;

  @override
  Future<void> wait(Duration duration, {CancelToken? cancelToken}) {
    waits.add(duration);
    tokens.add(cancelToken);
    if (cancelToken?.isCancelled ?? false) return Future<void>.value();
    if (!manual) return Future<void>.value();

    final completer = Completer<void>();
    _pending.add(completer);
    cancelToken?.whenCancel.then((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  void completePending() {
    final copy = List<Completer<void>>.from(_pending);
    _pending.clear();
    for (final completer in copy) {
      if (!completer.isCompleted) completer.complete();
    }
  }
}

/// 简单 fake 时钟。
class FakeClock {
  FakeClock([this.nowMs = 1000000]);

  int nowMs;

  int call() => nowMs;

  void advanceMs(int delta) {
    nowMs += delta;
  }

  void advanceSeconds(int seconds) {
    nowMs += seconds * 1000;
  }
}
