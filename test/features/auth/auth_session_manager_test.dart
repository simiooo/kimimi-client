import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/data/auth_session_manager.dart';

import 'auth_test_support.dart';

void main() {
  late AppDatabase db;
  late DraftRepository drafts;
  late MaintenanceRepository maintenance;
  late FakeAuthApi api;
  late InMemoryAuthCredentialStore store;
  late AuthSessionManager manager;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    drafts = DraftRepository(db);
    maintenance = MaintenanceRepository(db);
    api = FakeAuthApi();
    store = InMemoryAuthCredentialStore();
    manager = AuthSessionManager(api: api, credentialStore: store);
  });

  tearDown(() async {
    manager.dispose();
    await db.close();
  });

  Future<void> seedDraft({
    String hostId = 'h1',
    String owner = 'u_1',
    String scope = 's:sess-1:a:main',
  }) {
    return drafts.saveDraftSnapshot(
      hostId: hostId,
      ownerUserKey: owner,
      scopeKey: scope,
      roomKey: 'personal:$owner:$scope',
      plainTextPreview: '未发送草稿-$owner',
      snapshotBlob: Uint8List.fromList([1, 2, 3]),
      nowMs: 1000,
    );
  }

  Future<void> seedBCache(String hostId) {
    return db
        .into(db.cachedProjects)
        .insert(
          CachedProjectsCompanion.insert(
            hostId: hostId,
            workspaceId: 'ws-1',
            payloadJson: '{"id":"ws-1"}',
            updatedAtMs: 1000,
          ),
        );
  }

  group('login / persist', () {
    test('login writes tokens to secure store and exposes session', () async {
      final session = await manager.login(
        hostId: 'h1',
        baseUrl: 'http://192.168.31.47:18800',
        username: 'alice',
        password: 'pw',
      );
      expect(session.userId, 'u_1');
      expect(manager.isAuthenticated, isTrue);
      expect(manager.activeHostId, 'h1');
      expect(manager.activeOwnerUserKey, 'u_1');
      expect(await store.read('access_token:h1'), 'access-1');
      expect(await store.read('gateway_refresh:h1'), 'refresh-1');
      expect(await store.read('active_user_id:h1'), 'u_1');
      expect(
        await store.read('gateway_base_url:h1'),
        'http://192.168.31.47:18800',
      );
      expect(await store.read('active_host_id'), 'h1');
    });

    test(
      'login failure propagates and writes nothing to secure store',
      () async {
        api.onLogin = () async => throw unauthorizedException();
        await expectLater(
          manager.login(
            hostId: 'h1',
            baseUrl: 'http://h:18800',
            username: 'alice',
            password: 'bad',
          ),
          throwsA(anything),
        );
        expect(store.snapshot(), isEmpty);
        expect(manager.isAuthenticated, isFalse);
        expect(manager.busy, isFalse);
      },
    );

    test(
      'bootstrap and registerWithInvite persist sessions per host',
      () async {
        final boot = await manager.bootstrap(
          hostId: 'h1',
          baseUrl: 'http://h:18800',
          token: 'bt-1',
          username: 'admin',
          password: 'password1',
        );
        expect(boot.isAdmin, isTrue);
        expect(api.bootstrapCalls, 1);
        expect(await store.read('active_user_id:h1'), 'u_1');

        api.onRegister = () async =>
            sampleSession(userId: 'u_2', username: 'bob', systemRole: 'member');
        final reg = await manager.registerWithInvite(
          hostId: 'h2',
          baseUrl: 'http://h2:18800',
          inviteCode: 'INV-1',
          username: 'bob',
          password: 'password1',
        );
        expect(reg.systemRole, 'member');
        expect(manager.activeHostId, 'h2');
        expect(await store.read('active_user_id:h2'), 'u_2');
        // 另一台主机的凭据保留。
        expect(await store.read('active_user_id:h1'), 'u_1');
      },
    );
  });

  group('restoreSession', () {
    test('valid access token restores via me()', () async {
      await store.write('access_token:h1', 'access-1');
      await store.write('gateway_refresh:h1', 'refresh-1');
      final session = await manager.restoreSession(
        hostId: 'h1',
        baseUrl: 'http://h:18800',
      );
      expect(session, isNotNull);
      expect(session!.userId, 'u_1');
      expect(api.meCalls, 1);
      expect(api.lastMeToken, 'access-1');
      expect(manager.isAuthenticated, isTrue);
    });

    test('401 from me() triggers silent refresh and rotates tokens', () async {
      await store.write('access_token:h1', 'expired-access');
      await store.write('gateway_refresh:h1', 'refresh-old');
      api.onMe = () async => throw unauthorizedException();
      api.onRefresh = () async =>
          sampleSession(accessToken: 'access-new', refreshToken: 'refresh-new');
      final session = await manager.restoreSession(
        hostId: 'h1',
        baseUrl: 'http://h:18800',
      );
      expect(session, isNotNull);
      expect(api.refreshCalls, 1);
      expect(api.lastRefreshToken, 'refresh-old');
      expect(await store.read('access_token:h1'), 'access-new');
      expect(await store.read('gateway_refresh:h1'), 'refresh-new');
    });

    test(
      '401 refresh failure clears tokens but never deletes drafts or B cache',
      () async {
        await seedDraft();
        await seedBCache('h1');
        await store.write('access_token:h1', 'expired-access');
        await store.write('gateway_refresh:h1', 'expired-refresh');
        await store.write('active_user_id:h1', 'u_1');
        await store.write('active_host_id', 'h1');
        api.onMe = () async => throw unauthorizedException();
        api.onRefresh = () async => throw unauthorizedException();

        final session = await manager.restoreSession(
          hostId: 'h1',
          baseUrl: 'http://h:18800',
        );
        expect(session, isNull);
        expect(manager.isAuthenticated, isFalse);
        expect(await store.read('access_token:h1'), isNull);
        expect(await store.read('gateway_refresh:h1'), isNull);
        expect(await store.read('active_user_id:h1'), isNull);
        expect(await store.read('gateway_base_url:h1'), isNull);

        // 本地草稿与可重建缓存都原样保留（绝未调用 clearRebuildableCache）。
        final draft = await drafts.getDraftState(
          hostId: 'h1',
          ownerUserKey: 'u_1',
          scopeKey: 's:sess-1:a:main',
        );
        expect(draft, isNotNull);
        expect(draft!.plainTextPreview, '未发送草稿-u_1');
        expect(await db.select(db.cachedProjects).get(), hasLength(1));
        final counts = await maintenance.countUnsyncedAssets();
        expect(counts.unsyncedDrafts, 1);
      },
    );

    test('no stored tokens returns null without touching drafts', () async {
      await seedDraft();
      final session = await manager.restoreSession(
        hostId: 'h1',
        baseUrl: 'http://h:18800',
      );
      expect(session, isNull);
      expect(
        await drafts.getDraftState(
          hostId: 'h1',
          ownerUserKey: 'u_1',
          scopeKey: 's:sess-1:a:main',
        ),
        isNotNull,
      );
    });

    test('network failure during me() keeps stored tokens', () async {
      await store.write('access_token:h1', 'access-1');
      api.onMe = () async => throw networkException();
      final session = await manager.restoreSession(
        hostId: 'h1',
        baseUrl: 'http://h:18800',
      );
      expect(session, isNull);
      expect(await store.read('access_token:h1'), 'access-1');
    });
  });

  group('handleUnauthorized / refreshAccessToken', () {
    test(
      'handleUnauthorized clears only that host tokens, drafts intact',
      () async {
        await seedDraft(hostId: 'h1', owner: 'u_1');
        await seedDraft(hostId: 'h2', owner: 'u_2');
        await store.write('access_token:h1', 'a1');
        await store.write('gateway_refresh:h1', 'r1');
        await store.write('access_token:h2', 'a2');
        await store.write('gateway_refresh:h2', 'r2');
        await manager.login(
          hostId: 'h1',
          baseUrl: 'http://h1:18800',
          username: 'alice',
          password: 'pw',
        );

        await manager.handleUnauthorized(hostId: 'h1');
        expect(manager.isAuthenticated, isFalse);
        expect(await store.read('access_token:h1'), isNull);
        expect(await store.read('gateway_refresh:h1'), isNull);
        expect(await store.read('access_token:h2'), 'a2');
        expect(await store.read('gateway_refresh:h2'), 'r2');
        expect(
          await drafts.listDraftsForUser(hostId: 'h1', ownerUserKey: 'u_1'),
          hasLength(1),
        );
        expect(
          await drafts.listDraftsForUser(hostId: 'h2', ownerUserKey: 'u_2'),
          hasLength(1),
        );
      },
    );

    test(
      'refreshAccessToken success returns new token and stores it',
      () async {
        await store.write('gateway_refresh:h1', 'refresh-old');
        final token = await manager.refreshAccessToken(hostId: 'h1');
        expect(token, 'access-2');
        expect(await store.read('access_token:h1'), 'access-2');
        expect(await store.read('gateway_refresh:h1'), 'refresh-2');
      },
    );

    test('refreshAccessToken failure clears memory and tokens only', () async {
      await seedDraft();
      await store.write('access_token:h1', 'a1');
      await store.write('gateway_refresh:h1', 'r1');
      api.onRefresh = () async => throw unauthorizedException();
      final token = await manager.refreshAccessToken(hostId: 'h1');
      expect(token, isNull);
      expect(await store.read('access_token:h1'), isNull);
      expect(await store.read('gateway_refresh:h1'), isNull);
      expect(
        await drafts.getDraftState(
          hostId: 'h1',
          ownerUserKey: 'u_1',
          scopeKey: 's:sess-1:a:main',
        ),
        isNotNull,
      );
    });
  });

  group('logout', () {
    test(
      'logout calls server and clears tokens while keeping drafts',
      () async {
        await seedDraft(owner: 'u_1');
        await seedDraft(owner: 'u_2', scope: 's:sess-2:a:main');
        await seedBCache('h1');
        await manager.login(
          hostId: 'h1',
          baseUrl: 'http://h1:18800',
          username: 'alice',
          password: 'pw',
        );
        await manager.logout(hostId: 'h1');
        expect(api.logoutCalls, 1);
        expect(api.lastLogoutAccessToken, 'access-1');
        expect(api.lastLogoutRefreshToken, 'refresh-1');
        expect(manager.isAuthenticated, isFalse);
        expect(manager.activeOwnerUserKey, isNull);
        expect(await store.read('access_token:h1'), isNull);
        expect(await store.read('gateway_refresh:h1'), isNull);
        // 两个账号的草稿与 B 类缓存均保留。
        expect(
          await drafts.listDraftsForUser(hostId: 'h1', ownerUserKey: 'u_1'),
          hasLength(1),
        );
        expect(
          await drafts.listDraftsForUser(hostId: 'h1', ownerUserKey: 'u_2'),
          hasLength(1),
        );
        expect(await db.select(db.cachedProjects).get(), hasLength(1));
      },
    );

    test('server logout failure still logs out locally', () async {
      await seedDraft();
      await manager.login(
        hostId: 'h1',
        baseUrl: 'http://h1:18800',
        username: 'alice',
        password: 'pw',
      );
      api.onLogout = () async => throw networkException();
      await manager.logout(hostId: 'h1');
      expect(manager.isAuthenticated, isFalse);
      expect(await store.read('access_token:h1'), isNull);
      expect(
        await drafts.listDraftsForUser(hostId: 'h1', ownerUserKey: 'u_1'),
        hasLength(1),
      );
    });

    test('logout of one host keeps another host credentials', () async {
      await store.write('access_token:h2', 'a2');
      await store.write('gateway_refresh:h2', 'r2');
      await store.write('access_token:h1', 'a1');
      await store.write('gateway_refresh:h1', 'r1');
      await manager.logout(hostId: 'h1');
      expect(await store.read('access_token:h2'), 'a2');
      expect(await store.read('access_token:h1'), isNull);
    });

    test('notifies listeners on login and logout', () async {
      var notifications = 0;
      manager.addListener(() => notifications++);
      await manager.login(
        hostId: 'h1',
        baseUrl: 'http://h1:18800',
        username: 'alice',
        password: 'pw',
      );
      await manager.logout(hostId: 'h1');
      expect(notifications, greaterThan(0));
    });
  });
}
