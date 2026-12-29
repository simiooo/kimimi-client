/// 轻量、纯 Dart 的通用严格模式辅助工具（生产代码也可复用）。
///
/// [OnceDisposable] 保证子类 [onDispose] 只执行一次：重复调用 [dispose]
/// 直接返回，避免超时 Timer、取消回调、网络回调多路竞争导致二次释放或
/// 关闭后仍然触发 UI 回调。
mixin OnceDisposable {
  bool _disposed = false;

  bool get isDisposed => _disposed;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    onDispose();
  }

  /// 子类在此释放资源；只会被调用一次。
  void onDispose();
}
