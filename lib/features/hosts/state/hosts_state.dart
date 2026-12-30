import 'package:flutter/foundation.dart';

import '../domain/host_address_selector.dart';
import '../domain/host_models.dart';

/// 单台主机的运行时探测状态（易失，不落库）。
@immutable
class HostRuntimeState {
  const HostRuntimeState({
    this.probing = false,
    this.online,
    this.latencyMs,
    this.errorMessage,
    this.mismatch = false,
    this.addressKind,
    this.gatewayInstanceId,
  });

  final bool probing;

  /// `null` 表示尚未探测；`true` 在线；`false` 离线。
  final bool? online;
  final int? latencyMs;
  final String? errorMessage;
  final bool mismatch;
  final HostAddressKind? addressKind;
  final String? gatewayInstanceId;

  HostRuntimeState copyWith({
    bool? probing,
    bool? online,
    int? latencyMs,
    String? errorMessage,
    bool? mismatch,
    HostAddressKind? addressKind,
    String? gatewayInstanceId,
    bool clearOnline = false,
    bool clearError = false,
  }) {
    return HostRuntimeState(
      probing: probing ?? this.probing,
      online: clearOnline ? null : (online ?? this.online),
      latencyMs: latencyMs ?? this.latencyMs,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      mismatch: mismatch ?? this.mismatch,
      addressKind: addressKind ?? this.addressKind,
      gatewayInstanceId: gatewayInstanceId ?? this.gatewayInstanceId,
    );
  }
}

/// 主机列表页状态。
@immutable
class HostsState {
  const HostsState({
    this.hosts = const <AppHostProfile>[],
    this.activeHostId,
    this.runtime = const <String, HostRuntimeState>{},
    this.loading = false,
    this.errorMessage,
  });

  final List<AppHostProfile> hosts;

  /// 已废弃：不再存在全局「当前电脑」；恒为 null，保留字段仅为兼容旧调用。
  @Deprecated('不再有全局当前电脑')
  final String? activeHostId;
  final Map<String, HostRuntimeState> runtime;
  final bool loading;
  final String? errorMessage;

  HostRuntimeState runtimeFor(String hostId) {
    return runtime[hostId] ?? const HostRuntimeState();
  }

  HostsState copyWith({
    List<AppHostProfile>? hosts,
    String? activeHostId,
    bool clearActiveHostId = false,
    Map<String, HostRuntimeState>? runtime,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HostsState(
      hosts: hosts ?? this.hosts,
      activeHostId: clearActiveHostId
          ? null
          : (activeHostId ?? this.activeHostId),
      runtime: runtime ?? this.runtime,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
