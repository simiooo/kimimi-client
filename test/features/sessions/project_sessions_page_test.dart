import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

Widget _wrapPage({
  required FakeSessionsListDataSource dataSource,
  required FakeSessionCommandPort port,
  ValueChanged<String>? onOpenSession,
  void Function(String draftUlid, String workspaceId)? onCreateDraftSession,
  ValueChanged<SessionListItem>? onOpenSideChat,
  void Function(SessionListItem session, ForkMode mode)? onForkRequested,
  ValueChanged<ForkResult>? onForkCreated,
  String workspaceId = 'ws1',
  String? projectName = 'Alpha Project',
  String? projectRoot = '/home/u/alpha',
}) {
  return ProviderScope(
    overrides: [
      sessionsListDataSourceProvider.overrideWithValue(dataSource),
      sessionCommandPortProvider.overrideWithValue(port),
    ],
    child: MaterialApp(
      home: ProjectSessionsPage(
        workspaceId: workspaceId,
        projectName: projectName,
        projectRoot: projectRoot,
        onOpenSession: onOpenSession ?? (_) {},
        onCreateDraftSession: onCreateDraftSession ?? (_, _) {},
        onOpenSideChat: onOpenSideChat,
        onForkRequested: onForkRequested,
        onForkCreated: onForkCreated,
      ),
    ),
  );
}

SessionListItem _session(
  String id, {
  String title = 'Session',
  bool busy = false,
  bool unread = false,
  bool draft = false,
  String draftPreview = '',
  bool archived = false,
}) {
  return SessionListItem(
    id: id,
    workspaceId: 'ws1',
    title: title,
    isBusy: busy,
    unreadCount: unread ? 2 : 0,
    hasDraft: draft,
    draftPreview: draftPreview,
    isArchived: archived,
    lastTurnId: 'turn-$id',
    updatedAtMs: 1700000000000,
  );
}

void main() {
  group('ProjectSessionsPage', () {
    testWidgets('首次加载显示骨架，完成后渲染会话列表与项目名称（不显示根路径）', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Fix login')],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      expect(find.byKey(const Key('sessions-skeleton')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sessions-skeleton')), findsNothing);
      expect(find.text('Alpha Project'), findsOneWidget);
      expect(find.byKey(const Key('project-sessions-title')), findsOneWidget);
      expect(find.text('/home/u/alpha'), findsNothing);
      expect(find.byKey(const Key('project-sessions-root')), findsNothing);
      expect(find.text('Fix login'), findsOneWidget);
      expect(dataSource.fetchArgs.single.workspaceId, 'ws1');
    });

    testWidgets('首次加载错误显示「加载失败 · 点击重试」，点重试成功后渲染列表', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Recovered')],
      )..failFetchTimes = 1;
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.text('加载失败 · 点击重试'), findsOneWidget);
      expect(find.byKey(const Key('sessions-retry-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sessions-retry-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sessions-skeleton')), findsNothing);
      expect(find.text('加载失败 · 点击重试'), findsNothing);
      expect(find.text('Recovered'), findsOneWidget);
      expect(dataSource.fetchCalls, 2);
    });

    testWidgets('有缓存数据刷新失败时旧列表仍在并显示顶部细提示', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Cached Session')],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.text('Cached Session'), findsOneWidget);

      dataSource.failFetchTimes = 1;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProjectSessionsPage)),
        listen: false,
      );
      await container.read(sessionListProvider('ws1').notifier).refresh();
      await tester.pump();
      expect(find.text('Cached Session'), findsOneWidget);
      expect(find.byKey(const Key('sessions-stale-banner')), findsOneWidget);
    });

    testWidgets('空会话态显示引导文案', (tester) async {
      final dataSource = FakeSessionsListDataSource();
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.text('还没有会话，点击右上角新建对话'), findsOneWidget);
      expect(find.byKey(const Key('sessions-empty')), findsOneWidget);
    });

    testWidgets('点击新建会话只生成本地 draftUlid 并回调，绝不调用 createSession', (tester) async {
      final dataSource = FakeSessionsListDataSource();
      final port = FakeSessionCommandPort();
      String? capturedUlid;
      String? capturedWs;
      await tester.pumpWidget(
        _wrapPage(
          dataSource: dataSource,
          port: port,
          onCreateDraftSession: (draftUlid, workspaceId) {
            capturedUlid = draftUlid;
            capturedWs = workspaceId;
          },
        ),
      );
      await tester.pumpAndSettle();
      final fetchesBefore = dataSource.fetchCalls;
      await tester.tap(find.byKey(const Key('new-session-draft-button')));
      await tester.pump();
      expect(capturedUlid, isNotNull);
      expect(capturedUlid, isNotEmpty);
      expect(capturedUlid!.length, 26);
      expect(capturedWs, 'ws1');
      expect(port.createSessionCalls, 0);
      expect(port.createDraftUlids, isEmpty);
      expect(dataSource.fetchCalls, fetchesBefore);
      expect(
        dataSource.fetchArgs.every((arg) => arg.workspaceId == 'ws1'),
        isTrue,
      );
    });

    testWidgets('搜索图标展开输入框，150ms 防抖后本地过滤；关闭重置', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [
          _session('s1', title: 'Fix login'),
          _session('s2', title: 'Other task'),
        ],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session-search-field')), findsNothing);
      await tester.tap(find.byKey(const Key('toggle-search-button')));
      await tester.pump();
      expect(find.byKey(const Key('session-search-field')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('session-search-field')),
        'login',
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Other task'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Other task'), findsNothing);
      expect(find.text('Fix login'), findsOneWidget);

      await tester.tap(find.byKey(const Key('toggle-search-button')));
      await tester.pump();
      expect(find.byKey(const Key('session-search-field')), findsNothing);
      expect(find.text('Other task'), findsOneWidget);
    });

    testWidgets('搜索防抖 Timer 在 Widget 销毁时取消，无异常抛出', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'One')],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('toggle-search-button')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('session-search-field')),
        'abc',
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('点击会话行触发 markRead（清蓝点 + 后台请求）与 onOpenSession', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Unread', unread: true)],
      );
      final port = FakeSessionCommandPort();
      String? openedId;
      await tester.pumpWidget(
        _wrapPage(
          dataSource: dataSource,
          port: port,
          onOpenSession: (id) => openedId = id,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unread-dot-s1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('session-row-s1')));
      await tester.pump();
      expect(openedId, 's1');
      expect(find.byKey(const Key('unread-dot-s1')), findsNothing);
      await tester.pump();
      expect(dataSource.markReadSessionIds, ['s1']);
    });

    testWidgets('markRead 后台请求失败不崩溃且蓝点不回滚', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', unread: true)],
      )..failMarkReadTimes = 1;
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-row-s1')));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('unread-dot-s1')), findsNothing);
    });

    testWidgets('信息流不渲染筛选 chips，运行中/草稿/空闲会话全部展示', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [
          _session('s1', title: 'Running', busy: true),
          _session('s2', title: 'Draft', draft: true, draftPreview: 'hello'),
          _session('s3', title: 'Idle'),
        ],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('session-filter-all')), findsNothing);
      expect(find.byKey(const Key('session-filter-running')), findsNothing);
      expect(find.byKey(const Key('session-filter-draft')), findsNothing);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Idle'), findsOneWidget);
      expect(find.byKey(const Key('session-row-s1')), findsOneWidget);
      expect(find.byKey(const Key('session-row-s2')), findsOneWidget);
      expect(find.byKey(const Key('session-row-s3')), findsOneWidget);
    });

    testWidgets('每张会话卡为独立白色超椭圆卡片，新建入口在顶栏且无右下角 FAB', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [
          _session('s1', title: 'Fix login'),
          _session('s2', title: 'Next'),
        ],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const Key('new-session-draft-button')), findsOneWidget);
      final row = find.byKey(const Key('session-row-s1'));
      final materialFinder = find.ancestor(
        of: row,
        matching: find.byType(Material),
      );
      final shapes = tester
          .widgetList<Material>(materialFinder)
          .map((m) => m.shape)
          .whereType<RoundedSuperellipseBorder>()
          .toList();
      expect(shapes, isNotEmpty);
      expect(shapes.first.borderRadius, BorderRadius.circular(26));
      expect(shapes.first.side, BorderSide.none);
    });

    testWidgets('load more 按钮加载下一页并追加去重', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1'), _session('s2')],
        hasMore: true,
        nextPageToken: 'tok2',
      )..pageTwoItems = [_session('s2'), _session('s3')];
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('load-more-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('load-more-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session-row-s3')), findsOneWidget);
      expect(find.byKey(const Key('load-more-button')), findsNothing);
      expect(dataSource.fetchArgs.last.pageToken, 'tok2');
    });

    testWidgets('Options Pin 触发 setPin 并更新置顶图标', (tester) async {
      final dataSource = FakeSessionsListDataSource(items: [_session('s1')]);
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      expect(find.text('会话选项'), findsOneWidget);
      await tester.tap(find.byKey(const Key('options-item-pin')));
      await tester.pumpAndSettle();
      expect(port.setPinCalls.single.sessionId, 's1');
      expect(port.setPinCalls.single.pinned, isTrue);
      expect(find.byKey(const Key('pinned-icon-s1')), findsOneWidget);
    });

    testWidgets('Options Rename 打开预填对话框，保存后调用 renameSession 并更新标题', (
      tester,
    ) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Old Title')],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-rename')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const Key('rename-title-field')),
      );
      expect(field.controller!.text, 'Old Title');
      await tester.enterText(
        find.byKey(const Key('rename-title-field')),
        'New Title',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('rename-save-button')));
      await tester.pumpAndSettle();
      expect(port.renameCalls, ['New Title']);
      expect(find.text('New Title'), findsOneWidget);
      expect(find.text('Old Title'), findsNothing);
    });

    testWidgets('Options Fork 走内置 forkSession 并回调 onForkCreated', (
      tester,
    ) async {
      final dataSource = FakeSessionsListDataSource(items: [_session('s1')]);
      final port = FakeSessionCommandPort()
        ..forkResult = const ForkResult(
          sessionId: 'forked-9',
          parentSessionId: 's1',
        );
      ForkResult? created;
      await tester.pumpWidget(
        _wrapPage(
          dataSource: dataSource,
          port: port,
          onForkCreated: (result) => created = result,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-fork')));
      await tester.pumpAndSettle();
      expect(find.text('修改这条问题重新问（推荐）'), findsOneWidget);
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      final input = port.forkInputs.single;
      expect(input.mode, ForkMode.forkToEdit);
      expect(input.turnId, 'turn-s1');
      expect(created?.sessionId, 'forked-9');
    });

    testWidgets('Options Fork 可通过 onForkRequested 交给上层处理', (tester) async {
      final dataSource = FakeSessionsListDataSource(items: [_session('s1')]);
      final port = FakeSessionCommandPort();
      ForkMode? requested;
      await tester.pumpWidget(
        _wrapPage(
          dataSource: dataSource,
          port: port,
          onForkRequested: (_, mode) => requested = mode,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-fork')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      expect(requested, ForkMode.forkToEdit);
      expect(port.forkInputs, isEmpty);
    });

    testWidgets('Options Side Chat 触发 onOpenSideChat 回调', (tester) async {
      final dataSource = FakeSessionsListDataSource(items: [_session('s1')]);
      final port = FakeSessionCommandPort();
      String? sideChatSessionId;
      await tester.pumpWidget(
        _wrapPage(
          dataSource: dataSource,
          port: port,
          onOpenSideChat: (session) => sideChatSessionId = session.id,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-side-chat')));
      await tester.pumpAndSettle();
      expect(sideChatSessionId, 's1');
    });

    testWidgets(
      'Options Archive 调用 archiveSession 并弹带撤销 Action 的 Snackbar，点撤销调用 restoreSession',
      (tester) async {
        final dataSource = FakeSessionsListDataSource(items: [_session('s1')]);
        final port = FakeSessionCommandPort();
        await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('session-options-s1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('options-item-archive')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(port.archiveCalls, ['s1']);
        expect(find.text('已归档'), findsOneWidget);
        expect(find.text('撤销'), findsOneWidget);
        await tester.tap(find.text('撤销'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(port.restoreCalls, ['s1']);
      },
    );

    testWidgets('Options Delete 先弹二次确认：取消不删除，确认后调用 deleteSession 并从列表消失', (
      tester,
    ) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Doomed')],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-delete')));
      await tester.pumpAndSettle();
      expect(find.text('删除会话？'), findsOneWidget);
      expect(find.textContaining('确认删除会话 Doomed？'), findsOneWidget);
      await tester.tap(find.byKey(const Key('delete-cancel-button')));
      await tester.pumpAndSettle();
      expect(port.deleteCalls, isEmpty);
      expect(find.text('Doomed'), findsOneWidget);

      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm-button')));
      await tester.pumpAndSettle();
      expect(port.deleteCalls, ['s1']);
      expect(find.text('Doomed'), findsNothing);
    });

    testWidgets('删除失败保留列表项并提示原因', (tester) async {
      final dataSource = FakeSessionsListDataSource(
        items: [_session('s1', title: 'Keep Me')],
      );
      final port = FakeSessionCommandPort()
        ..deleteError = const CommandException(
          code: 42010,
          message: 'forbidden delete',
        );
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Keep Me'), findsOneWidget);
      expect(find.textContaining('删除失败'), findsOneWidget);
    });

    testWidgets('hostId 指定时列表与删除/置顶/重命名/fork 走对应电脑 commandPort', (
      tester,
    ) async {
      final hostData = FakeSessionsListDataSource(
        items: [
          _session('s1', title: 'Host Session'),
          _session('s2', title: 'Host Session Two'),
        ],
      );
      final hostPort = FakeSessionCommandPort();
      final globalData = FakeSessionsListDataSource(
        items: [_session('g1', title: 'Global Session')],
      );
      final globalPort = FakeSessionCommandPort();
      final otherData = FakeSessionsListDataSource();
      final otherPort = FakeSessionCommandPort();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsListDataSourceForHostProvider.overrideWith(
              (ref, hostId) => hostId == 'h1' ? hostData : otherData,
            ),
            commandPortForHostProvider.overrideWith(
              (ref, hostId) => hostId == 'h1' ? hostPort : otherPort,
            ),
            draftSummaryForHostProvider.overrideWith(
              (ref, hostId) =>
                  (ws) async => const <String, String>{},
            ),
            sessionsListDataSourceProvider.overrideWithValue(globalData),
            sessionCommandPortProvider.overrideWithValue(globalPort),
            draftSummaryProvider.overrideWithValue(
              (_) async => const <String, String>{},
            ),
          ],
          child: MaterialApp(
            home: ProjectSessionsPage(
              workspaceId: 'ws1',
              hostId: 'h1',
              projectName: 'Alpha Project',
              onOpenSession: (_) {},
              onCreateDraftSession: (_, _) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Host Session'), findsOneWidget);
      expect(find.text('Global Session'), findsNothing);
      expect(hostData.fetchArgs.single.workspaceId, 'ws1');
      expect(globalData.fetchCalls, 0);
      expect(otherData.fetchCalls, 0);

      // Pin
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-pin')));
      await tester.pumpAndSettle();
      expect(hostPort.setPinCalls.single.sessionId, 's1');
      expect(globalPort.setPinCalls, isEmpty);
      expect(otherPort.setPinCalls, isEmpty);

      // Rename
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-rename')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('rename-title-field')),
        'Renamed On Host',
      );
      await tester.tap(find.byKey(const Key('rename-save-button')));
      await tester.pumpAndSettle();
      expect(hostPort.renameCalls, ['Renamed On Host']);
      expect(globalPort.renameCalls, isEmpty);

      // Fork
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-fork')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      expect(hostPort.forkInputs.single.sessionId, 's1');
      expect(globalPort.forkInputs, isEmpty);

      // Delete
      await tester.tap(find.byKey(const Key('session-options-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('options-item-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm-button')));
      await tester.pumpAndSettle();
      expect(hostPort.deleteCalls, ['s1']);
      expect(globalPort.deleteCalls, isEmpty);
      expect(find.text('Renamed On Host'), findsNothing);
    });

    testWidgets('手机宽度 390x844 多种行状态无 overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeSessionsListDataSource(
        items: [
          const SessionListItem(
            id: 's1',
            workspaceId: 'ws1',
            title: '一个非常非常非常长的会话标题应该被截断而不会撑破布局',
            hasPendingApproval: true,
            pendingApprovalCount: 3,
            unreadCount: 12,
            hasDraft: true,
            draftPreview: '这是一段很长的草稿预览内容用于测试截断和布局宽度是否溢出',
            pinned: true,
            isSideChat: true,
          ),
          const SessionListItem(
            id: 's2',
            workspaceId: 'ws1',
            title: 'Typing other user',
            isOtherTyping: true,
            otherTypingUserName: '很长的用户名测试',
            hasError: true,
            unreadCount: 1,
            lastTurnId: 't2',
          ),
        ],
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('session-row-s1')), findsOneWidget);
      expect(find.byKey(const Key('session-row-s2')), findsOneWidget);
    });

    testWidgets('平板宽度 1400x1000 布局无 overflow', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeSessionsListDataSource(
        items: List.generate(
          8,
          (i) => _session('s$i', title: 'Tablet Session $i', draft: i.isEven),
        ),
      );
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(_wrapPage(dataSource: dataSource, port: port));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('session-row-s0')), findsOneWidget);
    });
  });
}
