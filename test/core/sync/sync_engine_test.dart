import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/sync_engine.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

import 'support/fake_sync_transport.dart';

Map<String, dynamic> evFrame({
  required String sessionId,
  required int seq,
  required String cursor,
  required Map<String, dynamic> payload,
  String agentId = 'main',
}) {
  return <String, dynamic>{
    'type': 'ev',
    'channel': 'sync',
    'payload': <String, dynamic>{
      'session_id': sessionId,
      'agent_id': agentId,
      'channel_seq': seq,
      'last_cursor': cursor,
      'payload': payload,
    },
  };
}

void main() {
  late AppDatabase db;
  late LocalReadCursorRepository cursorRepo;
  late LocalOutboxRepository outboxRepo;
  final transports = <FakeSyncTransport>[];
  final engines = <SyncEngine>[];

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cursorRepo = LocalReadCursorRepository(db);
    outboxRepo = LocalOutboxRepository(db);
  });

  tearDown(() async {
    for (final engine in engines) {
      await engine.dispose();
    }
    engines.clear();
    for (final transport in transports) {
      await transport.dispose();
    }
    transports.clear();
    await db.close();
  });

  FakeSyncTransport newTransport({bool connected = true}) {
    final transport = FakeSyncTransport(connected: connected);
    transports.add(transport);
    return transport;
  }

  SyncEngine newEngine(
    FakeSyncTransport transport, {
    SyncListFetcher? listFetcher,
    Duration grace = const Duration(milliseconds: 10),
    String hostId = 'h1',
  }) {
    final engine = SyncEngine(
      hostId: hostId,
      ownerUserKey: 'u1',
      db: db,
      transport: transport,
      listFetcher: listFetcher,
      unsubscribeGrace: grace,
    );
    engines.add(engine);
    return engine;
  }

  test('ev 按 channel_seq 去重、跳号触发重订恢复、catchup 补齐并持久化不透明游标', () async {
    final transport = newTransport();
    final engine = newEngine(transport);
    await engine.initialize();
    final events = <SessionStreamEvent>[];
    final recoveries = <SyncRecoveryNotice>[];
    final eventSub = engine.eventBus.listen(events.add);
    final recoverySub = engine.recoveryNotices.listen(recoveries.add);

    final lease = engine.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);
    expect(
      (transport.sentOfType('sub.sync').first['payload'] as Map).containsKey(
        'cursor',
      ),
      isFalse,
    );

    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 1,
        cursor: 'cur-1',
        payload: {'type': 'agent', 'status': 'running'},
      ),
    );
    // 重放相同 channel_seq：丢弃并计入 dedupCount，游标不倒退
    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 1,
        cursor: 'cur-stale',
        payload: {'type': 'agent', 'status': 'running'},
      ),
    );
    expect(events.length, 1);
    expect(events.first.channelSeq, 1);
    expect(events.first.payload['type'], 'agent');
    expect(engine.dedupCount, 1);

    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 2,
        cursor: 'cur-2',
        payload: {'type': 'item.delta', 'item_id': 'i2'},
      ),
    );
    expect(events.length, 2);
    await engine.flushPending();
    expect(
      (await cursorRepo.getCursor(
        hostId: 'h1',
        ownerUserKey: 'u1',
        sessionId: 's1',
        agentId: 'main',
      ))!.cursor,
      'cur-2',
    );

    transport.sentFrames.clear();
    // 跳号：seq=4 期望 seq=3 → 不静默跳号、不应用、触发重订与 digest
    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 4,
        cursor: 'cur-4',
        payload: {'type': 'item.delta', 'item_id': 'i4'},
      ),
    );
    expect(events.length, 2);
    expect(engine.gapCount, 1);
    expect(recoveries.single.kind, SyncRecoveryKind.gapDetected);
    await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);
    final resub = transport.sentOfType('sub.sync').last['payload'] as Map;
    expect(resub['session_id'], 's1');
    expect(resub['cursor'], 'cur-2');
    expect(transport.digestRequests, greaterThanOrEqualTo(1));

    await engine.ingestFrame({
      'type': 'sync.catchup',
      'channel': 'sync',
      'payload': {
        'session_id': 's1',
        'agent_id': 'main',
        'events': [
          {
            'seq': 3,
            'cursor': 'cur-3',
            'type': 'agent',
            'payload': {'status': 'idle'},
          },
          {
            'seq': 4,
            'cursor': 'cur-4',
            'type': 'item.ended',
            'payload': {'item_id': 'i4'},
          },
        ],
        'cursor': 'cur-4',
        'head_marker': {'cursor': 'cur-4', 'updated_at_ms': 42},
      },
    });
    await waitUntil(() => events.length == 4);
    expect(events[2].channelSeq, 3);
    expect(events[2].payload['type'], 'agent');
    expect(events[3].channelSeq, 4);
    expect(events[3].payload['type'], 'item.ended');
    await engine.flushPending();
    final row = await cursorRepo.getCursor(
      hostId: 'h1',
      ownerUserKey: 'u1',
      sessionId: 's1',
      agentId: 'main',
    );
    expect(row!.cursor, 'cur-4');
    expect(row.headMarkerJson, contains('"updated_at_ms":42'));

    lease.dispose();
    await eventSub.cancel();
    await recoverySub.cancel();
  });

  test('sync.snapshot 竞态缓冲：3 条 ev 中 1 条在快照内，不丢不重', () async {
    final transport = newTransport();
    final engine = newEngine(transport);
    await engine.initialize();
    final streamEvents = <SessionStreamEvent>[];
    final snapshots = <SessionSnapshotEvent>[];
    final sub = engine.sessionEvents.listen((event) {
      if (event is SessionStreamEvent) streamEvents.add(event);
      if (event is SessionSnapshotEvent) snapshots.add(event);
    });
    engine.leaseManager.acquireSubscription(sessionId: 's2');
    await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);

    await engine.ingestFrame({
      'type': 'sync.ready',
      'channel': 'sync',
      'payload': {
        'session_id': 's2',
        'agent_id': 'main',
        'mode': 'snapshot',
        'cursor': 'c0',
        'head_marker': {'cursor': 'c0', 'updated_at_ms': 1},
      },
    });
    for (final seq in [10, 11, 12]) {
      await engine.ingestFrame(
        evFrame(
          sessionId: 's2',
          seq: seq,
          cursor: 'c$seq',
          payload: {'type': 'item.delta', 'item_id': 'i$seq'},
        ),
      );
    }
    expect(streamEvents, isEmpty);
    expect(snapshots, isEmpty);

    await engine.ingestFrame({
      'type': 'sync.snapshot',
      'channel': 'sync',
      'payload': {
        'session_id': 's2',
        'agent_id': 'main',
        'epoch': 'epoch-1',
        'base_seq': 11,
        'cursor': 'c11',
        'head_marker': {'cursor': 'c11', 'updated_at_ms': 2},
        'turns': [
          {'turn_id': 't-old'},
        ],
        'has_more': false,
        'states': {
          'agent': {'status': 'idle'},
        },
      },
    });
    await Future<void>.delayed(Duration.zero);
    expect(snapshots, hasLength(1));
    expect(snapshots.single.epoch, 'epoch-1');
    expect(snapshots.single.baseSeq, 11);
    expect(snapshots.single.turns, hasLength(1));
    expect(streamEvents, hasLength(1));
    expect(streamEvents.single.channelSeq, 12);
    expect(streamEvents.single.payload['item_id'], 'i12');

    await engine.ingestFrame(
      evFrame(
        sessionId: 's2',
        seq: 13,
        cursor: 'c13',
        payload: {'type': 'item.delta', 'item_id': 'i13'},
      ),
    );
    expect(streamEvents, hasLength(2));
    expect(streamEvents.last.channelSeq, 13);
    await engine.flushPending();
    expect(
      (await cursorRepo.getCursor(
        hostId: 'h1',
        ownerUserKey: 'u1',
        sessionId: 's2',
        agentId: 'main',
      ))!.cursor,
      'c13',
    );
    await sub.cancel();
  });

  test(
    'reset_required 清游标并重发不带 cursor 的 sub.sync；digest_ack reset 同理',
    () async {
      final transport = newTransport();
      final engine = newEngine(transport);
      await engine.initialize();
      final recoveries = <SyncRecoveryNotice>[];
      final recoverySub = engine.recoveryNotices.listen(recoveries.add);
      final lease = engine.leaseManager.acquireSubscription(sessionId: 's1');
      await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);
      await engine.ingestFrame(
        evFrame(
          sessionId: 's1',
          seq: 1,
          cursor: 'cur-old',
          payload: {'type': 'agent', 'status': 'running'},
        ),
      );
      await engine.flushPending();
      expect(
        (await cursorRepo.getCursor(
          hostId: 'h1',
          ownerUserKey: 'u1',
          sessionId: 's1',
          agentId: 'main',
        ))!.cursor,
        'cur-old',
      );

      transport.sentFrames.clear();
      await engine.ingestFrame({
        'type': 'sync.reset_required',
        'channel': 'sync',
        'payload': {
          'session_id': 's1',
          'agent_id': 'main',
          'reason': 'epoch_changed',
        },
      });
      await engine.flushPending();
      expect(recoveries.single.kind, SyncRecoveryKind.resetRequired);
      expect(recoveries.single.reason, 'epoch_changed');
      final resub = transport.sentOfType('sub.sync');
      expect(resub, hasLength(1));
      final payload = resub.single['payload'] as Map;
      expect(payload['session_id'], 's1');
      expect(payload.containsKey('cursor'), isFalse);
      expect(
        await cursorRepo.getCursor(
          hostId: 'h1',
          ownerUserKey: 'u1',
          sessionId: 's1',
          agentId: 'main',
        ),
        isNull,
      );

      transport.sentFrames.clear();
      await engine.ingestFrame({
        'type': 'digest_ack',
        'channel': 'sync',
        'payload': {
          'ok': true,
          'reset_channels': [
            {'session_id': 's3', 'agent_id': 'main'},
          ],
          'list_reset': false,
        },
      });
      expect(
        recoveries.map((n) => n.kind),
        contains(SyncRecoveryKind.digestReset),
      );
      final s3Resub = transport
          .sentOfType('sub.sync')
          .where((f) => (f['payload'] as Map)['session_id'] == 's3');
      expect(s3Resub, hasLength(1));
      expect((s3Resub.single['payload'] as Map).containsKey('cursor'), isFalse);

      lease.dispose();
      await recoverySub.cancel();
    },
  );

  test('持久化游标：dispose 重建新实例后 sub.sync 携带上次 last_cursor，A 类表不受影响', () async {
    final transport1 = newTransport();
    final engine1 = newEngine(transport1);
    await engine1.initialize();
    final inserted = await outboxRepo.enqueue(
      hostId: 'h1',
      promptId: 'p-asset',
      ownerUserKey: 'u1',
      scopeKey: 's:s1:a:main',
      firstPayloadSource: OutboxPayloadSources.fixedPayload,
      frozenPayloadJson: '{}',
      nowMs: 1,
    );
    expect(inserted, isTrue);
    final lease1 = engine1.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transport1.sentOfType('sub.sync').isNotEmpty);
    await engine1.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 7,
        cursor: 'opaque-persisted',
        payload: {'type': 'agent', 'status': 'idle'},
      ),
    );
    await engine1.flushPending();
    lease1.dispose();
    await engine1.dispose();
    engines.remove(engine1);

    final transport2 = newTransport();
    final engine2 = newEngine(transport2);
    await engine2.initialize();
    engine2.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transport2.sentOfType('sub.sync').isNotEmpty);
    final payload = transport2.sentOfType('sub.sync').first['payload'] as Map;
    expect(payload['session_id'], 's1');
    expect(payload['cursor'], 'opaque-persisted');
    final outboxRow = await outboxRepo.getByPromptId(
      hostId: 'h1',
      promptId: 'p-asset',
    );
    expect(outboxRow, isNotNull);
  });

  test(
    'session_summary / read_state / access.revoked 与类型化 gatewayEvents',
    () async {
      final transport = newTransport();
      final engine = newEngine(transport);
      await engine.initialize();
      final summaries = <SessionSummaryUpdatedEvent>[];
      final readStates = <ReadStateEvent>[];
      final revoked = <AccessRevokedEvent>[];
      final gatewayEvents = <GatewayEvent>[];
      final s1 = engine.summaryUpdates.listen(summaries.add);
      final s2 = engine.readStateUpdates.listen(readStates.add);
      final s3 = engine.accessRevokedEvents.listen(revoked.add);
      final s4 = engine.gatewayEvents.listen(gatewayEvents.add);
      final lease = engine.leaseManager.acquireSubscription(sessionId: 's9');
      await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);
      await engine.ingestFrame(
        evFrame(
          sessionId: 's9',
          seq: 1,
          cursor: 'cur-9',
          payload: {'type': 'agent', 'status': 'idle'},
        ),
      );
      await engine.flushPending();

      await engine.ingestFrame({
        'type': 'session_summary.updated',
        'channel': 'sync',
        'payload': {
          'session_id': 's9',
          'summary': {
            'title': 'Title9',
            'workspace_id': 'w9',
            'updated_at_ms': 123,
          },
        },
      });
      await engine.ingestFrame({
        'type': 'read_state',
        'channel': 'sync',
        'payload': {'session_id': 's9', 'last_read_at_ms': 99, 'unread': false},
      });
      await waitUntil(() => summaries.isNotEmpty && readStates.isNotEmpty);
      expect(summaries.single.sessionId, 's9');
      expect(summaries.single.summary['title'], 'Title9');
      expect(readStates.single.lastReadAtMs, 99);
      expect(readStates.single.unread, isFalse);
      await engine.flushPending();
      final cached =
          await (db.select(
                db.cachedSessions,
              )..where((t) => t.hostId.equals('h1') & t.sessionId.equals('s9')))
              .getSingleOrNull();
      expect(cached, isNotNull);
      expect(cached!.title, 'Title9');
      expect(cached.payloadJson, contains('Title9'));

      await engine.ingestFrame({
        'type': 'prompt_delivery',
        'channel': 'sync',
        'payload': {
          'prompt_id': 'p1',
          'session_id': 's9',
          'state': 'failed',
          'accepted_as': 'turn',
          'delivery_state': 'failed',
          'error': {'code': 42012, 'message': 'no perm', 'retryable': false},
        },
      });
      await engine.ingestFrame({
        'type': 'interaction_decided',
        'channel': 'sync',
        'payload': {
          'session_id': 's9',
          'interaction_id': 'int1',
          'outcome': 'approved',
          'decided_by': 'u2',
          'decided_at_ms': 55,
        },
      });
      await engine.ingestFrame({
        'type': 'draft.bound',
        'channel': 'sync',
        'payload': {'draft_ulid': 'd1', 'session_id': 's9'},
      });
      await engine.ingestFrame({
        'type': 'draft.expired_restored',
        'channel': 'sync',
        'payload': {
          'prompt_id': 'p-exp',
          'session_id': 's9',
          'content_preview': 'preview',
          'restored_at_ms': 77,
        },
      });
      await engine.ingestFrame({
        'type': 'stop.completed',
        'channel': 'sync',
        'payload': {
          'session_id': 's9',
          'scope': 'all_pending',
          'withdrawn_count': 2,
          'withdrawn_prompt_ids': ['p1', 'p2'],
        },
      });
      await engine.ingestFrame({
        'type': 'side_chat.added',
        'channel': 'sync',
        'payload': {'session_id': 's9', 'agent_id': 'btw1', 'title': 'side'},
      });
      await engine.ingestFrame({
        'type': 'queue_stale_flags',
        'channel': 'sync',
        'payload': {
          'session_id': 's9',
          'items': [
            {'prompt_id': 'p1', 'stale': true, 'waited_ms': 60000},
          ],
        },
      });
      await engine.ingestFrame({
        'type': 'job.updated',
        'channel': 'sync',
        'payload': {
          'job_id': 'j1',
          'kind': 'compact',
          'state': 'running',
          'progress': {'current': 1, 'total': 2},
        },
      });
      await waitUntil(() => gatewayEvents.length >= 9);
      final delivery = gatewayEvents.whereType<PromptDeliveryEvent>().single;
      expect(delivery.errorCode, 42012);
      expect(delivery.retryable, isFalse);
      final decided = gatewayEvents.whereType<InteractionDecidedEvent>().single;
      expect(decided.outcome, 'approved');
      expect(decided.decidedBy, 'u2');
      expect(gatewayEvents.whereType<DraftBoundEvent>().single.draftUlid, 'd1');
      expect(
        gatewayEvents
            .whereType<DraftExpiredRestoredEvent>()
            .single
            .contentPreview,
        'preview',
      );
      expect(
        gatewayEvents.whereType<StopCompletedEvent>().single.withdrawnPromptIds,
        ['p1', 'p2'],
      );
      expect(
        gatewayEvents.whereType<SideChatAddedEvent>().single.agentId,
        'btw1',
      );
      expect(
        gatewayEvents
            .whereType<QueueStaleFlagsEvent>()
            .single
            .items
            .single
            .stale,
        isTrue,
      );
      expect(gatewayEvents.whereType<JobUpdatedEvent>().single.jobId, 'j1');

      transport.sentFrames.clear();
      await engine.ingestFrame({
        'type': 'access.revoked',
        'channel': 'sync',
        'payload': {
          'scope': 'session',
          'session_id': 's9',
          'reason': 'removed',
        },
      });
      await waitUntil(() => revoked.isNotEmpty);
      expect(revoked.single.scope, AccessRevokedScope.session);
      expect(revoked.single.reason, 'removed');
      await engine.flushPending();
      expect(engine.leaseManager.hasActiveSubscription('s9', 'main'), isFalse);
      expect(
        transport
            .sentOfType('unsub')
            .where((f) => (f['payload'] as Map)['session_id'] == 's9'),
        hasLength(1),
      );
      expect(
        await cursorRepo.getCursor(
          hostId: 'h1',
          ownerUserKey: 'u1',
          sessionId: 's9',
          agentId: 'main',
        ),
        isNull,
      );
      expect(
        await (db.select(db.cachedSessions)
              ..where((t) => t.hostId.equals('h1') & t.sessionId.equals('s9')))
            .getSingleOrNull(),
        isNull,
      );
      lease.dispose();
      await s1.cancel();
      await s2.cancel();
      await s3.cancel();
      await s4.cancel();
    },
  );

  test('列表 list_rev 增量合并、reset_required 全量拉取、B 类清空不碰 A 类、单飞去重', () async {
    final sinceRevs = <int>[];
    late Future<Map<String, dynamic>> Function({
      required int sinceRev,
      String? cursor,
    })
    handler;
    final transport = newTransport();
    final engine = newEngine(
      transport,
      listFetcher: ({required int sinceRev, String? cursor}) {
        sinceRevs.add(sinceRev);
        return handler(sinceRev: sinceRev, cursor: cursor);
      },
    );
    await engine.initialize();

    // A 类用户资产
    await outboxRepo.enqueue(
      hostId: 'h1',
      promptId: 'p-keep',
      ownerUserKey: 'u1',
      scopeKey: 's:s1:a:main',
      firstPayloadSource: OutboxPayloadSources.fixedPayload,
      frozenPayloadJson: '{}',
      nowMs: 1,
    );
    // 预置陈旧 B 类缓存
    await db
        .into(db.cachedSessions)
        .insertOnConflictUpdate(
          const CachedSessionsCompanion(
            hostId: Value('h1'),
            sessionId: Value('s-stale'),
            workspaceId: Value('w1'),
            title: Value('stale'),
            payloadJson: Value('{}'),
            listRev: Value(0),
            updatedAtMs: Value(1),
          ),
        );

    var resetReturned = false;
    handler = ({required int sinceRev, String? cursor}) async {
      if (!resetReturned) {
        resetReturned = true;
        return {'changes': <dynamic>[], 'next_rev': 0, 'reset_required': true};
      }
      if (sinceRev == 0) {
        return {
          'changes': [
            {
              'entity': 'session',
              'op': 'upsert',
              'rev': 1,
              'id': 's-full',
              'workspace_id': 'w1',
              'data': {'title': 'Full', 'workspace_id': 'w1'},
            },
            {
              'entity': 'project',
              'op': 'upsert',
              'rev': 2,
              'id': 'w1',
              'data': {'name': 'Workspace'},
            },
          ],
          'next_rev': 2,
          'reset_required': false,
        };
      }
      return {
        'changes': [
          {
            'entity': 'session',
            'op': 'upsert',
            'rev': 3,
            'id': 's-inc',
            'data': {'title': 'Incremental', 'workspace_id': 'w1'},
          },
          {'entity': 'session', 'op': 'delete', 'rev': 4, 'id': 's-full'},
        ],
        'next_rev': 4,
        'reset_required': false,
      };
    };
    await engine.refreshList();
    expect(sinceRevs, [0, 0]);
    expect(engine.listRev, 2);
    final stale = await (db.select(
      db.cachedSessions,
    )..where((t) => t.sessionId.equals('s-stale'))).getSingleOrNull();
    expect(stale, isNull);
    final full = await (db.select(
      db.cachedSessions,
    )..where((t) => t.sessionId.equals('s-full'))).getSingleOrNull();
    expect(full, isNotNull);
    expect(full!.title, 'Full');
    expect(
      await (db.select(
        db.cachedProjects,
      )..where((t) => t.workspaceId.equals('w1'))).getSingleOrNull(),
      isNotNull,
    );
    final kept = await outboxRepo.getByPromptId(
      hostId: 'h1',
      promptId: 'p-keep',
    );
    expect(kept, isNotNull);
    final setting = await SettingsRepository(db).getSetting(
      key: SyncEngine.listRevSettingKey,
      ownerUserKey: 'u1',
      hostId: 'h1',
    );
    expect(setting, '2');

    await engine.refreshList();
    expect(sinceRevs.last, 2);
    expect(engine.listRev, 4);
    expect(
      await (db.select(
        db.cachedSessions,
      )..where((t) => t.sessionId.equals('s-full'))).getSingleOrNull(),
      isNull,
    );
    final incremental = await (db.select(
      db.cachedSessions,
    )..where((t) => t.sessionId.equals('s-inc'))).getSingleOrNull();
    expect(incremental, isNotNull);
    expect(incremental!.title, 'Incremental');

    // digest_ack.list_reset 触发 forceFull（清 B 类、since_rev=0），A 类仍在
    sinceRevs.clear();
    handler = ({required int sinceRev, String? cursor}) async => {
      'changes': <dynamic>[],
      'next_rev': 0,
      'reset_required': false,
    };
    await engine.ingestFrame({
      'type': 'digest_ack',
      'channel': 'sync',
      'payload': {'ok': true, 'list_reset': true},
    });
    await waitUntil(() => sinceRevs.isNotEmpty);
    await engine.flushPending();
    expect(sinceRevs.first, 0);
    expect(
      await (db.select(
        db.cachedSessions,
      )..where((t) => t.hostId.equals('h1'))).get(),
      isEmpty,
    );
    expect(
      await outboxRepo.getByPromptId(hostId: 'h1', promptId: 'p-keep'),
      isNotNull,
    );

    // 单飞去重：并发 refreshList 只触发一次 fetcher
    var calls = 0;
    final gate = Completer<Map<String, dynamic>>();
    handler = ({required int sinceRev, String? cursor}) {
      calls++;
      return gate.future;
    };
    final f1 = engine.refreshList();
    final f2 = engine.refreshList();
    await waitUntil(() => calls == 1);
    gate.complete({
      'changes': <dynamic>[],
      'next_rev': 0,
      'reset_required': false,
    });
    await Future.wait([f1, f2]);
    expect(calls, 1);

    // 新实例 initialize 读取持久化 list_rev
    handler = ({required int sinceRev, String? cursor}) async => {
      'changes': <dynamic>[],
      'next_rev': 0,
      'reset_required': false,
    };
    await engine.refreshList(forceFull: false);
    final savedRev = engine.listRev;
    final engine2 = newEngine(
      newTransport(),
      listFetcher: ({required int sinceRev, String? cursor}) async => {
        'changes': <dynamic>[],
        'next_rev': sinceRev,
        'reset_required': false,
      },
    );
    await engine2.initialize();
    expect(engine2.listRev, savedRev);
  });

  test('重连后重放活跃 sub.sync（带最新 cursor）与 sync.digest，离线清理待退订 Timer', () async {
    final transport = newTransport(connected: false);
    final engine = newEngine(transport);
    await engine.initialize();
    transport.emitOnline();
    await Future<void>.delayed(Duration.zero);
    final lease = engine.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);
    await engine.ingestFrame(
      evFrame(
        sessionId: 's1',
        seq: 1,
        cursor: 'cur-live',
        payload: {'type': 'agent', 'status': 'idle'},
      ),
    );

    // 一个归零待退订的条目
    final pending = engine.leaseManager.acquireSubscription(sessionId: 's2');
    pending.dispose();
    expect(engine.leaseManager.pendingTimerCount, 1);

    transport.emitOffline();
    await waitUntil(() => !transport.connected);
    await Future<void>.delayed(Duration.zero);
    // 断开清理待退订 Timer，保留活跃租约
    expect(engine.leaseManager.pendingTimerCount, 0);
    expect(engine.leaseManager.activeSubscriptionCount, 1);

    transport.sentFrames.clear();
    final digestBefore = transport.digestRequests;
    transport.emitOnline();
    await waitUntil(
      () =>
          transport.sentOfType('sub.sync').isNotEmpty &&
          transport.digestRequests > digestBefore,
    );
    final replay = transport.sentOfType('sub.sync').single['payload'] as Map;
    expect(replay['session_id'], 's1');
    expect(replay['cursor'], 'cur-live');
    expect(
      transport
          .sentOfType('sub.sync')
          .where((f) => (f['payload'] as Map)['session_id'] == 's2'),
      isEmpty,
    );
    lease.dispose();
  });

  test('delta 模式下 sync.ready.states 在 catchup 后回放为状态事件', () async {
    final transport = newTransport();
    final engine = newEngine(transport);
    await engine.initialize();
    final events = <SessionStreamEvent>[];
    final sub = engine.eventBus.listen(events.add);
    addTearDown(sub.cancel);

    final lease = engine.leaseManager.acquireSubscription(sessionId: 's1');
    addTearDown(lease.dispose);
    await waitUntil(() => transport.sentOfType('sub.sync').isNotEmpty);

    await engine.ingestFrame(<String, dynamic>{
      'type': 'sync.ready',
      'channel': 'sync',
      'payload': <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'mode': 'delta',
        'cursor': 'cur-1',
        'epoch': 'ep1',
        'current_seq': 1,
        'states': <String, dynamic>{
          'agent': <String, dynamic>{
            'status': 'idle',
            'model': 'kimi-code/k3',
            'thinking': 'high',
            'permission_mode': 'auto',
          },
        },
      },
    });
    await engine.ingestFrame(<String, dynamic>{
      'type': 'sync.catchup',
      'channel': 'sync',
      'payload': <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'cursor': 'cur-1',
        'events': <Map<String, dynamic>>[],
      },
    });

    final agentEvents = events.where((e) => e.payload['type'] == 'agent');
    expect(agentEvents, isNotEmpty);
    expect(agentEvents.last.payload['model'], 'kimi-code/k3');
    expect(agentEvents.last.payload['permission_mode'], 'auto');
    expect(agentEvents.last.channelSeq, isNull);
  });
}
