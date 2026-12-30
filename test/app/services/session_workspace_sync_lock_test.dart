import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitUntil timed out after $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Map<String, dynamic> _turnJson(
  String id,
  String text, {
  List<String> promptIds = const <String>[],
}) {
  return <String, dynamic>{
    'turn_id': id,
    'ordinal': id.hashCode % 100,
    'status': 'ended',
    'outcome': 'completed',
    'prompt_ids': promptIds,
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'item_id': 'u-$id',
        'type': 'user_message',
        'status': 'ended',
        'text': text,
        'placement': 'opener',
        'prompt_ids': promptIds,
      },
    ],
  };
}

SessionWorkspaceDeps _deps({
  required TestHarness harness,
  required FakeCommandPort port,
  required HostApiClient apiClient,
  Future<List<Map<String, dynamic>>> Function(String, String)? loadTurns,
  Stream<SessionEvent>? events,
  bool enableNetworkIO = true,
  Duration initialDelay = Duration.zero,
  Duration reconcileDelay = const Duration(milliseconds: 20),
}) {
  return SessionWorkspaceDeps(
    db: harness.db,
    hostId: 'h1',
    baseUrl: 'http://127.0.0.1:18800',
    mode: 'gateway',
    ownerUserKey: 'device',
    workspaceId: 'ws1',
    commandPort: port,
    apiClient: apiClient,
    sessionId: 's1',
    initialAgentId: 'main',
    initialTitle: '测试会话',
    loadTurns: loadTurns ?? (_, _) async => const <Map<String, dynamic>>[],
    sessionEvents: events,
    enableRealtime: false,
    enableAttachments: false,
    enableNetworkIO: enableNetworkIO,
    sessionAccessInitialDelay: initialDelay,
    sessionAccessPollInterval: const Duration(hours: 1),
    externalReconcileDelay: reconcileDelay,
  );
}

HostApiClient _apiClient(FakeHttpClientAdapter adapter) {
  return HostApiClient(
    baseUrl: 'http://127.0.0.1:18800',
    httpClientAdapter: adapter,
  );
}

void main() {
  group('外部消息同步', () {
    test('SessionStreamEvent 外部 turn/item 序列归约出用户与助手消息，无需本地发送', () async {
      final harness = await createTestHarness(onboardingCompleted: true);
      addTearDown(harness.dispose);
      final port = FakeCommandPort();
      final adapter = FakeHttpClientAdapter()
        ..fallback = (_) =>
            FakeHttpClientAdapter.responseJson(<String, dynamic>{
              'code': 0,
              'msg': 'ok',
              'data': <String, dynamic>{},
            });
      final events = StreamController<SessionEvent>.broadcast();
      addTearDown(events.close);
      final controller = SessionWorkspaceController(
        deps: _deps(
          harness: harness,
          port: port,
          apiClient: _apiClient(adapter),
          events: events.stream,
          enableNetworkIO: false,
        ),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await _waitUntil(
        () => controller.initialHistoryStatus == SessionHistoryLoadStatus.ready,
      );

      void send(String type, Map<String, dynamic> payload) {
        events.add(
          SessionStreamEvent(
            hostId: 'h1',
            sessionId: 's1',
            agentId: 'main',
            payload: <String, dynamic>{'type': type, ...payload},
          ),
        );
      }

      send('turn.started', <String, dynamic>{
        'turn': <String, dynamic>{
          'turn_id': 'ext-1',
          'ordinal': 1,
          'status': 'running',
          'outcome': null,
          'items': const <dynamic>[],
        },
      });
      send('item.started', <String, dynamic>{
        'turn_id': 'ext-1',
        'item': <String, dynamic>{
          'type': 'user_message',
          'item_id': 'ext-u1',
          'status': 'ended',
          'text': '来自电脑终端的消息',
          'placement': 'opener',
          'prompt_ids': <String>['ext-p1'],
        },
      });
      send('item.started', <String, dynamic>{
        'turn_id': 'ext-1',
        'item': <String, dynamic>{
          'type': 'assistant_message',
          'item_id': 'ext-a1',
          'status': 'running',
          'text': '',
        },
      });
      send('item.delta', <String, dynamic>{
        'turn_id': 'ext-1',
        'item_id': 'ext-a1',
        'field': 'text',
        'delta': '外部',
      });
      send('item.delta', <String, dynamic>{
        'turn_id': 'ext-1',
        'item_id': 'ext-a1',
        'field': 'text',
        'delta': '助手回复',
      });
      send('turn.ended', <String, dynamic>{
        'turn': <String, dynamic>{
          'turn_id': 'ext-1',
          'ordinal': 1,
          'status': 'ended',
          'outcome': 'completed',
          'ended_at': '2026-12-30T10:00:05.000Z',
        },
      });
      await _waitUntil(
        () =>
            controller.state.turns.isNotEmpty &&
            controller.state.turns.last.isEnded,
      );

      final turn = controller.state.turns.single;
      expect(turn.turnId, 'ext-1');
      expect(turn.isEnded, isTrue);
      expect(turn.outcome, 'completed');
      expect(turn.items, hasLength(2));
      expect((turn.items[0] as UserMessageItem).text, '来自电脑终端的消息');
      expect((turn.items[1] as AssistantMessageItem).text, '外部助手回复');
      expect(port.sentPrompts, isEmpty);
      expect(port.createSessionCalls, 0);
      expect(controller.state.isAgentRunning, isFalse);
    });

    test('外部 turn.ended 触发 600ms 级静默对账：debounce 合并、乐观气泡不重复', () async {
      final harness = await createTestHarness(onboardingCompleted: true);
      addTearDown(harness.dispose);
      final port = FakeCommandPort();
      final adapter = FakeHttpClientAdapter()
        ..fallback = (_) =>
            FakeHttpClientAdapter.responseJson(<String, dynamic>{
              'code': 0,
              'msg': 'ok',
              'data': <String, dynamic>{},
            });
      final events = StreamController<SessionEvent>.broadcast();
      addTearDown(events.close);
      var loadCalls = 0;
      final controller = SessionWorkspaceController(
        deps: _deps(
          harness: harness,
          port: port,
          apiClient: _apiClient(adapter),
          events: events.stream,
          reconcileDelay: const Duration(milliseconds: 30),
          loadTurns: (sid, agent) async {
            loadCalls++;
            if (loadCalls == 1) {
              return <Map<String, dynamic>>[_turnJson('t-local', '本地轮次')];
            }
            return <Map<String, dynamic>>[
              _turnJson('t-local', '本地轮次'),
              _turnJson('ext-2', '外部补拉轮次'),
            ];
          },
        ),
        initialState: const ConversationState(
          optimistic: <OptimisticMessage>[
            OptimisticMessage(promptId: 'p-opt', text: '乐观消息', createdAtMs: 1),
          ],
        ),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await _waitUntil(() => controller.state.turns.isNotEmpty);
      expect(loadCalls, 1);
      expect(controller.state.optimistic, hasLength(1));

      final endedFrame = SessionStreamEvent(
        hostId: 'h1',
        sessionId: 's1',
        agentId: 'main',
        payload: <String, dynamic>{
          'type': 'turn.ended',
          'turn': <String, dynamic>{
            'turn_id': 'ext-2',
            'ordinal': 2,
            'status': 'ended',
            'outcome': 'completed',
          },
        },
      );
      events.add(endedFrame);
      events.add(endedFrame);
      await _waitUntil(() => controller.state.turns.length == 2);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(loadCalls, 2, reason: '连续 turn.ended 应合并为一次静默对账');
      expect(controller.state.turns.map((turn) => turn.turnId), <String>[
        't-local',
        'ext-2',
      ]);
      expect(controller.state.optimistic, hasLength(1));
    });
  });

  group('session_access 写锁与接管', () {
    test('refreshSessionAccess 解析 writable / holder 并输出友好持有者名称', () async {
      final harness = await createTestHarness(onboardingCompleted: true);
      addTearDown(harness.dispose);
      final port = FakeCommandPort();
      var sessionDetail = <String, dynamic>{
        'id': 's1',
        'session_access': <String, dynamic>{
          'writable': false,
          'holder': <String, dynamic>{
            'pid': 123,
            'hostname': 'pc',
            'client_identity': 'cli',
            'client_display_name': 'Kimi TUI',
          },
        },
      };
      final adapter = FakeHttpClientAdapter()
        ..fallback = (request) {
          if (request.uri.path == '/api/v1/sessions/s1') {
            return FakeHttpClientAdapter.responseJson(<String, dynamic>{
              'code': 0,
              'msg': 'ok',
              'data': sessionDetail,
            });
          }
          return FakeHttpClientAdapter.responseJson(<String, dynamic>{
            'code': 0,
            'msg': 'ok',
            'data': <String, dynamic>{},
          });
        };
      final controller = SessionWorkspaceController(
        deps: _deps(
          harness: harness,
          port: port,
          apiClient: _apiClient(adapter),
        ),
      );
      addTearDown(controller.dispose);
      expect(controller.sessionWritable, isTrue);
      expect(controller.sessionLockHolderName, isNull);

      await controller.initialize();
      await _waitUntil(() => controller.sessionWritable == false);
      expect(controller.sessionLockHolderName, '电脑终端');

      sessionDetail = <String, dynamic>{
        'id': 's1',
        'session_access': <String, dynamic>{
          'writable': false,
          'holder': <String, dynamic>{
            'client_identity': 'kimi-tui',
            'hostname': 'pc',
            'pid': 1,
          },
        },
      };
      await controller.refreshSessionAccess();
      expect(controller.sessionLockHolderName, '电脑终端');

      sessionDetail = <String, dynamic>{
        'id': 's1',
        'session_access': <String, dynamic>{
          'writable': false,
          'holder': <String, dynamic>{
            'client_identity': 'web',
            'client_display_name': 'Design Studio',
          },
        },
      };
      await controller.refreshSessionAccess();
      expect(controller.sessionLockHolderName, 'Design Studio');

      sessionDetail = <String, dynamic>{
        'id': 's1',
        'session_access': <String, dynamic>{'writable': false},
      };
      await controller.refreshSessionAccess();
      expect(controller.sessionWritable, isFalse);
      expect(controller.sessionLockHolderName, '其他客户端');

      sessionDetail = <String, dynamic>{
        'id': 's1',
        'session_access': <String, dynamic>{'writable': true},
      };
      await controller.refreshSessionAccess();
      expect(controller.sessionWritable, isTrue);
      expect(controller.sessionLockHolderName, isNull);

      sessionDetail = <String, dynamic>{'id': 's1'};
      await controller.refreshSessionAccess();
      expect(controller.sessionWritable, isTrue);
      expect(controller.sessionLockHolderName, isNull);
    });

    test(
      'requestTakeover accepted 后刷新详情并恢复可写，declined 返回 false 且记录状态',
      () async {
        final harness = await createTestHarness(onboardingCompleted: true);
        addTearDown(harness.dispose);
        final port = FakeCommandPort();
        var sessionDetail = <String, dynamic>{
          'id': 's1',
          'session_access': <String, dynamic>{
            'writable': false,
            'holder': <String, dynamic>{
              'client_identity': 'cli',
              'client_display_name': 'Kimi TUI',
            },
          },
        };
        var takeoverData = <String, dynamic>{
          'session_id': 's1',
          'status': 'accepted',
          'request_id': 'req-server',
        };
        var sessionDetailGets = 0;
        final adapter = FakeHttpClientAdapter()
          ..fallback = (request) {
            if (request.method == 'GET' &&
                request.uri.path == '/api/v1/sessions/s1') {
              sessionDetailGets++;
              return FakeHttpClientAdapter.responseJson(<String, dynamic>{
                'code': 0,
                'msg': 'ok',
                'data': sessionDetail,
              });
            }
            if (request.method == 'POST' &&
                request.uri.path == '/api/v1/sessions/s1:takeover') {
              return FakeHttpClientAdapter.responseJson(<String, dynamic>{
                'code': 0,
                'msg': 'ok',
                'data': takeoverData,
              });
            }
            return FakeHttpClientAdapter.responseJson(<String, dynamic>{
              'code': 0,
              'msg': 'ok',
              'data': <String, dynamic>{},
            });
          };
        final controller = SessionWorkspaceController(
          deps: _deps(
            harness: harness,
            port: port,
            apiClient: _apiClient(adapter),
          ),
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await _waitUntil(() => controller.sessionWritable == false);
        final getsBefore = sessionDetailGets;

        sessionDetail = <String, dynamic>{
          'id': 's1',
          'session_access': <String, dynamic>{'writable': true},
        };
        final ok = await controller.requestTakeover(mode: 'graceful');
        expect(ok, isTrue);
        expect(controller.sessionWritable, isTrue);
        expect(controller.sessionLockHolderName, isNull);
        expect(controller.lastTakeoverOutcome?.status, 'accepted');
        expect(sessionDetailGets, greaterThan(getsBefore));

        final takeoverRequest = adapter.requests.firstWhere(
          (recorded) =>
              recorded.method == 'POST' &&
              recorded.uri.path == '/api/v1/sessions/s1:takeover',
        );
        final decoded =
            jsonDecode(takeoverRequest.bodyText) as Map<String, dynamic>;
        expect(decoded['mode'], 'graceful');
        final requestId = decoded['request_id'] as String;
        expect(requestId, isNotEmpty);
        expect(takeoverRequest.headers['Idempotency-Key'], requestId);

        // declined 返回 false 且记录 declined 状态，不崩溃。
        sessionDetail = <String, dynamic>{
          'id': 's1',
          'session_access': <String, dynamic>{
            'writable': false,
            'holder': <String, dynamic>{'client_identity': 'cli'},
          },
        };
        await controller.refreshSessionAccess();
        expect(controller.sessionWritable, isFalse);
        takeoverData = <String, dynamic>{
          'session_id': 's1',
          'status': 'declined',
          'request_id': 'req-server-2',
          'holder': <String, dynamic>{'client_identity': 'cli'},
        };
        final declined = await controller.requestTakeover(mode: 'cancel');
        expect(declined, isFalse);
        expect(controller.lastTakeoverOutcome?.status, 'declined');
        expect(controller.lastTakeoverOutcome?.isDeclined, isTrue);
        expect(controller.lastTakeoverOutcome?.holderLabel, '电脑终端');

        // 非法 mode 直接返回 false，不发请求。
        expect(await controller.requestTakeover(mode: 'bogus'), isFalse);
        expect(controller.sessionWritable, isFalse);

        // already_writable 也视为成功。
        sessionDetail = <String, dynamic>{
          'id': 's1',
          'session_access': <String, dynamic>{'writable': true},
        };
        takeoverData = <String, dynamic>{
          'session_id': 's1',
          'status': 'already_writable',
          'request_id': 'req-server-3',
        };
        expect(await controller.requestTakeover(mode: 'graceful'), isTrue);
        expect(controller.sessionWritable, isTrue);
      },
    );
  });
}
