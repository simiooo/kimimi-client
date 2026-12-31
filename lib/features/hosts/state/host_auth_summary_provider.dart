import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/services/app_services.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/auth_refresh.dart';
import '../../../core/api/models.dart';
import '../data/secure_credential_store.dart';
import '../domain/host_auth_connection_status.dart';
import '../domain/host_models.dart';
import 'hosts_providers.dart';

/// 单台电脑的登录态与账号摘要（三态 + 当前账号信息）。
class HostAuthSummary {
  const HostAuthSummary({
    required this.hostId,
    required this.connectionState,
    this.userName,
    this.systemRole,
    this.userId,
    this.checking = false,
  });

  final String hostId;
  final HostAuthConnectionState connectionState;
  final String? userName;
  final String? systemRole;
  final String? userId;
  final bool checking;
}

typedef HostAuthSummaryLoader = Future<HostAuthSummary> Function(String hostId);

/// 可覆盖的执行器：widget 测试注入 fake 三态结果，不走真实网络。
final hostAuthSummaryLoaderProvider = Provider<HostAuthSummaryLoader>((ref) {
  return (hostId) => _loadHostAuthSummary(ref, hostId);
});

/// 底层 socket 在线状态流（仅 true/false 翻转时发射，用于自动触发摘要重新校验）。
final _hostSocketOnlineFlipProvider = StreamProvider.autoDispose
    .family<bool, String>((ref, hostId) {
      try {
        final services = ref.read(appServicesProvider);
        final stream = services.runtimeManager
            .runtimeFor(hostId)
            ?.connectionSnapshots;
        if (stream == null) return const Stream<bool>.empty();
        return stream.map((s) => s.isOnline).distinct();
      } catch (_) {
        return const Stream<bool>.empty();
      }
    });

/// 电脑连接 + 认证合并三态的权威状态源（卡片、详情、设置共用）。
final hostAuthSummaryProvider = FutureProvider.autoDispose
    .family<HostAuthSummary, String>((ref, hostId) {
      // 监听底层 socket 在线/离线翻转（distinct），自动重算摘要，无需各页面手动 invalidate。
      ref.watch(_hostSocketOnlineFlipProvider(hostId));
      final loader = ref.watch(hostAuthSummaryLoaderProvider);
      return loader(hostId);
    });
HostAuthSummary _summary(
  String hostId,
  HostAuthConnectionState state, {
  String? userName,
  String? systemRole,
  String? userId,
}) {
  return HostAuthSummary(
    hostId: hostId,
    connectionState: state,
    userName: userName,
    systemRole: systemRole,
    userId: userId,
  );
}

HostAuthSummary _disconnected(String hostId) {
  return _summary(hostId, HostAuthConnectionState.disconnected);
}

AppServices? _readServices(Ref ref) {
  try {
    return ref.read(appServicesProvider);
  } catch (_) {
    return null;
  }
}

Future<AppHostProfile?> _resolveHost(Ref ref, String hostId) async {
  try {
    final state = ref.read(hostsNotifierProvider);
    for (final host in state.hosts) {
      if (host.hostId == hostId) return host;
    }
  } catch (_) {
    // 未配置主机依赖时继续尝试仓库。
  }
  try {
    final repo = ref.read(hostRepositoryProvider);
    final row = await repo.getHost(hostId);
    if (row != null) return AppHostProfile.fromRow(row);
  } catch (_) {
    // 仓库不可用或读取失败时视为未知主机。
  }
  return null;
}

/// 测试与无网络 IO 环境下的确定性本地状态：绝不发起请求、不启动定时器。
HostAuthSummary _localSummary(AppServices? services, AppHostProfile host) {
  if (services == null) return _disconnected(host.hostId);
  String? token;
  try {
    token = services.tokenFor(host.hostId);
  } catch (_) {
    token = null;
  }
  if (token == null || token.trim().isEmpty) return _disconnected(host.hostId);
  return _summary(host.hostId, HostAuthConnectionState.connectedAuthenticated);
}

Future<bool> _probeReachable(
  AppServices services,
  String baseUrl, {
  String? bearerToken,
}) async {
  try {
    final result = await services.hostProbeClient.probe(
      baseUrl,
      bearerToken: bearerToken,
      timeout: const Duration(seconds: 4),
    );
    return result.reachable;
  } catch (_) {
    return false;
  }
}

String? _nonEmpty(Object? raw) {
  if (raw is String) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  if (raw == null) return null;
  final text = raw.toString().trim();
  return text.isEmpty ? null : text;
}

Map<String, dynamic>? _meMap(Map<String, dynamic>? data) {
  if (data == null) return null;
  final nested = data['user'];
  if (nested is Map) {
    return nested.map((key, value) => MapEntry(key.toString(), value));
  }
  return data;
}

bool _isAuthFailure(GatewayApiException error) {
  if (error.code == 42010) return false;
  if (error.kind == ApiErrorKind.network ||
      error.kind == ApiErrorKind.timeout ||
      error.kind == ApiErrorKind.cancelled) {
    return false;
  }
  if (error.httpStatus == 401 ||
      error.kind == ApiErrorKind.unauthorized ||
      error.code == 40101) {
    return true;
  }
  // 仅 401xx 段里的纯鉴权码算登出；40105/40106 等业务码与 403 权限不足都不算未登录。
  return error.code >= 40100 && error.code <= 40104;
}

Future<HostAuthSummary> _loadHostAuthSummary(Ref ref, String hostId) async {
  final services = _readServices(ref);
  final host = await _resolveHost(ref, hostId);
  if (host == null) return _disconnected(hostId);
  if (services == null || !services.enableNetworkIO) {
    return _localSummary(services, host);
  }
  final baseUrl = (host.preferredBaseUrl ?? host.activeBaseUrl ?? '').trim();
  if (baseUrl.isEmpty) return _disconnected(hostId);

  if (host.mode == HostMode.direct) {
    return _loadDirectSummary(services, host, baseUrl);
  }
  return _loadGatewaySummary(services, host, baseUrl);
}

Future<HostAuthSummary> _loadDirectSummary(
  AppServices services,
  AppHostProfile host,
  String baseUrl,
) async {
  String? token;
  try {
    token = await services.readAccessToken(host.hostId);
  } catch (_) {
    token = null;
  }
  if (token == null || token.trim().isEmpty) {
    try {
      token = await services.secureCredentialStore.read(
        HostCredentialKeys.hostToken(host.hostId),
      );
    } catch (_) {
      token = null;
    }
  }
  final hasToken = token != null && token.trim().isNotEmpty;
  final reachable = await _probeReachable(
    services,
    baseUrl,
    bearerToken: hasToken ? token : null,
  );
  if (!reachable) return _disconnected(host.hostId);
  return _summary(
    host.hostId,
    hasToken
        ? HostAuthConnectionState.connectedAuthenticated
        : HostAuthConnectionState.connectedUnauthenticated,
  );
}

Future<HostAuthSummary> _fetchMeSummary(
  AppServices services,
  String hostId,
) async {
  final client = services.hostHub.apiClientFor(hostId);
  final response = await client.get('/api/v1/auth/me');
  final map = _meMap(response.dataMap);
  return _summary(
    hostId,
    HostAuthConnectionState.connectedAuthenticated,
    userName: _nonEmpty(map?['username']),
    systemRole: _nonEmpty(map?['system_role'] ?? map?['systemRole']),
    userId: _nonEmpty(map?['user_id'] ?? map?['userId']),
  );
}

Future<HostAuthSummary> _loadGatewaySummary(
  AppServices services,
  AppHostProfile host,
  String baseUrl,
) async {
  try {
    await services.readAccessToken(host.hostId);
  } catch (_) {
    // token 预热失败时仍继续探活。
  }
  final reachable = await _probeReachable(services, baseUrl);
  if (!reachable) {
    // 网络/服务不可达：只要未由服务端明确判定凭证失效，就显示「未连接」而非「未认证」。
    return _disconnected(host.hostId);
  }
  try {
    services.configureHost(host);
  } catch (_) {
    return _disconnected(host.hostId);
  }
  try {
    return await _fetchMeSummary(services, host.hostId);
  } on GatewayApiException catch (error) {
    if (!_isAuthFailure(error)) {
      return error.code == 42010
          ? _summary(
              host.hostId,
              HostAuthConnectionState.connectedAuthenticated,
            )
          : _disconnected(host.hostId);
    }
  } catch (_) {
    return _disconnected(host.hostId);
  }

  // 首次 401：先尝试静默刷新一次 token 再重试；临时失败/不可达返回「未连接」，只有服务端明确拒绝 refresh 才判「未认证」。
  try {
    final refreshed = await services.refreshHostToken(host.hostId);
    if (!refreshed) {
      return _summary(
        host.hostId,
        HostAuthConnectionState.connectedUnauthenticated,
      );
    }
  } on TransientAuthRefreshException {
    return _disconnected(host.hostId);
  } catch (_) {
    return _disconnected(host.hostId);
  }

  try {
    return await _fetchMeSummary(services, host.hostId);
  } on GatewayApiException catch (error) {
    if (_isAuthFailure(error)) {
      return _summary(
        host.hostId,
        HostAuthConnectionState.connectedUnauthenticated,
      );
    }
    return _disconnected(host.hostId);
  } catch (_) {
    return _disconnected(host.hostId);
  }
}
