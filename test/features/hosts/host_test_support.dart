import 'dart:async';

import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/host_probe_client.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';

typedef ProbeHandler = Future<HostProbeResult> Function(
  String baseUrl,
  String? bearerToken,
  Duration timeout,
);

class FakeHostProbeClient implements HostProbeClient {
  FakeHostProbeClient({this.onProbe});

  ProbeHandler? onProbe;
  final List<String> probedUrls = <String>[];
  final List<String?> probedTokens = <String?>[];
  int callCount = 0;

  @override
  Future<HostProbeResult> probe(
    String baseUrl, {
    String? bearerToken,
    Duration timeout = const Duration(seconds: 4),
  }) {
    callCount++;
    probedUrls.add(baseUrl);
    probedTokens.add(bearerToken);
    final handler = onProbe;
    if (handler == null) {
      return Future.value(
        const HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: 'gw-default',
          latencyMs: 12,
        ),
      );
    }
    return handler(baseUrl, bearerToken, timeout);
  }
}

class RecordingHostProfileRepository extends HostProfileRepository {
  RecordingHostProfileRepository(super.db);

  final List<({String hostId, bool purgeDrafts})> deleteCalls =
      <({String hostId, bool purgeDrafts})>[];
  int upsertCalls = 0;

  @override
  Future<void> upsertHost({
    required String hostId,
    required String name,
    required String mode,
    required int nowMs,
    String? lanBaseUrl,
    String? publicBaseUrl,
    String? activeBaseUrl,
    String? gatewayInstanceId,
    String? serverId,
    bool pinned = false,
    bool enabled = true,
  }) async {
    upsertCalls++;
    await super.upsertHost(
      hostId: hostId,
      name: name,
      mode: mode,
      nowMs: nowMs,
      lanBaseUrl: lanBaseUrl,
      publicBaseUrl: publicBaseUrl,
      activeBaseUrl: activeBaseUrl,
      gatewayInstanceId: gatewayInstanceId,
      serverId: serverId,
      pinned: pinned,
      enabled: enabled,
    );
  }

  @override
  Future<bool> deleteHostProfile(String hostId, {bool purgeDrafts = false}) {
    deleteCalls.add((hostId: hostId, purgeDrafts: purgeDrafts));
    return super.deleteHostProfile(hostId, purgeDrafts: purgeDrafts);
  }
}
