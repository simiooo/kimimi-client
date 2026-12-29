import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/session_runtime_pool.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import 'support/fake_sync_transport.dart';

Map<String, dynamic> evFrame({
  required String sessionId,
  required int seq,
  required String cursor,
  required Map<String, dynamic> payload,
}) {
  return <String, dynamic>{
    'type': 'ev',
    'channel': 'sync',
    'payload': <String, dynamic>{
      'session_id': sessionId,
      'agent_id': 'main',
      'channel_seq': seq,
      'last_cursor': cursor,
      'payload': payload,
    },
  };
}

void main() {
  late AppDatabase db;
  late FakeSyncTransport transport;
  late SyncEngine engine;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    transport = FakeSyncTransport(connected: true);
    engine = SyncEngine(
      hostId: 'h1',
      ownerUserKey: 'u1',
      db: db,
      transport: transport,
      unsubscribeGrace: const Duration(milliseconds: 10),
    );
    await engine.initialize();
  });

  tearDown(() async {
    await engine.dispose();
    await transport.dispose();
    await db.close();
  });

  test('StrictMode 20 会话快速 acquire/release：保护项存活、上限恢复 ≤10、无泄漏订阅', () async {
    final pool = SessionRuntimePool(engine: engine, maxRuntimes: 10);
    final handles = <SessionRuntimeHandle>[];
    final allRuntimes = <SessionRuntime>[];
    for (var i = 0; i < 20; i++) {
      final handle = pool.acquire(sessionId: 's$i');
      handles.add(handle);
      allRuntimes.add(handle.runtime);
    }
    // 所有句柄都处于打开状态：全部受保护，允许暂时超容量
    expect(pool.runtimeCount, 20);
    expect(allRuntimes.every((r) => r.hasOpenHandles), isTrue);

    // 乱序并发 dispose 句柄（含重复 dispose 幂等校验）
    final order = <int>[];
    for (var i = 19; i >= 0; i--) {
      order.add(i);
    }
    for (var i = 0; i < order.length; i += 2) {
      final tmp = order[i];
      order[i] = order[order.length - 1 - i];
      order[order.length - 1 - i] = tmp;
    }
    await Future.wait(
      order.map((index) async {
        handles[index].dispose();
        handles[index].dispose();
      }),
    );
    await waitUntil(() => pool.runtimeCount <= 10);
    expect(pool.runtimeCount, 10);
    expect(allRuntimes.where((runtime) => !runtime.isDisposed).length, 10);
    expect(allRuntimes.where((runtime) => runtime.isDisposed).length, 10);
    expect(pool.runtimes.every((runtime) => !runtime.hasOpenHandles), isTrue);

    await waitUntil(
      () =>
          engine.leaseManager.activeSubscriptionCount == 10 &&
          engine.leaseManager.pendingUnsubscribeCount == 0 &&
          engine.leaseManager.pendingTimerCount == 0,
    );

    await pool.dispose();
    expect(pool.isDisposed, isTrue);
    expect(pool.runtimeCount, 0);
    await waitUntil(
      () =>
          engine.leaseManager.activeSubscriptionCount == 0 &&
          engine.leaseManager.pendingUnsubscribeCount == 0 &&
          engine.leaseManager.pendingTimerCount == 0,
    );
  });

  test('LRU 保护：租约句柄 / busy / 草稿 / 未决审批提问 不驱逐，解除保护后回落到容量上限', () async {
    final drafts = <String>{};
    final pool = SessionRuntimePool(
      engine: engine,
      maxRuntimes: 1,
      hasDraft: (sessionId) => drafts.contains(sessionId),
    );

    final hBusy = pool.acquire(sessionId: 'busy');
    await engine.ingestFrame(
      evFrame(
        sessionId: 'busy',
        seq: 1,
        cursor: 'c1',
        payload: {'type': 'agent', 'status': 'running'},
      ),
    );
    await waitUntil(() => hBusy.runtime.state.isAgentRunning);

    drafts.add('draft');
    final hDraft = pool.acquire(sessionId: 'draft');

    final hInteract = pool.acquire(sessionId: 'interact');
    await engine.ingestFrame(
      evFrame(
        sessionId: 'interact',
        seq: 1,
        cursor: 'c1',
        payload: {
          'type': 'interaction',
          'interaction_id': 'i1',
          'status': 'pending',
        },
      ),
    );
    await waitUntil(() => hInteract.runtime.hasPendingInteraction);

    expect(pool.runtimeCount, 3);
    expect(pool.isProtected(hBusy.runtime), isTrue);
    expect(pool.isProtected(hDraft.runtime), isTrue);
    expect(pool.isProtected(hInteract.runtime), isTrue);

    // 句柄全部释放，但保护条件仍在：不驱逐
    hBusy.dispose();
    hDraft.dispose();
    hInteract.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(pool.runtimeCount, 3);

    // 新会话句柄释放后被立即淘汰，保护项存活
    final hOther = pool.acquire(sessionId: 'other');
    expect(pool.runtimeCount, 4);
    hOther.dispose();
    await waitUntil(() => pool.runtimeCount == 3);
    expect(pool.runtimeFor('other'), isNull);
    expect(pool.runtimeFor('busy'), isNotNull);
    expect(pool.runtimeFor('draft'), isNotNull);
    expect(pool.runtimeFor('interact'), isNotNull);

    // 解除草稿保护 → 淘汰 draft
    final draftRuntime = pool.runtimeFor('draft')!;
    drafts.remove('draft');
    pool.evictIfNeeded();
    expect(pool.runtimeCount, 2);
    expect(draftRuntime.isDisposed, isTrue);

    // busy 结束流式输出 → 自动收敛到容量 1
    await engine.ingestFrame(
      evFrame(
        sessionId: 'busy',
        seq: 2,
        cursor: 'c2',
        payload: {'type': 'agent', 'status': 'idle'},
      ),
    );
    await waitUntil(() => pool.runtimeCount == 1);
    expect(pool.runtimeFor('busy'), isNull);
    expect(pool.runtimeFor('interact'), isNotNull);
    expect(hInteract.runtime.hasPendingInteraction, isTrue);

    // 未决提问结束后解除保护；新会话 acquire 后回收旧的无保护 runtime
    await engine.ingestFrame(
      evFrame(
        sessionId: 'interact',
        seq: 2,
        cursor: 'c2',
        payload: {
          'type': 'interaction',
          'interaction_id': 'i1',
          'status': 'ended',
        },
      ),
    );
    await waitUntil(() => !hInteract.runtime.hasPendingInteraction);
    expect(pool.runtimeCount, 1);

    final hNext = pool.acquire(sessionId: 'next');
    expect(pool.runtimeCount, 1);
    expect(pool.runtimeFor('interact'), isNull);
    expect(pool.runtimeFor('next'), isNotNull);
    hNext.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(pool.runtimeCount, 1);

    await pool.dispose();
  });

  test('SessionRuntime 消费 ev / 快照 / 乐观消息状态机', () async {
    final pool = SessionRuntimePool(engine: engine, maxRuntimes: 3);
    final handle = pool.acquire(sessionId: 's1');
    final runtime = handle.runtime;
    final emissions = <ConversationState>[];
    final sub = runtime.stateStream.listen(emissions.add);

    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 1,
        cursor: 'c1',
        payload: {'type': 'agent', 'status': 'running'},
      ),
    );
    await waitUntil(() => runtime.state.isAgentRunning);
    expect(runtime.isBusy, isTrue);

    runtime.applyOptimistic(
      const OptimisticMessage(promptId: 'p1', text: 'hello', createdAtMs: 1),
    );
    expect(runtime.state.optimistic, hasLength(1));
    runtime.applyCommitResult(
      'p1',
      const PromptCommitAck(
        promptId: 'p1',
        acceptedAs: 'turn',
        submitted: true,
      ),
      nowMs: 2,
    );
    expect(
      runtime.state.optimistic.single.deliveryState,
      OptimisticDeliveryState.submitted,
    );
    expect(runtime.state.optimistic.single.acceptedAs, 'turn');

    await engine.ingestFrame({
      'type': 'sync.snapshot',
      'channel': 'sync',
      'payload': {
        'session_id': 's1',
        'agent_id': 'main',
        'epoch': 'e1',
        'base_seq': 5,
        'cursor': 'c5',
        'head_marker': {'cursor': 'c5', 'updated_at_ms': 1},
        'turns': <dynamic>[],
        'has_more': false,
        'states': {
          'agent': {'status': 'idle'},
        },
      },
    });
    await waitUntil(() => !runtime.state.isAgentRunning);
    expect(runtime.state.optimistic, hasLength(1));
    expect(emissions, isNotEmpty);
    expect(runtime.activeLease.isDisposed, isFalse);
    await sub.cancel();
    handle.dispose();
    await pool.dispose();
  });

  test('不同 agentId 独立绑定且不串事件', () async {
    final pool = SessionRuntimePool(engine: engine, maxRuntimes: 3);
    final mainHandle = pool.acquire(sessionId: 's1', agentId: 'main');
    final sideHandle = pool.acquire(sessionId: 's1', agentId: 'btw1');
    expect(pool.runtimeCount, 2);
    await engine.ingestFrame({
      'type': 'ev',
      'channel': 'sync',
      'payload': {
        'session_id': 's1',
        'agent_id': 'btw1',
        'channel_seq': 1,
        'last_cursor': 'side-c1',
        'payload': {'type': 'agent', 'status': 'running'},
      },
    });
    await waitUntil(() => sideHandle.runtime.state.isAgentRunning);
    expect(mainHandle.runtime.state.isAgentRunning, isFalse);
    mainHandle.dispose();
    sideHandle.dispose();
    await pool.dispose();
  });
}
