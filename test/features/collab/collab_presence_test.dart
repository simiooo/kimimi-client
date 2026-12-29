import 'dart:convert';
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

  CollabRoomSession newSession(
    CollabTestClient client, {
    bool canWrite = true,
    bool autoVerifyConvergence = false,
  }) {
    return CollabRoomSession(
      controller: client.controller,
      transport: client.transport,
      userId: client.relayClient.userId,
      displayName: client.relayClient.displayName,
      canWrite: canWrite,
      autoVerifyConvergence: autoVerifyConvergence,
      quietConvergenceDelay: const Duration(milliseconds: 40),
      convergenceVerifyTimeout: const Duration(milliseconds: 600),
      awarenessThrottle: const Duration(milliseconds: 15),
    );
  }

  group('Awareness 光标 / typing 与 Presence', () {
    test(
      'B 更新光标与 typing → A 的 onlineEditors 出现 B；presence.state 合并去重；B 下线后移除',
      () async {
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

        expect(aSession.localAwarenessState?['user_id'], 'u_alice');
        expect(aSession.localAwarenessState?['name'], '张三');
        expect(aSession.localAwarenessState?['color'], startsWith('#'));
        expect(aSession.localAwarenessState?['typing'], isFalse);
        expect(aSession.localAwarenessState?['selection'], <String, Object?>{
          'base': 0,
          'extent': 0,
        });

        bSession.updateLocalCursor(base: 1, extent: 2, isTyping: true);
        expect(bSession.localAwarenessState?['typing'], isTrue);
        expect(bSession.localAwarenessState?['selection'], <String, Object?>{
          'base': 1,
          'extent': 2,
        });

        await waitUntil(
          () => aSession.onlineEditors.any(
            (editor) =>
                editor.userId == 'u_bob' &&
                editor.isTyping &&
                editor.selectionStart == 1 &&
                editor.selectionEnd == 2,
          ),
          description: 'A 收到 B 的光标与 typing',
        );
        final bob = aSession.onlineEditors.firstWhere(
          (editor) => editor.userId == 'u_bob',
        );
        expect(bob.name, '李四');
        expect(bob.colorValue & 0xFF000000, 0xFF000000);
        expect(bob.isOnline, isTrue);
        // 本地用户默认不出现在自己的在线成员列表。
        expect(
          aSession.onlineEditors.any((editor) => editor.userId == 'u_alice'),
          isFalse,
        );

        // presence.state：carol 仅存在 presence 列表；dave away；bob 与 Awareness 去重合并。
        a.transport.injectFrame(<String, dynamic>{
          'type': CollabFrameTypes.presence,
          'channel': CollabFrameTypes.presenceChannel,
          'payload': <String, dynamic>{
            'session_id': scope.sessionId,
            'room_key': scope.roomKey,
            'users': <Map<String, dynamic>>[
              <String, dynamic>{
                'user_id': 'u_bob',
                'display_name': '李四',
                'state': 'editing',
              },
              <String, dynamic>{
                'user_id': 'u_carol',
                'display_name': '王五',
                'avatar_color': '#35A854',
                'state': 'online',
              },
              <String, dynamic>{
                'user_id': 'u_dave',
                'display_name': '赵六',
                'state': 'away',
              },
              <String, dynamic>{
                'user_id': 'u_alice',
                'display_name': '张三',
                'state': 'online',
              },
            ],
          },
        });
        await waitUntil(
          () =>
              aSession.onlineEditors.any(
                (editor) => editor.userId == 'u_carol',
              ) &&
              aSession.onlineEditors.any((editor) => editor.userId == 'u_dave'),
          description: 'presence.state 合并进在线成员',
        );
        final editors = aSession.onlineEditors;
        expect(
          editors.where((editor) => editor.userId == 'u_bob').length,
          1,
          reason: 'Awareness 与 presence.state 同一用户应去重',
        );
        expect(editors.any((editor) => editor.userId == 'u_alice'), isFalse);
        final carol = editors.firstWhere((e) => e.userId == 'u_carol');
        expect(carol.name, '王五');
        expect(carol.isOnline, isTrue);
        expect(carol.colorValue, 0xFF35A854);
        final dave = editors.firstWhere((e) => e.userId == 'u_dave');
        expect(dave.isOnline, isFalse);

        // B 关闭会话：发送 state=null 的离场 Awareness，A 的在线列表移除 B。
        bSession.close();
        await waitUntil(
          () =>
              !aSession.onlineEditors.any((editor) => editor.userId == 'u_bob'),
          description: 'B 离场后从 A 在线列表移除',
        );
        expect(
          aSession.onlineEditors.any((editor) => editor.userId == 'u_carol'),
          isTrue,
        );
      },
    );

    test('viewer（canWrite=false）只接收远端同步，本地上传 Update 被跳过', () async {
      final relay = InMemoryYjsRelay();
      final scope = sharedSessionScope();
      final editor = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_alice',
        displayName: '张三',
        fileStore: fileStore,
      );
      final viewer = await createTestClient(
        relay: relay,
        scope: scope,
        userId: 'u_bob',
        displayName: '李四',
        fileStore: fileStore,
      );
      final editorSession = newSession(editor);
      final viewerSession = newSession(viewer, canWrite: false);
      addTearDown(() async {
        editorSession.close();
        viewerSession.close();
        await editor.transport.close();
        await viewer.transport.close();
        await editor.disposeController();
        await viewer.disposeController();
        relay.dispose();
      });

      await editorSession.start();
      await viewerSession.start();
      await waitUntil(
        () =>
            editorSession.handshakeComplete && viewerSession.handshakeComplete,
        description: 'viewer 也能完成只读握手',
      );
      expect(viewerSession.isReadOnlyRoom, isTrue);
      await waitUntil(
        () => viewerSession.syncStatus == CollabSyncStatus.readOnly,
        description: 'viewer 状态为只读房间',
      );

      editor.controller.applyDisplayEdit('只读可接收', baseOffset: 5);
      await waitUntil(
        () => viewer.controller.displayText == '只读可接收',
        description: 'viewer 收到编辑者文本',
      );

      viewer.controller.applyDisplayEdit('只读可接收+本地草稿', baseOffset: 11);
      await settleMicrotasks(50);
      expect(viewer.controller.displayText, '只读可接收+本地草稿');
      expect(relay.updateMessagesFrom(viewer.relayClient), 0);
      expect(viewerSession.outboundUpdateCount, 0);
      // 编辑者不应看到 viewer 的本地草稿。
      expect(editor.controller.displayText, '只读可接收');
    });

    test(
      '服务端 42010 VIEWER_READ_ONLY 拒绝写 → 置只读并拉取权威 SyncStep1；其它错误不崩溃',
      () async {
        final relay = InMemoryYjsRelay();
        final scope = sharedSessionScope();
        final a = await createTestClient(
          relay: relay,
          scope: scope,
          userId: 'u_alice',
          displayName: '张三',
          fileStore: fileStore,
        );
        final session = newSession(a);
        addTearDown(() async {
          session.close();
          await a.transport.close();
          await a.disposeController();
          relay.dispose();
        });

        await session.start();
        await waitUntil(() => session.handshakeComplete, description: '握手完成');
        final step1Before = session.outboundSyncStep1Count;

        // 注入一条带 request_id 匹配的 viewer 拒绝响应。
        final lastSent = a.transport.sent.last;
        final requestId = lastSent['request_id'] as String?;
        a.transport.injectFrame(<String, dynamic>{
          'type': CollabFrameTypes.response,
          'channel': CollabFrameTypes.systemChannel,
          'request_id': ?requestId,
          'payload': <String, dynamic>{
            'code': CollabErrorCodes.viewerReadOnly,
            'msg': 'viewer cannot write draft sync',
            'data': <String, dynamic>{},
            'details': <String, dynamic>{'reason': 'VIEWER_READ_ONLY'},
          },
        });
        await waitUntil(
          () => session.isReadOnlyRoom && session.viewerRejectCount == 1,
          description: '识别 VIEWER_READ_ONLY 并置只读',
        );
        expect(session.isServerReadOnly, isTrue);
        await waitUntil(
          () => session.outboundSyncStep1Count > step1Before,
          description: '收到 42010 后补发一次权威 SyncStep1',
        );

        // 之后的本地编辑不再上传 Update。
        final updatesBefore = session.outboundUpdateCount;
        a.controller.applyDisplayEdit('只读后的本地草稿', baseOffset: 3);
        await settleMicrotasks(40);
        expect(session.outboundUpdateCount, updatesBefore);

        // 其它非 0 错误通知 lastSyncError，但不抛出。
        a.transport.injectFrame(<String, dynamic>{
          'type': CollabFrameTypes.response,
          'channel': CollabFrameTypes.systemChannel,
          'payload': <String, dynamic>{
            'code': 40001,
            'msg': 'room_key or session_id is required',
            'data': <String, dynamic>{},
          },
        });
        await waitUntil(
          () => (session.lastSyncError ?? '').contains('gateway_40001'),
          description: '记录其它 gateway 错误',
        );
      },
    );

    test('无关房间/损坏 base64/空 bin/未知 msgType 帧静默容错，不影响正常同步', () async {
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

      final payload = <String, dynamic>{
        'room_key': scope.roomKey,
        'session_id': scope.sessionId,
        'agent_id': 'main',
      };
      final frames = <Map<String, dynamic>>[
        // 损坏 base64
        <String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
          'bin': '!!!not-base64!!!',
        },
        // 空 bin
        <String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
          'bin': '',
        },
        <String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
        },
        // 未知 msgType
        <String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
          'bin': base64Encode(<int>[9, 1, 2]),
        },
        // 其它房间的帧
        <String, dynamic>{
          'type': CollabFrameTypes.sync,
          'channel': CollabFrameTypes.collabChannel,
          'payload': <String, dynamic>{'room_key': 'shared:other-room'},
          'bin': base64Encode(<int>[0, 0]),
        },
        // 损坏 Awareness
        <String, dynamic>{
          'type': CollabFrameTypes.awareness,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
          'bin': '!!!bad!!!',
        },
        <String, dynamic>{
          'type': CollabFrameTypes.awareness,
          'channel': CollabFrameTypes.collabChannel,
          'payload': payload,
          'bin': base64Encode(<int>[1, 0xFF, 0xFF, 0xFF]),
        },
        // 未知 type 与畸形 payload
        <String, dynamic>{
          'type': 'unknown.frame',
          'channel': 'system',
          'payload': 'not-a-map',
        },
        <String, dynamic>{
          'type': CollabFrameTypes.presence,
          'channel': CollabFrameTypes.presenceChannel,
          'payload': <String, dynamic>{'room_key': 'shared:other-room'},
        },
      ];
      for (final frame in frames) {
        a.transport.injectFrame(frame);
      }
      await settleMicrotasks(40);
      expect(aSession.malformedSyncCount, greaterThanOrEqualTo(2));
      expect(aSession.malformedAwarenessCount, greaterThanOrEqualTo(2));

      a.controller.applyDisplayEdit('仍可正常同步', baseOffset: 6);
      await waitUntil(
        () => b.controller.displayText == '仍可正常同步',
        description: '容错后其它房间/本房间正常同步不受影响',
      );
    });
  });
}
