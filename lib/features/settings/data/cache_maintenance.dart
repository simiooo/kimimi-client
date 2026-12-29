import '../../../core/db/daos.dart';

/// 「重置本机全部数据」底层执行回调（总装层负责删除本地 sqlite 文件 /
/// 清空所有表 / 关闭当前 Host 会话与凭据 / 清理内存状态）。
typedef ResetAllDataHandler = Future<void> Function();

/// 缓存维护与未同步资产统计的抽象接口，便于 UI 单测注入 fake。
abstract interface class CacheMaintenanceGateway {
  /// 只清理 B 类可重建缓存表；传 [hostId] 时只清该主机缓存。
  Future<void> clearRebuildableCache({String? hostId});

  /// 统计本机未归档草稿数与尚未进入终态的待发送队列消息数。
  Future<({int unsyncedDrafts, int pendingOutbox})> countUnsyncedAssets();
}

/// 默认生产实现：直接委托 [MaintenanceRepository]。
class RepositoryCacheMaintenanceGateway implements CacheMaintenanceGateway {
  RepositoryCacheMaintenanceGateway(this.repository);

  final MaintenanceRepository repository;

  @override
  Future<void> clearRebuildableCache({String? hostId}) {
    return repository.clearRebuildableCache(hostId: hostId);
  }

  @override
  Future<({int unsyncedDrafts, int pendingOutbox})> countUnsyncedAssets() {
    return repository.countUnsyncedAssets();
  }
}
