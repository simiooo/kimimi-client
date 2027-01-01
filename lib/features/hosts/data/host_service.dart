import 'package:flutter/foundation.dart';
import 'package:ulid/ulid.dart';

import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../domain/address_autofill.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_import_parser.dart';
import '../domain/host_models.dart';
import 'host_probe_client.dart';
import 'secure_credential_store.dart';

/// 默认设备名优先级：真实系统主机名 > 域名首段标签 > Gateway 自报实例名。
/// 供保存主机与登录/首启自动建档共用。
String? suggestedDeviceNameFromProbe(HostProbeResult probe, {String? baseUrl}) {
  final host = _cleanProbeText(probe.hostname);
  if (host != null) return host;
  final domainLabel = _domainLabelFromBaseUrl(baseUrl);
  if (domainLabel != null) return domainLabel;
  return _cleanProbeText(probe.instanceName);
}

String? _cleanProbeText(String? raw) {
  final t = raw?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

String? _domainLabelFromBaseUrl(String? baseUrl) {
  final trimmed = baseUrl?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final normalized = tryNormalizeGatewayAddressInput(trimmed);
  final uri = Uri.tryParse(normalized ?? trimmed);
  final host = (uri?.host ?? '').toLowerCase();
  if (host.isEmpty ||
      host.contains(':') ||
      RegExp(r'^\d+(\.\d+){3}$').hasMatch(host)) {
    return null;
  }
  final first = host.split('.').first.trim();
  if (first.isEmpty || first == 'localhost' || first == 'www') return null;
  return first;
}

enum DuplicateHostBehavior { reject, reuse }

class DuplicateHostException implements Exception {
  const DuplicateHostException(this.message, this.existingHost);

  final String message;
  final AppHostProfile existingHost;

  @override
  String toString() => message;
}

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
    DuplicateHostBehavior onDuplicate = DuplicateHostBehavior.reject,
  }) async {
    final existing = hostId == null ? null : await getHost(hostId);
    final id = hostId ?? idGenerator();

    final lan = _normalizeOptional(lanBaseUrl);
    final pub = _normalizeOptional(publicBaseUrl);
    if (lan == null && pub == null) {
      throw FormatException(L10n.current.hostServiceNoAddress);
    }

    // 预探测先按地址拦截明显重复，避免明显重复也要等 3 秒网络探测。
    final preAddressKeys = _addressKeys(<String?>[lan, pub]);
    final addressDuplicate = await _findDuplicate(
      selfId: id,
      addressKeys: preAddressKeys,
    );
    if (addressDuplicate != null) {
      return _handleDuplicate(
        addressDuplicate,
        onDuplicate: onDuplicate,
        mode: mode,
        bearerToken: bearerToken,
        gatewayRefreshToken: gatewayRefreshToken,
      );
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
    final idDuplicate = await _findDuplicate(
      selfId: id,
      addressKeys: const <String>{},
      gatewayInstanceId: resolvedGatewayId,
      serverId: resolvedServerId,
    );
    if (idDuplicate != null) {
      return _handleDuplicate(
        idDuplicate,
        onDuplicate: onDuplicate,
        mode: mode,
        bearerToken: bearerToken,
        gatewayRefreshToken: gatewayRefreshToken,
      );
    }

    final suggestedInstanceName = _suggestedDeviceName(
      lanProbe,
      publicProbe,
      lanUrl: lan,
      publicUrl: pub,
    );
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

  Future<AppHostProfile?> _findDuplicate({
    required String selfId,
    required Set<String> addressKeys,
    String? gatewayInstanceId,
    String? serverId,
  }) async {
    final all = await listHosts();
    for (final other in all) {
      if (other.hostId == selfId) continue;
      if (gatewayInstanceId != null &&
          other.gatewayInstanceId != null &&
          other.gatewayInstanceId == gatewayInstanceId) {
        return other;
      }
      if (gatewayInstanceId == null &&
          serverId != null &&
          other.serverId == serverId &&
          other.gatewayInstanceId == null) {
        return other;
      }
      if (addressKeys.isNotEmpty) {
        final otherKeys = _addressKeys(<String?>[
          other.lanBaseUrl,
          other.publicBaseUrl,
          other.activeBaseUrl,
        ]);
        if (otherKeys.intersection(addressKeys).isNotEmpty) {
          return other;
        }
      }
    }
    return null;
  }

  Future<AppHostProfile> _handleDuplicate(
    AppHostProfile duplicate, {
    required DuplicateHostBehavior onDuplicate,
    required HostMode mode,
    String? bearerToken,
    String? gatewayRefreshToken,
  }) async {
    if (onDuplicate == DuplicateHostBehavior.reuse) {
      final token = _emptyToNull(bearerToken);
      if (mode == HostMode.direct && token != null) {
        await credentialStore.write(
          HostCredentialKeys.hostToken(duplicate.hostId),
          token,
        );
      }
      final refresh = _emptyToNull(gatewayRefreshToken);
      if (refresh != null) {
        await credentialStore.write(
          HostCredentialKeys.gatewayRefresh(duplicate.hostId),
          refresh,
        );
      }
      return await getHost(duplicate.hostId) ?? duplicate;
    }
    throw DuplicateHostException(
      L10n.current.hostDuplicateAlreadyAdded(duplicate.name),
      duplicate,
    );
  }

  static Set<String> _addressKeys(Iterable<String?> urls) {
    final keys = <String>{};
    for (final url in urls) {
      final trimmed = url?.trim();
      if (trimmed == null || trimmed.isEmpty) continue;
      try {
        keys.add(normalizeBaseUrl(trimmed).toLowerCase());
      } catch (_) {}
      final gw = tryNormalizeGatewayAddressInput(trimmed);
      if (gw != null && gw.isNotEmpty) keys.add(gw.toLowerCase());
    }
    return keys;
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

  /// 从可达探测结果里取默认设备名：真实主机名优先，再域名标签与实例花名。
  static String? _suggestedDeviceName(
    HostProbeResult? lanProbe,
    HostProbeResult? publicProbe, {
    String? lanUrl,
    String? publicUrl,
  }) {
    final pairs = <(HostProbeResult?, String?)>[
      (lanProbe, lanUrl),
      (publicProbe, publicUrl),
    ];
    for (final (probe, url) in pairs) {
      if (probe == null || !probe.reachable) continue;
      final name = suggestedDeviceNameFromProbe(probe, baseUrl: url);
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
