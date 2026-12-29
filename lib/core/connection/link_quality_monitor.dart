import 'dart:async';

import 'package:kimi_client/core/api/retry_policy.dart';

/// 随链路档位动态调整的媒体与预取策略（PLAN §4.4(C) 第 2 条）。
class LinkMediaPolicy {
  const LinkMediaPolicy({
    required this.autoLoadThumbnails,
    required this.autoLoadFullImage,
    required this.allowBackgroundPrefetch,
    required this.maxConcurrentDownloads,
    required this.thumbnailLongEdge,
  });

  final bool autoLoadThumbnails;
  final bool autoLoadFullImage;
  final bool allowBackgroundPrefetch;
  final int maxConcurrentDownloads;
  final int thumbnailLongEdge;

  /// poor 档位下大图/外链图不自动加载，显示占位，用户点击后才加载。
  bool shouldAutoLoadImage({
    required bool isThumbnail,
    required bool isExternal,
  }) {
    if (isExternal && autoLoadFullImage == false) return false;
    if (!autoLoadFullImage) {
      return isThumbnail && autoLoadThumbnails;
    }
    return true;
  }
}

class _RttSample {
  _RttSample({required this.atMs, required this.rttMs, required this.timedOut});

  final int atMs;
  final double rttMs;
  final bool timedOut;
}

/// 按 `host_id` 维护的链路质量评估器（PLAN §4.4(C)）。
///
/// 采样窗口：最近 60s 或最多 50 次请求（先到先裁）；综合 RTT 滑动中位数、
/// 超时率与 WS 重连频次判定 `good / degraded / poor`。
/// - 恶化立即生效（及时放宽超时保护请求）；
/// - 恢复到更好档位需持续 `recoveryDwell`（默认 5s，可注入 clock 测试）避免抖动。
class LinkQualityMonitor implements LinkQualityProvider {
  LinkQualityMonitor({
    this.hostId = 'default',
    this.window = const Duration(seconds: 60),
    this.maxSamples = 50,
    this.recoveryDwell = const Duration(seconds: 5),
    this.reconnectWindow = const Duration(seconds: 60),
    this.reconnectThreshold = 3,
    int Function()? nowMs,
  }) : _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final String hostId;
  final Duration window;
  final int maxSamples;
  final Duration recoveryDwell;
  final Duration reconnectWindow;
  final int reconnectThreshold;
  final int Function() _nowMs;

  final List<_RttSample> _samples = <_RttSample>[];
  final List<int> _reconnects = <int>[];

  LinkQuality _quality = LinkQuality.good;
  int _lastChangeMs = 0;
  int? _firstGoodCandidateMs;
  final StreamController<LinkQuality> _controller =
      StreamController<LinkQuality>.broadcast(sync: true);
  bool _disposed = false;

  @override
  LinkQuality get currentQuality => _quality;

  Stream<LinkQuality> get qualityStream => _controller.stream;

  TimeoutProfile get timeoutProfile => timeoutProfileFor(_quality);

  /// `item.delta` 合并窗口：good 24ms / degraded 60ms / poor 120ms。
  Duration get mergeWindow {
    switch (_quality) {
      case LinkQuality.good:
        return const Duration(milliseconds: 24);
      case LinkQuality.degraded:
        return const Duration(milliseconds: 60);
      case LinkQuality.poor:
        return const Duration(milliseconds: 120);
    }
  }

  LinkMediaPolicy get mediaPolicy {
    switch (_quality) {
      case LinkQuality.good:
        return const LinkMediaPolicy(
          autoLoadThumbnails: true,
          autoLoadFullImage: true,
          allowBackgroundPrefetch: true,
          maxConcurrentDownloads: 4,
          thumbnailLongEdge: 512,
        );
      case LinkQuality.degraded:
        return const LinkMediaPolicy(
          autoLoadThumbnails: true,
          autoLoadFullImage: false,
          allowBackgroundPrefetch: false,
          maxConcurrentDownloads: 2,
          thumbnailLongEdge: 512,
        );
      case LinkQuality.poor:
        return const LinkMediaPolicy(
          autoLoadThumbnails: false,
          autoLoadFullImage: false,
          allowBackgroundPrefetch: false,
          maxConcurrentDownloads: 1,
          thumbnailLongEdge: 512,
        );
    }
  }

  void recordRtt(Duration rtt) {
    _addSample(rtt.inMicroseconds / 1000.0, false);
  }

  void recordTimeout() {
    _addSample(0, true);
  }

  void recordReconnect() {
    if (_disposed) return;
    final now = _nowMs();
    _reconnects.add(now);
    _prune(now);
    _recompute(now);
  }

  void _addSample(double rttMs, bool timedOut) {
    if (_disposed) return;
    final now = _nowMs();
    _samples.add(_RttSample(atMs: now, rttMs: rttMs, timedOut: timedOut));
    _prune(now);
    _recompute(now);
  }

  void _prune(int nowMs) {
    final cutoff = nowMs - window.inMilliseconds;
    while (_samples.isNotEmpty && _samples.first.atMs < cutoff) {
      _samples.removeAt(0);
    }
    while (_samples.length > maxSamples) {
      _samples.removeAt(0);
    }
    final rcCutoff = nowMs - reconnectWindow.inMilliseconds;
    _reconnects.removeWhere((t) => t < rcCutoff);
  }

  double get medianRttMs {
    final vals = <double>[
      for (final s in _samples)
        if (!s.timedOut) s.rttMs,
    ]..sort();
    if (vals.isEmpty) return 0;
    final mid = vals.length ~/ 2;
    if (vals.length.isOdd) return vals[mid];
    return (vals[mid - 1] + vals[mid]) / 2.0;
  }

  double get timeoutRate {
    if (_samples.isEmpty) return 0;
    final timeouts = _samples.where((s) => s.timedOut).length;
    return timeouts / _samples.length;
  }

  int get reconnectCount => _reconnects.length;

  void _recompute(int nowMs) {
    final median = medianRttMs;
    final tRate = timeoutRate;
    LinkQuality candidate;
    if (median > 600 || tRate > 0.10) {
      candidate = LinkQuality.poor;
    } else if (median >= 200 ||
        tRate >= 0.02 ||
        _reconnects.length >= reconnectThreshold) {
      candidate = LinkQuality.degraded;
    } else {
      candidate = LinkQuality.good;
    }

    if (candidate == _quality) {
      _firstGoodCandidateMs = null;
      return;
    }
    final isUpgrade = candidate.index < _quality.index;
    if (isUpgrade && recoveryDwell > Duration.zero) {
      _firstGoodCandidateMs ??= nowMs;
      if (nowMs - _firstGoodCandidateMs! < recoveryDwell.inMilliseconds) {
        return;
      }
    }
    _quality = candidate;
    _lastChangeMs = nowMs;
    _firstGoodCandidateMs = null;
    if (!_controller.isClosed) {
      _controller.add(candidate);
    }
  }

  int get lastChangeMs => _lastChangeMs;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _controller.close();
  }
}

/// `item.delta` 合并窗口与首 token 立即 flush 攒批器（PLAN §4.4(C) 第 2 条）。
///
/// - 每个 item 的第一个非空 delta，或距该 item 上一次 delta 间隔 > 150ms 后的
///   新一段开头：立即绕过合并窗口直接回调输出（保证秒出第一个字体感）。
/// - 紧跟其后的连续密集 delta 在 `mergeWindow` 内合并成一次回调输出。
/// - 若当前 item 还有未输出的缓冲文本又遇到立即输出条件，先按原顺序合并输出
///   已有缓冲与新 delta，绝不重排或丢字。
class DeltaFlushCoalescer {
  DeltaFlushCoalescer({
    required this.onFlush,
    this.mergeWindow = const Duration(milliseconds: 24),
    this.immediateGap = const Duration(milliseconds: 150),
    this.maxItemEntries = 512,
    int Function()? nowMs,
  }) : _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final void Function(String itemId, String text) onFlush;
  final Duration mergeWindow;
  final Duration immediateGap;
  final int maxItemEntries;
  final int Function() _nowMs;

  final Map<String, _ItemBatch> _items = <String, _ItemBatch>{};
  bool _disposed = false;

  int get pendingItemCount => _items.length;

  void addDelta(String itemId, String delta) {
    if (_disposed || delta.isEmpty) return;
    var entry = _items[itemId];
    if (entry == null) {
      if (_items.length >= maxItemEntries) {
        flushAll();
      }
      entry = _ItemBatch();
      _items[itemId] = entry;
    }
    final nowMs = _nowMs();
    final isImmediate =
        entry.lastDeltaAtMs == null ||
        (nowMs - entry.lastDeltaAtMs!) > immediateGap.inMilliseconds;
    entry.lastDeltaAtMs = nowMs;
    entry.buffer.write(delta);

    if (isImmediate) {
      entry.timer?.cancel();
      entry.timer = null;
      final out = entry.buffer.toString();
      entry.buffer.clear();
      onFlush(itemId, out);
      return;
    }

    entry.timer ??= Timer(mergeWindow, () {
      final current = _items[itemId];
      if (current == null || _disposed) return;
      current.timer = null;
      final out = current.buffer.toString();
      current.buffer.clear();
      if (out.isNotEmpty) onFlush(itemId, out);
    });
  }

  void flushAll() {
    for (final entry in _items.entries) {
      entry.value.timer?.cancel();
      entry.value.timer = null;
      final out = entry.value.buffer.toString();
      if (out.isNotEmpty) {
        entry.value.buffer.clear();
        onFlush(entry.key, out);
      }
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _items.values) {
      entry.timer?.cancel();
      entry.timer = null;
    }
    _items.clear();
  }
}

class _ItemBatch {
  final StringBuffer buffer = StringBuffer();
  Timer? timer;
  int? lastDeltaAtMs;
}
