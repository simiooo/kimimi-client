import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/commands.dart';

import 'auth_api.dart';
import 'auth_credential_store.dart';
import 'auth_session_manager.dart';

export 'auth_api.dart';
export 'auth_credential_store.dart';
export 'auth_session_manager.dart';

/// 认证 HTTP 传输发送器（由 CTO 注入，例如基于各 Host 的 `HostApiClient`）。
final authTransportSenderProvider = Provider<TransportSender>((ref) {
  throw UnimplementedError(
    'authTransportSenderProvider 未配置：请在 ProviderScope.overrides 中注入 '
    'TransportSender（或直接覆盖 authApiProvider / authSessionManagerProvider）',
  );
});

/// 认证接口（默认用 [HttpAuthApi] 包装注入的 [TransportSender]）。
final authApiProvider = Provider<AuthApi>((ref) {
  return HttpAuthApi(sender: ref.watch(authTransportSenderProvider));
});

/// 认证安全存储（默认 `FlutterSecureStorage`，测试覆盖为内存实现）。
final authCredentialStoreProvider = Provider<AuthCredentialStore>((ref) {
  return FlutterSecureAuthCredentialStore();
});

/// 认证会话管理器（页面读取或测试直接注入）。
final authSessionManagerProvider = Provider<AuthSessionManager>((ref) {
  final manager = AuthSessionManager(
    api: ref.watch(authApiProvider),
    credentialStore: ref.watch(authCredentialStoreProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});
