import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/app/pages/session_workspace_page.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/sync/sync_events.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/fake_http_client_adapter.dart';
import 'support/assembly_support.dart';

ComposerSubmitRequest _requestFor(
  ComposerDraftController draft,
  String promptId,
) {
  final snapshot = draft.snapshotForSend(promptId: promptId);
  return ComposerSubmitRequest(
    promptId: promptId,
    scope: draft.scope,
    wireText: snapshot.wireText,
    displayText: snapshot.displayText,
    content: snapshot.content,
    skills: snapshot.skillsJson.isEmpty ? null : snapshot.skillsJson,
    delivery: snapshot.delivery,
    clientYjsUpdate: snapshot.fullUpdateBase64,
    attachments: snapshot.attachments,
    commandState: snapshot.commandState,
  );
}

SessionWorkspaceDeps _deps({
  required TestHarness harness,
  required SessionCommandPort port,
  required HostApiClient apiClient,
  String? sessionId,
  String? draftUlid,
  String mode = 'gateway',
  String workspaceId = 'ws1',
  Future<List<Map<String, dynamic>>> Function(String, String)? loadTurns,
  Stream<SessionEvent>? events,
  SwarmController Function()? createSwarmController,
}) {
  return SessionWorkspaceDeps(
    db: harness.db,
    hostId: 'h1',
    baseUrl: 'http://127.0.0.1:18800',
    mode: mode,
    ownerUserKey: 'device',
    workspaceId: workspaceId,
    commandPort: port,
    apiClient: apiClient,
    sessionId: sessionId,
    draftUlid: draftUlid,
    initialAgentId: 'main',
    initialTitle: '测试会话',
    loadTurns: loadTurns ?? (_, _) async => const <Map<String, dynamic>>[],
    sessionEvents: events,
    createSwarmController: createSwarmController,
    enableRealtime: false,
    enableAttachments: false,
  );
}

void main() {
  testWidgets('会话工作台渲染 ChatDetailPage + Composer 与图标工具条，队列/子任务/预览弹层可用', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final port = FakeCommandPort();
    final adapter = FakeHttpClientAdapter();
    final apiClient = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: port,
        apiClient: apiClient,
        sessionId: 's1',
        loadTurns: (_, _) async => <Map<String, dynamic>>[
          <String, dynamic>{
            'turn_id': 't1',
            'ordinal': 1,
            'status': 'ended',
            'outcome': 'completed',
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'u1',
                'type': 'user_message',
                'status': 'ended',
                'text': '看看 README.md',
                'placement': 'opener',
              },
              <String, dynamic>{
                'item_id': 'a1',
                'type': 'assistant_message',
                'status': 'ended',
                'text': '已完成，文件在 `docs/plan.md`',
              },
            ],
          },
        ],
        createSwarmController: () => SwarmController(
          sessionId: 's1',
          upstreamEvents: const Stream<Map<String, dynamic>>.empty(),
          taskCommand: (type, payload) async => const <String, dynamic>{},
        ),
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KimiTheme.light(),
          home: SessionWorkspacePage.test(controller: controller),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(ChatDetailPage).evaluate().isNotEmpty,
      reason: 'ChatDetailPage 渲染',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('composer-text-field'))
          .evaluate()
          .isNotEmpty,
      reason: 'ComposerBar 挂载',
    );
    // 外层不再平铺 4 个圆形工具按钮，入口统一收进右上「...」选项菜单。
    expect(find.byKey(const ValueKey('workspace-queue-action')), findsNothing);
    expect(find.byKey(const ValueKey('workspace-swarm-action')), findsNothing);
    expect(find.byKey(const ValueKey('workspace-acl-action')), findsNothing);
    expect(
      find.byKey(const ValueKey('workspace-preview-action')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    Future<void> openMenu() async {
      await tester.tap(find.byKey(const Key('chat-options-button')));
      await pumpUntil(
        tester,
        () => find
            .byKey(const ValueKey('workspace-queue-action'))
            .evaluate()
            .isNotEmpty,
        reason: '选项菜单打开',
      );
      await tester.pump(const Duration(milliseconds: 350));
    }

    await openMenu();
    expect(
      find.byKey(const ValueKey('workspace-queue-action')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('workspace-swarm-action')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('workspace-acl-action')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('workspace-preview-action')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('composer-menu-add')), findsOneWidget);
    expect(find.byKey(const Key('composer-menu-mention')), findsOneWidget);
    expect(find.byKey(const Key('composer-menu-command')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('workspace-queue-action')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('queue-title')).evaluate().isNotEmpty,
      reason: '队列弹层打开',
    );
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('消息队列（0）'), findsOneWidget);
    await tester.tap(find.byKey(const Key('queue-close-button')));
    await tester.pump(const Duration(milliseconds: 500));

    await openMenu();
    await tester.tap(find.byKey(const ValueKey('workspace-swarm-action')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('swarm-empty-title')).evaluate().isNotEmpty,
      reason: '子任务弹层打开',
    );
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('子任务'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('gentle_sheet_close')));
    await tester.pump(const Duration(milliseconds: 500));

    await openMenu();
    await tester.tap(find.byKey(const ValueKey('workspace-preview-action')));
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('preview-path-field'))
          .evaluate()
          .isNotEmpty,
      reason: '预览选择弹层打开',
    );
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byKey(const ValueKey('preview-open-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gentle_sheet_close')));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('新建草稿首发：先建会话再以 consume_room 发送并回传 updated_doc_state', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final port = FakeCommandPort()..createSessionResult = 'session_created_1';
    final adapter = FakeHttpClientAdapter();
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'state': 'submitted',
        'accepted_as': 'turn',
        'updated_doc_state': 'DOC_STATE_BASE64',
        'job_id': 'job_1',
      },
    });
    final apiClient = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final created = <String>[];
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: port,
        apiClient: apiClient,
        draftUlid: 'draft_ulid_1',
      ),
    );
    controller.onSessionCreated = created.add;
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    final draft = controller.draftController!;
    draft.applyDisplayEdit('第一条消息内容');
    await draft.flush();

    final request = _requestFor(draft, 'prompt_1');
    final result = await controller.submitPrompt(request);
    expect(result.isSuccess, isTrue, reason: result.errorMessage);
    expect(result.updatedDocStateBase64, 'DOC_STATE_BASE64');
    expect(result.jobId, 'job_1');
    expect(port.createSessionCalls, 1);
    expect(port.createSessionArgs.single['workspaceId'], 'ws1');
    expect(port.createSessionArgs.single['draftUlid'], 'draft_ulid_1');
    expect(
      port.createSessionArgs.single['idempotencyKey'],
      'create_draft_ulid_1',
    );
    expect(port.createSessionArgs.single['title'], '第一条消息内容');
    expect(controller.sessionId, 'session_created_1');
    expect(created, <String>['session_created_1']);
    expect(adapter.requestCount, 1);
    final recorded = adapter.lastRequest;
    expect(
      recorded.uri.path,
      contains('/api/v1/sessions/session_created_1/prompts:commit'),
    );
    expect(recorded.headers['Idempotency-Key'], 'prompt_1');
    final body = jsonDecode(recorded.bodyText) as Map<String, dynamic>;
    expect(body['payload_source'], 'consume_room');
    expect(body['prompt_id'], 'prompt_1');
    expect(body['client_yjs_update'], request.clientYjsUpdate);

    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'state': 'submitted',
        'accepted_as': 'turn',
        'updated_doc_state': 'DOC_STATE_2',
      },
    });
    final secondRequest = _requestFor(draft, 'prompt_2');
    final second = await controller.submitPrompt(secondRequest);
    expect(second.isSuccess, isTrue);
    expect(port.createSessionCalls, 1);
  });

  test('直连模式发送走 fixed_payload 命令端口；内置 /compact 成功且未知命令不抛错', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final port = FakeCommandPort();
    final apiClient = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: FakeHttpClientAdapter(),
    );
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: port,
        apiClient: apiClient,
        sessionId: 's_direct',
        mode: 'direct',
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    final draft = controller.draftController!;
    draft.applyDisplayEdit('直连消息');
    await draft.flush();
    final request = _requestFor(draft, 'prompt_direct');

    final result = await controller.submitPrompt(request);
    expect(result.isSuccess, isTrue);
    expect(port.sentPrompts, hasLength(1));
    expect(port.sentPrompts.single.payloadSource, PayloadSource.fixedPayload);
    expect(port.sentPrompts.single.sessionId, 's_direct');

    final compact = await controller.submitBuiltinAction(
      'compact',
      '总结一下',
      request,
    );
    expect(compact.isSuccess, isTrue);
    expect(port.compactCalls, hasLength(1));
    expect(port.compactCalls.single['sessionId'], 's_direct');
    expect(port.compactCalls.single['instruction'], '总结一下');

    await controller.controlGoal('pause');
    expect(port.agentConfigPatches.last.goalControl, 'pause');

    final goalResult = await controller.submitBuiltinAction(
      'goal',
      '完成全量验收',
      request,
    );
    expect(goalResult.isSuccess, isTrue);
    expect(port.agentConfigPatches.last.goalObjective, '完成全量验收');
    expect(port.sentPrompts, hasLength(1));

    final unknown = await controller.submitBuiltinAction('hack', '', request);
    expect(unknown.isSuccess, isFalse);
  });

  test('实时事件流：快照初始化 turns，增量帧归约到当前 agent 状态', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final port = FakeCommandPort();
    final apiClient = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: FakeHttpClientAdapter(),
    );
    final events = StreamController<SessionEvent>.broadcast();
    addTearDown(events.close);
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: port,
        apiClient: apiClient,
        sessionId: 's_rt',
        events: events.stream,
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    events.add(
      const SessionSnapshotEvent(
        hostId: 'h1',
        sessionId: 's_rt',
        agentId: 'main',
        epoch: 'e1',
        baseSeq: 1,
        cursor: 'c1',
        headMarker: <String, dynamic>{},
        turns: <Map<String, dynamic>>[
          <String, dynamic>{
            'turn_id': 'turn_snap',
            'ordinal': 1,
            'status': 'ended',
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'item_id': 'u1',
                'type': 'user_message',
                'status': 'ended',
                'text': '快照消息',
                'placement': 'opener',
              },
            ],
          },
        ],
        hasMore: false,
        states: <String, dynamic>{},
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.turns.map((turn) => turn.turnId), ['turn_snap']);

    events.add(
      const SessionStreamEvent(
        hostId: 'h1',
        sessionId: 's_rt',
        agentId: 'main',
        payload: <String, dynamic>{
          'type': 'agent',
          'agent_id': 'main',
          'status': 'running',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.isAgentRunning, isTrue);
  });

  test('侧聊创建与关闭走 :btw / :cancel / :close 并切换标签状态', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final port = FakeCommandPort();
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      final path = request.uri.path;
      if (path == '/api/v1/sessions/s_side:btw') {
        return FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'agent_id': 'btw_1', 'title': '侧聊一'},
        });
      }
      if (path == '/api/v1/sessions/s_side:cancel') {
        return FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'cancelled': true},
        });
      }
      if (path == '/api/v1/sessions/s_side/agents/btw_1:close') {
        return FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'closed': true},
        });
      }
      return FakeHttpClientAdapter.responseJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{},
      });
    };
    final apiClient = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
    );
    final controller = SessionWorkspaceController(
      deps: _deps(
        harness: harness,
        port: port,
        apiClient: apiClient,
        sessionId: 's_side',
      ),
    );
    await controller.initialize();
    addTearDown(() async {
      if (!controller.isDisposed) controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    await controller.createSideChat();
    expect(controller.sideChats, hasLength(1));
    expect(controller.sideChats.single.agentId, 'btw_1');
    expect(controller.activeAgentId, 'btw_1');
    expect(
      adapter.requests.map((request) => request.uri.path),
      contains('/api/v1/sessions/s_side:btw'),
    );

    await controller.closeSideChat('btw_1');
    expect(controller.sideChats, isEmpty);
    expect(controller.activeAgentId, 'main');
    expect(
      adapter.requests.map((request) => request.uri.path),
      containsAll(<String>[
        '/api/v1/sessions/s_side:btw',
        '/api/v1/sessions/s_side:cancel',
        '/api/v1/sessions/s_side/agents/btw_1:close',
      ]),
    );
  });
}
