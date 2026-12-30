import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';

import 'host_test_support.dart';

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
    container = ProviderContainer(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('load populates hosts without any global active host', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '家里电脑',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 100,
    );
    await repo.upsertHost(
      hostId: 'h2',
      name: '公司工作站',
      mode: HostModes.direct,
      lanBaseUrl: 'http://192.168.1.20:58627',
      nowMs: 200,
    );
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    final state = container.read(hostsNotifierProvider);
    expect(state.hosts.map((h) => h.hostId).toList(), ['h1', 'h2']);
    expect(state.activeHostId, isNull);
    expect(state.loading, isFalse);
    expect(state.errorMessage, isNull);
  });

  test('refreshAll probes every host and stores online runtime', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '家里电脑',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 100,
    );
    probe.onProbe = (url, token, timeout) async => const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-1',
      latencyMs: 21,
    );
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.refreshAll();
    final runtime = container.read(hostsNotifierProvider).runtimeFor('h1');
    expect(runtime.probing, isFalse);
    expect(runtime.online, isTrue);
    expect(runtime.latencyMs, 21);
    expect(runtime.gatewayInstanceId, 'gw-1');
    expect(probe.callCount, 1);
  });

  test('probeHost marks offline when probe reports unreachable', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '家里电脑',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 100,
    );
    probe.onProbe = (url, token, timeout) async =>
        HostProbeResult.unreachable('连接超时');
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    await notifier.probeHost('h1');
    final runtime = container.read(hostsNotifierProvider).runtimeFor('h1');
    expect(runtime.online, isFalse);
    expect(runtime.errorMessage, contains('连接超时'));
  });

  test('probeHost updates runtime with mismatch flag', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '双地址',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      publicBaseUrl: 'https://home.example.com',
      nowMs: 100,
    );
    probe.onProbe = (url, token, timeout) async => HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: url.contains('192.168') ? 'gw-a' : 'gw-b',
      latencyMs: 10,
    );
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    await notifier.probeHost('h1');
    final runtime = container.read(hostsNotifierProvider).runtimeFor('h1');
    expect(runtime.online, isFalse);
    expect(runtime.mismatch, isTrue);
    expect(runtime.errorMessage, contains('不同的网关实例'));
  });

  test('saveHost persists and refreshes state', () async {
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    final saved = await notifier.saveHost(
      name: '新主机',
      mode: HostMode.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
    );
    final state = container.read(hostsNotifierProvider);
    expect(state.hosts.single.hostId, saved.hostId);
    expect(state.activeHostId, isNull);
  });

  test('deleteHost removes host and keeps activeHostId null', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '家里电脑',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 100,
    );
    await repo.upsertHost(
      hostId: 'h2',
      name: '公司工作站',
      mode: HostModes.direct,
      lanBaseUrl: 'http://192.168.1.20:58627',
      nowMs: 200,
    );
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    await notifier.deleteHost('h1');
    final state = container.read(hostsNotifierProvider);
    expect(state.hosts.map((h) => h.hostId).toList(), ['h2']);
    expect(state.activeHostId, isNull);
    expect(repo.deleteCalls.single.purgeDrafts, isFalse);
  });

  test('setActiveHost is a deprecated no-op and never changes state', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: 'A',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://a:18800',
      nowMs: 100,
    );
    await repo.upsertHost(
      hostId: 'h2',
      name: 'B',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://b:18800',
      nowMs: 200,
    );
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    // ignore: deprecated_member_use_from_same_package
    notifier.setActiveHost('h2');
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
    // ignore: deprecated_member_use_from_same_package
    notifier.setActiveHost('missing');
    expect(container.read(hostsNotifierProvider).activeHostId, isNull);
  });

  test('probe completing after container dispose does not throw', () async {
    await repo.upsertHost(
      hostId: 'h1',
      name: '慢主机',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 100,
    );
    final completer = Completer<HostProbeResult>();
    probe.onProbe = (url, token, timeout) => completer.future;
    final notifier = container.read(hostsNotifierProvider.notifier);
    await notifier.load();
    final probing = notifier.probeHost('h1');
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(hostsNotifierProvider).runtimeFor('h1').probing,
      isTrue,
    );
    container.dispose();
    completer.complete(const HostProbeResult(reachable: true, latencyMs: 5));
    await expectLater(probing, completes);
    // tearDown 再次 dispose 是幂等的；避免重复 dispose 在这里重建容器。
    container = ProviderContainer();
  });
}
