import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Map<String, dynamic> _turn(String id) {
  return <String, dynamic>{
    'turn_id': id,
    'ordinal': 1,
    'status': 'ended',
    'outcome': 'completed',
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'item_id': 'u-$id',
        'type': 'user_message',
        'status': 'ended',
        'text': '历史消息',
        'placement': 'opener',
      },
    ],
  };
}

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitUntil timed out');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test('冷启动进入会话自动恢复上下文用量与排队快照并发出队列流事件', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    final requested = <String>[];
    adapter.fallback = (request) {
      final path = request.uri.path;
      requested.add(path);
      Object data = <String, dynamic>{};
      if (path == '/api/v1/sessions/s1/context/summary') {
        data = <String, dynamic>{
          'tokens': <String, dynamic>{'used': 12345, 'max': 262144},
          'groups': <Map<String, dynamic>>[],
        };
      } else if (path == '/api/v1/sessions/s1/prompts') {
        data = <String, dynamic>{
          'active': null,
          'queued': <Map<String, dynamic>>[
            <String, dynamic>{
              'prompt_id': 'qp-1',
              'status': 'queued',
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'text', 'text': '排队中的第二条消息'},
              ],
            },
          ],
        };
      }
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': data,
      });
    };
    final api = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final controller = SessionWorkspaceController(
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'ws1',
        commandPort: FakeCommandPort(),
        apiClient: api,
        sessionId: 's1',
        initialAgentId: 'main',
        initialTitle: '测试会话',
        loadTurns: (_, _) async => <Map<String, dynamic>>[_turn('t1')],
        enableRealtime: false,
        enableAttachments: false,
      ),
    );
    addTearDown(controller.dispose);
    final queueEvents = <QueueSnapshot>[];
    final sub = controller.queueStream.listen(queueEvents.add);
    addTearDown(sub.cancel);

    await controller.initialize();
    await _waitUntil(
      () =>
          controller.state.contextTokens == 12345 &&
          controller.state.queue.queued.isNotEmpty,
    );

    expect(controller.state.contextTokens, 12345);
    expect(controller.state.maxContextTokens, 262144);
    expect(controller.state.queue.queued.single.promptId, 'qp-1');
    expect(
      controller.state.queue.queued.single.textPreview,
      contains('排队中的第二条消息'),
    );
    expect(requested, contains('/api/v1/sessions/s1/prompts'));
    expect(queueEvents.any((q) => q.queued.isNotEmpty), isTrue);

    final snap = await controller.reloadQueue();
    expect(snap.queued.single.promptId, 'qp-1');
  });

  test('context/summary 返回空数据时不把已有 contextTokens 覆盖为 0', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{},
      });
    };
    final api = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final controller = SessionWorkspaceController(
      initialState: const ConversationState(
        contextTokens: 54321,
        maxContextTokens: 200000,
      ),
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'ws1',
        commandPort: FakeCommandPort(),
        apiClient: api,
        sessionId: 's1',
        initialAgentId: 'main',
        initialTitle: '测试会话',
        loadTurns: (_, _) async => <Map<String, dynamic>>[_turn('t1')],
        enableRealtime: false,
        enableAttachments: false,
      ),
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(controller.state.contextTokens, 54321);
    expect(controller.state.maxContextTokens, 200000);
  });

  test('收到 agent 状态帧或含 states 的快照后恢复模型、思考与权限模式', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{},
      });
    };
    final api = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final eventsCtrl = StreamController<SessionEvent>.broadcast();
    addTearDown(eventsCtrl.close);
    final controller = SessionWorkspaceController(
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'ws1',
        commandPort: FakeCommandPort(),
        apiClient: api,
        sessionId: 's1',
        initialAgentId: 'main',
        initialTitle: '测试会话',
        loadTurns: (_, _) async => <Map<String, dynamic>>[_turn('t1')],
        sessionEvents: eventsCtrl.stream,
        enableRealtime: false,
        enableAttachments: false,
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await _waitUntil(() => controller.state.turns.isNotEmpty);

    eventsCtrl.add(
      SessionStreamEvent(
        hostId: 'h1',
        sessionId: 's1',
        agentId: 'main',
        payload: const <String, dynamic>{
          'type': 'agent',
          'status': 'idle',
          'model': 'kimi-code/k3',
          'thinking': 'max',
          'permission_mode': 'auto',
        },
      ),
    );
    await _waitUntil(() => controller.state.model == 'kimi-code/k3');
    expect(controller.state.thinking, 'max');
    expect(controller.state.permissionMode, 'auto');

    eventsCtrl.add(
      const SessionSnapshotEvent(
        hostId: 'h1',
        sessionId: 's1',
        agentId: 'main',
        epoch: 'ep1',
        baseSeq: 10,
        cursor: 'cur-10',
        headMarker: <String, dynamic>{},
        turns: <Map<String, dynamic>>[],
        hasMore: false,
        states: <String, dynamic>{
          'agent': <String, dynamic>{
            'status': 'idle',
            'model': 'kimi-code/k2',
            'thinking': 'low',
            'permission_mode': 'yolo',
          },
          'context': <String, dynamic>{
            'context_tokens': 9000,
            'max_context_tokens': 200000,
          },
          'queue': <String, dynamic>{
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'sq1', 'text_preview': '快照里的排队消息'},
            ],
          },
        },
      ),
    );
    await _waitUntil(() => controller.state.model == 'kimi-code/k2');
    expect(controller.state.thinking, 'low');
    expect(controller.state.permissionMode, 'yolo');
    expect(controller.state.contextTokens, 9000);
    expect(controller.state.maxContextTokens, 200000);
    expect(controller.state.queue.queued.single.promptId, 'sq1');
  });
}
