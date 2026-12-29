import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_admin_gateway_api.dart';
import 'settings_test_support.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  FakeAdminGatewayApi buildRichFake() {
    final fake = FakeAdminGatewayApi();
    fake.connectionsResponse = <Map<String, dynamic>>[
      <String, dynamic>{
        'conn_id': 'c1',
        'user_id': 'u1',
        'device_name': 'iPhone 16 Pro Max',
        'remote_addr': '192.168.31.100:51234',
        'connected_at_ms': DateTime.now()
            .subtract(const Duration(minutes: 3))
            .millisecondsSinceEpoch,
        'subscriptions': <dynamic>['sess-1', 'sess-2', 'sess-3'],
        'lag': 120,
        'rtt_ms': 88,
      },
      <String, dynamic>{
        'conn_id': 'c2',
        'user_id': 'u2',
        'device_name': 'iPad Pro 13',
        'remote_addr': '10.0.0.8:40000',
        'connected_at_ms': DateTime.now()
            .subtract(const Duration(seconds: 30))
            .millisecondsSinceEpoch,
        'subscriptions': <dynamic>[],
        'lag': 5,
        'rtt_ms': 24,
      },
    ];
    fake.eventsHandler = ({required int limit, int? beforeId}) {
      return <String, dynamic>{
        'events': <dynamic>[
          <String, dynamic>{
            'id': 102,
            'type': 'process.state_changed',
            'at_ms': DateTime(2026, 1, 1, 12, 0, 0).millisecondsSinceEpoch,
            'summary': '进程状态从 starting 切换到 active，探针全部通过',
            'user_id': 'u1',
            'session_id': 'sess-1',
          },
          <String, dynamic>{
            'id': 101,
            'type': 'session.resync',
            'at_ms': DateTime(2026, 1, 1, 11, 59, 0).millisecondsSinceEpoch,
            'summary': '会话触发 resync',
          },
        ],
        'next_before_id': 42,
      };
    };
    fake.queuesResponse = <String, dynamic>{
      'queues': <dynamic>[
        <String, dynamic>{
          'name': 'default',
          'available': 1,
          'pending': 2,
          'running': 3,
          'retryable': 4,
          'scheduled': 5,
          'failed': 1,
          'completed': 20,
        },
        <String, dynamic>{
          'name': 'attachments',
          'available': 0,
          'pending': 0,
          'running': 1,
          'retryable': 0,
          'scheduled': 0,
          'failed': 0,
          'completed': 8,
        },
      ],
      'failed_jobs': <dynamic>[
        <String, dynamic>{
          'river_job_id': 77,
          'kind': 'prompt.deliver',
          'state': 'discarded',
          'queue': 'default',
          'attempt': 3,
          'max_attempts': 5,
          'errors': <dynamic>['timeout after 30s'],
          'created_at': '2026-01-01T11:00:00Z',
          'scheduled_at': '2026-01-01T11:00:05Z',
          'args_preview': '{"session_id":"sess-1","prompt_id":"p1"}',
        },
      ],
    };
    return fake;
  }

  Future<void> expectNoOverflow(WidgetTester tester, String label) async {
    await pumpFrames(tester, frames: 10);
    expect(tester.takeException(), isNull, reason: '$label overflow/exception');
  }

  Future<void> checkAllPages(WidgetTester tester) async {
    // Settings page
    await tester.pumpWidget(
      buildTestApp(
        SettingsPage(
          userName: 'alice with a very long display name for overflow check',
          systemRole: 'admin',
          hostName: 'Mac mini M4 Pro 很长的主机名称用于检测布局',
          gatewayUrl: 'http://192.168.31.47:18800/api/v1/very/long/path',
          gatewayVersion: '1.4.0-beta.1',
          isAdmin: true,
          connectionSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.reconnecting,
            attempt: 3,
            isWeakNetwork: true,
            rttMs: 320,
          ),
        ),
      ),
    );
    await expectNoOverflow(tester, 'SettingsPage');
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await expectNoOverflow(tester, 'SettingsPage scrolled');
    await disposeTree(tester);

    // Cache storage page
    await tester.pumpWidget(
      buildTestApp(
        CacheStoragePage(
          maintenance: RepositoryCacheMaintenanceGateway(
            MaintenanceRepository(db),
          ),
          database: db,
          onResetAllData: () async {},
        ),
      ),
    );
    await expectNoOverflow(tester, 'CacheStoragePage');
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await expectNoOverflow(tester, 'CacheStoragePage scrolled');
    await disposeTree(tester);

    // Connection diagnostics page
    await tester.pumpWidget(
      buildTestApp(
        ConnectionDiagnosticsPage(
          initialSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.offline,
            isWeakNetwork: true,
            upstreamDegraded: true,
            authRequired: true,
            rttMs: 420,
            attempt: 4,
            lastError: 'connection reset by peer while reading websocket frame',
          ),
          hostUrl: 'http://192.168.31.47:18800',
          gatewayInstanceId: 'instance-very-long-identifier-0000',
        ),
      ),
    );
    await expectNoOverflow(tester, 'ConnectionDiagnosticsPage');
    await disposeTree(tester);

    // Gateway admin page — all 5 tabs
    for (var tabIndex = 0; tabIndex < 5; tabIndex++) {
      final fake = buildRichFake();
      await tester.pumpWidget(
        buildTestApp(
          GatewayAdminPage(
            api: fake,
            initialTabIndex: tabIndex,
            currentUserId: 'u1',
            localConnId: 'c1',
            sessionCandidates: const <String>[
              'sess-1-with-long-identifier',
              'sess-2',
            ],
          ),
        ),
      );
      await expectNoOverflow(tester, 'GatewayAdminPage tab $tabIndex');
      final scrollViews = find.byType(SingleChildScrollView);
      if (scrollViews.evaluate().isNotEmpty) {
        await tester.drag(scrollViews.first, const Offset(0, -500));
        await expectNoOverflow(
          tester,
          'GatewayAdminPage tab $tabIndex scrolled',
        );
      }
      await disposeTree(tester);
    }
  }

  testWidgets('no RenderFlex overflow on phone 390x844', (tester) async {
    setTestSurface(tester, const Size(390, 844));
    await checkAllPages(tester);
  });

  testWidgets('no RenderFlex overflow on tablet 1400x1000', (tester) async {
    setTestSurface(tester, const Size(1400, 1000));
    await checkAllPages(tester);
  });
}
