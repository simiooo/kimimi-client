import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Map<String, dynamic> _turnWithOrdinal(int ordinal) {
  return <String, dynamic>{
    'turn_id': 't-$ordinal',
    'ordinal': ordinal,
    'status': 'ended',
    'outcome': 'completed',
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'item_id': 'u-$ordinal',
        'type': 'user_message',
        'status': 'ended',
        'text': '第 $ordinal 条消息',
        'placement': 'opener',
      },
    ],
  };
}

Future<SessionWorkspaceController> _readyController(
  TestHarness harness, {
  int initialStart = 100,
  int initialCount = 50,
  bool initialHasMore = true,
  required Future<({List<Map<String, dynamic>> turns, bool hasMore})> Function(
    String sessionId,
    String agentId,
    int? beforeOrdinal,
    int pageSize,
  )
  loadPage,
}) async {
  final adapter = FakeHttpClientAdapter();
  adapter.fallback = (request) {
    if (request.uri.path == '/api/v1/sessions/s1/agents/main/turns') {
      final turns = <Map<String, dynamic>>[
        for (var i = 0; i < initialCount; i++)
          _turnWithOrdinal(initialStart + i),
      ];
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{'turns': turns, 'has_more': initialHasMore},
      });
    }
    return FakeHttpClientAdapter.responseJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{},
    });
  };
  final controller = SessionWorkspaceController(
    deps: SessionWorkspaceDeps(
      db: harness.db,
      hostId: 'h1',
      baseUrl: 'http://127.0.0.1:18800',
      mode: 'gateway',
      ownerUserKey: 'device',
      workspaceId: 'ws1',
      commandPort: FakeCommandPort(),
      apiClient: HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        httpClientAdapter: adapter,
      ),
      sessionId: 's1',
      initialAgentId: 'main',
      loadTurnsPage: loadPage,
      enableRealtime: false,
      enableAttachments: false,
    ),
  );
  addTearDown(controller.dispose);
  await controller.initialize();
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (controller.state.turns.length != initialCount) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError(
        'initial turns timeout: got ' +
            controller.state.turns.length.toString(),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return controller;
}

void main() {
  test('上翻分页携带最小 ordinal 排他游标前插、按 turnId 去重并维护 hasMore', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    var calls = 0;
    final controller = await _readyController(
      harness,
      loadPage: (sessionId, agentId, beforeOrdinal, pageSize) async {
        calls++;
        expect(sessionId, 's1');
        expect(agentId, 'main');
        expect(pageSize, 50);
        if (calls == 1) {
          expect(beforeOrdinal, 100);
          return (
            turns: <Map<String, dynamic>>[
              for (var i = 60; i < 110; i++) _turnWithOrdinal(i),
            ],
            hasMore: true,
          );
        }
        expect(beforeOrdinal, 60);
        return (
          turns: <Map<String, dynamic>>[
            for (var i = 20; i < 60; i++) _turnWithOrdinal(i),
          ],
          hasMore: false,
        );
      },
    );
    expect(controller.state.turns, hasLength(50));
    expect(controller.state.hasMoreHistory, isTrue);

    await controller.loadOlderHistory();
    expect(controller.state.turns, hasLength(90));
    expect(controller.state.turns.first.ordinal, 60);
    expect(controller.state.turns.last.ordinal, 149);
    expect(controller.state.hasMoreHistory, isTrue);
    expect(controller.state.isLoadingOlder, isFalse);

    await controller.loadOlderHistory();
    expect(controller.state.turns, hasLength(130));
    expect(controller.state.turns.first.ordinal, 20);
    expect(controller.state.hasMoreHistory, isFalse);

    await controller.loadOlderHistory();
    expect(calls, 2);
  });

  test('并发触发被单次闩锁去重且只请求一页', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final completer =
        Completer<({List<Map<String, dynamic>> turns, bool hasMore})>();
    var calls = 0;
    final controller = await _readyController(
      harness,
      loadPage: (sessionId, agentId, beforeOrdinal, pageSize) {
        calls++;
        return completer.future;
      },
    );

    final f1 = controller.loadOlderHistory();
    final f2 = controller.loadOlderHistory();
    expect(calls, 1);
    expect(controller.state.isLoadingOlder, isTrue);

    completer.complete((
      turns: <Map<String, dynamic>>[
        for (var i = 80; i < 100; i++) _turnWithOrdinal(i),
      ],
      hasMore: false,
    ));
    await Future.wait(<Future<void>>[f1, f2]);
    expect(controller.state.isLoadingOlder, isFalse);
    expect(controller.state.turns, hasLength(70));
    expect(controller.state.hasMoreHistory, isFalse);
  });

  test('加载失败保留原历史并置错误态，重试清除错误并合并成功', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    var shouldFail = true;
    final controller = await _readyController(
      harness,
      loadPage: (sessionId, agentId, beforeOrdinal, pageSize) async {
        if (shouldFail) throw Exception('offline');
        return (
          turns: <Map<String, dynamic>>[
            for (var i = 80; i < 100; i++) _turnWithOrdinal(i),
          ],
          hasMore: false,
        );
      },
    );

    await controller.loadOlderHistory();
    expect(controller.state.historyError, isNotNull);
    expect(controller.state.isLoadingOlder, isFalse);
    expect(controller.state.hasMoreHistory, isTrue);
    expect(controller.state.turns, hasLength(50));

    shouldFail = false;
    await controller.loadOlderHistory();
    expect(controller.state.historyError, isNull);
    expect(controller.state.isLoadingOlder, isFalse);
    expect(controller.state.turns, hasLength(70));
    expect(controller.state.hasMoreHistory, isFalse);
  });

  test('最小 ordinal 为 0 时直接收敛 hasMore=false 且不发请求', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    var calls = 0;
    final controller = await _readyController(
      harness,
      initialStart: 0,
      loadPage: (sessionId, agentId, beforeOrdinal, pageSize) async {
        calls++;
        return (turns: const <Map<String, dynamic>>[], hasMore: false);
      },
    );

    await controller.loadOlderHistory();
    expect(calls, 0);
    expect(controller.state.hasMoreHistory, isFalse);
    expect(controller.state.isLoadingOlder, isFalse);
  });
}
