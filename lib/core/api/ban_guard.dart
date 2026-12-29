import 'dart:math';

import 'exceptions.dart';
import 'models.dart';

/// 按 host 维度的 42901 鉴权封禁冷却器（PLAN §4.4(A)）。
///
/// 上游 kap-server 对来源 IP 实施 `10 次/60s` 鉴权失败即封 60s。客户端
/// 一旦收到 HTTP 429 且包络 `code == 42901`，对该 host 的所有请求立即
/// 停止发送至少 65 秒（65s + 0..5000ms 随机抖动），期间本地快速失败并
/// 携带剩余冷却毫秒数，绝不继续向封禁端口发包造成 NAT 下连坐循环。
class HostBanGuard {
  HostBanGuard({
    int Function()? clock,
    Random? random,
    this.banDurationMs = 65000,
    this.maxJitterMs = 5000,
    this.jitterMs,
  }) : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch),
       _random = random ?? Random();

  final int Function() _clock;
  final Random _random;
  final int banDurationMs;
  final int maxJitterMs;
  final int Function()? jitterMs;

  final Map<String, int> _bannedUntilMs = <String, int>{};

  int _jitter() {
    final provider = jitterMs;
    if (provider != null) return provider();
    if (maxJitterMs <= 0) return 0;
    return _random.nextInt(maxJitterMs + 1);
  }

  /// 记录一次 42901 封禁：`bannedUntil = clock() + 65000 + jitter(0..5000ms)`。
  void recordBan(String hostKey) {
    _bannedUntilMs[hostKey] = _clock() + banDurationMs + _jitter();
  }

  /// 剩余冷却毫秒数；已到期时清理记录并返回 0。
  int remainingMs(String hostKey) {
    final until = _bannedUntilMs[hostKey];
    if (until == null) return 0;
    final remaining = until - _clock();
    if (remaining <= 0) {
      _bannedUntilMs.remove(hostKey);
      return 0;
    }
    return remaining;
  }

  bool isBanned(String hostKey) => remainingMs(hostKey) > 0;

  int? bannedUntilMs(String hostKey) {
    if (!isBanned(hostKey)) return null;
    return _bannedUntilMs[hostKey];
  }

  /// 冷却中则抛 [GatewayApiException]（`kind: rateLimitedBan`, `code: 42901`,
  /// `details: {remaining_ms, cooldown_until_ms}`）；到期自动放行。
  void checkAllowed(String hostKey) {
    final remaining = remainingMs(hostKey);
    if (remaining <= 0) return;
    final until = _bannedUntilMs[hostKey] ?? (_clock() + remaining);
    throw GatewayApiException(
      ApiError.hostBanned(remainingMs: remaining, cooldownUntilMs: until),
    );
  }

  /// 清除单个 host 或全部冷却记录（如重新登录/切换 host 后）。
  void clear([String? hostKey]) {
    if (hostKey == null) {
      _bannedUntilMs.clear();
    } else {
      _bannedUntilMs.remove(hostKey);
    }
  }
}
