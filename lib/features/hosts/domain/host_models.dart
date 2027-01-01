import 'package:flutter/foundation.dart';

import '../../../core/db/database.dart';

/// 主机接入模式（wire 值：`gateway` / `direct`，与 drift `host_profiles.mode` 一致）。
enum HostMode {
  gateway('gateway'),
  direct('direct');

  const HostMode(this.wireValue);

  final String wireValue;

  static HostMode fromWire(String? value) {
    return value == HostModes.direct ? HostMode.direct : HostMode.gateway;
  }
}

/// 客户端侧不可变主机档案（由 drift `HostProfileRow` 转换而来）。
@immutable
class AppHostProfile {
  const AppHostProfile({
    required this.hostId,
    required this.name,
    required this.mode,
    this.lanBaseUrl,
    this.publicBaseUrl,
    this.activeBaseUrl,
    this.gatewayInstanceId,
    this.serverId,
    this.enabled = true,
    this.pinned = false,
    this.lastConnectedAtMs,
    required this.createdAtMs,
  });

  /// 从 drift 行转换；空字符串 URL 视为 null（用于编辑清空字段）。
  factory AppHostProfile.fromRow(HostProfileRow row, {int? lastConnectedAtMs}) {
    return AppHostProfile(
      hostId: row.hostId,
      name: row.name,
      mode: HostMode.fromWire(row.mode),
      lanBaseUrl: _emptyToNull(row.lanBaseUrl),
      publicBaseUrl: _emptyToNull(row.publicBaseUrl),
      activeBaseUrl: _emptyToNull(row.activeBaseUrl),
      gatewayInstanceId: _emptyToNull(row.gatewayInstanceId),
      serverId: _emptyToNull(row.serverId),
      enabled: row.enabled,
      pinned: row.pinned,
      lastConnectedAtMs: lastConnectedAtMs,
      createdAtMs: row.createdAtMs,
    );
  }

  /// 客户端生成的持久 ULID，改地址 / 改名永不变化。
  final String hostId;
  final String name;
  final HostMode mode;
  final String? lanBaseUrl;
  final String? publicBaseUrl;
  final String? activeBaseUrl;
  final String? gatewayInstanceId;
  final String? serverId;
  final bool enabled;
  final bool pinned;
  final int? lastConnectedAtMs;
  final int createdAtMs;

  /// 当前首选地址（无 active 时回退局域网，再回退公网）。
  String? get preferredBaseUrl {
    final active = _emptyToNull(activeBaseUrl);
    if (active != null) return active;
    final lan = _emptyToNull(lanBaseUrl);
    if (lan != null) return lan;
    return _emptyToNull(publicBaseUrl);
  }

  bool get hasDualAddresses =>
      _emptyToNull(lanBaseUrl) != null && _emptyToNull(publicBaseUrl) != null;

  /// 短指纹（展示用，取 gatewayInstanceId 前 8 位）。
  String? get instanceFingerprint {
    final id = _emptyToNull(gatewayInstanceId);
    if (id == null) return null;
    return id.length <= 8 ? id : id.substring(0, 8);
  }

  AppHostProfile copyWith({
    String? name,
    HostMode? mode,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? activeBaseUrl,
    String? gatewayInstanceId,
    String? serverId,
    bool? enabled,
    bool? pinned,
    int? lastConnectedAtMs,
    int? createdAtMs,
  }) {
    return AppHostProfile(
      hostId: hostId,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      lanBaseUrl: lanBaseUrl ?? this.lanBaseUrl,
      publicBaseUrl: publicBaseUrl ?? this.publicBaseUrl,
      activeBaseUrl: activeBaseUrl ?? this.activeBaseUrl,
      gatewayInstanceId: gatewayInstanceId ?? this.gatewayInstanceId,
      serverId: serverId ?? this.serverId,
      enabled: enabled ?? this.enabled,
      pinned: pinned ?? this.pinned,
      lastConnectedAtMs: lastConnectedAtMs ?? this.lastConnectedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppHostProfile &&
        other.hostId == hostId &&
        other.name == name &&
        other.mode == mode &&
        other.lanBaseUrl == lanBaseUrl &&
        other.publicBaseUrl == publicBaseUrl &&
        other.activeBaseUrl == activeBaseUrl &&
        other.gatewayInstanceId == gatewayInstanceId &&
        other.serverId == serverId &&
        other.enabled == enabled &&
        other.pinned == pinned &&
        other.lastConnectedAtMs == lastConnectedAtMs &&
        other.createdAtMs == createdAtMs;
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    name,
    mode,
    lanBaseUrl,
    publicBaseUrl,
    activeBaseUrl,
    gatewayInstanceId,
    serverId,
    enabled,
    pinned,
    lastConnectedAtMs,
    createdAtMs,
  );

  @override
  String toString() =>
      'AppHostProfile(hostId: $hostId, name: $name, mode: ${mode.wireValue})';
}

/// 单地址探测结果。
@immutable
class HostProbeResult {
  const HostProbeResult({
    required this.reachable,
    this.isGateway = false,
    this.gatewayInstanceId,
    this.instanceName,
    this.hostname,
    this.serverId,
    this.version,
    this.latencyMs = 0,
    this.errorMessage,
    this.capabilities = const <String, dynamic>{},
  });

  factory HostProbeResult.unreachable(String message, {int latencyMs = 0}) {
    return HostProbeResult(
      reachable: false,
      latencyMs: latencyMs,
      errorMessage: message,
    );
  }

  final bool reachable;
  final bool isGateway;
  final String? gatewayInstanceId;

  /// 电脑端自报的可读实例名（如「松风书房·A3F9」），旧版电脑端可能不返回。
  final String? instanceName;

  /// 电脑自身的系统主机名（新版 Gateway 在 /gateway/info 或 /meta 返回）。
  final String? hostname;
  final String? serverId;
  final String? version;
  final int latencyMs;
  final String? errorMessage;
  final Map<String, dynamic> capabilities;

  String? get instanceIdNonEmpty {
    final id = gatewayInstanceId;
    if (id == null || id.isEmpty) return null;
    return id;
  }

  @override
  String toString() =>
      'HostProbeResult(reachable: $reachable, isGateway: $isGateway, '
      'gatewayInstanceId: $gatewayInstanceId, latencyMs: $latencyMs, '
      'errorMessage: $errorMessage)';
}

String? _emptyToNull(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
