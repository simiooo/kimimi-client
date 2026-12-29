import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/collab/collab_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';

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

  CollabRoomSession newSession(CollabTestClient client) {
    return CollabRoomSession(
      controller: client.controller,
      transport: client.transport,
      userId: client.relayClient.userId,
      displayName: client.relayClient.displayName,
      autoVerifyConvergence: false,
      quietConvergenceDelay: const Duration(milliseconds: 40),
      convergenceVerifyTimeout: const Duration(milliseconds: 600),
      awarenessThrottle: const Duration(milliseconds: 15),
    );
  }

  group('断线双向恢复', () {
    test('A 断线期间本地打字、B 在线打字；重连后两端互补合并完整', () async {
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
        description: '握手完成',
      );

      // A 断线（服务端成员表暂留，模拟 WS 断开但房间仍在）。
      a.relayClient.goOfflineWithoutLeavingRoom();
      await waitUntil(
        () => aSession.syncStatus == CollabSyncStatus.offline,
        description: 'A 进入离线待同步状态',
      );

      // A 本地离线打字（发送被丢弃，但本地草稿已持久化）。
      a.controller.applyDisplayEdit('离线A', baseOffset: 3);
      expect(a.controller.displayText, '离线A');

      // B 在线打字，写入服务端房间。
      b.controller.applyDisplayEdit('在线B', baseOffset: 3);
      await waitUntil(
        () => relay.wireTextFor(scope.roomKey).contains('在线B'),
        description: '服务端收到 B 的在线文本',
      );
      await settleMicrotasks(40);
      expect(a.controller.displayText, '离线A');
      expect(a.controller.displayText.contains('在线B'), isFalse);
      expect(relay.wireTextFor(scope.roomKey).contains('离线A'), isFalse);

      // 重连：先上传本地全量状态，再发 SyncStep1 拉取服务端缺失部分。
      a.relayClient.goOnline();
      await waitUntil(
        () =>
            aSession.handshakeComplete &&
            a.controller.wireText.contains('离线A') &&
            a.controller.wireText.contains('在线B') &&
            b.controller.wireText.contains('离线A') &&
            b.controller.wireText.contains('在线B') &&
            relay.wireTextFor(scope.roomKey).contains('离线A') &&
            relay.wireTextFor(scope.roomKey).contains('在线B'),
        description: '重连后 A/B/服务端双向补齐',
      );
      expect(a.controller.wireText, b.controller.wireText);
      expect(a.controller.wireText, relay.wireTextFor(scope.roomKey));
      expect(a.controller.displayText.length, '离线A在线B'.length);
      expect(b.controller.displayText, a.controller.displayText);
      expect(b.controller.displayText.contains('离线A'), isTrue);
      expect(b.controller.displayText.contains('在线B'), isTrue);
    });
  });
}
