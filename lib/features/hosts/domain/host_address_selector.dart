import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';
import 'host_models.dart';

/// 当前选中的线路类型。
enum HostAddressKind { lan, public }

/// 双地址择优选出的结果。
@immutable
class HostAddressSelection {
  const HostAddressSelection({
    this.url,
    this.kind,
    this.latencyMs,
    this.mismatch = false,
    this.errorMessage,
    this.switched = false,
  });

  const HostAddressSelection.mismatch(String message)
    : url = null,
      kind = null,
      latencyMs = null,
      mismatch = true,
      errorMessage = message,
      switched = false;

  final String? url;
  final HostAddressKind? kind;
  final int? latencyMs;

  /// 两个地址的 `gateway_instance_id` 不一致，禁止切换/保存。
  final bool mismatch;
  final String? errorMessage;

  /// 本次是否从旧地址切换到了新地址。
  final bool switched;

  bool get hasAddress => url != null;

  @override
  String toString() =>
      'HostAddressSelection(url: $url, kind: $kind, mismatch: $mismatch, '
      'switched: $switched, errorMessage: $errorMessage)';
}

/// 双地址指向不同网关实例时抛出（绝不允许把两台机器混进同一 host_id）。
class DualAddressMismatchException implements Exception {
  DualAddressMismatchException([String? message])
    : message = message ?? L10n.current.hostDualAddressMismatch;

  final String message;

  @override
  String toString() => 'DualAddressMismatchException($message)';
}

/// 校验两个探测结果是否指向同一网关实例。
///
/// 仅当两边都可达且都返回了非空 `gatewayInstanceId` 时才比较；不相等则抛
/// [DualAddressMismatchException]。
void validateDualAddresses({
  required HostProbeResult? lanProbe,
  required HostProbeResult? publicProbe,
}) {
  if (lanProbe == null || publicProbe == null) return;
  if (!lanProbe.reachable || !publicProbe.reachable) return;
  final lanId = lanProbe.instanceIdNonEmpty;
  final publicId = publicProbe.instanceIdNonEmpty;
  if (lanId == null || publicId == null) return;
  if (lanId != publicId) {
    throw DualAddressMismatchException();
  }
}

/// LAN / 公网双地址择优与防震荡纯逻辑类（时钟 `nowMs` 由调用方注入）。
///
/// 规则：
/// 1. 两个探测结果的 `gatewayInstanceId` 都非空且不同 → 返回 mismatch，
///    绝不选中任何地址；
/// 2. 只有一边可达 → 选可达的一边；都不可达 → 返回无地址（保持离线）；
/// 3. 两边都可达 → 按延迟择优，LAN 享有 [lanPreferenceBonus] 优先加成；
/// 4. 当前地址仍可达且距上次切换不足 [minDwellDuration] 时保持当前地址，
///    不因另一线路 RTT 略优而频繁抖动；
/// 5. 当前地址不可达时立即切换，不等驻留时间。
class HostAddressSelector {
  const HostAddressSelector({
    this.minDwellDuration = const Duration(seconds: 30),
    this.lanPreferenceBonus = const Duration(milliseconds: 30),
  });

  /// 默认最小驻留时间 30s。
  final Duration minDwellDuration;

  /// LAN 相对公网的延迟容差加成（LAN 略慢也优先保留局域网）。
  final Duration lanPreferenceBonus;

  HostAddressSelection selectBestAddress({
    String? lanUrl,
    String? publicUrl,
    required String? currentUrl,
    required HostProbeResult? lanProbe,
    required HostProbeResult? publicProbe,
    required int nowMs,
    int? lastSwitchAtMs,
  }) {
    try {
      validateDualAddresses(lanProbe: lanProbe, publicProbe: publicProbe);
    } on DualAddressMismatchException catch (error) {
      return HostAddressSelection.mismatch(error.message);
    }

    final lan = _cleanUrl(lanUrl);
    final pub = _cleanUrl(publicUrl);
    final lanReachable = lan != null && (lanProbe?.reachable ?? false);
    final pubReachable = pub != null && (publicProbe?.reachable ?? false);

    if (!lanReachable && !pubReachable) {
      return HostAddressSelection(
        errorMessage: L10n.current.hostAllAddressesUnreachable,
        switched: currentUrl != null,
      );
    }

    final desired = _pickDesired(
      lan: lan,
      pub: pub,
      lanReachable: lanReachable,
      pubReachable: pubReachable,
      lanProbe: lanProbe,
      publicProbe: publicProbe,
    );

    final current = _cleanUrl(currentUrl);
    final currentKind = current == null
        ? null
        : (current == lan
              ? HostAddressKind.lan
              : (current == pub ? HostAddressKind.public : null));
    final currentReachable = switch (currentKind) {
      HostAddressKind.lan => lanReachable,
      HostAddressKind.public => pubReachable,
      null => false,
    };

    if (current != null && currentReachable) {
      if (desired.kind == currentKind) {
        return HostAddressSelection(
          url: current,
          kind: currentKind,
          latencyMs: _latencyFor(currentKind!, lanProbe, publicProbe),
          switched: false,
        );
      }
      final dwellActive =
          lastSwitchAtMs != null &&
          nowMs - lastSwitchAtMs < minDwellDuration.inMilliseconds;
      if (dwellActive) {
        return HostAddressSelection(
          url: current,
          kind: currentKind,
          latencyMs: _latencyFor(currentKind!, lanProbe, publicProbe),
          switched: false,
        );
      }
      return HostAddressSelection(
        url: desired.url,
        kind: desired.kind,
        latencyMs: desired.latencyMs,
        switched: true,
      );
    }

    return HostAddressSelection(
      url: desired.url,
      kind: desired.kind,
      latencyMs: desired.latencyMs,
      switched: current != null && current != desired.url,
    );
  }

  _DesiredAddress _pickDesired({
    required String? lan,
    required String? pub,
    required bool lanReachable,
    required bool pubReachable,
    required HostProbeResult? lanProbe,
    required HostProbeResult? publicProbe,
  }) {
    if (lanReachable && !pubReachable) {
      return _DesiredAddress(
        url: lan,
        kind: HostAddressKind.lan,
        latencyMs: lanProbe?.latencyMs,
      );
    }
    if (pubReachable && !lanReachable) {
      return _DesiredAddress(
        url: pub,
        kind: HostAddressKind.public,
        latencyMs: publicProbe?.latencyMs,
      );
    }
    final lanLatency = lanProbe?.latencyMs ?? 0;
    final pubLatency = publicProbe?.latencyMs ?? 0;
    final lanPreferred =
        lanLatency <= pubLatency + lanPreferenceBonus.inMilliseconds;
    if (lanPreferred) {
      return _DesiredAddress(
        url: lan,
        kind: HostAddressKind.lan,
        latencyMs: lanLatency,
      );
    }
    return _DesiredAddress(
      url: pub,
      kind: HostAddressKind.public,
      latencyMs: pubLatency,
    );
  }

  int? _latencyFor(
    HostAddressKind kind,
    HostProbeResult? lanProbe,
    HostProbeResult? publicProbe,
  ) {
    return kind == HostAddressKind.lan
        ? lanProbe?.latencyMs
        : publicProbe?.latencyMs;
  }

  static String? _cleanUrl(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _DesiredAddress {
  const _DesiredAddress({
    required this.url,
    required this.kind,
    required this.latencyMs,
  });

  final String? url;
  final HostAddressKind kind;
  final int? latencyMs;
}
