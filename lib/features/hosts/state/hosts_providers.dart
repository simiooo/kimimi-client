import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../data/host_probe_client.dart';
import '../data/host_service.dart';
import '../data/secure_credential_store.dart';
import '../domain/host_models.dart';
import 'hosts_state.dart';

export 'hosts_state.dart';

/// 主机档案仓库（由 CTO 在 `ProviderScope` 中覆盖为基于 `AppDatabase` 的实例）。
final hostRepositoryProvider = Provider<HostProfileRepository>((ref) {
  throw UnimplementedError(
    'hostRepositoryProvider 未配置：请在 ProviderScope.overrides 中覆盖为 '
    'HostProfileRepository(AppDatabase)',
  );
});

/// 安全凭据存储（默认 `FlutterSecureStorage`，测试覆盖为内存实现）。
final secureCredentialStoreProvider = Provider<SecureCredentialStore>((ref) {
  return FlutterSecureCredentialStore();
});

/// 主机探测客户端（默认 Dio 实现，测试覆盖为 fake）。
final hostProbeClientProvider = Provider<HostProbeClient>((ref) {
  return const HttpHostProbeClient();
});

/// 主机业务服务。
final hostServiceProvider = Provider<HostService>((ref) {
  return HostService(
    repository: ref.watch(hostRepositoryProvider),
    credentialStore: ref.watch(secureCredentialStoreProvider),
    probeClient: ref.watch(hostProbeClientProvider),
  );
});

/// 主机列表状态 Notifier。
final hostsNotifierProvider = NotifierProvider<HostsNotifier, HostsState>(
  HostsNotifier.new,
);

class HostsNotifier extends Notifier<HostsState> {
  late HostService _service;
  bool _disposed = false;

  @override
  HostsState build() {
    _service = ref.watch(hostServiceProvider);
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const HostsState();
  }

  void _safeSet(HostsState next) {
    if (_disposed) return;
    state = next;
  }

  /// 从 drift 加载主机列表（不探测）。
  Future<void> load() async {
    _safeSet(state.copyWith(loading: true, clearError: true));
    try {
      final hosts = await _service.listHosts();
      if (_disposed) return;
      var active = state.activeHostId;
      if (active == null || !hosts.any((h) => h.hostId == active)) {
        active = hosts.isEmpty ? null : hosts.first.hostId;
      }
      _safeSet(
        state.copyWith(
          hosts: hosts,
          activeHostId: active,
          clearActiveHostId: active == null,
          loading: false,
          clearError: true,
        ),
      );
    } catch (error) {
      _safeSet(
        state.copyWith(
          loading: false,
          errorMessage: L10n.current.hostListLoadFailed,
        ),
      );
    }
  }

  /// 重新加载并并行探测所有主机（下拉刷新）。
  Future<void> refreshAll() async {
    await load();
    final hosts = List<AppHostProfile>.of(state.hosts);
    await Future.wait<void>([for (final host in hosts) probeHost(host.hostId)]);
  }

  /// 探测单台主机并更新运行时在线状态。
  Future<void> probeHost(String hostId) async {
    AppHostProfile? host;
    for (final item in state.hosts) {
      if (item.hostId == hostId) {
        host = item;
        break;
      }
    }
    if (host == null) return;

    final probingMap = Map<String, HostRuntimeState>.of(state.runtime);
    probingMap[hostId] =
        probingMap[hostId]?.copyWith(probing: true) ??
        const HostRuntimeState(probing: true);
    _safeSet(state.copyWith(runtime: probingMap));

    try {
      final snapshot = await _service.checkHost(host);
      if (_disposed) return;
      final nextMap = Map<String, HostRuntimeState>.of(state.runtime);
      nextMap[hostId] = HostRuntimeState(
        probing: false,
        online: snapshot.online,
        latencyMs: snapshot.latencyMs,
        errorMessage: snapshot.errorMessage,
        mismatch: snapshot.mismatch,
        addressKind: snapshot.addressKind,
        gatewayInstanceId: snapshot.gatewayInstanceId,
      );
      _safeSet(state.copyWith(runtime: nextMap));
    } catch (error) {
      if (_disposed) return;
      final nextMap = Map<String, HostRuntimeState>.of(state.runtime);
      nextMap[hostId] = HostRuntimeState(
        probing: false,
        online: false,
        errorMessage: L10n.current.hostProbeFailedState,
      );
      _safeSet(state.copyWith(runtime: nextMap));
    }
  }

  /// 新增或编辑主机并刷新列表。
  Future<AppHostProfile> saveHost({
    String? hostId,
    required String name,
    required HostMode mode,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? bearerToken,
    String? gatewayRefreshToken,
    bool? pinned,
    bool? enabled,
    bool validateAddresses = true,
    Duration probeTimeout = const Duration(seconds: 3),
  }) async {
    final saved = await _service.saveHost(
      hostId: hostId,
      name: name,
      mode: mode,
      lanBaseUrl: lanBaseUrl,
      publicBaseUrl: publicBaseUrl,
      bearerToken: bearerToken,
      gatewayRefreshToken: gatewayRefreshToken,
      pinned: pinned,
      enabled: enabled,
      validateAddresses: validateAddresses,
      probeTimeout: probeTimeout,
    );
    if (!_disposed) {
      await load();
      if (!_disposed && state.activeHostId == null) {
        _safeSet(state.copyWith(activeHostId: saved.hostId));
      }
    }
    return saved;
  }

  /// 删除主机（默认保留本机未发送草稿，显式 `purgeDrafts` 才清除）。
  Future<bool> deleteHost(String hostId, {bool purgeDrafts = false}) async {
    final deleted = await _service.deleteHost(hostId, purgeDrafts: purgeDrafts);
    if (_disposed) return deleted;
    final nextRuntime = Map<String, HostRuntimeState>.of(state.runtime)
      ..remove(hostId);
    _safeSet(state.copyWith(runtime: nextRuntime));
    await load();
    return deleted;
  }

  /// 切换当前激活主机。
  void setActiveHost(String hostId) {
    final exists = state.hosts.any((h) => h.hostId == hostId);
    if (!exists) return;
    _safeSet(state.copyWith(activeHostId: hostId));
  }

  /// 表单「测试连接」委托给 [HostService]。
  Future<HostConnectionTestResult> testConnection({
    required HostMode mode,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  }) {
    return _service.testConnection(
      mode: mode,
      lanBaseUrl: lanBaseUrl,
      publicBaseUrl: publicBaseUrl,
      bearerToken: bearerToken,
      timeout: timeout,
    );
  }
}
