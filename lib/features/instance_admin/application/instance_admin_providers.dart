import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../../hosts/domain/host_models.dart';
import '../data/instance_admin_api.dart';

final instanceAdminApiProvider = Provider.family<InstanceAdminApi, String>((
  ref,
  hostId,
) {
  final client = ref.watch(hostApiClientForHostProvider(hostId));
  final host = ref.watch(hostProfileProvider(hostId));
  final isGateway = host?.mode != HostMode.direct;
  return InstanceAdminApi(client: client, isGateway: isGateway);
});

class ModelCatalogEpoch extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

/// 供应商或 OAuth 登录态变更后递增，通知已打开的会话页刷新可选模型目录。
final modelCatalogEpochProvider = NotifierProvider<ModelCatalogEpoch, int>(
  ModelCatalogEpoch.new,
);
