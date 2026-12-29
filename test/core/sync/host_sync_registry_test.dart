import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/sync_engine_manager.dart';

import 'support/fake_sync_transport.dart';

void main() {
  test('HostSyncRegistry 按 hostId 隔离多 Host 游标与生命周期', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final cursorRepo = LocalReadCursorRepository(db);
    final registry = HostSyncRegistry(db: db);
    final transportA = FakeSyncTransport(connected: true);
    final transportB = FakeSyncTransport(connected: true);

    final engineA = registry.engineFor(
      'host-a',
      ownerUserKey: 'u1',
      transport: transportA,
      unsubscribeGrace: const Duration(milliseconds: 10),
    );
    final engineB = registry.engineFor(
      'host-b',
      ownerUserKey: 'u1',
      transport: transportB,
      unsubscribeGrace: const Duration(milliseconds: 10),
    );
    await engineA.initialize();
    await engineB.initialize();

    engineA.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transportA.sentOfType('sub.sync').isNotEmpty);
    await engineA.ingestFrame({
      'type': 'ev',
      'channel': 'sync',
      'payload': {
        'session_id': 's1',
        'agent_id': 'main',
        'channel_seq': 1,
        'last_cursor': 'host-a-cursor',
        'payload': {'type': 'agent', 'status': 'idle'},
      },
    });
    await engineA.flushPending();

    engineB.leaseManager.acquireSubscription(sessionId: 's1');
    await waitUntil(() => transportB.sentOfType('sub.sync').isNotEmpty);
    final bSub = transportB.sentOfType('sub.sync').first['payload'] as Map;
    expect(bSub.containsKey('cursor'), isFalse);

    expect(
      (await cursorRepo.getCursor(
        hostId: 'host-a',
        ownerUserKey: 'u1',
        sessionId: 's1',
        agentId: 'main',
      ))!.cursor,
      'host-a-cursor',
    );
    expect(
      await cursorRepo.getCursor(
        hostId: 'host-b',
        ownerUserKey: 'u1',
        sessionId: 's1',
        agentId: 'main',
      ),
      isNull,
    );
    expect(identical(engineA, engineB), isFalse);
    expect(registry.hostCount, 2);

    await registry.removeHost('host-a');
    expect(registry.engineById('host-a'), isNull);
    expect(registry.engineById('host-b'), engineB);
    await registry.dispose();
    await transportA.dispose();
    await transportB.dispose();
    await db.close();
  });
}
