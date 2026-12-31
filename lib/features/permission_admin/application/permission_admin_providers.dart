import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../data/permission_admin_api.dart';

final permissionAdminApiProvider = Provider.family<PermissionAdminApi, String>((
  ref,
  hostId,
) {
  return PermissionAdminApi(
    client: ref.watch(hostApiClientForHostProvider(hostId)),
  );
});
