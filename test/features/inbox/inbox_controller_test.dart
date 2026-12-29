import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/inbox/application/inbox_controller.dart';
import 'package:kimi_client/features/inbox/domain/inbox_deep_link.dart';
import 'package:kimi_client/features/inbox/domain/inbox_models.dart';

InboxHostDescriptor _host(String id, {String? name}) {
  return InboxHostDescriptor(
    hostId: id,
    name: name ?? '主机-$id',
    baseUrl: 'http://$id.local',
  );
}

Map<String, dynamic> _session(
  String id, {
  String title = '',
  String? pendingInteraction,
  int approvalCount = 0,
  int questionCount = 0,
  String activity = 'idle',
  int subagents = 0,
  String updatedAtMs = '1000',
  String? interactionId,
}) {
  return <String, dynamic>{
    'id': id,
    'title': title.isEmpty ? '会话 $id' : title,
    'pending_interaction': pendingInteraction ?? 'none',
    'pending_approval_count': approvalCount,
    'pending_question_count': questionCount,
    'activity': activity,
    'running_subagent_count': subagents,
    'updated_at_ms': updatedAtMs,
    'interaction_id': ?interactionId,
  };
}

class _FakeFetch {
  _FakeFetch(this.handlers);

  final Map<String, Future<List<Map<String, dynamic>>> Function()> handlers;
  final Map<String, int> calls = <String, int>{};
  final List<String> callOrder = <String>[];
  int active = 0;
  int maxActive = 0;

  Future<List<Map<String, dynamic>>> call(InboxHostDescriptor host) async {
    calls[host.hostId] = (calls[host.hostId] ?? 0) + 1;
    callOrder.add(host.hostId);
    active++;
    if (active > maxActive) maxActive = active;
    try {
      final handler = handlers[host.hostId];
      if (handler == null) throw StateError('no handler for ${host.hostId}');
      return await handler();
    } finally {
      active--;
    }
  }
}

void main() {
  group('跨主机聚合与失败隔离', () {
    test('3 台主机：h1 正常、h2 超时错误、h3 慢但正常，且重试只刷新 h2', () async {
      final h2Completer = Completer<List<Map<String, dynamic>>>();
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () async => <Map<String, dynamic>>[
            _session(
              'h1-approval',
              pendingInteraction: 'approval',
              approvalCount: 2,
            ),
            _session('h1-running', activity: 'turn', subagents: 1),
            _session('h1-idle'),
          ],
          'h2': () => h2Completer.future,
          'h3': () async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return <Map<String, dynamic>>[
              _session('h3-question', pendingInteraction: 'question'),
            ];
          },
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[
          _host('h1', name: '家中电脑'),
          _host('h2', name: '公司工作站'),
          _host('h3', name: '测试机'),
        ],
        fetcher: fake.call,
        perHostTimeout: const Duration(milliseconds: 50),
        maxConcurrentHosts: 3,
      );
      addTearDown(controller.dispose);

      await controller.refresh();

      expect(controller.items.map((item) => item.dedupeKey).toSet(), <String>{
        'h1:h1-approval',
        'h1:h1-running',
        'h3:h3-question',
      });
      expect(controller.loadStateFor('h1').isReady, isTrue);
      expect(controller.loadStateFor('h3').isReady, isTrue);
      expect(controller.loadStateFor('h2').isError, isTrue);
      expect(controller.loadStateFor('h2').errorMessage, '连接超时');
      expect(controller.failedHosts.map((h) => h.hostId).toList(), <String>[
        'h2',
      ]);
      expect(controller.allHostsFailed, isFalse);
      expect(controller.lastRefreshAt, isNotNull);

      // 修复 h2 后只重试该主机。
      final before = Map<String, int>.of(fake.calls);
      fake.handlers['h2'] = () async => <Map<String, dynamic>>[
        _session('h2-approval', pendingInteraction: 'approval'),
      ];
      await controller.refreshHost('h2');

      expect(fake.calls['h1'], before['h1']);
      expect(fake.calls['h3'], before['h3']);
      expect(fake.calls['h2'], (before['h2'] ?? 0) + 1);
      expect(controller.loadStateFor('h2').isReady, isTrue);
      expect(controller.failedHosts, isEmpty);
      expect(
        controller.items.map((item) => item.sessionId),
        containsAll(<String>['h2-approval', 'h1-approval', 'h3-question']),
      );
      // 清理未完成的 completer，避免悬空 Future。
      h2Completer.complete(const <Map<String, dynamic>>[]);
    });

    test('并发拉取受 maxConcurrentHosts 限制', () async {
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          for (final id in <String>['h1', 'h2', 'h3', 'h4'])
            id: () async {
              await Future<void>.delayed(const Duration(milliseconds: 15));
              return <Map<String, dynamic>>[
                _session('s-$id', activity: 'turn'),
              ];
            },
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[
          for (final id in <String>['h1', 'h2', 'h3', 'h4']) _host(id),
        ],
        fetcher: fake.call,
        maxConcurrentHosts: 2,
      );
      addTearDown(controller.dispose);

      await controller.refresh();

      expect(fake.maxActive, lessThanOrEqualTo(2));
      expect(fake.maxActive, 2);
      expect(controller.items, hasLength(4));
    });
  });

  group('单飞、分区写入与过期响应防护', () {
    test('并发 5 次 refresh 单飞合并只请求一轮', () async {
      final gate = Completer<void>();
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () async {
            await gate.future;
            return <Map<String, dynamic>>[
              _session('s1', pendingInteraction: 'approval'),
            ];
          },
          'h2': () async {
            await gate.future;
            return <Map<String, dynamic>>[_session('s2', activity: 'turn')];
          },
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1'), _host('h2')],
        fetcher: fake.call,
      );
      addTearDown(controller.dispose);

      final futures = <Future<void>>[
        for (var i = 0; i < 5; i++) controller.refresh(),
      ];
      gate.complete();
      await Future.wait(futures);

      expect(fake.calls['h1'], 1);
      expect(fake.calls['h2'], 1);
      expect(controller.items, hasLength(2));

      // 同一轮返回后再次调用才发新一轮。
      await controller.refresh();
      expect(fake.calls['h1'], 2);
      expect(fake.calls['h2'], 2);
    });

    test('refreshHost 不影响其他主机缓存条目，筛选不发网络请求', () async {
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () async => <Map<String, dynamic>>[
            _session('a1', pendingInteraction: 'approval'),
          ],
          'h2': () async => <Map<String, dynamic>>[
            _session('a2', activity: 'background'),
          ],
          'h3': () async => <Map<String, dynamic>>[
            _session('a3', pendingInteraction: 'question'),
          ],
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1'), _host('h2'), _host('h3')],
        fetcher: fake.call,
      );
      addTearDown(controller.dispose);

      await controller.refresh();
      expect(controller.items, hasLength(3));
      final h3Before = controller.items.where((i) => i.hostId == 'h3').toList();

      fake.handlers['h1'] = () async => <Map<String, dynamic>>[
        _session('a1-new', pendingInteraction: 'approval'),
      ];
      await controller.refreshHost('h1');

      expect(fake.calls['h2'], 1);
      expect(fake.calls['h3'], 1);
      expect(
        controller.items.where((i) => i.hostId == 'h3').toList(),
        h3Before,
      );
      expect(
        controller.items.where((i) => i.hostId == 'h1').single.sessionId,
        'a1-new',
      );
      expect(
        controller.items.where((i) => i.hostId == 'h2').single.sessionId,
        'a2',
      );

      final callsBefore = Map<String, int>.of(fake.calls);
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);
      controller.setFilter(InboxFilter.pending);
      controller.setFilterHostId('h2');
      expect(notifyCount, 2);
      // h2 只有运行中条目，被待处理筛选过滤。
      expect(controller.filteredItems, isEmpty);
      controller.setFilter(InboxFilter.all);
      expect(
        controller.filteredItems.map((i) => i.sessionId).toList(),
        <String>['a2'],
      );
      controller.setFilterHostId(null);
      expect(controller.filteredItems, hasLength(3));
      expect(fake.calls, callsBefore);
    });

    test('慢轮晚到结果不覆盖后发起的快轮结果', () async {
      final slowH1 = Completer<List<Map<String, dynamic>>>();
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () => slowH1.future,
          'h2': () async => <Map<String, dynamic>>[
            _session('h2-s', activity: 'turn'),
          ],
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1'), _host('h2')],
        fetcher: fake.call,
        perHostTimeout: const Duration(seconds: 5),
      );
      addTearDown(controller.dispose);

      final fullRefresh = controller.refresh();
      // 手动交叉触发 h1 的单机刷新，快速返回新数据。
      fake.handlers['h1'] = () async => <Map<String, dynamic>>[
        _session('h1-new', pendingInteraction: 'approval'),
      ];
      await controller.refreshHost('h1');
      expect(
        controller.items.where((i) => i.hostId == 'h1').single.sessionId,
        'h1-new',
      );

      // 第一轮慢响应晚到，不得覆盖新数据。
      slowH1.complete(<Map<String, dynamic>>[
        _session('h1-stale', pendingInteraction: 'approval'),
      ]);
      await fullRefresh;

      expect(
        controller.items.where((i) => i.hostId == 'h1').single.sessionId,
        'h1-new',
      );
      expect(
        controller.items.where((i) => i.hostId == 'h2').single.sessionId,
        'h2-s',
      );
    });

    test('updateHosts 新增触发增量拉取，移除清理条目与状态', () async {
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () async => <Map<String, dynamic>>[
            _session('s1', pendingInteraction: 'approval'),
          ],
          'h2': () async => <Map<String, dynamic>>[
            _session('s2', activity: 'turn'),
          ],
          'h3': () async => <Map<String, dynamic>>[
            _session('s3', pendingInteraction: 'question'),
          ],
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1'), _host('h2')],
        fetcher: fake.call,
      );
      addTearDown(controller.dispose);

      await controller.refresh();
      expect(controller.items, hasLength(2));

      await controller.updateHosts(<InboxHostDescriptor>[_host('h1')]);
      expect(controller.hosts.map((h) => h.hostId).toList(), <String>['h1']);
      expect(controller.items.map((i) => i.hostId).toSet(), <String>{'h1'});
      expect(controller.loadStateFor('h2').itemCount, 0);
      expect(fake.calls['h1'], 1);

      await controller.updateHosts(<InboxHostDescriptor>[
        _host('h1'),
        _host('h3', name: '测试机'),
      ]);
      expect(fake.calls['h3'], 1);
      expect(fake.calls['h1'], 1);
      expect(controller.items.map((i) => i.dedupeKey).toSet(), <String>{
        'h1:s1',
        'h3:s3',
      });

      // 改名同步更新既有条目的 hostName。
      await controller.updateHosts(<InboxHostDescriptor>[
        _host('h1', name: '家中电脑新名'),
        _host('h3', name: '测试机'),
      ]);
      expect(
        controller.items.firstWhere((i) => i.hostId == 'h1').hostName,
        '家中电脑新名',
      );
    });

    test(
      'pendingSessionCount / runningSessionCount / totalBadgeCount 准确',
      () async {
        final fake = _FakeFetch(
          <String, Future<List<Map<String, dynamic>>> Function()>{
            'h1': () async => <Map<String, dynamic>>[
              _session('p1', pendingInteraction: 'approval'),
              _session('p2', pendingInteraction: 'question'),
              _session('r1', activity: 'turn'),
              _session('i1'),
            ],
            'h2': () async => <Map<String, dynamic>>[
              _session('r2', activity: 'background', subagents: 2),
              _session('i2'),
            ],
          },
        );
        final controller = InboxController(
          hosts: <InboxHostDescriptor>[_host('h1'), _host('h2')],
          fetcher: fake.call,
        );
        addTearDown(controller.dispose);

        await controller.refresh();

        expect(controller.pendingItems, hasLength(2));
        expect(controller.runningItems, hasLength(2));
        expect(controller.pendingSessionCount, 2);
        expect(controller.runningSessionCount, 2);
        expect(controller.totalBadgeCount, 2);
        expect(controller.items, hasLength(4));

        controller.setFilter(InboxFilter.running);
        expect(controller.filteredItems, hasLength(2));
        controller.setFilter(InboxFilter.pending);
        expect(controller.filteredItems, hasLength(2));
        // 计数为全局聚合值，不受筛选影响。
        expect(controller.totalBadgeCount, 2);
      },
    );
  });

  group('新待办通知去重', () {
    test('首次加载仅建基线，后续仅对新待办回调且消失后可再次提醒', () async {
      var authoritativeSessions = <Map<String, dynamic>>[
        _session('s1', pendingInteraction: 'approval', updatedAtMs: '2000'),
        _session('s2', pendingInteraction: 'question', updatedAtMs: '1500'),
        _session('s-idle'),
      ];
      final received = <InboxItem>[];
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1', name: '家中电脑')],
        fetcher: (_) async => authoritativeSessions,
        onNewPendingItem: received.add,
      );
      addTearDown(controller.dispose);

      // 第一次 refresh：0 回调。
      await controller.refresh();
      expect(received, isEmpty);

      // 第二次 refresh 新增一条待审批：恰好回调 1 次。
      authoritativeSessions = <Map<String, dynamic>>[
        ...authoritativeSessions,
        _session('s3', pendingInteraction: 'approval', updatedAtMs: '3000'),
      ];
      await controller.refresh();
      expect(received, hasLength(1));
      expect(received.single.hostId, 'h1');
      expect(received.single.sessionId, 's3');
      expect(received.single.buildDeepLink(), contains('host_id=h1'));
      expect(received.single.buildDeepLink(), contains('s3'));

      // 第三次 refresh 不变：不重复回调。
      await controller.refresh();
      expect(received, hasLength(1));

      // 该待办消失后再出现：可再次提醒。
      authoritativeSessions = authoritativeSessions
          .where((s) => s['id'] != 's3')
          .toList();
      await controller.refresh();
      expect(received, hasLength(1));

      authoritativeSessions = <Map<String, dynamic>>[
        ...authoritativeSessions,
        _session('s3', pendingInteraction: 'approval', updatedAtMs: '4000'),
      ];
      await controller.refresh();
      expect(received, hasLength(2));
      expect(received.last.sessionId, 's3');
    });

    test('多主机按 hostId 分区去重，不同主机同名会话互不干扰', () async {
      final received = <InboxItem>[];
      var h1Sessions = <Map<String, dynamic>>[
        _session('shared', pendingInteraction: 'approval'),
      ];
      var h2Sessions = <Map<String, dynamic>>[
        _session('shared', pendingInteraction: 'approval'),
      ];
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[
          _host('h1', name: '家中电脑'),
          _host('h2', name: '公司工作站'),
        ],
        fetcher: (host) async => host.hostId == 'h1' ? h1Sessions : h2Sessions,
        onNewPendingItem: received.add,
      );
      addTearDown(controller.dispose);

      await controller.refresh();
      expect(received, isEmpty);
      expect(controller.items, hasLength(2));
      expect(controller.items.map((i) => i.dedupeKey).toSet(), <String>{
        'h1:shared',
        'h2:shared',
      });

      // 仅 h2 新增同 sessionId 的新类型待办（question）。
      h2Sessions = <Map<String, dynamic>>[
        _session('shared', pendingInteraction: 'question'),
      ];
      await controller.refresh();
      expect(received, hasLength(1));
      expect(received.single.hostId, 'h2');
      expect(controller.items.map((i) => i.dedupeKey).toSet(), <String>{
        'h1:shared',
        'h2:shared',
      });
      expect(h1Sessions, hasLength(1));
    });
  });

  group('自动刷新生命周期', () {
    test('默认构造不启动 Timer；重复 start 幂等；stop/dispose 后不再请求', () async {
      final fake = _FakeFetch(
        <String, Future<List<Map<String, dynamic>>> Function()>{
          'h1': () async => <Map<String, dynamic>>[
            _session('s1', pendingInteraction: 'approval'),
          ],
        },
      );
      final controller = InboxController(
        hosts: <InboxHostDescriptor>[_host('h1')],
        fetcher: fake.call,
        autoRefreshInterval: const Duration(milliseconds: 50),
      );

      expect(controller.isAutoRefreshActive, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(fake.calls['h1'] ?? 0, 0);

      controller.startAutoRefresh();
      controller.startAutoRefresh();
      expect(controller.isAutoRefreshActive, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 170));
      final callsWithSingleTimer = fake.calls['h1'] ?? 0;
      // 50ms 周期在 170ms 内约触发 3 次：单 Timer 为 2-3 次（含边界），双 Timer 会翻倍。
      expect(callsWithSingleTimer, greaterThanOrEqualTo(2));
      expect(callsWithSingleTimer, lessThanOrEqualTo(4));

      controller.stopAutoRefresh();
      expect(controller.isAutoRefreshActive, isFalse);
      final afterStop = fake.calls['h1'] ?? 0;
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(fake.calls['h1'] ?? 0, afterStop);

      controller.startAutoRefresh();
      controller.dispose();
      expect(controller.isAutoRefreshActive, isFalse);
      final afterDispose = fake.calls['h1'] ?? 0;
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(fake.calls['h1'] ?? 0, afterDispose);
    });
  });
}
