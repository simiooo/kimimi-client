import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_admin_gateway_api.dart';
import 'settings_test_support.dart';

Future<void> pumpAdminPage(
  WidgetTester tester,
  FakeAdminGatewayApi api, {
  int initialTabIndex = 0,
  SaveDiagnosticBytesCallback? saveBytesCallback,
  ValueChanged<bool>? onToggleLiveDiag,
  List<String> sessionCandidates = const <String>[],
  Size size = const Size(390, 844),
}) async {
  setTestSurface(tester, size);
  await tester.pumpWidget(
    buildTestApp(
      GatewayAdminPage(
        api: api,
        initialTabIndex: initialTabIndex,
        currentUserId: 'u1',
        localConnId: 'c1',
        saveBytesCallback: saveBytesCallback,
        onToggleLiveDiag: onToggleLiveDiag,
        sessionCandidates: sessionCandidates,
      ),
    ),
  );
  await pumpFrames(tester, frames: 10);
}

void main() {
  group('overview tab', () {
    testWidgets('403 shows friendly admin placeholder and retry recovers', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi()
        ..overviewError = adminForbiddenException();
      await pumpAdminPage(tester, fake);

      expect(find.text('需要系统管理员权限（403）'), findsOneWidget);
      expect(find.text('当前账号不是系统管理员，无法查看网关管理数据。'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      expect(tester.takeException(), isNull);

      fake.overviewError = null;
      await tester.tap(find.text('重试'));
      await pumpFrames(tester, frames: 10);
      expect(fake.overviewCalls, 2);
      expect(find.text('v1.4.0'), findsOneWidget);
      expect(find.text('进程健康'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeTree(tester);
    });

    testWidgets('renders metrics and process probes', (tester) async {
      final fake = FakeAdminGatewayApi();
      await pumpAdminPage(tester, fake);

      expect(find.text('Gateway 版本'), findsOneWidget);
      expect(find.text('v1.4.0'), findsOneWidget);
      expect(find.text(formatDurationSec(3661)), findsOneWidget);
      expect(find.text('在线连接数'), findsOneWidget);
      expect(find.text('未投递消息积压'), findsOneWidget);
      expect(find.text('投递失败数'), findsOneWidget);
      expect(find.text('12.5 MB'), findsOneWidget);
      expect(find.text('状态：运行中'), findsOneWidget);
      expect(find.text('模式：托管模式'), findsOneWidget);
      expect(find.text('Startup passing'), findsOneWidget);
      expect(find.text('Liveness passing'), findsOneWidget);
      expect(find.text('Readiness failing'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeTree(tester);
    });
  });

  group('process tab', () {
    testWidgets('buttons follow process state, stop passes grace period', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi();
      await pumpAdminPage(tester, fake, initialTabIndex: 1);

      expect(find.text('状态：运行中'), findsOneWidget);
      expect(
        buttonEnabled(tester, const ValueKey('process-start-button')),
        isFalse,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-stop-button')),
        isTrue,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-restart-button')),
        isTrue,
      );
      expect(find.byKey(const ValueKey('process-log-list')), findsOneWidget);
      expect(fake.logsTailCalls, <int>[200]);

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('process-stop-button')),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('process-grace-input')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('process-grace-input')),
            )
            .controller!
            .text,
        '10',
      );
      await tester.enterText(
        find.byKey(const ValueKey('process-grace-input')),
        '5',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('process-stop-confirm-button')),
      );
      await pumpFrames(tester);

      expect(fake.stopGraceCalls, <int>[5]);
      expect(find.text('状态：未运行'), findsOneWidget);
      expect(
        buttonEnabled(tester, const ValueKey('process-start-button')),
        isTrue,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-stop-button')),
        isFalse,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-restart-button')),
        isFalse,
      );
      expect(find.text('进程已停止'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('process-logs-tail-field')),
        '50',
      );
      await tester.pump();
      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('process-logs-refresh-button')),
      );
      await pumpFrames(tester);
      expect(fake.logsTailCalls.last, 50);
      await disposeTree(tester);
    });

    testWidgets('in-flight action shows progress and disables all buttons', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi()
        ..processResponse = <String, dynamic>{
          'state': 'inactive',
          'mode': 'managed',
        };
      final completer = Completer<Map<String, dynamic>>();
      fake.startHandler = () => completer.future;
      await pumpAdminPage(tester, fake, initialTabIndex: 1);

      expect(
        buttonEnabled(tester, const ValueKey('process-start-button')),
        isTrue,
      );
      await tester.tap(find.byKey(const ValueKey('process-start-button')));
      await tester.pump(const Duration(milliseconds: 20));

      expect(fake.startCalls, 1);
      expect(
        find.byKey(const ValueKey('process-action-progress')),
        findsOneWidget,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-start-button')),
        isFalse,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-stop-button')),
        isFalse,
      );
      expect(
        buttonEnabled(tester, const ValueKey('process-restart-button')),
        isFalse,
      );

      completer.complete(<String, dynamic>{
        'state': 'active',
        'mode': 'managed',
        'pid': 4321,
      });
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('process-action-progress')),
        findsNothing,
      );
      expect(find.text('状态：运行中'), findsOneWidget);
      await disposeTree(tester);
    });

    testWidgets('202 start polls bounded until state settles', (tester) async {
      final fake = FakeAdminGatewayApi()
        ..processResponse = <String, dynamic>{
          'state': 'inactive',
          'mode': 'managed',
        }
        ..startResponse = <String, dynamic>{
          'state': 'starting',
          'job_id': 'job-1',
          'process': <String, dynamic>{'state': 'starting', 'mode': 'managed'},
        };
      await pumpAdminPage(tester, fake, initialTabIndex: 1);
      expect(fake.processCalls, 1);

      fake.processQueue = <Map<String, dynamic>>[
        <String, dynamic>{'state': 'starting', 'mode': 'managed'},
        <String, dynamic>{'state': 'active', 'mode': 'managed', 'pid': 4321},
      ];
      await tester.tap(find.byKey(const ValueKey('process-start-button')));
      await pumpFrames(tester);
      expect(fake.startCalls, 1);
      expect(find.text('进程启动任务已受理'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 20));
      expect(fake.processCalls, 2);
      expect(find.text('状态：启动中'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 20));
      expect(fake.processCalls, 3);
      expect(find.text('状态：运行中'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      expect(fake.processCalls, 3);
      await disposeTree(tester);
    });

    testWidgets('dispose cancels pending 202 polling timer', (tester) async {
      final fake = FakeAdminGatewayApi()
        ..processResponse = <String, dynamic>{
          'state': 'inactive',
          'mode': 'managed',
        }
        ..startResponse = <String, dynamic>{
          'state': 'starting',
          'job_id': 'job-1',
          'process': <String, dynamic>{'state': 'starting', 'mode': 'managed'},
        };
      await pumpAdminPage(tester, fake, initialTabIndex: 1);
      fake.processQueue = <Map<String, dynamic>>[
        <String, dynamic>{'state': 'starting', 'mode': 'managed'},
        <String, dynamic>{'state': 'starting', 'mode': 'managed'},
        <String, dynamic>{'state': 'starting', 'mode': 'managed'},
      ];
      await tester.tap(find.byKey(const ValueKey('process-start-button')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 20));
      final callsBeforeDispose = fake.processCalls;
      expect(callsBeforeDispose, 2);

      await disposeTree(tester);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(fake.processCalls, callsBeforeDispose);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'restart PROCESS_BUSY 409 prompts busy sessions and honors choice',
      (tester) async {
        final fake = FakeAdminGatewayApi();
        await pumpAdminPage(tester, fake, initialTabIndex: 1);

        fake.restartOutcomes.clear();
        fake.restartOutcomes.addAll(<Object>[
          processBusyException(<dynamic>[
            <String, dynamic>{'id': 's1', 'title': '修复登录'},
            <String, dynamic>{'id': 's2'},
          ]),
          <String, dynamic>{'state': 'active', 'mode': 'managed', 'pid': 4321},
        ]);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('process-restart-button')),
        );
        await pumpFrames(tester);
        expect(fake.restartAllowCalls, <bool>[false]);
        expect(find.text('有会话正在运行'), findsOneWidget);
        expect(find.text('当前有 2 个会话正在运行中：'), findsOneWidget);
        expect(find.text('• s1（修复登录）'), findsOneWidget);
        expect(find.text('• s2'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('busy-restart-cancel-button')),
        );
        await pumpFrames(tester, frames: 25);
        expect(find.text('有会话正在运行'), findsNothing);
        expect(fake.restartAllowCalls, <bool>[false]);

        fake.restartOutcomes.clear();
        fake.restartOutcomes.addAll(<Object>[
          processBusyException(<dynamic>[
            <String, dynamic>{'id': 's1', 'title': '修复登录'},
            <String, dynamic>{'id': 's2'},
          ]),
          <String, dynamic>{'state': 'active', 'mode': 'managed', 'pid': 4321},
        ]);
        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('process-restart-button')),
        );
        await pumpFrames(tester);
        expect(find.text('有会话正在运行'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('busy-restart-force-button')),
        );
        await pumpFrames(tester, frames: 25);

        expect(fake.restartAllowCalls, <bool>[false, false, true]);
        expect(find.text('有会话正在运行'), findsNothing);
        expect(find.text('进程已重启'), findsOneWidget);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('process-allow-interrupt-switch')),
        );
        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('process-restart-button')),
        );
        await pumpFrames(tester);
        expect(fake.restartAllowCalls.last, isTrue);
        expect(find.text('有会话正在运行'), findsNothing);
        await disposeTree(tester);
      },
    );

    testWidgets('non-409 restart error displays message with retry', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi();
      await pumpAdminPage(tester, fake, initialTabIndex: 1);
      fake.restartOutcomes.add(genericAdminError('registry unavailable'));

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('process-restart-button')),
      );
      await pumpFrames(tester);
      expect(
        find.byKey(const ValueKey('process-action-error')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('process-action-error')))
            .data,
        contains('重启失败：registry unavailable'),
      );
      expect(
        find.byKey(const ValueKey('process-retry-action-button')),
        findsOneWidget,
      );

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('process-retry-action-button')),
      );
      await pumpFrames(tester);
      expect(fake.restartAllowCalls, <bool>[false, false]);
      expect(find.byKey(const ValueKey('process-action-error')), findsNothing);
      await disposeTree(tester);
    });

    testWidgets('logs error shows retry and recovers', (tester) async {
      final fake = FakeAdminGatewayApi()
        ..logsError = genericAdminError('log read failed');
      await pumpAdminPage(tester, fake, initialTabIndex: 1);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('process-logs-retry-button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('日志加载失败：log read failed'), findsOneWidget);
      fake.logsError = null;
      await tapVisible(
        tester,
        find.byKey(const ValueKey('process-logs-retry-button')),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('process-log-list')), findsOneWidget);
      await disposeTree(tester);
    });
  });

  group('connections tab', () {
    testWidgets(
      'renders ledger, expands subscriptions and disconnects with revoke',
      (tester) async {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final fake = FakeAdminGatewayApi()
          ..connectionsResponse = <Map<String, dynamic>>[
            <String, dynamic>{
              'conn_id': 'c1',
              'user_id': 'u1',
              'device_name': 'iPhone 16',
              'remote_addr': '192.168.1.10:50000',
              'connected_at_ms': nowMs - 125000,
              'subscriptions': <dynamic>['sess-1', 'sess-2'],
              'lag': 120,
              'rtt_ms': 80,
            },
            <String, dynamic>{
              'conn_id': 'c2',
              'user_id': 'u2',
              'device_name': 'iPad Pro',
              'remote_addr': '10.0.0.8:40000',
              'connected_at_ms': nowMs - 60000,
              'subscriptions': <dynamic>[],
              'lag': 10,
              'rtt_ms': 30,
            },
          ];
        await pumpAdminPage(tester, fake, initialTabIndex: 2);

        expect(find.text('iPhone 16'), findsOneWidget);
        expect(find.text('iPad Pro'), findsOneWidget);
        expect(find.text('本机连接'), findsOneWidget);
        expect(find.text('慢客户端'), findsOneWidget);
        expect(find.text('积压帧 120'), findsOneWidget);
        expect(find.textContaining('连接时长'), findsNWidgets(2));

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('toggle-subscriptions-c1')),
        );
        await pumpFrames(tester);
        expect(find.text('• sess-1'), findsOneWidget);
        expect(find.text('• sess-2'), findsOneWidget);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('disconnect-conn-c1')),
        );
        await pumpFrames(tester);
        expect(find.text('这是当前设备的连接，断开后本机将立即掉线。'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('disconnect-cancel-button')),
        );
        await pumpFrames(tester);
        expect(fake.disconnectCalls, isEmpty);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('disconnect-conn-c2')),
        );
        await pumpFrames(tester);
        await tester.tap(
          find.byKey(const ValueKey('disconnect-revoke-checkbox')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('disconnect-confirm-button')),
        );
        await pumpFrames(tester);

        expect(fake.disconnectCalls, hasLength(1));
        expect(fake.disconnectCalls.single.connId, 'c2');
        expect(fake.disconnectCalls.single.revoke, isTrue);
        expect(find.byKey(const ValueKey('connection-card-c2')), findsNothing);
        expect(
          find.byKey(const ValueKey('connection-card-c1')),
          findsOneWidget,
        );
        expect(find.text('已断开连接并吊销登录 Token'), findsOneWidget);
        await disposeTree(tester);
      },
    );
  });

  group('events and queues tab', () {
    testWidgets('events paginate with before_id and failed job retry works', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi();
      fake.eventsHandler = ({required int limit, int? beforeId}) {
        if (beforeId == null) {
          return <String, dynamic>{
            'events': <dynamic>[
              <String, dynamic>{
                'id': 102,
                'type': 'login',
                'at_ms': DateTime(2026, 1, 1, 12, 0, 0).millisecondsSinceEpoch,
                'summary': '用户登录',
                'user_id': 'u1',
              },
              <String, dynamic>{
                'id': 101,
                'type': 'session.resync',
                'at_ms': DateTime(2026, 1, 1, 11, 59, 0).millisecondsSinceEpoch,
                'summary': '会话重同步',
                'session_id': 'sess-1',
              },
            ],
            'next_before_id': 42,
          };
        }
        return <String, dynamic>{
          'events': <dynamic>[
            <String, dynamic>{
              'id': 99,
              'type': 'process.state_changed',
              'at_ms': DateTime(2026, 1, 1, 11, 58, 0).millisecondsSinceEpoch,
              'summary': '进程重启',
            },
          ],
          'next_before_id': 0,
        };
      };
      fake.queuesResponse = <String, dynamic>{
        'queues': <dynamic>[
          <String, dynamic>{
            'name': 'default',
            'available': 1,
            'pending': 0,
            'running': 2,
            'retryable': 3,
            'scheduled': 4,
            'failed': 1,
            'completed': 9,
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
            'errors': <dynamic>['timeout'],
            'created_at': '2026-01-01T11:00:00Z',
            'scheduled_at': '2026-01-01T11:00:05Z',
            'args_preview': '{"session_id":"sess-1"}',
          },
        ],
      };
      await pumpAdminPage(tester, fake, initialTabIndex: 3);

      expect(find.text('用户登录'), findsOneWidget);
      expect(find.text('会话重同步'), findsOneWidget);
      expect(find.text('12:00:00'), findsOneWidget);
      expect(find.text('default'), findsOneWidget);
      expect(find.text('available 1'), findsOneWidget);
      expect(find.text('running 2'), findsOneWidget);
      expect(find.text('retryable 3'), findsOneWidget);
      expect(find.text('scheduled 4'), findsOneWidget);
      expect(find.text('failed 1'), findsOneWidget);
      expect(find.text('prompt.deliver'), findsOneWidget);
      expect(find.textContaining('重试 3/5'), findsOneWidget);
      expect(find.text('错误：timeout'), findsOneWidget);

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('toggle-args-77')),
      );
      await pumpFrames(tester);
      expect(find.text('{"session_id":"sess-1"}'), findsOneWidget);

      expect(fake.eventsCalls, hasLength(1));
      expect(fake.eventsCalls.single.beforeId, isNull);
      expect(
        buttonEnabled(tester, const ValueKey('events-load-more-button')),
        isTrue,
      );
      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('events-load-more-button')),
      );
      await pumpFrames(tester);
      expect(fake.eventsCalls, hasLength(2));
      expect(fake.eventsCalls.last.beforeId, 42);
      expect(find.text('进程重启'), findsOneWidget);
      expect(
        buttonEnabled(tester, const ValueKey('events-load-more-button')),
        isFalse,
      );

      expect(fake.queuesCalls, 1);
      await scrollToAndTap(tester, find.byKey(const ValueKey('retry-job-77')));
      await pumpFrames(tester);
      expect(fake.retryCalls, <String>['77']);
      expect(fake.queuesCalls, 2);
      expect(find.text('已提交任务重试'), findsOneWidget);
      await disposeTree(tester);
    });
  });

  group('diagnostics tab', () {
    testWidgets(
      'resubscribe, export/download/save bytes and live diag toggle',
      (tester) async {
        final fake = FakeAdminGatewayApi();
        final saved = <({String fileName, List<int> bytes})>[];
        final liveCalls = <bool>[];
        await pumpAdminPage(
          tester,
          fake,
          initialTabIndex: 4,
          saveBytesCallback: (fileName, bytes) async {
            saved.add((fileName: fileName, bytes: List<int>.from(bytes)));
          },
          onToggleLiveDiag: liveCalls.add,
          sessionCandidates: const <String>['sess-1', 'sess-2'],
        );

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('resubscribe-candidate-sess-2')),
        );
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('resubscribe-session-field')),
              )
              .controller!
              .text,
          'sess-2',
        );
        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('resubscribe-button')),
        );
        await pumpFrames(tester);
        expect(fake.resubscribeCalls, <String>['sess-2']);
        expect(find.textContaining('已触发会话 sess-2 强制重订阅'), findsOneWidget);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('diagnostics-export-button')),
        );
        await pumpFrames(tester);
        expect(fake.exportCalls, 1);
        expect(find.textContaining('诊断包已生成，有效期至'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('diagnostics-download-button')),
          findsOneWidget,
        );

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('diagnostics-download-button')),
        );
        await pumpFrames(tester);
        expect(fake.downloadCalls, <String>[
          '/api/v1/admin/diagnostics/diag-123/download',
        ]);
        expect(saved, hasLength(1));
        expect(saved.single.fileName, 'kimimi-diagnostics-diag-123.zip');
        expect(saved.single.bytes, equals(fake.downloadResponse));
        expect(find.textContaining('已生成诊断包'), findsOneWidget);

        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('live-diag-switch')),
        );
        await pumpFrames(tester);
        expect(liveCalls, <bool>[true]);
        expect(find.text('实时诊断流已开启（每秒/每周期上报网关指标）'), findsOneWidget);
        await scrollToAndTap(
          tester,
          find.byKey(const ValueKey('live-diag-switch')),
        );
        await pumpFrames(tester);
        expect(liveCalls, <bool>[true, false]);
        await disposeTree(tester);
      },
    );

    testWidgets('diagnostics export 429 shows rate limit message', (
      tester,
    ) async {
      final fake = FakeAdminGatewayApi()
        ..exportOutcomes.add(rateLimitedException());
      await pumpAdminPage(tester, fake, initialTabIndex: 4);

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('diagnostics-export-button')),
      );
      await pumpFrames(tester);
      expect(fake.exportCalls, 1);
      expect(find.text('诊断导出过于频繁，请 5 分钟后再试'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('diagnostics-download-button')),
        findsNothing,
      );
      await disposeTree(tester);
    });
  });
}
