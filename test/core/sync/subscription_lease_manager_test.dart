import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/sync/subscription_lease_manager.dart';

import 'support/fake_sync_transport.dart';

class _Harness {
  _Harness({Duration grace = const Duration(milliseconds: 20)}) {
    manager = SubscriptionLeaseManager(
      isConnected: () => connected,
      sendFrame: (frame) {
        if (!connected) return false;
        sent.add(Map<String, dynamic>.from(frame));
        return true;
      },
      unsubscribeGrace: grace,
      cursorProvider: (sessionId, agentId) => cursors['$sessionId::$agentId'],
    );
  }

  bool connected = true;
  final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];
  final Map<String, String?> cursors = <String, String?>{};
  late final SubscriptionLeaseManager manager;

  List<Map<String, dynamic>> ofType(String type) =>
      sent.where((frame) => frame['type'] == type).toList(growable: false);
}

void main() {
  test('引用计数：2 个句柄只发 1 次 sub.sync，释放 1 个不发 unsub，宽限期内重获不重订', () async {
    final h = _Harness();
    final lease1 = h.manager.acquireSubscription(sessionId: 's1');
    final lease2 = h.manager.acquireSubscription(sessionId: 's1');
    expect(h.ofType('sub.sync').length, 1);
    final payload = h.ofType('sub.sync').first['payload'] as Map;
    expect(payload['session_id'], 's1');
    expect(payload['agent_id'], 'main');
    expect(payload.containsKey('cursor'), isFalse);
    expect(h.manager.refCountFor('s1', 'main'), 2);
    expect(h.manager.activeSubscriptionCount, 1);

    lease1.dispose();
    lease1.dispose(); // 幂等
    expect(h.ofType('unsub'), isEmpty);
    expect(h.manager.refCountFor('s1', 'main'), 1);
    expect(h.manager.pendingTimerCount, 0);

    lease2.dispose();
    expect(h.manager.refCountFor('s1', 'main'), 0);
    expect(h.manager.pendingTimerCount, 1);
    expect(h.ofType('unsub'), isEmpty);

    // 宽限期内重新 acquire：取消退订、不重发 sub.sync
    final lease3 = h.manager.acquireSubscription(sessionId: 's1');
    expect(h.manager.pendingTimerCount, 0);
    expect(h.ofType('sub.sync').length, 1);
    expect(h.ofType('unsub'), isEmpty);
    expect(h.manager.refCountFor('s1', 'main'), 1);

    lease3.dispose();
    // 延迟窗口过后发 unsub，且是唯一一次
    await waitUntil(() => h.ofType('unsub').isNotEmpty);
    expect(h.ofType('unsub').length, 1);
    final unsubPayload = h.ofType('unsub').first['payload'] as Map;
    expect(unsubPayload['session_id'], 's1');
    expect(h.manager.activeSubscriptionCount, 0);
    expect(h.manager.pendingUnsubscribeCount, 0);
    expect(h.manager.pendingTimerCount, 0);
    h.manager.dispose();
  });

  test('断开清理待退订 Timer，重连只重订活跃租约并携带最新 cursor', () async {
    final h = _Harness();
    h.cursors['s2::main'] = 'opaque-1';
    final active = h.manager.acquireSubscription(sessionId: 's2');
    expect(h.ofType('sub.sync').length, 1);
    expect(
      (h.ofType('sub.sync').first['payload'] as Map)['cursor'],
      'opaque-1',
    );

    // 归零待退订条目
    final pending = h.manager.acquireSubscription(sessionId: 's3');
    pending.dispose();
    expect(h.manager.pendingTimerCount, 1);

    h.connected = false;
    h.manager.handleConnectionLost();
    expect(h.manager.pendingTimerCount, 0);
    expect(h.manager.activeSubscriptionCount, 1);
    expect(h.manager.pendingUnsubscribeCount, 0);
    h.sent.clear();
    // 死连接不发送任何帧
    h.manager.resubscribe(sessionId: 's2', agentId: 'main');
    expect(h.ofType('sub.sync'), isEmpty);

    h.connected = true;
    h.cursors['s2::main'] = 'opaque-2';
    h.sent.clear();
    await h.manager.handleConnectionRestored();
    expect(h.ofType('sub.sync').length, 1);
    final replay = h.ofType('sub.sync').first['payload'] as Map;
    expect(replay['session_id'], 's2');
    expect(replay['cursor'], 'opaque-2');
    // 已归零条目不再重订
    expect(
      h
          .ofType('sub.sync')
          .where((f) => (f['payload'] as Map)['session_id'] == 's3'),
      isEmpty,
    );
    active.dispose();
    await waitUntil(() => h.ofType('unsub').isNotEmpty);
    h.manager.dispose();
  });

  test('StrictMode 快速建销 100 个句柄后活跃订阅为 0 且无残留 Timer', () async {
    final h = _Harness(grace: const Duration(milliseconds: 10));
    final leases = <SubscriptionLease>[];
    for (var i = 0; i < 100; i++) {
      leases.add(h.manager.acquireSubscription(sessionId: 's$i'));
    }
    expect(h.manager.activeSubscriptionCount, 100);
    expect(h.ofType('sub.sync').length, 100);
    // 反序并发乱序 dispose，并重复 dispose 验证幂等
    final futures = <Future<void>>[];
    for (var i = leases.length - 1; i >= 0; i--) {
      futures.add(
        Future<void>.sync(() {
          leases[i].dispose();
          leases[i].dispose();
        }),
      );
    }
    await Future.wait(futures);
    await waitUntil(
      () =>
          h.manager.activeSubscriptionCount == 0 &&
          h.manager.pendingUnsubscribeCount == 0 &&
          h.manager.pendingTimerCount == 0,
    );
    expect(h.ofType('unsub').length, 100);
    h.manager.dispose();
    h.manager.dispose();
    expect(h.manager.isDisposed, isTrue);
  });

  test('forceUnsubscribeSession 取消相关活跃订阅并幂等释放句柄', () async {
    final h = _Harness();
    final lease = h.manager.acquireSubscription(sessionId: 's1');
    h.manager.acquireSubscription(sessionId: 's2');
    expect(h.manager.activeSubscriptionCount, 2);
    h.manager.forceUnsubscribeSession('s1');
    expect(h.manager.hasActiveSubscription('s1', 'main'), isFalse);
    expect(h.manager.hasActiveSubscription('s2', 'main'), isTrue);
    expect(
      h
          .ofType('unsub')
          .where((f) => (f['payload'] as Map)['session_id'] == 's1'),
      hasLength(1),
    );
    // 旧句柄 release 不影响新订阅
    final leaseNew = h.manager.acquireSubscription(sessionId: 's1');
    expect(h.manager.refCountFor('s1', 'main'), 1);
    lease.dispose();
    expect(h.manager.refCountFor('s1', 'main'), 1);
    leaseNew.dispose();
    await waitUntil(() => h.ofType('unsub').length >= 2);
    h.manager.dispose();
  });

  test('forceResync 在宽限期内重发不带 cursor 的 sub.sync', () {
    final h = _Harness(grace: const Duration(milliseconds: 200));
    h.cursors['s1::main'] = 'opaque-1';
    final lease = h.manager.acquireSubscription(sessionId: 's1');
    expect(h.ofType('sub.sync').length, 1);
    expect(
      (h.ofType('sub.sync').first['payload'] as Map)['cursor'],
      'opaque-1',
    );
    // 释放进入宽限期：entry 未 removed，重新 acquire 不重发 sub.sync。
    lease.dispose();
    expect(h.manager.refCountFor('s1', 'main'), 0);
    expect(h.manager.pendingTimerCount, 1);
    h.sent.clear();
    h.manager.forceResync('s1');
    expect(h.ofType('sub.sync').length, 1);
    final payload = h.ofType('sub.sync').single['payload'] as Map;
    expect(payload['session_id'], 's1');
    expect(payload['agent_id'], 'main');
    expect(payload.containsKey('cursor'), isFalse);
    h.manager.dispose();
  });

  test('forceResync 对活跃租约发送不带 cursor 的 sub.sync 且不改引用计数', () {
    final h = _Harness();
    h.cursors['s2::main'] = 'opaque-9';
    final lease = h.manager.acquireSubscription(sessionId: 's2');
    h.sent.clear();
    h.manager.forceResync('s2', agentId: 'main');
    expect(h.ofType('sub.sync').length, 1);
    final payload = h.ofType('sub.sync').single['payload'] as Map;
    expect(payload['session_id'], 's2');
    expect(payload['agent_id'], 'main');
    expect(payload.containsKey('cursor'), isFalse);
    expect(h.manager.refCountFor('s2', 'main'), 1);
    lease.dispose();
    h.manager.dispose();
  });

  test('forceResync 无租约时发送瞬态 sub.sync，未连接或已销毁时不发送', () {
    final h = _Harness();
    h.manager.forceResync('s-none', agentId: 'side');
    expect(h.ofType('sub.sync').length, 1);
    final payload = h.ofType('sub.sync').single['payload'] as Map;
    expect(payload['session_id'], 's-none');
    expect(payload['agent_id'], 'side');
    expect(payload.containsKey('cursor'), isFalse);
    expect(h.manager.activeSubscriptionCount, 0);

    h.sent.clear();
    h.connected = false;
    h.manager.forceResync('s-none');
    expect(h.ofType('sub.sync'), isEmpty);

    h.connected = true;
    h.manager.dispose();
    h.sent.clear();
    h.manager.forceResync('s-none');
    expect(h.ofType('sub.sync'), isEmpty);
  });
}
