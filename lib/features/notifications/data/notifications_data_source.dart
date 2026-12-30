import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/services/app_services.dart';
import '../../../core/db/daos.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/hosts_feature.dart';
import '../../sessions/sessions_feature.dart';
import '../domain/app_notification.dart';

/// 通知中心数据源：返回跨设备聚合后的通知条目（已按种类与 ID 归一）。
abstract class NotificationsDataSource {
  Future<List<AppNotificationItem>> fetchItems();
}

/// 默认生产实现：跨已配置电脑聚合未归档会话的待确认/待回复/运行中通知。
final notificationsDataSourceProvider = Provider<NotificationsDataSource>((
  ref,
) {
  final services = ref.watch(appServicesProvider);
  return HostsNotificationsDataSource(services);
});

/// 生产实现：逐个电脑拉取会话列表，单台失败跳过，全部失败返回空列表
/// （由控制器保留本地缓存并标记离线提示）。
class HostsNotificationsDataSource implements NotificationsDataSource {
  HostsNotificationsDataSource(this._services);

  final AppServices _services;

  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    if (!_services.enableNetworkIO) {
      return const <AppNotificationItem>[];
    }
    final l10n = L10n.current;
    final rows = await HostProfileRepository(_services.db).listHosts();
    final result = <AppNotificationItem>[];
    for (final row in rows) {
      final host = AppHostProfile.fromRow(row);
      if (!host.enabled) continue;
      final baseUrl = host.preferredBaseUrl ?? '';
      if (baseUrl.isEmpty) continue;
      try {
        await _services.readAccessToken(host.hostId);
        _services.configureHost(host);
        final client = _services.hostHub.bridgeFor(host.hostId);
        final source = HttpSessionsListDataSource(client.call);
        final fetched = await source.fetchSessions(
          workspaceId: '',
          includeArchived: false,
          pageSize: 50,
        );
        for (final session in fetched.items) {
          result.addAll(_itemsForSession(host.hostId, session, l10n));
        }
      } catch (_) {
        // 单台电脑不可达不影响其他电脑的聚合结果。
        continue;
      }
    }
    result.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return result;
  }

  List<AppNotificationItem> _itemsForSession(
    String hostId,
    SessionListItem session,
    AppLocalizations l10n,
  ) {
    final items = <AppNotificationItem>[];
    final title = session.displayTitle.trim().isNotEmpty
        ? session.displayTitle.trim()
        : l10n.sessUntitledSession;
    final updatedAtMs = session.updatedAtMs;
    if (session.hasPendingApproval || session.pendingApprovalCount > 0) {
      items.add(
        AppNotificationItem(
          id: '$hostId:${session.id}:approval:$updatedAtMs',
          hostId: hostId,
          sessionId: session.id,
          workspaceId: session.workspaceId,
          title: title,
          body: l10n.notifPendingApprovalBody,
          kind: AppNotificationKinds.approval,
          updatedAtMs: updatedAtMs,
        ),
      );
    }
    if (session.hasPendingQuestion || session.pendingQuestionCount > 0) {
      items.add(
        AppNotificationItem(
          id: '$hostId:${session.id}:question:$updatedAtMs',
          hostId: hostId,
          sessionId: session.id,
          workspaceId: session.workspaceId,
          title: title,
          body: l10n.notifPendingQuestionBody,
          kind: AppNotificationKinds.question,
          updatedAtMs: updatedAtMs,
        ),
      );
    }
    if (session.isRunning) {
      items.add(
        AppNotificationItem(
          id: '$hostId:${session.id}:running:$updatedAtMs',
          hostId: hostId,
          sessionId: session.id,
          workspaceId: session.workspaceId,
          title: title,
          body: l10n.notifRunningBody,
          kind: AppNotificationKinds.running,
          updatedAtMs: updatedAtMs,
          isRead: true,
        ),
      );
    }
    return items;
  }
}
