import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/presentation/animated_reorder_item.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

class _WorkspaceAwareSessionsDataSource implements SessionsListDataSource {
  final Map<String, int> fetchCallsByWorkspace = <String, int>{};

  int get totalFetchCalls =>
      fetchCallsByWorkspace.values.fold(0, (sum, value) => sum + value);

  @override
  Future<SessionsFetchResult> fetchSessions({
    required String workspaceId,
    bool includeArchived = false,
    String? query,
    String? pageToken,
    int? pageSize,
  }) async {
    fetchCallsByWorkspace.update(
      workspaceId,
      (value) => value + 1,
      ifAbsent: () => 1,
    );
    return SessionsFetchResult(
      items: <SessionListItem>[
        SessionListItem(
          id: 'session-$workspaceId',
          workspaceId: workspaceId,
          title: '会话标题-$workspaceId',
          updatedAtMs: 1000,
        ),
      ],
    );
  }

  @override
  Future<void> markRead(String sessionId) async {}
}

ProjectItem _project(String workspaceId, int index) => ProjectItem(
  workspaceId: workspaceId,
  hostId: '',
  projectId: workspaceId,
  name: '项目 $index',
  root: '/home/u/$workspaceId',
  myRole: 'owner',
  claimed: true,
  isMember: true,
  updatedAtMs: 100000 - index * 1000,
);

Future<void> _pumpFrames(WidgetTester tester, [int count = 5]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('展开的内联会话列表滑出视口再滑回不重新拉取也不重播加载', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final projects = FakeProjectsDataSource()
      ..projects = [for (var i = 0; i < 20; i++) _project('ws$i', i)];
    final sessions = _WorkspaceAwareSessionsDataSource();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectsDataSourceProvider.overrideWithValue(projects),
          sessionsListDataSourceProvider.overrideWithValue(sessions),
        ],
        child: MaterialApp(home: ProjectsListPage(onOpenProject: (_) {})),
      ),
    );
    await _pumpFrames(tester, 20);

    await tester.tap(find.byKey(const ValueKey('project-card-ws0')));
    await _pumpFrames(tester, 25);
    expect(find.text('会话标题-ws0'), findsOneWidget);
    final ws0FetchesAfterExpand = sessions.fetchCallsByWorkspace['ws0'] ?? 0;
    expect(ws0FetchesAfterExpand, 1);

    final listFinder = find.byKey(const Key('projects-list'));
    for (var i = 0; i < 4; i++) {
      await tester.drag(listFinder, const Offset(0, -1200));
      await _pumpFrames(tester, 6);
    }
    expect(sessions.fetchCallsByWorkspace['ws0'] ?? 0, ws0FetchesAfterExpand);

    final scrollableState = tester.state<ScrollableState>(
      find.descendant(of: listFinder, matching: find.byType(Scrollable)).first,
    );
    scrollableState.position.jumpTo(scrollableState.position.minScrollExtent);
    await _pumpFrames(tester, 15);

    expect(find.text('会话标题-ws0'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('project-sessions-loading-ws0')),
      findsNothing,
    );
    expect(sessions.fetchCallsByWorkspace['ws0'] ?? 0, ws0FetchesAfterExpand);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AnimatedReorderItem 在滚动后普通 rebuild 不误播位移，真实顺序变化才播', (
    tester,
  ) async {
    var order = <String>[for (var i = 0; i < 20; i++) 'row-$i'];
    late StateSetter setHostState;
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              final token = order.join('|');
              return SizedBox(
                height: 400,
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    children: [
                      for (final id in order)
                        AnimatedReorderItem(
                          key: ValueKey('flip-$id'),
                          orderToken: token,
                          child: SizedBox(
                            key: ValueKey('row-box-$id'),
                            height: 60,
                            child: Text(id),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await _pumpFrames(tester, 10);

    scrollController.jumpTo(180);
    await _pumpFrames(tester, 5);

    setHostState(() {});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    for (final t in tester.widgetList<Transform>(find.byType(Transform))) {
      expect(t.transform.getTranslation().y.abs(), lessThan(0.01));
    }

    setHostState(
      () => order = <String>['row-5', ...order.where((e) => e != 'row-5')],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final moving = tester
        .widgetList<Transform>(find.byType(Transform))
        .any((t) => t.transform.getTranslation().y.abs() > 0.5);
    expect(moving, isTrue);

    await _pumpFrames(tester, 25);
    expect(tester.takeException(), isNull);
  });
}
