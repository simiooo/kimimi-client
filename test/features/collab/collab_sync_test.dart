import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import 'test_support.dart';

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

  CollabRoomSession newSession(
    CollabTestClient client, {
    bool canWrite = true,
    bool autoVerifyConvergence = true,
    Duration convergenceVerifyTimeout = const Duration(milliseconds: 600),
  }) {
    return CollabRoomSession(
      controller: client.controller,
      transport: client.transport,
      userId: client.relayClient.userId,
      displayName: client.relayClient.displayName,
      canWrite: canWrite,
      autoVerifyConvergence: autoVerifyConvergence,
      quietConvergenceDelay: const Duration(milliseconds: 40),
      convergenceVerifyTimeout: convergenceVerifyTimeout,
      awarenessThrottle: const Duration(milliseconds: 15),
    );
  }

  group('CollabRoomSession 实时同步', () {
    test('两端输入实时合并：A 输入你好 → B 看到 → B 输入世界 → 两端 wireText 一致', () async {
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
      final aSession = newSession(a);
      final bSession = newSession(b);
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
        description: '两端完成初次握手',
      );

      expect(a.controller.applyDisplayEdit('你好', baseOffset: 2), isTrue);
      await waitUntil(
        () => b.controller.displayText == '你好',
        description: 'B 收到 A 的「你好」',
      );

      // B 收到远端更新后不应被重复触发（回声导致重复追加）。
      await settleMicrotasks(80);
      expect(b.controller.displayText, '你好');

      expect(b.controller.applyDisplayEdit('你好世界', baseOffset: 4), isTrue);
      await waitUntil(
        () =>
            a.controller.displayText == '你好世界' &&
            b.controller.displayText == '你好世界',
        description: '两端合并为「你好世界」',
      );
      expect(a.controller.wireText, b.controller.wireText);
      expect(a.controller.wireText, '你好世界');
    });

    test('防回声循环：A 每次本地操作只发一条 Update，收到广播不回发', () async {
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
      final aSession = newSession(a, autoVerifyConvergence: false);
      final bSession = newSession(b, autoVerifyConvergence: false);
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

      final baselineA = relay.updateMessagesFrom(a.relayClient);
      final baselineB = relay.updateMessagesFrom(b.relayClient);

      a.controller.applyDisplayEdit('abc', baseOffset: 3);
      await waitUntil(
        () => b.controller.displayText == 'abc',
        description: 'B 收到 abc',
      );
      await settleMicrotasks(60);
      expect(relay.updateMessagesFrom(a.relayClient), baselineA + 1);
      expect(relay.updateMessagesFrom(b.relayClient), baselineB);

      a.controller.applyDisplayEdit('abcdef', baseOffset: 6);
      await waitUntil(
        () => b.controller.displayText == 'abcdef',
        description: 'B 收到 abcdef',
      );
      await settleMicrotasks(60);
      expect(relay.updateMessagesFrom(a.relayClient), baselineA + 2);
      expect(relay.updateMessagesFrom(b.relayClient), baselineB);
    });

    test('迟到加入的 C 通过初次 SyncStep1→SyncStep2 拿到文本、mention 与附件状态', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final a = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final aSession = newSession(a, autoVerifyConvergence: false);
      addTearDown(() async {
        aSession.close();
        await a.transport.close();
        await a.disposeController();
        relay.dispose();
      });

      await aSession.start();
      await waitUntil(() => aSession.handshakeComplete, description: 'A 握手完成');
      a.controller.applyDisplayEdit('请检查 ', baseOffset: 4);
      final cursor = a.controller.insertMention(
        const MentionCandidate(
          kind: 'file',
          name: 'login.ts',
          path: 'src/auth/login.ts',
        ),
        displayOffset: 4,
      );
      expect(cursor, greaterThan(4));
      expect(a.controller.displayText, contains('@login.ts'));

      final sourceFile = await writeTempCollabFile(
        tempDir,
        'spec.txt',
        utf8.encode('hello attachment'),
      );
      final attachment = await a.controller.addAttachmentFromPath(
        sourceFile.path,
        name: 'spec.txt',
      );
      expect(attachment, isNotNull);
      final attId = attachment!.attId;
      await a.controller.updateAttachmentUploadState(
        attId: attId,
        state: 'ready',
        upstreamFileId: 'file_up_collab',
      );

      final serverDoc = relay.docFor(scope.roomKey)!;
      await waitUntil(
        () =>
            composerText(serverDoc).toString().contains('login.ts') &&
            composerAttachments(serverDoc).has(attId) &&
            composerAttachmentOrder(serverDoc).toArray().contains(attId),
        description: '服务端房间已收到 A 的文本/mention/附件状态',
      );

      final expectedWire = a.controller.wireText;
      final expectedDisplay = a.controller.displayText;
      aSession.close();
      a.relayClient.goOffline();
      await settleMicrotasks(20);

      final c = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_carol',
        displayName: '王五',
        fileStore: fileStore,
      );
      final cSession = newSession(c, autoVerifyConvergence: false);
      addTearDown(() async {
        cSession.close();
        await c.transport.close();
        await c.disposeController();
      });
      await cSession.start();
      await waitUntil(
        () =>
            cSession.handshakeComplete &&
            c.controller.wireText == expectedWire &&
            c.controller.displayText == expectedDisplay,
        description: 'C 初次握手后拿到全部文本与 mention',
      );
      expect(c.controller.wireText, expectedWire);
      expect(c.controller.displayText, expectedDisplay);
      expect(
        c.controller.segments.any(
          (segment) => segment.kind == ComposerSegmentKind.mention,
        ),
        isTrue,
      );
      expect(c.controller.attachments, hasLength(1));
      expect(c.controller.attachments.single.attId, attId);
      expect(c.controller.attachments.single.upstreamFileId, 'file_up_collab');
    });

    test('IME composing 期间远端更新暂存 deferred，flush 后两端文本合并正确', () async {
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
      final aSession = newSession(a, autoVerifyConvergence: false);
      final bSession = newSession(b, autoVerifyConvergence: false);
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

      b.controller.applyDisplayEdit('本地', baseOffset: 2);
      await waitUntil(
        () => a.controller.displayText == '本地',
        description: 'A 收到 B 初始文本',
      );
      await settleMicrotasks(30);

      // B 进入中文输入法 composing，期间不应用远端更新。
      b.controller.setLocalComposing(true);
      a.controller.applyDisplayEdit('本地+远端', baseOffset: 6);
      await waitUntil(
        () => bSession.deferredRemoteUpdateCount > 0,
        description: 'B 的远端更新进入 deferred 暂存',
      );
      expect(b.controller.hasDeferredRemoteUpdates, isTrue);
      expect(b.controller.displayText, '本地');

      // composing 结束并 flush 暂存更新。
      b.controller.setLocalComposing(false);
      b.controller.flushDeferredRemoteUpdates();
      await waitUntil(
        () =>
            a.controller.displayText == '本地+远端' &&
            b.controller.displayText == '本地+远端' &&
            a.controller.wireText == b.controller.wireText,
        description: 'flush 后两端合并一致',
      );
      expect(b.controller.hasDeferredRemoteUpdates, isFalse);
      expect(a.controller.wireText, b.controller.wireText);
    });
  });
}
