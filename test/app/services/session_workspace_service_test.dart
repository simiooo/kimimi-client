import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Map<String, dynamic> _turn(String id, String text) {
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
        'text': text,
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
      throw StateError('waitUntil timed out after $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

HostApiClient _apiClient({
  Map<String, dynamic>? sessionDetail,
  List<String>? requestedPaths,
}) {
  final adapter = FakeHttpClientAdapter();
  adapter.fallback = (request) {
    final path = request.uri.path;
    requestedPaths?.add(path);
    if (path == '/api/v1/sessions/s1' && sessionDetail != null) {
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
  return HostApiClient(
    baseUrl: 'http://127.0.0.1:18800',
    httpClientAdapter: adapter,
  );
}

SessionWorkspaceDeps _deps({
  required TestHarness harness,
  required FakeCommandPort port,
  required HostApiClient apiClient,
  Future<List<Map<String, dynamic>>> Function(String, String)? loadTurns,
  Stream<SessionEvent>? events,
  Duration historyLoadTimeout = const Duration(seconds: 8),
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
    loadTurns: loadTurns,
    sessionEvents: events,
    enableRealtime: false,
    enableAttachments: false,
    historyLoadTimeout: historyLoadTimeout,
  );
}

void main() {
  test('初次进入先 loading，REST 返回非空 turns 后 ready 并写入状态', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final completer = Completer<List<Map<String, dynamic>>>();
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(),
        loadTurns: (_, _) => completer.future,
      ),
    );
    addTearDown(controller.dispose);

    final initFuture = controller.initialize();
    expect(controller.initialHistoryStatus, SessionHistoryLoadStatus.loading);
    expect(controller.isInitialHistoryLoading, isTrue);
    await initFuture;
    expect(controller.isInitialHistoryLoading, isTrue);
    expect(controller.initialHistoryError, isNull);

    completer.complete(<Map<String, dynamic>>[_turn('t1', '你好')]);
    await _waitUntil(
      () => controller.initialHistoryStatus == SessionHistoryLoadStatus.ready,
    );
    expect(controller.isInitialHistoryLoading, isFalse);
    expect(controller.initialHistoryError, isNull);
    expect(controller.state.turns, hasLength(1));
    expect(controller.state.turns.first.turnId, 't1');
  });

  test(
    '旧 Gateway turns 404 保持 loading，WS 快照到达后 ready 并合并 states 与 turns',
    () async {
      final harness = await createTestHarness(onboardingCompleted: true);
      addTearDown(harness.dispose);
      final events = StreamController<SessionEvent>.broadcast();
      addTearDown(events.close);
      final loadCompleter = Completer<List<Map<String, dynamic>>>();
      final controller = SessionWorkspaceController(
        deps: _deps(
          harness: harness,
          port: FakeCommandPort(),
          apiClient: _apiClient(),
          loadTurns: (_, _) => loadCompleter.future,
          events: events.stream,
          historyLoadTimeout: const Duration(seconds: 5),
        ),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      loadCompleter.completeError(
        GatewayApiException(
          ApiError.httpFallback(httpStatus: 404, msg: 'not found'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(controller.initialHistoryStatus, SessionHistoryLoadStatus.loading);
      expect(controller.isInitialHistoryLoading, isTrue);
      expect(controller.initialHistoryError, isNull);

      events.add(
        SessionSnapshotEvent(
          hostId: 'h1',
          sessionId: 's1',
          agentId: 'main',
          epoch: 'e1',
          baseSeq: 1,
          cursor: 'c1',
          headMarker: const <String, dynamic>{},
          turns: <Map<String, dynamic>>[_turn('snap-1', '快照消息')],
          hasMore: false,
          states: const <String, dynamic>{
            'agent': <String, dynamic>{
              'status': 'idle',
              'model': 'kimi-k2',
              'thinking': 'on',
              'permission_mode': 'auto',
            },
            'context': <String, dynamic>{
              'context_tokens': 1234,
              'max_context_tokens': 200000,
            },
            'session': <String, dynamic>{'id': 's1', 'title': '测试会话'},
          },
        ),
      );
      await _waitUntil(
        () => controller.initialHistoryStatus == SessionHistoryLoadStatus.ready,
      );
      expect(controller.isInitialHistoryLoading, isFalse);
      expect(controller.initialHistoryError, isNull);
      expect(controller.state.model, 'kimi-k2');
      expect(controller.state.thinking, 'on');
      expect(controller.state.permissionMode, 'auto');
      expect(controller.state.contextTokens, 1234);
      expect(controller.state.turns.map((turn) => turn.turnId), ['snap-1']);
    },
  );

  test('REST 成功返回空列表 → ready 且 turns 为空（真实空会话）', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(),
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await _waitUntil(
      () => controller.initialHistoryStatus == SessionHistoryLoadStatus.ready,
    );
    expect(controller.isInitialHistoryLoading, isFalse);
    expect(controller.initialHistoryError, isNull);
    expect(controller.state.turns, isEmpty);
  });

  test('REST 挂起超时进入 error，重试后重新 loading 并在成功时恢复 ready', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    var calls = 0;
    final hanging = Completer<List<Map<String, dynamic>>>();
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(),
        loadTurns: (_, _) {
          calls++;
          if (calls == 1) return hanging.future;
          return Future<List<Map<String, dynamic>>>.value(
            <Map<String, dynamic>>[_turn('t2', '重试成功')],
          );
        },
        historyLoadTimeout: const Duration(milliseconds: 100),
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(controller.isInitialHistoryLoading, isTrue);

    await _waitUntil(
      () => controller.initialHistoryStatus == SessionHistoryLoadStatus.error,
      timeout: const Duration(seconds: 2),
    );
    expect(controller.isInitialHistoryLoading, isFalse);
    expect(controller.initialHistoryError, isNotNull);
    expect(controller.initialHistoryError!.trim(), isNotEmpty);
    expect(controller.initialHistoryNeedsLogin, isFalse);

    unawaited(controller.retryInitialHistory());
    expect(controller.isInitialHistoryLoading, isTrue);
    await _waitUntil(
      () => controller.initialHistoryStatus == SessionHistoryLoadStatus.ready,
    );
    expect(controller.isInitialHistoryLoading, isFalse);
    expect(controller.initialHistoryError, isNull);
    expect(controller.state.turns, hasLength(1));
    expect(controller.state.turns.first.turnId, 't2');
  });

  test('REST 401 立即进入 error 且提示登录，不等超时', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(),
        loadTurns: (_, _) async => throw GatewayApiException(
          ApiError.httpFallback(httpStatus: 401, msg: 'unauthorized'),
        ),
        historyLoadTimeout: const Duration(seconds: 10),
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await _waitUntil(
      () => controller.initialHistoryStatus == SessionHistoryLoadStatus.error,
    );
    expect(controller.initialHistoryNeedsLogin, isTrue);
    expect(controller.initialHistoryError, isNotNull);
    expect(controller.initialHistoryError!, contains('登录'));
  });

  test('会话详情元信息兜底补 model/thinking/permissionMode，且不覆盖已有 WS 值', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final requested = <String>[];
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(
          requestedPaths: requested,
          sessionDetail: const <String, dynamic>{
            'id': 's1',
            'agent_config': <String, dynamic>{
              'model': 'kimi-k2',
              'thinking': 'on',
              'permission_mode': 'auto',
            },
          },
        ),
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await _waitUntil(() => controller.state.model == 'kimi-k2');
    expect(controller.state.thinking, 'on');
    expect(controller.state.permissionMode, 'auto');
    expect(requested, contains('/api/v1/sessions/s1'));

    final requested2 = <String>[];
    final controller2 = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: FakeCommandPort(),
        apiClient: _apiClient(
          requestedPaths: requested2,
          sessionDetail: const <String, dynamic>{
            'model': 'stale-rest-model',
            'thinking': 'off',
            'permission_mode': 'yolo',
          },
        ),
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      ),
      initialState: const ConversationState(
        model: 'ws-model',
        thinking: 'high',
        permissionMode: 'manual',
      ),
    );
    addTearDown(controller2.dispose);
    await controller2.initialize();
    await _waitUntil(() => requested2.contains('/api/v1/sessions/s1'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller2.state.model, 'ws-model');
    expect(controller2.state.thinking, 'high');
    expect(controller2.state.permissionMode, 'manual');
  });
}
