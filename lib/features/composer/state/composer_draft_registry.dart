// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import '../../../core/db/database.dart';
import '../controller/composer_draft_controller.dart';
import '../domain/draft_scope.dart';

typedef ComposerControllerFactory = ComposerDraftController Function(
  DraftScope scope,
  AppDatabase database,
);

class _Lease {
  _Lease({required this.scope, required this.controller});

  final DraftScope scope;
  final ComposerDraftController controller;
  int refCount = 0;
  Timer? graceTimer;
}

/// 草稿控制器引用计数租约表。
///
/// - 同一 `(hostId, ownerUserKey, scopeKey)` 共享同一 Controller；
/// - 引用归零后延迟 [graceDuration]（默认 300ms）再销毁以吸收 StrictMode /
///   路由转场 / 快速切换抖动；宽限期内重新 acquire 复用实例不重新加载；
/// - 登出切换 `ownerUserKey` 只产生不同 key 实例，绝不清理 A 类草稿表。
class ComposerDraftRegistry {
  ComposerDraftRegistry({
    required AppDatabase database,
    Duration graceDuration = const Duration(milliseconds: 300),
    ComposerControllerFactory? controllerFactory,
    DateTime Function()? now,
    bool autoLoad = true,
  }) : _database = database,
       _graceDuration = graceDuration,
       _controllerFactory =
           controllerFactory ??
           ((scope, db) =>
               ComposerDraftController(scope: scope, database: db, now: now)),
       _autoLoad = autoLoad;

  final AppDatabase _database;
  final Duration _graceDuration;
  final ComposerControllerFactory _controllerFactory;
  final bool _autoLoad;

  final Map<String, _Lease> _leases = <String, _Lease>{};
  int _totalControllersCreated = 0;
  int _totalControllersDisposed = 0;
  bool _disposed = false;

  /// 当前仍被引用（含宽限期）的租约数量。
  int get liveLeaseCount => _leases.length;

  /// 当前引用计数 > 0 的租约数量。
  int get activeLeaseCount =>
      _leases.values.where((lease) => lease.refCount > 0).length;

  int get totalControllersCreated => _totalControllersCreated;
  int get totalControllersDisposed => _totalControllersDisposed;

  bool get hasPendingGraceTimers =>
      _leases.values.any((lease) => lease.graceTimer?.isActive ?? false);

  /// 获取某作用域的草稿控制器租约（引用计数 +1）。
  ComposerDraftController acquire(DraftScope scope) {
    if (_disposed) {
      throw StateError('ComposerDraftRegistry has been disposed');
    }
    final key = scope.tenantKey;
    var lease = _leases[key];
    if (lease != null) {
      lease.graceTimer?.cancel();
      lease.graceTimer = null;
      lease.refCount++;
      return lease.controller;
    }
    final controller = _controllerFactory(scope, _database);
    _totalControllersCreated++;
    lease = _Lease(scope: scope, controller: controller);
    lease.refCount = 1;
    _leases[key] = lease;
    if (_autoLoad) unawaited(controller.load());
    return controller;
  }

  /// 释放一次引用；归零后延迟 [graceDuration] 销毁。
  void release(DraftScope scope) {
    final lease = _leases[scope.tenantKey];
    if (lease == null) return;
    if (lease.refCount <= 0) return;
    lease.refCount--;
    if (lease.refCount > 0) return;
    lease.graceTimer?.cancel();
    lease.graceTimer = Timer(_graceDuration, () {
      lease.graceTimer = null;
      if (lease.refCount > 0) return;
      if (identical(_leases[scope.tenantKey], lease)) {
        _leases.remove(scope.tenantKey);
      }
      if (!lease.controller.isDisposed) {
        lease.controller.dispose();
        _totalControllersDisposed++;
      }
    });
  }

  /// 立即销毁全部 Controller 并取消全部宽限 Timer（幂等）。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final leases = _leases.values.toList(growable: false);
    _leases.clear();
    for (final lease in leases) {
      lease.graceTimer?.cancel();
      lease.graceTimer = null;
      if (!lease.controller.isDisposed) {
        lease.controller.dispose();
        _totalControllersDisposed++;
      }
    }
  }
}
