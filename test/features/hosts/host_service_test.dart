import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/host_service.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_address_selector.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';

import 'host_test_support.dart';

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late DraftRepository drafts;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;
  late HostService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    drafts = DraftRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
    service = HostService(
      repository: repo,
      credentialStore: credentials,
      probeClient: probe,
      nowMs: () => 123456,
      idGenerator: () => 'HOST_ULID_0000000000000001',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedDraft(String hostId) {
    return drafts.saveDraftSnapshot(
      hostId: hostId,
      ownerUserKey: 'u_alice',
      scopeKey: 's:sess-1:a:main',
      roomKey: 'personal:u_alice:s:sess-1:a:main',
      plainTextPreview: '未发送草稿',
      snapshotBlob: Uint8List.fromList([1, 2, 3]),
      nowMs: 1000,
    );
  }

  group('HostService.saveHost', () {
    test(
      'creates new host with persistent ULID and normalized address',
      () async {
        final saved = await service.saveHost(
          name: '',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800/api/v1/',
        );
        expect(saved.hostId, 'HOST_ULID_0000000000000001');
        expect(saved.lanBaseUrl, 'http://192.168.31.47:18800');
        expect(saved.activeBaseUrl, 'http://192.168.31.47:18800');
        expect(saved.name, '192.168.31.47:18800');
        expect(saved.mode, HostMode.gateway);
        expect(saved.gatewayInstanceId, 'gw-default');
        expect(saved.createdAtMs, 123456);
        final rows = await repo.listHosts();
        expect(rows.length, 1);
      },
    );

    test('edit preserves hostId and direct credential association', () async {
      final created = await service.saveHost(
        name: '家里电脑',
        mode: HostMode.direct,
        lanBaseUrl: 'http://192.168.1.20:58627',
        bearerToken: 'secret-token-1',
      );
      expect(
        await credentials.read(HostCredentialKeys.hostToken(created.hostId)),
        'secret-token-1',
      );

      final edited = await service.saveHost(
        hostId: created.hostId,
        name: '家里电脑-改名',
        mode: HostMode.direct,
        lanBaseUrl: 'http://192.168.1.30:58627',
      );
      expect(edited.hostId, created.hostId);
      expect(edited.name, '家里电脑-改名');
      expect(edited.lanBaseUrl, 'http://192.168.1.30:58627');
      expect(await repo.listHosts(), hasLength(1));
      expect(await service.readDirectToken(created.hostId), 'secret-token-1');
    });

    test(
      'direct token only stored in secure store, never in host row',
      () async {
        final saved = await service.saveHost(
          name: '直连',
          mode: HostMode.direct,
          lanBaseUrl: 'http://192.168.1.20:58627',
          bearerToken: 'tok-SUPER-SECRET',
        );
        expect(
          await credentials.read(HostCredentialKeys.hostToken(saved.hostId)),
          'tok-SUPER-SECRET',
        );
        final row = await repo.getHost(saved.hostId);
        final serialized = row.toString();
        expect(serialized.contains('tok-SUPER-SECRET'), isFalse);
        expect(row!.lanBaseUrl, 'http://192.168.1.20:58627');
      },
    );

    test('rejects save with no address', () async {
      await expectLater(
        service.saveHost(name: '空', mode: HostMode.gateway),
        throwsFormatException,
      );
      expect(await repo.listHosts(), isEmpty);
    });

    test('dual address with same gatewayInstanceId saves both urls', () async {
      probe.onProbe = (url, token, timeout) async => HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-abc',
        latencyMs: url.contains('192.168') ? 10 : 40,
      );
      final saved = await service.saveHost(
        name: '双地址',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
        publicBaseUrl: 'https://home.example.com',
      );
      expect(saved.lanBaseUrl, 'http://192.168.31.47:18800');
      expect(saved.publicBaseUrl, 'https://home.example.com');
      expect(saved.gatewayInstanceId, 'gw-abc');
      expect(probe.callCount, 2);
    });

    test(
      'dual address with mismatched instanceId is rejected and not saved',
      () async {
        probe.onProbe = (url, token, timeout) async => HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: url.contains('192.168') ? 'gw-home' : 'gw-office',
          latencyMs: 15,
        );
        await expectLater(
          service.saveHost(
            name: '串台',
            mode: HostMode.gateway,
            lanBaseUrl: 'http://192.168.31.47:18800',
            publicBaseUrl: 'https://office.example.com',
          ),
          throwsA(
            isA<DualAddressMismatchException>().having(
              (e) => e.message,
              'message',
              contains('两个地址指向不同的网关实例'),
            ),
          ),
        );
        expect(await repo.listHosts(), isEmpty);
        expect(repo.upsertCalls, 0);
      },
    );

    test('gateway refresh token stored under gateway_refresh key', () async {
      final saved = await service.saveHost(
        name: '网关',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
        gatewayRefreshToken: 'refresh-123',
      );
      expect(
        await credentials.read(HostCredentialKeys.gatewayRefresh(saved.hostId)),
        'refresh-123',
      );
    });
  });

  group('HostService.saveHost instanceName 默认命名', () {
    test('blank name adopts instanceName from probe', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-abc',
        instanceName: '松风书房·A3F9',
        latencyMs: 12,
      );
      final saved = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
      );
      expect(saved.name, '松风书房·A3F9');
      expect(saved.gatewayInstanceId, 'gw-abc');
    });

    test('generic default name is replaced by instanceName', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-abc',
        instanceName: '松风书房·A3F9',
        latencyMs: 12,
      );
      for (final generic in const ['我的电脑', '未命名电脑', '未命名设备']) {
        final saved = await service.saveHost(
          name: generic,
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        expect(saved.name, '松风书房·A3F9', reason: generic);
      }
    });

    test('custom name is never overwritten by instanceName', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-abc',
        instanceName: '松风书房·A3F9',
        latencyMs: 12,
      );
      final saved = await service.saveHost(
        name: '我的工作电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
      );
      expect(saved.name, '我的工作电脑');
    });

    test('prefers lan instanceName over public', () async {
      probe.onProbe = (url, token, timeout) async => HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-abc',
        instanceName: url.contains('192.168') ? '松风书房·A3F9' : '公网实例',
        latencyMs: 12,
      );
      final saved = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
        publicBaseUrl: 'https://home.example.com',
      );
      expect(saved.name, '松风书房·A3F9');
    });

    test('falls back to original inference without instanceName', () async {
      final saved = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
      );
      expect(saved.name, '192.168.31.47:18800');
      final generic = await service.saveHost(
        name: '我的电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.48:18800',
      );
      expect(generic.name, '我的电脑');
    });

    test(
      'edit keeps custom name and empty falls back to instanceName',
      () async {
        final created = await service.saveHost(
          name: '旧名字',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        final kept = await service.saveHost(
          hostId: created.hostId,
          name: '新名字',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        expect(kept.name, '新名字');

        probe.onProbe = (url, token, timeout) async => const HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: 'gw-abc',
          instanceName: '松风书房·A3F9',
          latencyMs: 12,
        );
        final renamed = await service.saveHost(
          hostId: created.hostId,
          name: '',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        expect(renamed.name, '松风书房·A3F9');

        probe.onProbe = (url, token, timeout) async => const HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: 'gw-abc',
          latencyMs: 12,
        );
        final fallbackExisting = await service.saveHost(
          hostId: created.hostId,
          name: '',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        expect(fallbackExisting.name, '松风书房·A3F9');
      },
    );
  });

  group('HostService.deleteHost', () {
    test('default keeps local drafts and passes purgeDrafts=false', () async {
      final saved = await service.saveHost(
        name: '家里电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
      );
      await seedDraft(saved.hostId);
      await credentials.write(
        HostCredentialKeys.hostToken(saved.hostId),
        'tok',
      );

      final deleted = await service.deleteHost(saved.hostId);
      expect(deleted, isTrue);
      expect(repo.deleteCalls.single.purgeDrafts, isFalse);
      expect(await service.getHost(saved.hostId), isNull);
      // 草稿仍保留。
      final draft = await drafts.getDraftState(
        hostId: saved.hostId,
        ownerUserKey: 'u_alice',
        scopeKey: 's:sess-1:a:main',
      );
      expect(draft, isNotNull);
      expect(draft!.plainTextPreview, '未发送草稿');
      expect(
        await credentials.read(HostCredentialKeys.hostToken(saved.hostId)),
        isNull,
      );
    });

    test('purgeDrafts=true removes local drafts of that host', () async {
      final saved = await service.saveHost(
        name: '家里电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
      );
      await seedDraft(saved.hostId);
      await service.deleteHost(saved.hostId, purgeDrafts: true);
      expect(repo.deleteCalls.single.purgeDrafts, isTrue);
      final draft = await drafts.getDraftState(
        hostId: saved.hostId,
        ownerUserKey: 'u_alice',
        scopeKey: 's:sess-1:a:main',
      );
      expect(draft, isNull);
    });
  });

  group('HostService.testConnection / checkHost', () {
    test(
      'testConnection returns latency message on reachable address',
      () async {
        probe.onProbe = (url, token, timeout) async => const HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: 'gw-x',
          latencyMs: 18,
          serverId: 'srv-1',
          version: '2.11.0',
        );
        final result = await service.testConnection(
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        expect(result.ok, isTrue);
        expect(result.mismatch, isFalse);
        expect(result.message, contains('连接成功'));
        expect(result.message, contains('18ms'));
        expect(result.preferredUrl, 'http://192.168.31.47:18800');
        expect(result.latencyMs, 18);
      },
    );

    test('testConnection reports specific error when unreachable', () async {
      probe.onProbe = (url, token, timeout) async =>
          HostProbeResult.unreachable('无法连接该地址，请检查网络与地址');
      final result = await service.testConnection(
        mode: HostMode.direct,
        lanBaseUrl: 'http://192.168.1.20:58627',
        bearerToken: 'tok',
      );
      expect(result.ok, isFalse);
      expect(result.message, contains('无法连接'));
      expect(probe.probedTokens.single, 'tok');
    });

    test('testConnection marks mismatch when dual addresses differ', () async {
      probe.onProbe = (url, token, timeout) async => HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: url.contains('192.168') ? 'gw-a' : 'gw-b',
        latencyMs: 10,
      );
      final result = await service.testConnection(
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47:18800',
        publicBaseUrl: 'https://home.example.com',
      );
      expect(result.mismatch, isTrue);
      expect(result.ok, isFalse);
      expect(result.message, contains('不同的网关实例'));
    });

    test('testConnection validates empty addresses', () async {
      await expectLater(
        service.testConnection(mode: HostMode.gateway),
        throwsFormatException,
      );
    });

    test(
      'checkHost probes direct host with stored token and reports latency',
      () async {
        final saved = await service.saveHost(
          name: '直连',
          mode: HostMode.direct,
          lanBaseUrl: 'http://192.168.1.20:58627',
          bearerToken: 'direct-tok',
        );
        probe.onProbe = (url, token, timeout) async {
          expect(token, 'direct-tok');
          return const HostProbeResult(
            reachable: true,
            isGateway: false,
            gatewayInstanceId: null,
            serverId: 'srv-direct',
            latencyMs: 33,
          );
        };
        probe.probedTokens.clear();
        probe.probedUrls.clear();
        final snapshot = await service.checkHost(saved);
        expect(snapshot.online, isTrue);
        expect(snapshot.latencyMs, 33);
        expect(snapshot.addressKind, HostAddressKind.lan);
        expect(probe.probedTokens.single, 'direct-tok');
      },
    );

    test(
      'checkHost returns offline snapshot when all addresses fail',
      () async {
        final saved = await service.saveHost(
          name: '网关',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
        );
        probe.onProbe = (url, token, timeout) async =>
            HostProbeResult.unreachable('连接超时');
        final snapshot = await service.checkHost(saved);
        expect(snapshot.online, isFalse);
        expect(snapshot.errorMessage, contains('连接超时'));
      },
    );

    test(
      'checkHost surfaces mismatch flag without selecting address',
      () async {
        probe.onProbe = (url, token, timeout) async => HostProbeResult(
          reachable: true,
          isGateway: true,
          gatewayInstanceId: url.contains('192.168') ? 'gw-1' : 'gw-2',
          latencyMs: 20,
        );
        final saved = await service.saveHost(
          name: '双地址',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://192.168.31.47:18800',
          publicBaseUrl: 'https://home.example.com',
          validateAddresses: false,
        );
        final snapshot = await service.checkHost(saved);
        expect(snapshot.online, isFalse);
        expect(snapshot.mismatch, isTrue);
        expect(snapshot.errorMessage, contains('不同的网关实例'));
      },
    );
  });

  group('重复电脑查重（地址与实例标识）', () {
    setUp(() {
      var seq = 0;
      service = HostService(
        repository: repo,
        credentialStore: credentials,
        probeClient: probe,
        nowMs: () => 123456,
        idGenerator: () => 'HOST_DUP_${++seq}',
      );
    });

    test('相同地址不同写法（裸 IP、尾斜杠、/api/v1）视为重复，拒绝并保留原主机', () async {
      final first = await service.saveHost(
        name: '办公室电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.31.47',
        validateAddresses: false,
      );
      for (final input in <String>[
        'http://192.168.31.47',
        'http://192.168.31.47:18800/',
        'http://192.168.31.47:18800/api/v1',
      ]) {
        await expectLater(
          service.saveHost(
            name: '重复电脑',
            mode: HostMode.gateway,
            lanBaseUrl: input,
            validateAddresses: false,
          ),
          throwsA(
            isA<DuplicateHostException>().having(
              (e) => e.existingHost.hostId,
              'existingHost.hostId',
              first.hostId,
            ),
          ),
        );
      }
      expect((await service.listHosts()).length, 1);
    });

    test('不同地址但 gatewayInstanceId 相同视为同一台电脑并拦截', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-machine-A',
      );
      final first = await service.saveHost(
        name: '家里电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.10:18800',
      );
      probe.onProbe = null;
      await expectLater(
        service.saveHost(
          name: '另一入口地址',
          mode: HostMode.gateway,
          lanBaseUrl: 'http://100.64.1.20:18800',
          validateAddresses: false,
          serverId: null,
          gatewayInstanceId: 'gw-machine-A',
        ),
        throwsA(
          isA<DuplicateHostException>().having(
            (e) => e.existingHost.hostId,
            'existing',
            first.hostId,
          ),
        ),
      );
      expect((await service.listHosts()).length, 1);
    });

    test('编辑自身不报重复；把编辑目标改成另一台电脑地址则拦截', () async {
      final a = await service.saveHost(
        name: '电脑A',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.11:18800',
        validateAddresses: false,
      );
      final b = await service.saveHost(
        name: '电脑B',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.12:18800',
        validateAddresses: false,
      );
      final editedSelf = await service.saveHost(
        hostId: a.hostId,
        name: '电脑A改名',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.11:18800',
        validateAddresses: false,
      );
      expect(editedSelf.name, '电脑A改名');

      await expectLater(
        service.saveHost(
          hostId: a.hostId,
          name: '电脑A撞车B',
          mode: HostMode.gateway,
          lanBaseUrl: b.lanBaseUrl,
          validateAddresses: false,
        ),
        throwsA(
          isA<DuplicateHostException>().having(
            (e) => e.existingHost.hostId,
            'existing',
            b.hostId,
          ),
        ),
      );
      expect((await service.listHosts()).length, 2);
    });

    test('reuse 模式复用已有 hostId 并把新直连凭据写到已有主机名下', () async {
      final first = await service.saveHost(
        name: '直连电脑',
        mode: HostMode.direct,
        lanBaseUrl: 'http://192.168.1.50:58627',
        bearerToken: 'old-token',
        validateAddresses: false,
      );
      final reused = await service.saveHost(
        mode: HostMode.direct,
        name: '重复直连',
        lanBaseUrl: 'http://192.168.1.50:58627/',
        bearerToken: 'new-token',
        validateAddresses: false,
        onDuplicate: DuplicateHostBehavior.reuse,
      );
      expect(reused.hostId, first.hostId);
      expect((await service.listHosts()).length, 1);
      expect(await service.readDirectToken(first.hostId), 'new-token');
    });
  });

  group('默认设备名使用真实主机名（向后兼容旧 Gateway）', () {
    setUp(() {
      var seq = 0;
      service = HostService(
        repository: repo,
        credentialStore: credentials,
        probeClient: probe,
        nowMs: () => 123456,
        idGenerator: () => 'HOST_NAME_${++seq}',
      );
    });

    test('Gateway 返回 hostname 时优先用真实主机名', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-hn-1',
        instanceName: '松风书房·A3F9',
        hostname: 'fedora-desktop-01',
      );
      final saved = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.80:18800',
      );
      expect(saved.name, 'fedora-desktop-01');
    });

    test('用户手填自定义名称不被 hostname 覆盖，通用默认名会被替换', () async {
      probe.onProbe = (url, token, timeout) async => HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-hn-${Uri.parse(url).host}',
        hostname: 'nas-host',
      );
      final custom = await service.saveHost(
        name: '我的工作电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.81:18800',
      );
      expect(custom.name, '我的工作电脑');

      final generic = await service.saveHost(
        name: '我的电脑',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.82:18800',
      );
      expect(generic.name, 'nas-host');
    });

    test('旧版无 hostname：IP 地址回退实例花名，域名地址优先域名标签', () async {
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        instanceName: '夕照工作台·363F',
      );
      final byIp = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'http://192.168.1.90:18800',
      );
      expect(byIp.name, '夕照工作台·363F');

      final byDomain = await service.saveHost(
        name: '',
        mode: HostMode.gateway,
        lanBaseUrl: 'my-desk.example.com:18800'.replaceFirst('my', 'http://my'),
      );
      expect(byDomain.name, 'my-desk');
    });
  });
}
