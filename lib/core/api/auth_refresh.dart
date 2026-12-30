import 'dart:async';

/// 底层 refresh token 执行函数：成功后返回新的 access token，
/// 并在返回前把新 token 写回本地凭据存储。
typedef TokenRefreshFn = Future<String> Function();

/// 跳登录回调：刷新失败时触发一次。
typedef AuthFailedCallback = void Function();

/// 单飞 access token 刷新协调器（PLAN §4.4(B)）。
///
/// 并发 N 个 401 同时调用 [refreshAccessToken] 只执行 1 次底层刷新，
/// 所有调用方共享同一个新 token 或同一个错误。完成后清空 `_inFlight`，
/// 允许下一次 401 再触发一轮刷新。
///
/// 刷新失败时 [onAuthFailed] 只回调一次，直到显式 [reset]（重新登录成功后
/// 调用）才重新允许触发，避免并发 401 连续弹多次跳登录。
class TokenRefreshCoordinator {
  TokenRefreshCoordinator({required this.refresh, this.onAuthFailed});

  final TokenRefreshFn refresh;
  final AuthFailedCallback? onAuthFailed;

  Future<String>? _inFlight;
  bool _authFailureNotified = false;

  bool get isRefreshing => _inFlight != null;

  Future<String> refreshAccessToken() {
    final existing = _inFlight;
    if (existing != null) return existing;

    final completer = Completer<String>();
    final future = completer.future;
    // 必须先登记 _inFlight 再调用 _refresh，避免同步抛错时 finally 先清空
    // 又被后续赋值覆盖留下已失败 Future 的竞态。
    _inFlight = future;

    Future.sync(refresh).then(
      (token) {
        if (identical(_inFlight, future)) _inFlight = null;
        if (!completer.isCompleted) completer.complete(token);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_inFlight, future)) _inFlight = null;
        _notifyAuthFailedOnce();
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    );

    return future;
  }

  /// 显式上报一次鉴权失败（如刷新成功但新 token 重放仍返回 401），
  /// 同样受闩锁约束只回调一次直到 [reset]。
  void reportAuthFailure() {
    _notifyAuthFailedOnce();
  }

  void _notifyAuthFailedOnce() {
    if (_authFailureNotified) return;
    _authFailureNotified = true;
    onAuthFailed?.call();
  }

  /// 仅清除失败通知闩锁，不影响进行中的刷新单飞引用。
  void clearAuthFailureLatch() {
    _authFailureNotified = false;
  }

  /// 重新登录成功后调用：清空进行中的刷新引用并重置失败通知闩锁。
  void reset() {
    _inFlight = null;
    _authFailureNotified = false;
  }
}
