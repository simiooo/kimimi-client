import 'package:flutter/foundation.dart';
import 'package:ulid/ulid.dart';

import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_import_parser.dart';
import '../domain/host_models.dart';
import 'host_probe_client.dart';
import 'secure_credential_store.dart';

/// 表单「测试连接」的汇总结果。
@immutable
class HostConnectionTestResult {
  const HostConnectionTestResult({
    this.lanResult,
    this.publicResult,
    this.mismatch = false,
    this.message,
    this.preferredUrl,
    this.preferredKind,
    this.latencyMs,
    this.gatewayInstanceId,
    this.serverId,
    this.version,
  });

  final HostProbeResult? lanResult;
  final HostProbeResult? publicResult;

  /// 双地址校验发现 `gateway_instance_id` 不一致。
  final bool mismatch;
  final String? message;
  final String? preferredUrl;
  final HostAddressKind? preferredKind;
  final int? latencyMs;
  final String? gatewayInstanceId;
  final String? serverId;
  final String? version;

  bool get hasReachableAddress =>
      !mismatch &&
      (lanResult?.reachable == true || publicResult?.reachable == true);

  bool get ok => hasReachableAddress;

  HostProbeResult? get preferredProbe {
    final kind = preferredKind;
    if (kind == HostAddressKind.lan) return lanResult;
    if (kind == HostAddressKind.public) return publicResult;
    return null;
  }

  @override
  String toString() =>
      'HostConnectionTestResult(ok: $ok, mismatch: $mismatch, '
      'message: $message, preferredUrl: $preferredUrl)';
}

/// 探测主机在线状态的运行时快照（不落库）。
@immutable
class HostRuntimeSnapshot {
  const HostRuntimeSnapshot({
    required this.online,
    this.latencyMs,
    this.addressKind,
    this.activeUrl,
    this.gatewayInstanceId,
    this.mismatch = false,
    this.errorMessage,
  });

  final bool online;
  final int? latencyMs;
  final HostAddressKind? addressKind;
  final String? activeUrl;
  final String? gatewayInstanceId;
  final bool mismatch;
  final String? errorMessage;
}

/// 协调 `HostProfileRepository` 持久化、安全凭据与地址探测的主机服务。
class HostService {
  HostService({
    required this.repository,
    required this.credentialStore,
    required this.probeClient,
    int Function()? nowMs,
    String Function()? idGenerator,
    this.accessTokenLoader,
  }) : nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch),
       idGenerator = idGenerator ?? (() => Ulid().toString());

  final HostProfileRepository repository;
  final SecureCredentialStore credentialStore;
  final HostProbeClient probeClient;
  final int Function() nowMs;
  final String Function() idGenerator;
  final Future<String?> Function(String hostId)? accessTokenLoader;
  final HostAddressSelector _selector = const HostAddressSelector();

  Future<List<AppHostProfile>> listHosts() async {
    final rows = await repository.listHosts();
    return <AppHostProfile>[
      for (final row in rows) AppHostProfile.fromRow(row),
    ];
  }

  Future<AppHostProfile?> getHost(String hostId) async {
    final row = await repository.getHost(hostId);
    return row == null ? null : AppHostProfile.fromRow(row);
  }

  Future<String?> readDirectToken(String hostId) {
    return credentialStore.read(HostCredentialKeys.hostToken(hostId));
  }

  Future<String?> readGatewayRefreshToken(String hostId) {
    return credentialStore.read(HostCredentialKeys.gatewayRefresh(hostId));
  }

  /// 新增或编辑主机。
  ///
  /// - 新主机生成持久 ULID `host_id`，编辑时保持原 `host_id` 不变；
  /// - 保存前若同时填写了局域网与公网地址且双方均可达，校验两边的
  ///   `gateway_instance_id` 必须一致，否则抛 [DualAddressMismatchException]；
  /// - Direct bearer token / Gateway refresh token 只写入安全存储。
  Future<AppHostProfile> saveHost({
    String? hostId,
    required String name,
    required HostMode mode,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? bearerToken,
    String? gatewayRefreshToken,
    String? gatewayInstanceId,
    String? serverId,
    bool? pinned,
    bool? enabled,
    bool validateAddresses = true,
    Duration probeTimeout = const Duration(seconds: 3),
  }) async {
    final existing = hostId == null ? null : await getHost(hostId);
    final id = hostId ?? idGenerator();

    final lan = _normalizeOptional(lanBaseUrl);
    final pub = _normalizeOptional(publicBaseUrl);
    if (lan == null && pub == null) {
      throw FormatException(L10n.current.hostServiceNoAddress);
    }

    var resolvedGatewayId = _emptyToNull(gatewayInstanceId);
    var resolvedServerId = _emptyToNull(serverId) ?? existing?.serverId;

    final existingToken = mode == HostMode.direct
        ? await readDirectToken(id)
        : null;
    final providedToken = _emptyToNull(bearerToken);
    final effectiveToken = mode == HostMode.direct
        ? (providedToken ?? existingToken)
        : null;

    HostProbeResult? lanProbe;
    HostProbeResult? publicProbe;
    if (validateAddresses && lan != null && pub != null) {
      final results = await Future.wait<HostProbeResult?>([
        probeClient.probe(
          lan,
          bearerToken: effectiveToken,
          timeout: probeTimeout,
        ),
        probeClient.probe(
          pub,
          bearerToken: effectiveToken,
          timeout: probeTimeout,
        ),
      ]);
      lanProbe = results[0];
      publicProbe = results[1];
      validateDualAddresses(lanProbe: lanProbe, publicProbe: publicProbe);
    }
    if (validateAddresses) {
      // 单地址时也顺便采集 gatewayInstanceId / serverId / version。
      if (lan != null && lanProbe == null) {
        lanProbe = await probeClient.probe(
          lan,
          bearerToken: effectiveToken,
          timeout: probeTimeout,
        );
      }
      if (pub != null && publicProbe == null) {
        publicProbe = await probeClient.probe(
          pub,
          bearerToken: effectiveToken,
          timeout: probeTimeout,
        );
      }
    }

    final probeWithId = <HostProbeResult?>[lanProbe, publicProbe]
        .where((probe) => probe != null && probe.reachable)
        .cast<HostProbeResult>()
        .toList();
    if (resolvedGatewayId == null) {
      for (final probe in probeWithId) {
        final idFromProbe = probe.instanceIdNonEmpty;
        if (idFromProbe != null) {
          resolvedGatewayId = idFromProbe;
          break;
        }
      }
    }
    if (resolvedServerId == null) {
      for (final probe in probeWithId) {
        if (_emptyToNull(probe.serverId) != null) {
          resolvedServerId = probe.serverId;
          break;
        }
      }
    }
    final suggestedInstanceName = _suggestedInstanceName(lanProbe, publicProbe);
    final trimmedName = name.trim();
    final String effectiveName;
    if (existing == null) {
      if (_isGenericHostName(trimmedName) && suggestedInstanceName != null) {
        effectiveName = suggestedInstanceName;
      } else if (trimmedName.isNotEmpty) {
        effectiveName = trimmedName;
      } else {
        effectiveName = _inferHostName(lan ?? pub!, null);
      }
    } else if (trimmedName.isNotEmpty) {
      effectiveName = trimmedName;
    } else {
      effectiveName =
          suggestedInstanceName ??
          _emptyToNull(existing.name) ??
          _inferHostName(lan ?? pub!, existing.name);
    }

    final existingActive = existing?.activeBaseUrl;
    String activeUrl;
    if (existingActive != null &&
        (existingActive == lan || existingActive == pub)) {
      activeUrl = existingActive;
    } else {
      activeUrl = lan ?? pub!;
    }

    final now = nowMs();
    await repository.upsertHost(
      hostId: id,
      name: effectiveName,
      mode: mode.wireValue,
      nowMs: now,
      lanBaseUrl: _persistNullable(lan, existing?.lanBaseUrl),
      publicBaseUrl: _persistNullable(pub, existing?.publicBaseUrl),
      activeBaseUrl: activeUrl,
      gatewayInstanceId: resolvedGatewayId,
      serverId: resolvedServerId,
      pinned: pinned ?? existing?.pinned ?? false,
      enabled: enabled ?? existing?.enabled ?? true,
    );

    if (mode == HostMode.direct && providedToken != null) {
      await credentialStore.write(
        HostCredentialKeys.hostToken(id),
        providedToken,
      );
    }
    final refresh = _emptyToNull(gatewayRefreshToken);
    if (refresh != null) {
      await credentialStore.write(
        HostCredentialKeys.gatewayRefresh(id),
        refresh,
      );
    }

    final saved = await getHost(id);
    if (saved == null) {
      throw StateError('主机保存失败：未找到 $id');
    }
    return saved;
  }

  /// 删除主机配置与安全存储凭据；默认保留本机未发送草稿（`purgeDrafts=false`）。
  Future<bool> deleteHost(String hostId, {bool purgeDrafts = false}) async {
    final deleted = await repository.deleteHostProfile(
      hostId,
      purgeDrafts: purgeDrafts,
    );
    await credentialStore.delete(HostCredentialKeys.hostToken(hostId));
    await credentialStore.delete(HostCredentialKeys.gatewayRefresh(hostId));
    return deleted;
  }

  /// 表单「测试连接」：并行探测已填写的地址并校验双地址一致性。
  Future<HostConnectionTestResult> testConnection({
    required HostMode mode,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final lan = _normalizeOptional(lanBaseUrl);
    final pub = _normalizeOptional(publicBaseUrl);
    if (lan == null && pub == null) {
      throw FormatException(L10n.current.hostServiceNoAddressFirst);
    }
    final token = mode == HostMode.direct ? _emptyToNull(bearerToken) : null;
    final results = await Future.wait<HostProbeResult?>([
      if (lan != null)
        probeClient.probe(lan, bearerToken: token, timeout: timeout),
      if (pub != null)
        probeClient.probe(pub, bearerToken: token, timeout: timeout),
    ]);
    final lanProbe = lan == null ? null : results[0];
    final publicProbe = pub == null
        ? null
        : (lan == null ? results[0] : results[1]);

    try {
      validateDualAddresses(lanProbe: lanProbe, publicProbe: publicProbe);
    } on DualAddressMismatchException catch (error) {
      return HostConnectionTestResult(
        lanResult: lanProbe,
        publicResult: publicProbe,
        mismatch: true,
        message: error.message,
      );
    }

    final selection = _selector.selectBestAddress(
      lanUrl: lan,
      publicUrl: pub,
      currentUrl: null,
      lanProbe: lanProbe,
      publicProbe: publicProbe,
      nowMs: nowMs(),
    );
    if (selection.hasAddress) {
      final probe = selection.kind == HostAddressKind.lan
          ? lanProbe
          : publicProbe;
      return HostConnectionTestResult(
        lanResult: lanProbe,
        publicResult: publicProbe,
        preferredUrl: selection.url,
        preferredKind: selection.kind,
        latencyMs: selection.latencyMs,
        gatewayInstanceId: probe?.instanceIdNonEmpty,
        serverId: _emptyToNull(probe?.serverId),
        version: _emptyToNull(probe?.version),
        message: L10n.current.hostServiceTestOk(
          selection.latencyMs ?? probe?.latencyMs ?? 0,
        ),
      );
    }
    final errors = <String>[
      if (lanProbe?.errorMessage != null) lanProbe!.errorMessage!,
      if (publicProbe?.errorMessage != null) publicProbe!.errorMessage!,
    ];
    return HostConnectionTestResult(
      lanResult: lanProbe,
      publicResult: publicProbe,
      message: errors.isNotEmpty
          ? errors.first
          : L10n.current.hostServiceCannotConnect,
    );
  }

  /// 探测已保存主机的在线状态（供列表刷新）。
  Future<HostRuntimeSnapshot> checkHost(
    AppHostProfile host, {
    String? bearerToken,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final lan = _emptyToNull(host.lanBaseUrl);
    final pub = _emptyToNull(host.publicBaseUrl);
    if (lan == null && pub == null) {
      return HostRuntimeSnapshot(
        online: false,
        errorMessage: L10n.current.hostServiceNoAddressConfigured,
      );
    }
    String? token = bearerToken;
    if (token == null) {
      if (host.mode == HostMode.direct) {
        token = await readDirectToken(host.hostId);
      } else {
        token =
            await accessTokenLoader?.call(host.hostId) ??
            await credentialStore.read('access_token:${host.hostId}');
      }
    }
    final results = await Future.wait<HostProbeResult?>([
      if (lan != null)
        probeClient.probe(lan, bearerToken: token, timeout: timeout),
      if (pub != null)
        probeClient.probe(pub, bearerToken: token, timeout: timeout),
    ]);
    final lanProbe = lan == null ? null : results[0];
    final publicProbe = pub == null
        ? null
        : (lan == null ? results[0] : results[1]);

    try {
      validateDualAddresses(lanProbe: lanProbe, publicProbe: publicProbe);
    } on DualAddressMismatchException catch (error) {
      return HostRuntimeSnapshot(
        online: false,
        mismatch: true,
        errorMessage: error.message,
      );
    }

    final selection = _selector.selectBestAddress(
      lanUrl: lan,
      publicUrl: pub,
      currentUrl: host.activeBaseUrl,
      lanProbe: lanProbe,
      publicProbe: publicProbe,
      nowMs: nowMs(),
      lastSwitchAtMs: host.lastConnectedAtMs,
    );
    if (!selection.hasAddress) {
      final errors = <String>[
        if (lanProbe?.errorMessage != null) lanProbe!.errorMessage!,
        if (publicProbe?.errorMessage != null) publicProbe!.errorMessage!,
      ];
      return HostRuntimeSnapshot(
        online: false,
        errorMessage: errors.isNotEmpty
            ? errors.first
            : (selection.errorMessage ?? L10n.current.hostServiceCannotConnect),
      );
    }
    final probe = selection.kind == HostAddressKind.lan
        ? lanProbe
        : publicProbe;
    return HostRuntimeSnapshot(
      online: true,
      latencyMs: selection.latencyMs,
      addressKind: selection.kind,
      activeUrl: selection.url,
      gatewayInstanceId: probe?.instanceIdNonEmpty,
    );
  }

  static String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return normalizeBaseUrl(trimmed);
  }

  static String? _emptyToNull(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// drift `upsertHost` 对 null 保留旧值，因此显式清空时传空字符串。
  static String? _persistNullable(String? next, String? existing) {
    if (next != null) return next;
    if (existing != null && existing.trim().isNotEmpty) return '';
    return null;
  }

  /// 从可达探测结果里取电脑端自报实例名：先局域网，再公网。
  static String? _suggestedInstanceName(
    HostProbeResult? lanProbe,
    HostProbeResult? publicProbe,
  ) {
    for (final probe in <HostProbeResult?>[lanProbe, publicProbe]) {
      if (probe == null || !probe.reachable) continue;
      final name = _emptyToNull(probe.instanceName);
      if (name != null) return name;
    }
    return null;
  }

  /// 表单未填或仍是通用默认名（用户没起过名字）。
  static bool _isGenericHostName(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return true;
    return trimmed == '我的电脑' ||
        trimmed == '未命名电脑' ||
        trimmed == '未命名设备' ||
        trimmed == '未命名主机' ||
        trimmed == L10n.current.hostServiceUnnamed ||
        trimmed == L10n.current.routeDefaultHostName;
  }

  static String _inferHostName(String url, String? fallbackName) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.host.isNotEmpty) {
      if (uri.hasPort) return '${uri.host}:${uri.port}';
      return uri.host;
    }
    final fallback = fallbackName?.trim();
    if (fallback != null && fallback.isNotEmpty) return fallback;
    return L10n.current.hostServiceUnnamed;
  }
}
