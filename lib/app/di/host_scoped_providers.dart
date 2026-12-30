import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import '../../core/api/host_api_client.dart';
import '../../features/auth/auth_feature.dart';
import '../../features/hosts/hosts_feature.dart';
import '../../features/projects/projects_feature.dart';
import '../../features/sessions/sessions_feature.dart';

/// 按显式 `hostId` 参数化的 Riverpod family providers。
///
/// Wave 2 多电脑 UI 统一使用这些 family 访问指定电脑的连接、认证、项目与
/// 会话能力，按显式 `hostId` 隔离，绝不依赖全局激活电脑抽象。生产实现在
/// `appProviderOverrides` 中通过 `overrideWith` 注入；测试可单独覆盖。
final hostProfileProvider = Provider.family<AppHostProfile?, String>((
  ref,
  hostId,
) {
  return ref.watch(
    hostsNotifierProvider.select((state) {
      for (final host in state.hosts) {
        if (host.hostId == hostId) return host;
      }
      return null;
    }),
  );
});

final hostApiClientForHostProvider = Provider.family<HostApiClient, String>((
  ref,
  hostId,
) {
  throw UnimplementedError(
    'hostApiClientForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
  );
});

final commandPortForHostProvider = Provider.family<SessionCommandPort, String>((
  ref,
  hostId,
) {
  throw UnimplementedError(
    'commandPortForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
  );
});

final projectsDataSourceForHostProvider =
    Provider.family<ProjectsDataSource, String>((ref, hostId) {
      throw UnimplementedError(
        'projectsDataSourceForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
      );
    });

final projectsRepositoryForHostProvider =
    Provider.family<ProjectsRepository, String>((ref, hostId) {
      return ProjectsRepository(
        ref.watch(projectsDataSourceForHostProvider(hostId)),
      );
    });

final sessionsListDataSourceForHostProvider =
    Provider.family<SessionsListDataSource, String>((ref, hostId) {
      throw UnimplementedError(
        'sessionsListDataSourceForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
      );
    });

final authSessionManagerForHostProvider =
    Provider.family<AuthSessionManager, String>((ref, hostId) {
      throw UnimplementedError(
        'authSessionManagerForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
      );
    });

final draftSummaryForHostProvider = Provider.family<DraftSummaryLoader, String>(
  (ref, hostId) {
    throw UnimplementedError(
      'draftSummaryForHostProvider 未配置：请在 appProviderOverrides 中覆盖',
    );
  },
);
