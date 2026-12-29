// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:yjs_dart/yjs_dart.dart' show createDecoder, readVarUint;

import '../composer/test_support.dart' as cs;
import 'test_support.dart';

/// 可注入 `applyRemoteUpdate` 抛错次数的真实 Controller 子类。
class FlakyApplyController extends ComposerDraftController {
  FlakyApplyController({
    required super.scope,
    required super.database,
    required super.fileStore,
    super.throttle,
    super.selectionDebounce,
  });

  int failuresRemaining = 0;
  int applyAttempts = 0;

  @override
  void applyRemoteUpdate(Uint8List updateBytes) {
    applyAttempts++;
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw StateError('injected applyRemoteUpdate failure');
    }
    super.applyRemoteUpdate(updateBytes);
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

  Future<FlakyApplyController> createFlakyController(
    AppDatabase db,
    DraftScope scope,
  ) async {
    final controller = FlakyApplyController(
      scope: scope,
      database: db,
      fileStore: fileStore,
      throttle: const Duration(milliseconds: 20),
      selectionDebounce: const Duration(milliseconds: 10),
    );
    await controller.load();
    return controller;
  }

  CollabRoomSession newSession(
    ComposerDraftController controller,
    CollabTestClient client, {
    Duration convergenceVerifyTimeout = const Duration(milliseconds: 700),
    void Function(String reason)? onResyncNeeded,
  }) {
    return CollabRoomSession(
      controller: controller,
      transport: client.transport,
      userId: client.relayClient.userId,
      displayName: client.relayClient.displayName,
      autoVerifyConvergence: false,
      quietConvergenceDelay: const Duration(milliseconds: 40),
      convergenceVerifyTimeout: convergenceVerifyTimeout,
      awarenessThrottle: const Duration(milliseconds: 15),
      onResyncNeeded: onResyncNeeded,
    );
  }

  group('铁律四：状态向量收敛校验与全量自愈', () {
    test('漏掉一个远端 delta 后 verifyConvergence 通过全量权威合并补齐且保留本地额外内容', () async {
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
      final aSession = newSession(a.controller, a);
      final bSession = newSession(b.controller, b);
      addTearDown(() async {
        aSession.close();
        bSession.close();
        await a.transport.close();
        await b.transport.close();
        await a.disposeController();
        await b.disposeController();
        relay.dispose();
      });

      await aSession.start();
      await bSession.start();
      await waitUntil(
        () => aSession.handshakeComplete && bSession.handshakeComplete,
        description: '握手完成',
      );

      // 仅丢弃第一条 A → B 的 delta Update（模拟中途丢帧/吞异常）。
      var droppedOnce = false;
      b.transport.dropIncoming = (frame) {
        if (droppedOnce) return false;
        if (frame['type'] != CollabFrameTypes.sync) return false;
        if ((frame['request_id'] as String?)?.isNotEmpty ?? false) {
          return false;
        }
        final payload = frame['payload'];
        if (payload is! Map || payload['room_key'] != scope.roomKey) {
          return false;
        }
        final bin = frame['bin'];
        if (bin is! String || bin.isEmpty) return false;
        try {
          final bytes = base64Decode(bin);
          final decoder = createDecoder(bytes);
          if (readVarUint(decoder) != CollabSyncMessageTypes.update) {
            return false;
          }
        } catch (_) {
          return false;
        }
        droppedOnce = true;
        return true;
      };

      a.controller.applyDisplayEdit('服务端新增', baseOffset: 5);
      await waitUntil(
        () => relay.wireTextFor(scope.roomKey).contains('服务端新增'),
        description: '服务端收到 A 的文本',
      );
      await settleMicrotasks(50);
      expect(droppedOnce, isTrue);
      expect(b.controller.displayText, isEmpty);

      // 本地 B 也打一段字（本地未上云/刚上云内容必须保留）。
      b.controller.applyDisplayEdit('本地额外', baseOffset: 4);
      await waitUntil(
        () => relay.wireTextFor(scope.roomKey).contains('本地额外'),
        description: '服务端收到 B 的文本',
      );
      await waitUntil(
        () => a.controller.displayText.contains('本地额外'),
        description: 'A 收到 B 的文本',
      );
      expect(b.controller.displayText, '本地额外');

      final scratchBefore = bSession.scratchDocCreatedCount;
      final verify = await bSession.verifyConvergence();
      expect(verify, isTrue);
      expect(bSession.lastConvergenceOk, isTrue);
      expect(bSession.needsAttention, isFalse);
      expect(bSession.needsFullResync, isFalse);
      expect(bSession.convergenceVerifyCount, 1);
      expect(bSession.convergenceRetryCount, 0);
      expect(
        bSession.scratchDocCreatedCount,
        scratchBefore + 1,
        reason: 'verifyConvergence 创建临时空 Doc 请求全量快照',
      );
      expect(
        bSession.scratchDocDestroyedCount,
        bSession.scratchDocCreatedCount,
        reason: '临时 scratch Doc 必须全部 destroy',
      );

      // CRDT 合并：补齐缺失的「服务端新增」，同时保留本地「本地额外」。
      await waitUntil(
        () =>
            b.controller.wireText.contains('服务端新增') &&
            b.controller.wireText.contains('本地额外') &&
            a.controller.wireText.contains('服务端新增') &&
            a.controller.wireText.contains('本地额外'),
        description: 'B 补齐缺失内容并保留本地额外文本',
      );
      expect(b.controller.wireText, a.controller.wireText);
      expect(b.controller.wireText, relay.wireTextFor(scope.roomKey));
      expect(relay.wireTextFor(scope.roomKey), a.controller.wireText);

      // 多次 verify 不泄漏 scratch Doc。
      expect(await bSession.verifyConvergence(), isTrue);
      expect(
        bSession.scratchDocCreatedCount,
        bSession.scratchDocDestroyedCount,
      );
    });

    test('正常同步中 applyRemoteUpdate 抛异常被捕获 → 立即全量恢复收敛，不丢本地字', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final a = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final bDb = await cs.openMemoryDb();
      final bScope = scope;
      final bController = await createFlakyController(bDb, bScope);
      final bRelay = relay.connectClient(
        userId: 'u_bob',
        displayName: '李四',
        connected: true,
      );
      final b = CollabTestClient(
        db: bDb,
        controller: bController,
        relayClient: bRelay,
      );
      String? resyncReason;
      final aSession = newSession(a.controller, a);
      final bSession = newSession(
        b.controller,
        b,
        onResyncNeeded: (reason) => resyncReason = reason,
      );
      addTearDown(() async {
        aSession.close();
        bSession.close();
        await a.transport.close();
        await b.transport.close();
        await a.disposeController();
        await b.disposeController();
        relay.dispose();
      });

      await aSession.start();
      await bSession.start();
      await waitUntil(
        () => aSession.handshakeComplete && bSession.handshakeComplete,
        description: '握手完成',
      );

      bController.applyDisplayEdit('B本地', baseOffset: 3);
      await waitUntil(
        () => a.controller.displayText == 'B本地',
        description: 'A 先收到 B 本地文本',
      );
      await settleMicrotasks(30);

      // 注入：下一次远端 apply 抛异常。
      bController.failuresRemaining = 1;
      a.controller.applyDisplayEdit('B本地A远端', baseOffset: 6);
      await waitUntil(
        () =>
            bSession.remoteApplyFailureCount >= 1 &&
            bSession.lastConvergenceOk &&
            b.controller.wireText == a.controller.wireText &&
            b.controller.displayText.contains('A远端') &&
            b.controller.displayText.contains('B本地'),
        description: '异常被捕获并自动全量恢复到两端一致',
      );
      expect(resyncReason, isNull);
      expect(bSession.needsAttention, isFalse);
      expect(bSession.needsFullResync, isFalse);
      expect(bSession.fullSnapshotRequestCount, greaterThanOrEqualTo(1));
      expect(
        bSession.scratchDocCreatedCount,
        bSession.scratchDocDestroyedCount,
      );
      expect(b.controller.displayText, 'B本地A远端');
    });

    test('verifyConvergence 内部 apply 抛错一次 → 自动重发全量请求重试一次成功', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final a = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final bDb = await cs.openMemoryDb();
      final bController = await createFlakyController(bDb, scope);
      final bRelay = relay.connectClient(
        userId: 'u_bob',
        displayName: '李四',
        connected: true,
      );
      final b = CollabTestClient(
        db: bDb,
        controller: bController,
        relayClient: bRelay,
      );
      final aSession = newSession(a.controller, a);
      final bSession = newSession(b.controller, b);
      addTearDown(() async {
        aSession.close();
        bSession.close();
        await a.transport.close();
        await b.transport.close();
        await a.disposeController();
        await b.disposeController();
        relay.dispose();
      });

      await aSession.start();
      await bSession.start();
      await waitUntil(
        () => aSession.handshakeComplete && bSession.handshakeComplete,
        description: '握手完成',
      );
      a.controller.applyDisplayEdit('权威内容', baseOffset: 4);
      await waitUntil(
        () => bController.displayText == '权威内容',
        description: '初始同步完成',
      );
      await settleMicrotasks(30);

      final createdBefore = bSession.scratchDocCreatedCount;
      bController.failuresRemaining = 1;
      final ok = await bSession.verifyConvergence();
      expect(ok, isTrue);
      expect(bSession.lastConvergenceOk, isTrue);
      expect(bSession.convergenceVerifyCount, 1);
      expect(bSession.convergenceRetryCount, 1);
      expect(bSession.remoteApplyFailureCount, 1);
      expect(
        bSession.scratchDocCreatedCount,
        createdBefore + 2,
        reason: '首次全量请求失败后重发一次全量请求',
      );
      expect(
        bSession.scratchDocDestroyedCount,
        bSession.scratchDocCreatedCount,
      );
      expect(bController.displayText, '权威内容');
    });

    test('verifyConvergence 连续两次 apply 失败 → needsAttention 并回调 onResyncNeeded，本地草稿保留', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final a = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final bDb = await cs.openMemoryDb();
      final bController = await createFlakyController(bDb, scope);
      final bRelay = relay.connectClient(
        userId: 'u_bob',
        displayName: '李四',
        connected: true,
      );
      final b = CollabTestClient(
        db: bDb,
        controller: bController,
        relayClient: bRelay,
      );
      String? resyncReason;
      final aSession = newSession(a.controller, a);
      final bSession = newSession(
        b.controller,
        b,
        onResyncNeeded: (reason) => resyncReason = reason,
      );
      addTearDown(() async {
        aSession.close();
        bSession.close();
        await a.transport.close();
        await b.transport.close();
        await a.disposeController();
        await b.disposeController();
        relay.dispose();
      });

      await aSession.start();
      await bSession.start();
      await waitUntil(
        () => aSession.handshakeComplete && bSession.handshakeComplete,
        description: '握手完成',
      );
      bController.applyDisplayEdit('神圣本地草稿', baseOffset: 4);
      await waitUntil(
        () => a.controller.displayText == '神圣本地草稿',
        description: 'A 收到本地草稿',
      );
      await settleMicrotasks(30);

      bController.failuresRemaining = 5;
      final ok = await bSession.verifyConvergence();
      expect(ok, isFalse);
      expect(bSession.lastConvergenceOk, isFalse);
      expect(bSession.needsAttention, isTrue);
      expect(bSession.needsFullResync, isTrue);
      expect(resyncReason, contains('apply_failed'));
      expect(bSession.remoteApplyFailureCount, 2);
      expect(
        bSession.scratchDocCreatedCount,
        bSession.scratchDocDestroyedCount,
      );
      // 不清空本地草稿，controller 仍可继续使用。
      expect(bController.isDisposed, isFalse);
      expect(bController.displayText, '神圣本地草稿');
      expect(bController.applyDisplayEdit('神圣本地草稿+继续', baseOffset: 8), isTrue);
    });
  });
}
