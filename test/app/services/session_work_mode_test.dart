import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/chat/domain/conversation_state.dart';
import 'package:kimi_client/features/composer/domain/composer_models.dart';
import 'package:kimi_client/features/composer/domain/draft_scope.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Future<void> waitUntil(bool Function() cond) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!cond()) {
    if (DateTime.now().isAfter(deadline)) throw StateError('timeout');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  DraftScope scope(String sid) => DraftScope.session(
    hostId: 'h1',
    ownerUserKey: 'device',
    sessionId: sid,
    workspaceId: 'w1',
  );

  ComposerSubmitRequest req(String text) => ComposerSubmitRequest(
    promptId: 'p-${text.hashCode}',
    scope: scope('s1'),
    wireText: text,
    displayText: text,
    content: <Map<String, dynamic>>[
      <String, dynamic>{'type': 'text', 'text': text},
    ],
    skills: null,
    delivery: RunningSendMode.queue,
    clientYjsUpdate: '',
    attachments: const [],
    commandState: ComposerCommandState.empty,
  );

  test('工作模式互斥选择、持久化恢复、goal/plan 原子提交语义', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) => FakeHttpClientAdapter.responseJson({
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{},
    });
    final port = FakeCommandPort();
    final deps = SessionWorkspaceDeps(
      db: harness.db,
      hostId: 'h1',
      baseUrl: 'http://127.0.0.1:18800',
      mode: 'gateway',
      ownerUserKey: 'device',
      workspaceId: 'w1',
      commandPort: port,
      apiClient: HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        httpClientAdapter: adapter,
      ),
      sessionId: 's1',
      initialAgentId: 'main',
      loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      enableRealtime: false,
      enableNetworkIO: false,
      enableAttachments: false,
    );

    final c1 = SessionWorkspaceController(
      deps: deps,
      initialState: const ConversationState(
        planMode: true,
        goal: <String, dynamic>{'objective': '已完成的目标', 'status': 'completed'},
      ),
    );
    addTearDown(c1.dispose);
    await c1.initialize();

    // planMode 已开启时再选 plan：返回提示且不重复置 armed。
    expect(await c1.selectWorkMode('plan'), isNotNull);
    expect(c1.armedWorkMode, isNull);

    // 选 goal 会把服务端 planMode 关掉并持久化 goal 模式；已完成 goal 不阻塞。
    expect(await c1.selectWorkMode('goal'), isNull);
    expect(c1.armedWorkMode, 'goal');
    await waitUntil(() => c1.state.planMode == false);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    // 重复选择相同指令幂等。
    expect(await c1.selectWorkMode('goal'), isNull);
    expect(c1.armedWorkMode, 'goal');

    // 新实例恢复同一 session 的 armed 模式。
    final cReload = SessionWorkspaceController(deps: deps);
    await cReload.initialize();
    cReload.ensureScopedComposerConfigLoaded();
    await waitUntil(() => cReload.armedWorkMode == 'goal');
    cReload.dispose();

    // goal 提交只写 goal_objective（原子 CAS），不额外发普通 prompt。
    final r1 = await c1.submitArmedWorkMode('goal', req('上线前完成回归'));
    expect(r1.isSuccess, isTrue);
    final goalPatch = port.agentConfigPatches.last;
    expect(goalPatch.goalObjective, '上线前完成回归');
    expect(goalPatch.planMode, isFalse);
    expect(c1.armedWorkMode, isNull);

    // plan 先原子提交 plan_mode=true 再发普通 prompt；提交配置失败则保留 armed 供重试。
    expect(await c1.selectWorkMode('plan'), isNull);
    expect(c1.armedWorkMode, 'plan');
    port.setAgentConfigError = Exception('network down');
    final failPlan = await c1.submitArmedWorkMode('plan', req('先规划重构'));
    expect(failPlan.isSuccess, isFalse);
    expect(c1.armedWorkMode, 'plan');
    expect(c1.state.planMode, isFalse);

    port.setAgentConfigError = null;
    final okPlan = await c1.submitArmedWorkMode('plan', req('先规划重构'));
    expect(okPlan.isSuccess, isTrue);
    expect(c1.state.planMode, isTrue);
    expect(c1.armedWorkMode, isNull);
  });

  test('进行中 goal 拒绝重复加入并给出人话提示', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) => FakeHttpClientAdapter.responseJson({
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{},
    });
    final port = FakeCommandPort();
    final c = SessionWorkspaceController(
      deps: SessionWorkspaceDeps(
        db: harness.db,
        hostId: 'h1',
        baseUrl: 'http://127.0.0.1:18800',
        mode: 'gateway',
        ownerUserKey: 'device',
        workspaceId: 'w1',
        commandPort: port,
        apiClient: HostApiClient(
          baseUrl: 'http://127.0.0.1:18800',
          httpClientAdapter: adapter,
        ),
        sessionId: 's1',
        initialAgentId: 'main',
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
        enableRealtime: false,
        enableNetworkIO: false,
        enableAttachments: false,
      ),
      initialState: const ConversationState(
        goal: <String, dynamic>{'objective': '正在推进的目标', 'status': 'active'},
      ),
    );
    addTearDown(c.dispose);
    await c.initialize();
    final notice = await c.selectWorkMode('goal');
    expect(notice, isNotNull);
    expect(notice, contains('目标'));
    expect(c.armedWorkMode, isNull);
  });

  test('loadContextSummary 解析分组与缓冲；/swarm 幂等开启不来回翻转', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) => FakeHttpClientAdapter.responseJson({
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'session_id': 's1',
        'agent_id': 'main',
        'captured_at': 1000,
        'tokens': {'used': 102400, 'max': 1048576},
        'groups': [
          {'role': 'system', 'count': 2, 'tokens': 3600},
          {'role': 'definition', 'count': 20, 'tokens': 15800},
        ],
      },
    });
    final port = FakeCommandPort();
    final deps = SessionWorkspaceDeps(
      db: harness.db,
      hostId: 'h1',
      baseUrl: 'http://127.0.0.1:18800',
      mode: 'gateway',
      ownerUserKey: 'device',
      workspaceId: 'w1',
      commandPort: port,
      apiClient: HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        httpClientAdapter: adapter,
      ),
      sessionId: 's1',
      initialAgentId: 'main',
      loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      enableRealtime: false,
      enableNetworkIO: false,
      enableAttachments: false,
    );
    final c = SessionWorkspaceController(deps: deps);
    addTearDown(c.dispose);
    await c.initialize();
    final usage = await c.loadContextSummary();
    expect(usage.maxTokens, 1048576);
    expect(usage.segments, hasLength(2));
    expect(usage.segments.first.roleKey, 'system');
    expect(usage.autoCompactBufferTokens, greaterThan(0));
    expect(c.state.contextTokens, 102400);

    expect(c.state.swarmMode, isFalse);
    final snap = req('');
    await c.submitBuiltinAction('swarm', '', snap);
    await c.submitBuiltinAction('swarm', '', snap);
    expect(c.state.swarmMode, isTrue);
  });
}
