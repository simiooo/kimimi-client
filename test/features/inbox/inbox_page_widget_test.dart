import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:material_ui/material_ui.dart';

const InboxHostDescriptor _homeHost = InboxHostDescriptor(
  hostId: 'h1',
  name: '家中电脑',
  baseUrl: 'http://h1.local',
);
const InboxHostDescriptor _officeHost = InboxHostDescriptor(
  hostId: 'h2',
  name: '公司工作站',
  baseUrl: 'http://h2.local',
);

Widget _wrap(Widget child) {
  return MaterialApp(theme: KimiTheme.light(), home: child);
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxSteps = 60,
  Duration step = const Duration(milliseconds: 20),
  String reason = 'condition',
}) async {
  for (var i = 0; i < maxSteps; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
  fail('Timed out waiting for: $reason');
}

Future<void> _pumpFrames(WidgetTester tester, {int count = 4}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Map<String, dynamic> _session(
  String id, {
  String title = '',
  String workspaceId = '',
  String workspaceName = '',
  String pendingInteraction = 'none',
  int approvalCount = 0,
  int questionCount = 0,
  String activity = 'idle',
  int subagents = 0,
  int updatedAtMs = 1700000000000,
  String? interactionId,
}) {
  return <String, dynamic>{
    'id': id,
    'title': title.isEmpty ? '会话 $id' : title,
    'workspace_id': workspaceId,
    'workspace_name': workspaceName,
    'pending_interaction': pendingInteraction,
    'pending_approval_count': approvalCount,
    'pending_question_count': questionCount,
    'activity': activity,
    'running_subagent_count': subagents,
    'updated_at_ms': updatedAtMs,
    'interaction_id': ?interactionId,
  };
}

Map<String, Future<List<Map<String, dynamic>>> Function()> _baseHandlers() {
  return <String, Future<List<Map<String, dynamic>>> Function()>{
    'h1': () async => <Map<String, dynamic>>[
      _session(
        'session_1',
        title: '修复登录',
        workspaceId: 'ws-1',
        workspaceName: '客户端项目',
        pendingInteraction: 'approval',
        approvalCount: 2,
        updatedAtMs: 1700000000000,
        interactionId: 'int-1',
      ),
      _session(
        'session_2',
        title: '跑测试',
        workspaceId: 'ws-1',
        workspaceName: '客户端项目',
        activity: 'turn',
        subagents: 3,
        updatedAtMs: 1699999900000,
      ),
    ],
    'h2': () async => <Map<String, dynamic>>[
      _session(
        'session_1',
        title: '部署脚本',
        workspaceId: 'ws-2',
        workspaceName: '运维项目',
        pendingInteraction: 'question',
        updatedAtMs: 1699999800000,
        interactionId: 'q-2',
      ),
    ],
  };
}

void main() {
  testWidgets('渲染分区、审批盾牌与数量、子任务 badge、主机胶囊与跳转回调', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) => handlers[host.hostId]!(),
      autoRefreshInterval: null,
    );
    addTearDown(controller.dispose);
    final intents = <InboxOpenSessionIntent>[];
    final fixedNow = DateTime.fromMillisecondsSinceEpoch(
      1700000000000 + 3 * 60 * 1000,
    );

    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: controller,
          autoRefresh: false,
          clock: () => fixedNow,
          onOpenSession: intents.add,
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => controller.items.length == 3 && !controller.isLoading,
      reason: 'initial aggregate load',
    );
    await _pumpFrames(tester);

    expect(find.text('收件箱'), findsOneWidget);
    expect(find.byKey(const Key('inbox-section-pending')), findsOneWidget);
    expect(find.byKey(const Key('inbox-section-running')), findsOneWidget);
    expect(find.text('待你处理'), findsOneWidget);
    expect(find.text('正在运行'), findsOneWidget);
    expect(find.text('待处理 (2)'), findsOneWidget);
    expect(find.text('运行中 (1)'), findsOneWidget);
    expect(find.byKey(const Key('inbox-total-badge')), findsOneWidget);

    expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsOneWidget);
    final countBadge = find.byKey(
      const Key('inbox-pending-count-h1-session_1'),
    );
    expect(countBadge, findsOneWidget);
    expect(
      find.descendant(of: countBadge, matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inbox-pending-count-h2-session_1')),
      findsNothing,
    );

    expect(find.text('3 个子任务'), findsOneWidget);
    expect(find.text('对话执行中'), findsOneWidget);
    expect(find.text('3 分钟前'), findsOneWidget);
    expect(find.text('待审批'), findsOneWidget);
    expect(find.text('待回答'), findsOneWidget);

    // 两家主机各自的主机胶囊标签（同名 sessionId 各占一条）。
    final h1Pill = find.byKey(const Key('inbox-host-pill-h1-session_1'));
    expect(h1Pill, findsOneWidget);
    expect(
      find.descendant(of: h1Pill, matching: find.text('家中电脑')),
      findsOneWidget,
    );
    final h2Pill = find.byKey(const Key('inbox-host-pill-h2-session_1'));
    expect(h2Pill, findsOneWidget);
    expect(
      find.descendant(of: h2Pill, matching: find.text('公司工作站')),
      findsOneWidget,
    );

    // 点击「去处理」：focusInteraction = true，带 host/session/interaction。
    await tester.tap(find.byKey(const Key('inbox-action-h1-session_1')));
    await _pumpFrames(tester, count: 1);
    expect(intents, hasLength(1));
    expect(
      intents.last,
      const InboxOpenSessionIntent(
        hostId: 'h1',
        sessionId: 'session_1',
        workspaceId: 'ws-1',
        interactionId: 'int-1',
        focusInteraction: true,
      ),
    );

    // 主机 2 同名 sessionId 路由到各自 host。
    await tester.tap(find.byKey(const Key('inbox-action-h2-session_1')));
    await _pumpFrames(tester, count: 1);
    expect(intents, hasLength(2));
    expect(intents.last.hostId, 'h2');
    expect(intents.last.sessionId, 'session_1');
    expect(intents.last.focusInteraction, isTrue);

    // 点击运行中条目：focusInteraction = false。
    await tester.tap(find.byKey(const Key('inbox-item-h1-session_2')));
    await _pumpFrames(tester, count: 1);
    expect(intents, hasLength(3));
    expect(intents.last.hostId, 'h1');
    expect(intents.last.sessionId, 'session_2');
    expect(intents.last.focusInteraction, isFalse);

    // 切换筛选只本地过滤，不发网络请求。
    final callsBefore = controller.hostLoadStates['h1']!.itemCount;
    await tester.tap(find.byKey(const Key('inbox-filter-pending')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('inbox-item-h1-session_2')), findsNothing);
    expect(find.byKey(const Key('inbox-item-h1-session_1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inbox-host-filter-h2')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('inbox-item-h1-session_1')), findsNothing);
    expect(find.byKey(const Key('inbox-item-h2-session_1')), findsOneWidget);
    expect(controller.hostLoadStates['h1']!.itemCount, callsBefore);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390x844 与 1400x1000 无 RenderFlex overflow', (tester) async {
    for (final size in const <Size>[Size(390, 844), Size(1400, 1000)]) {
      await tester.binding.setSurfaceSize(size);
      final handlers = _baseHandlers();
      final controller = InboxController(
        hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
        fetcher: (host) => handlers[host.hostId]!(),
        autoRefreshInterval: null,
      );
      await tester.pumpWidget(
        _wrap(
          InboxPage(
            controller: controller,
            autoRefresh: false,
            onOpenSession: (_) {},
          ),
        ),
      );
      await _pumpUntil(
        tester,
        () => controller.items.length == 3 && !controller.isLoading,
        reason: 'load at $size',
      );
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull, reason: 'overflow at $size');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      controller.dispose();
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('刷新按钮与下拉刷新都触发 refresh(force: true)', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    final calls = <String, int>{'h1': 0, 'h2': 0};
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) {
        calls[host.hostId] = calls[host.hostId]! + 1;
        return handlers[host.hostId]!();
      },
      autoRefreshInterval: null,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: controller,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => controller.items.length == 3 && !controller.isLoading,
      reason: 'initial load',
    );
    expect(calls, <String, int>{'h1': 1, 'h2': 1});

    await tester.tap(find.byKey(const Key('inbox-refresh-button')));
    await _pumpUntil(
      tester,
      () => calls['h1'] == 2 && calls['h2'] == 2 && !controller.isRefreshing,
      reason: 'manual refresh',
    );
    await _pumpFrames(tester);

    // 下拉刷新。
    await tester.drag(
      find.byKey(const Key('inbox-list')),
      const Offset(0, 320),
    );
    await _pumpUntil(
      tester,
      () => calls['h1'] == 3 && calls['h2'] == 3,
      maxSteps: 120,
      reason: 'pull to refresh',
    );
    // 让 RefreshIndicator 退出动画完成，避免遗留 ticker/timer。
    await _pumpFrames(tester, count: 30);
  });

  testWidgets('单主机错误横幅与局部重试只刷新失败主机', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    handlers['h2'] = () async => throw StateError('offline');
    final calls = <String, int>{'h1': 0, 'h2': 0};
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) {
        calls[host.hostId] = calls[host.hostId]! + 1;
        return handlers[host.hostId]!();
      },
      autoRefreshInterval: null,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: controller,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () =>
          controller.loadStateFor('h2').isError &&
          controller.loadStateFor('h1').isReady &&
          !controller.isLoading,
      reason: 'h2 error isolated',
    );
    await _pumpFrames(tester);

    expect(controller.loadStateFor('h2').isError, isTrue);
    expect(find.text('公司工作站 连接失败，其余主机已更新'), findsOneWidget);
    expect(find.byKey(const Key('inbox-host-error-h2')), findsOneWidget);
    // 其余主机条目照常显示。
    expect(find.byKey(const Key('inbox-item-h1-session_1')), findsOneWidget);
    expect(find.byKey(const Key('inbox-item-h1-session_2')), findsOneWidget);
    expect(find.byKey(const Key('inbox-all-failed')), findsNothing);
    expect(calls, <String, int>{'h1': 1, 'h2': 1});

    handlers['h2'] = () async => <Map<String, dynamic>>[
      _session('session_1', title: '部署脚本', pendingInteraction: 'question'),
    ];
    await tester.tap(find.byKey(const Key('inbox-retry-host-h2')));
    await _pumpUntil(
      tester,
      () =>
          controller.loadStateFor('h2').isReady &&
          !controller.failedHosts.any((h) => h.hostId == 'h2'),
      reason: 'h2 retry',
    );
    await _pumpFrames(tester);

    expect(calls, <String, int>{'h1': 1, 'h2': 2});
    expect(find.byKey(const Key('inbox-host-error-h2')), findsNothing);
    expect(find.byKey(const Key('inbox-item-h2-session_1')), findsOneWidget);
    expect(find.byKey(const Key('inbox-item-h1-session_1')), findsOneWidget);
  });

  testWidgets('深链处理：有效跳转 / 未知主机提示 / 格式错误提示', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) => handlers[host.hostId]!(),
      autoRefreshInterval: null,
    );
    addTearDown(controller.dispose);
    final intents = <InboxOpenSessionIntent>[];
    final results = <DeepLinkParseResult>[];
    final pageKey = GlobalKey<InboxPageState>();

    await tester.pumpWidget(
      _wrap(
        InboxPage(
          key: pageKey,
          controller: controller,
          autoRefresh: false,
          onOpenSession: intents.add,
          onOpenDeepLink: results.add,
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => controller.items.length == 3 && !controller.isLoading,
      reason: 'initial load',
    );
    final state = pageKey.currentState!;

    // 1. 有效深链：跳到 h2 的会话并聚焦交互。
    final ok = state.handleDeepLink(
      'kimiapp://session/session_9?host_id=h2&workspace_id=w2&focus=interaction',
    );
    expect(ok.isOk, isTrue);
    expect(intents, hasLength(1));
    expect(
      intents.single,
      const InboxOpenSessionIntent(
        hostId: 'h2',
        sessionId: 'session_9',
        workspaceId: 'w2',
        focusInteraction: true,
      ),
    );

    // 2. 未知主机：拒绝并提示。
    final unknown = state.handleDeepLink(
      'kimiapp://session/session_1?host_id=h9',
    );
    expect(unknown.isUnknownHost, isTrue);
    expect(intents, hasLength(1));
    await tester.pump();
    expect(find.text('该链接指向的主机尚未在本机添加'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pump();
    await _pumpFrames(tester);

    // 3. 格式错误（https 冒充）：拒绝并提示。
    final invalid = state.handleDeepLink(
      'https://evil.example/session/session_1?host_id=h1',
    );
    expect(invalid.isInvalid, isTrue);
    expect(intents, hasLength(1));
    await tester.pump();
    expect(find.text('链接无效或已损坏'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pump();
    await _pumpFrames(tester);

    expect(results.map((r) => r.status).toList(), <DeepLinkParseStatus>[
      DeepLinkParseStatus.ok,
      DeepLinkParseStatus.unknownHost,
      DeepLinkParseStatus.invalid,
    ]);

    // 路径形式兼容链接同样可用。
    final pathOk = state.handleDeepLink('kimiapp://h/h1/s/session_2');
    expect(pathOk.isOk, isTrue);
    expect(intents.last.hostId, 'h1');
    expect(intents.last.sessionId, 'session_2');
    expect(intents.last.focusInteraction, isFalse);
  });

  testWidgets('空态：无主机 / 全部安静 / 全部失败并可全部重试', (tester) async {
    await _setSurface(tester, const Size(390, 844));

    // 无主机。
    final noHostController = InboxController(
      hosts: const <InboxHostDescriptor>[],
      fetcher: (_) async => const <Map<String, dynamic>>[],
      autoRefreshInterval: null,
    );
    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: noHostController,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('请先在「主机」页面添加 Kimi CLI 主机'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    noHostController.dispose();

    // 有主机但只有 idle 会话。
    final quietController = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost],
      fetcher: (_) async => <Map<String, dynamic>>[
        _session('s-idle', title: '安静会话'),
      ],
      autoRefreshInterval: null,
    );
    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: quietController,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => quietController.lastRefreshAt != null && !quietController.isLoading,
      reason: 'quiet load',
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('inbox-empty')), findsOneWidget);
    expect(find.text('全部安静，没有待处理或运行中的会话'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    quietController.dispose();

    // 全部主机失败。
    var failing = true;
    final calls = <String, int>{'h1': 0, 'h2': 0};
    final failedController = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) async {
        calls[host.hostId] = calls[host.hostId]! + 1;
        if (failing) throw TimeoutException('timeout');
        return <Map<String, dynamic>>[
          _session('ok-${host.hostId}', pendingInteraction: 'approval'),
        ];
      },
      autoRefreshInterval: null,
    );
    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: failedController,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => failedController.allHostsFailed && !failedController.isLoading,
      reason: 'all hosts failed',
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('inbox-all-failed')), findsOneWidget);
    expect(find.text('所有主机暂时不可达'), findsOneWidget);

    failing = false;
    await tester.tap(find.byKey(const Key('inbox-retry-all')));
    await _pumpUntil(
      tester,
      () => failedController.items.length == 2 && !failedController.isLoading,
      reason: 'retry all',
    );
    await _pumpFrames(tester);
    expect(calls, <String, int>{'h1': 2, 'h2': 2});
    expect(find.byKey(const Key('inbox-all-failed')), findsNothing);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    failedController.dispose();
  });

  testWidgets('卸载后外部 controller 未被销毁且自动刷新 Timer 已停', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    final calls = <String, int>{'h1': 0, 'h2': 0};
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost, _officeHost],
      fetcher: (host) {
        calls[host.hostId] = calls[host.hostId]! + 1;
        return handlers[host.hostId]!();
      },
      autoRefreshInterval: const Duration(milliseconds: 40),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: controller,
          autoRefresh: true,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpUntil(
      tester,
      () => controller.items.length == 3 && !controller.isLoading,
      reason: 'initial load',
    );
    expect(controller.isAutoRefreshActive, isTrue);

    // 卸载页面：外部 controller 不应被 dispose，Timer 应停止。
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();
    expect(controller.isAutoRefreshActive, isFalse);

    final callsAfterUnmount = Map<String, int>.of(calls);
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, callsAfterUnmount);

    // controller 仍可正常使用。
    var notified = 0;
    controller.addListener(() => notified++);
    controller.setFilter(InboxFilter.pending);
    expect(notified, 1);
    expect(controller.filter, InboxFilter.pending);
    await controller.refresh();
    expect(calls['h1'], greaterThan(callsAfterUnmount['h1']!));
  });

  testWidgets('autoRefresh=false 时页面不启动 Timer', (tester) async {
    await _setSurface(tester, const Size(390, 844));
    final handlers = _baseHandlers();
    final controller = InboxController(
      hosts: const <InboxHostDescriptor>[_homeHost],
      fetcher: (host) => handlers[host.hostId]!(),
      autoRefreshInterval: const Duration(milliseconds: 40),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrap(
        InboxPage(
          controller: controller,
          autoRefresh: false,
          onOpenSession: (_) {},
        ),
      ),
    );
    await _pumpFrames(tester, count: 6);
    expect(controller.isAutoRefreshActive, isFalse);
  });
}
