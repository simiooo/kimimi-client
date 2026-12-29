import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';

import '../composer/test_support.dart' as cs;
import 'test_support.dart';

class CountingMigrateController extends ComposerDraftController {
  CountingMigrateController({
    required super.scope,
    required super.database,
    required super.fileStore,
    super.throttle,
    super.selectionDebounce,
  });

  int migrateCalls = 0;

  @override
  Future<void> migrateToSession(String newSessionId) {
    migrateCalls++;
    return super.migrateToSession(newSessionId);
  }
}

void main() {
  setUpAll(() {
    configureDynamicTestDrift();
  });

  late Directory tempDir;
  late DraftFileStore fileStore;

  setUp(() async {
    tempDir = createCollabTempDir();
    fileStore = createCollabFileStore(tempDir);
  });

  tearDown(() {
    deleteCollabTempDir(tempDir);
  });

  Future<({AppDatabase db, ComposerDraftController controller})>
  createController(DraftScope scope) async {
    final db = await cs.openMemoryDb();
    final controller = ComposerDraftController(
      scope: scope,
      database: db,
      fileStore: fileStore,
      throttle: const Duration(milliseconds: 20),
      selectionDebounce: const Duration(milliseconds: 10),
    );
    await controller.load();
    return (db: db, controller: controller);
  }

  group('CollabSessionManager 生命周期与 StrictMode', () {
    test('同 scope 双 attach 共享会话；引用归零宽限期后关闭；宽限期内重挂载复用不重建 Awareness', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final client = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final manager = CollabSessionManager(
        transport: client.transport,
        userId: 'u_alice',
        displayName: '张三',
        closeGracePeriod: const Duration(milliseconds: 60),
        quietConvergenceDelay: const Duration(milliseconds: 40),
        convergenceVerifyTimeout: const Duration(milliseconds: 300),
        autoVerifyConvergence: false,
      );
      addTearDown(() async {
        manager.dispose();
        await client.transport.close();
        await client.disposeController();
        relay.dispose();
      });

      client.controller.applyDisplayEdit('初始', baseOffset: 2);
      final handle1 = manager.attach(controller: client.controller);
      final handle2 = manager.attach(controller: client.controller);
      final session = handle1.session;
      expect(identical(session, handle2.session), isTrue);
      expect(manager.activeSessionCount, 1);
      expect(manager.attachedHandleCount, 2);
      await waitUntil(
        () => session.isStarted && session.isAwarenessActive,
        description: '会话启动并创建 Awareness',
      );
      expect(session.awarenessInstanceCount, 1);
      await waitUntil(() => session.handshakeComplete, description: '初次握手完成');

      // 释放一个引用：会话仍存活，不重建 Awareness。
      handle1.dispose();
      handle1.dispose(); // 幂等
      expect(session.isClosed, isFalse);
      expect(manager.attachedHandleCount, 1);
      expect(session.awarenessInstanceCount, 1);

      // 释放第二个引用：进入宽限期但尚未关闭。
      handle2.dispose();
      handle2.dispose();
      expect(manager.attachedHandleCount, 0);
      expect(manager.hasPendingGraceTimers, isTrue);
      expect(session.isClosed, isFalse);

      // 宽限期内重新 attach：取消关闭计时器，复用同一会话与 Awareness。
      final handle3 = manager.attach(controller: client.controller);
      expect(identical(handle3.session, session), isTrue);
      expect(manager.hasPendingGraceTimers, isFalse);
      expect(session.awarenessInstanceCount, 1);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(session.isClosed, isFalse);
      expect(manager.activeSessionCount, 1);
      expect(session.awarenessInstanceCount, 1);

      // 释放最后一个引用并等待宽限期结束：会话关闭、监听摘除、Awareness 销毁。
      handle3.dispose();
      await waitUntil(
        () => session.isClosed && manager.activeSessionCount == 0,
        description: '宽限期后关闭会话',
      );
      expect(session.isAwarenessActive, isFalse);
      expect(session.awarenessInstanceCount, 1);

      // 关闭后修改 doc 不再触发已关闭会话的网络发送。
      final sentBefore = client.transport.sent.length;
      client.controller.applyDisplayEdit('初始+关闭后编辑', baseOffset: 6);
      await settleMicrotasks(40);
      expect(client.transport.sent.length, sentBefore);

      // 再次 attach 后 manager.dispose 两次幂等；不销毁 controller。
      final handle4 = manager.attach(controller: client.controller);
      await waitUntil(
        () => handle4.session.isStarted,
        description: '重新 attach 后启动',
      );
      manager.dispose();
      manager.dispose();
      handle4.dispose();
      expect(manager.isDisposed, isTrue);
      expect(manager.activeSessionCount, 0);
      expect(handle4.session.isClosed, isTrue);

      expect(client.controller.isDisposed, isFalse);
      final sentAfterDispose = client.transport.sent.length;
      expect(
        client.controller.applyDisplayEdit('初始+关闭后编辑+dispose后', baseOffset: 10),
        isTrue,
      );
      await settleMicrotasks(40);
      expect(client.transport.sent.length, sentAfterDispose);
      await client.controller.flush();
      expect(client.controller.displayText, '初始+关闭后编辑+dispose后');
    });

    test('多房间路由隔离：同一 Manager 两个房间会话互不串稿', () async {
      final relay = InMemoryYjsRelay();
      final clientA = relay.connectClient(userId: 'u_alice', displayName: '张三');
      final scope1 = sharedSessionScope(sessionId: 'sess-room-1');
      final scope2 = sharedSessionScope(sessionId: 'sess-room-2');
      final c1 = await createController(scope1);
      final c2 = await createController(scope2);
      final manager = CollabSessionManager(
        transport: clientA.transport,
        userId: 'u_alice',
        displayName: '张三',
        autoVerifyConvergence: false,
        closeGracePeriod: const Duration(milliseconds: 40),
      );
      final handle1 = manager.attach(controller: c1.controller);
      final handle2 = manager.attach(controller: c2.controller);

      final clientB = relay.connectClient(userId: 'u_bob', displayName: '李四');
      final bControllerPair = await createController(scope2);
      final bSession = CollabRoomSession(
        controller: bControllerPair.controller,
        transport: clientB.transport,
        userId: 'u_bob',
        displayName: '李四',
        autoVerifyConvergence: false,
        quietConvergenceDelay: const Duration(milliseconds: 40),
      );
      addTearDown(() async {
        bSession.close();
        manager.dispose();
        handle1.dispose();
        handle2.dispose();
        await clientA.transport.close();
        await clientB.transport.close();
        c1.controller.dispose();
        await c1.controller.awaitPersistence();
        await c1.db.close();
        c2.controller.dispose();
        await c2.controller.awaitPersistence();
        await c2.db.close();
        bControllerPair.controller.dispose();
        await bControllerPair.controller.awaitPersistence();
        await bControllerPair.db.close();
        relay.dispose();
      });

      await handle1.session.start();
      await handle2.session.start();
      await bSession.start();
      await waitUntil(
        () =>
            handle1.session.handshakeComplete &&
            handle2.session.handshakeComplete &&
            bSession.handshakeComplete,
        description: '三个会话握手完成',
      );

      bControllerPair.controller.applyDisplayEdit('房间2文字', baseOffset: 3);
      await waitUntil(
        () => c2.controller.displayText == '房间2文字',
        description: '房间 2 收到 B 文本',
      );
      await settleMicrotasks(50);
      expect(c1.controller.displayText, isEmpty);
      expect(manager.activeSessionCount, 2);
      expect(manager.sessionForRoomKey(scope2.roomKey), same(handle2.session));
      expect(manager.sessionForRoomKey(scope1.roomKey), same(handle1.session));
      expect(handle1.session.onlineEditors, isEmpty);
    });

    test('Manager 连接事件驱动重连双向补齐', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final a = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final b = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_bob',
        displayName: '李四',
        fileStore: fileStore,
      );
      final managerA = CollabSessionManager(
        transport: a.transport,
        userId: 'u_alice',
        displayName: '张三',
        autoVerifyConvergence: false,
        closeGracePeriod: const Duration(milliseconds: 40),
      );
      final managerB = CollabSessionManager(
        transport: b.transport,
        userId: 'u_bob',
        displayName: '李四',
        autoVerifyConvergence: false,
        closeGracePeriod: const Duration(milliseconds: 40),
      );
      final handleA = managerA.attach(controller: a.controller);
      final handleB = managerB.attach(controller: b.controller);
      addTearDown(() async {
        managerA.dispose();
        managerB.dispose();
        await a.transport.close();
        await b.transport.close();
        await a.disposeController();
        await b.disposeController();
        relay.dispose();
      });

      await waitUntil(
        () =>
            handleA.session.handshakeComplete &&
            handleB.session.handshakeComplete,
        description: '握手完成',
      );
      a.relayClient.goOfflineWithoutLeavingRoom();
      await waitUntil(
        () => handleA.session.syncStatus == CollabSyncStatus.offline,
        description: 'Manager 收到断线事件',
      );

      a.controller.applyDisplayEdit('离线A', baseOffset: 3);
      b.controller.applyDisplayEdit('在线B', baseOffset: 3);
      await waitUntil(
        () => relay.wireTextFor(scope.roomKey).contains('在线B'),
        description: '服务端收到 B 在线文本',
      );
      await settleMicrotasks(30);
      expect(a.controller.displayText, '离线A');

      a.relayClient.goOnline();
      await waitUntil(
        () =>
            a.controller.wireText.contains('离线A') &&
            a.controller.wireText.contains('在线B') &&
            b.controller.wireText.contains('离线A') &&
            b.controller.wireText.contains('在线B') &&
            a.controller.wireText == b.controller.wireText,
        description: 'Manager 连接恢复后双向补齐',
      );
      expect(relay.wireTextFor(scope.roomKey), b.controller.wireText);
    });

    test('draft.bound 迁移到正式会话房间并重新握手；重复事件幂等不重复迁移', () async {
      final relay = InMemoryYjsRelay();
      final draftUlid = '01DRAFTCOLLAB0000000000000';
      final scope = DraftScope.newDraft(
        hostId: 'host-1',
        ownerUserKey: 'u_alice',
        workspaceId: 'ws-1',
        draftUlid: draftUlid,
      );
      final db = await cs.openMemoryDb();
      final controller = CountingMigrateController(
        scope: scope,
        database: db,
        fileStore: fileStore,
        throttle: const Duration(milliseconds: 20),
        selectionDebounce: const Duration(milliseconds: 10),
      );
      await controller.load();
      controller.applyDisplayEdit('迁移草稿', baseOffset: 4);
      await controller.flush();
      final relayClient = relay.connectClient(
        userId: 'u_alice',
        displayName: '张三',
      );
      final externalEvents = <({String draftUlid, String sessionId})>[];
      final manager = CollabSessionManager(
        transport: relayClient.transport,
        userId: 'u_alice',
        displayName: '张三',
        autoVerifyConvergence: false,
        closeGracePeriod: const Duration(milliseconds: 40),
        onDraftBoundExternal: (d, s) =>
            externalEvents.add((draftUlid: d, sessionId: s)),
      );
      final handle = manager.attach(controller: controller);
      addTearDown(() async {
        manager.dispose();
        await relayClient.transport.close();
        if (!controller.isDisposed) {
          controller.dispose();
          await controller.awaitPersistence();
        }
        await db.close();
        relay.dispose();
      });

      await waitUntil(
        () => handle.session.isStarted && handle.session.handshakeComplete,
        description: '草稿房间初始握手完成',
      );
      final oldRoomKey = scope.roomKey;
      await waitUntil(
        () => relay.wireTextFor(oldRoomKey).contains('迁移草稿'),
        description: '旧草稿房间已收到本地内容',
      );

      final bindFrame = <String, dynamic>{
        'type': CollabFrameTypes.draftBound,
        'channel': CollabFrameTypes.syncChannel,
        'payload': <String, dynamic>{
          'draft_ulid': draftUlid,
          'session_id': 'sess-bound-1',
        },
      };
      relayClient.transport.injectFrame(bindFrame);
      relayClient.transport.injectFrame(bindFrame);
      await waitUntil(
        () => controller.scope.sessionId == 'sess-bound-1',
        description: 'controller 完成 migrateToSession',
      );
      final newRoomKey = controller.scope.roomKey;
      expect(controller.scope.scopeKey, 's:sess-bound-1:a:main');
      expect(newRoomKey, startsWith('personal:u_alice:'));
      expect(controller.scope.draftUlid, draftUlid);
      await waitUntil(
        () =>
            relay.wireTextFor(newRoomKey).contains('迁移草稿') &&
            handle.session.roomAliases.contains(newRoomKey) &&
            handle.session.handshakeComplete,
        description: '新房间重新握手并收到迁移内容',
      );
      expect(controller.migrateCalls, 1);
      await settleMicrotasks(70);
      expect(controller.migrateCalls, 1);
      expect(handle.session.roomAliases.contains(oldRoomKey), isFalse);
      expect(
        handle.session.roomAliases.contains('s:sess-bound-1:a:main'),
        isTrue,
      );
      expect(manager.sessionForRoomKey(newRoomKey), same(handle.session));
      expect(manager.activeSessionCount, 1);
      expect(externalEvents.length, 2);
      expect(externalEvents.last.draftUlid, draftUlid);
      expect(externalEvents.last.sessionId, 'sess-bound-1');

      // 已迁移后再收到一次 draft.bound 仍幂等。
      relayClient.transport.injectFrame(bindFrame);
      await settleMicrotasks(60);
      expect(controller.migrateCalls, 1);
      expect(controller.scope.sessionId, 'sess-bound-1');
    });
  });
}
