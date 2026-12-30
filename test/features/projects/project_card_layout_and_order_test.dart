import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/ui/kimimi_ui_kit.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/presentation/animated_reorder_item.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';
import 'session_fakes.dart';

class _EmptyHostsNotifier extends HostsNotifier {
  @override
  HostsState build() => const HostsState();

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> probeHost(String hostId) async {}
}

ProjectItem _project(
  String id, {
  String? name,
  String hostId = '',
  int updatedAtMs = 0,
}) {
  return ProjectItem(
    workspaceId: id,
    hostId: hostId,
    projectId: id,
    name: name ?? id,
    root: '/home/u/$id',
    myRole: 'owner',
    claimed: true,
    isMember: true,
    updatedAtMs: updatedAtMs,
  );
}

SessionListItem _session(
  String id, {
  required String workspaceId,
  String? title,
  int updatedAtMs = 0,
}) {
  return SessionListItem(
    id: id,
    workspaceId: workspaceId,
    title: title ?? id,
    updatedAtMs: updatedAtMs,
  );
}

Widget _wrapProjects({
  required FakeProjectsDataSource dataSource,
  FakeInlineSessionsDataSource? sessions,
  ValueChanged<ProjectItem>? onOpenProject,
  void Function(String draftUlid, String workspaceId)? onCreateDraftSession,
  void Function(String draftUlid, String workspaceId, String hostId)?
  onCreateDraftSessionForHost,
}) {
  return ProviderScope(
    overrides: [
      projectsDataSourceProvider.overrideWithValue(dataSource),
      if (sessions != null)
        sessionsListDataSourceProvider.overrideWithValue(sessions),
    ],
    child: MaterialApp(
      home: ProjectsListPage(
        onOpenProject: onOpenProject ?? (_) {},
        onCreateDraftSession: onCreateDraftSession,
        onCreateDraftSessionForHost: onCreateDraftSessionForHost,
      ),
    ),
  );
}

Future<AppServices> _createServices(AppDatabase db) {
  return Future<AppServices>.value(
    AppServices.create(
      db: db,
      secureCredentialStore: InMemorySecureCredentialStore(),
      authCredentialStore: InMemoryAuthCredentialStore(),
      enableNetworkIO: false,
    ),
  );
}

Future<void> _seedCachedSession(
  AppDatabase db, {
  required String sessionId,
  required String workspaceId,
  required int updatedAtMs,
  String hostId = '',
}) {
  return db
      .into(db.cachedSessions)
      .insert(
        CachedSessionsCompanion.insert(
          hostId: hostId,
          sessionId: sessionId,
          workspaceId: Value(workspaceId),
          payloadJson: '{}',
          updatedAtMs: updatedAtMs,
        ),
      );
}

double? _translationYOf(WidgetTester tester, String label) {
  final matches = find.ancestor(
    of: find.text(label),
    matching: find.byType(Transform),
  );
  if (matches.evaluate().isEmpty) return null;
  return tester.widget<Transform>(matches.first).transform.getTranslation().y;
}

void main() {
  group('展开内联排版与入口', () {
    testWidgets('无分割线、缩进有层级、会话与项目更多按钮右边对齐', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final sessions = FakeInlineSessionsDataSource(
        items: [
          _session(
            's1',
            workspaceId: 'ws1',
            title: 'Fix login bug',
            updatedAtMs: 2000,
          ),
          _session(
            's2',
            workspaceId: 'ws1',
            title: 'Second session',
            updatedAtMs: 1000,
          ),
        ],
      );
      await tester.pumpWidget(
        _wrapProjects(dataSource: dataSource, sessions: sessions),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pumpAndSettle();

      final panel = find.byKey(const ValueKey('project-sessions-panel-ws1'));
      expect(panel, findsOneWidget);
      expect(
        find.descendant(of: panel, matching: find.byType(MuseRowDivider)),
        findsNothing,
      );
      expect(find.text('Fix login bug'), findsOneWidget);

      final menuRight = tester
          .getTopRight(find.byKey(const ValueKey('project-menu-ws1')))
          .dx;
      final optionsRight = tester
          .getTopRight(find.byKey(const ValueKey('project-session-options-s1')))
          .dx;
      expect((menuRight - optionsRight).abs(), lessThanOrEqualTo(1.0));

      final projectLeft = tester.getTopLeft(find.text('Alpha')).dx;
      final sessionLeft = tester.getTopLeft(find.text('Fix login bug')).dx;
      expect(sessionLeft, greaterThan(projectLeft));
      expect(sessionLeft - projectLeft, closeTo(14, 0.5));
    });

    testWidgets('项目头新建会话为 ghost IconButton 且移除底部文字行', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      String? draftUlid;
      String? draftWorkspaceId;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onCreateDraftSession: (ulid, wsId) {
            draftUlid = ulid;
            draftWorkspaceId = wsId;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pumpAndSettle();

      final newSessionFinder = find.byKey(
        const ValueKey('project-new-session-ws1'),
      );
      expect(newSessionFinder, findsOneWidget);
      expect(tester.widget(newSessionFinder), isA<IconButton>());
      expect(find.text('新建会话'), findsNothing);
      expect(find.text('查看全部会话'), findsNothing);

      await tester.tap(newSessionFinder);
      await tester.pumpAndSettle();
      expect(draftWorkspaceId, 'ws1');
      expect(draftUlid, isNotNull);
      expect(draftUlid!.length, 26);
    });

    testWidgets('折叠态也显示新建会话按钮；多电脑项目回调带 hostId', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha', hostId: 'h1')];
      String? draftUlid;
      String? draftWorkspaceId;
      String? draftHostId;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onCreateDraftSessionForHost: (ulid, wsId, hostId) {
            draftUlid = ulid;
            draftWorkspaceId = wsId;
            draftHostId = hostId;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('project-new-session-ws1')));
      await tester.pumpAndSettle();
      expect(draftUlid, isNotNull);
      expect(draftUlid!.length, 26);
      expect(draftWorkspaceId, 'ws1');
      expect(draftHostId, 'h1');
    });

    testWidgets('查看全部会话移入项目更多菜单后仍触发 onOpenProject', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapProjects(
          dataSource: dataSource,
          onOpenProject: (project) => opened = project,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-view-all-sessions-ws1')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('project-menu-ws1')));
      await tester.pumpAndSettle();
      final viewAll = find.byKey(
        const ValueKey('project-view-all-sessions-ws1'),
      );
      expect(viewAll, findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-action-viewSessions')),
        findsOneWidget,
      );
      await tester.tap(viewAll);
      await tester.pumpAndSettle();
      expect(opened?.workspaceId, 'ws1');
    });

    testWidgets('内联仅展示前 kProjectInlinePreviewLimit 条最近活跃会话', (tester) async {
      expect(kProjectInlinePreviewLimit, 10);
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Alpha')];
      final sessions = FakeInlineSessionsDataSource(
        items: [
          for (var i = 0; i < 15; i++)
            _session(
              's$i',
              workspaceId: 'ws1',
              title: '会话$i',
              updatedAtMs: 1000 + i,
            ),
        ],
      );
      await tester.pumpWidget(
        _wrapProjects(dataSource: dataSource, sessions: sessions),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project-card-ws1')));
      await tester.pumpAndSettle();

      for (var i = 5; i < 15; i++) {
        expect(
          find.byKey(ValueKey('project-session-row-s$i')),
          findsOneWidget,
          reason: 's$i 应在前 10 条内',
        );
      }
      for (var i = 0; i < 5; i++) {
        expect(
          find.byKey(ValueKey('project-session-row-s$i')),
          findsNothing,
          reason: 's$i 超出前 10 条',
        );
      }
      var previousY = tester
          .getTopLeft(find.byKey(const ValueKey('project-session-row-s14')))
          .dy;
      for (var i = 13; i >= 5; i--) {
        final y = tester
            .getTopLeft(find.byKey(ValueKey('project-session-row-s$i')))
            .dy;
        expect(y, greaterThan(previousY));
        previousY = y;
      }
    });
  });

  group('项目按最近会话活跃排序', () {
    test('sortProjectsByActivity 降序、同值稳定、缺省回退 updatedAtMs', () {
      final a = _project('a', hostId: 'h', updatedAtMs: 100);
      final b = _project('b', hostId: 'h', updatedAtMs: 200);
      final c = _project('c', hostId: 'h', updatedAtMs: 50);
      final d = _project('d', hostId: 'h', updatedAtMs: 50);
      final sorted = sortProjectsByActivity(
        [a, b, c, d],
        {projectActivityKey(b): 500, 'h\u0001a': 300},
      );
      expect(sorted.map((e) => e.workspaceId), ['b', 'a', 'c', 'd']);

      final tied = sortProjectsByActivity(
        [a, b, c],
        {'h\u0001a': 100, 'h\u0001b': 100},
      );
      expect(tied.map((e) => e.workspaceId), ['a', 'b', 'c']);

      final byCustomKey = sortProjectsByActivity(
        [a, b],
        {'name-b': 500},
        keyOf: (project) => 'name-${project.name}',
      );
      expect(byCustomKey.map((e) => e.workspaceId), ['b', 'a']);
    });

    test('projectsListNotifier 读取 cachedSessions 活跃时间并随刷新重排', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final services = await _createServices(db);
      addTearDown(() => services.dispose(closeDatabase: true));

      await _seedCachedSession(
        db,
        sessionId: 'sA',
        workspaceId: 'wsA',
        updatedAtMs: 100,
      );
      await _seedCachedSession(
        db,
        sessionId: 'sB',
        workspaceId: 'wsB',
        updatedAtMs: 500,
      );
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('wsA', name: 'Alpha', updatedAtMs: 9999),
          _project('wsB', name: 'Beta', updatedAtMs: 1),
        ];
      final container = ProviderContainer(
        overrides: [
          appServicesProvider.overrideWithValue(services),
          projectsDataSourceProvider.overrideWithValue(dataSource),
        ],
      );
      addTearDown(container.dispose);
      container.listen(projectsListProvider, (_, _) {}, fireImmediately: true);
      await container.read(projectsListProvider.notifier).ensureLoaded();
      expect(
        container.read(projectsListProvider).items.map((e) => e.workspaceId),
        ['wsB', 'wsA'],
      );

      await (db.update(db.cachedSessions)
            ..where((t) => t.sessionId.equals('sA')))
          .write(const CachedSessionsCompanion(updatedAtMs: Value(900)));
      await container
          .read(projectsListProvider.notifier)
          .refresh(background: true);
      expect(
        container.read(projectsListProvider).items.map((e) => e.workspaceId),
        ['wsA', 'wsB'],
      );
    });

    testWidgets('项目卡片按活跃时间排序，刷新后顺序更新', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final services = await _createServices(db);
      addTearDown(() => services.dispose(closeDatabase: true));

      await _seedCachedSession(
        db,
        sessionId: 'sA',
        workspaceId: 'wsA',
        updatedAtMs: 100,
      );
      await _seedCachedSession(
        db,
        sessionId: 'sB',
        workspaceId: 'wsB',
        updatedAtMs: 500,
      );
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('wsA', name: 'Alpha', updatedAtMs: 9999),
          _project('wsB', name: 'Beta', updatedAtMs: 1),
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appServicesProvider.overrideWithValue(services),
            hostsNotifierProvider.overrideWith(_EmptyHostsNotifier.new),
            projectsDataSourceProvider.overrideWithValue(dataSource),
          ],
          child: MaterialApp(home: ProjectsListPage(onOpenProject: (_) {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Beta')).dy,
        lessThan(tester.getTopLeft(find.text('Alpha')).dy),
      );

      await (db.update(db.cachedSessions)
            ..where((t) => t.sessionId.equals('sA')))
          .write(const CachedSessionsCompanion(updatedAtMs: Value(900)));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProjectsListPage)),
        listen: false,
      );
      await container
          .read(projectsListProvider.notifier)
          .refresh(background: true);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Alpha')).dy,
        lessThan(tester.getTopLeft(find.text('Beta')).dy),
      );
    });
  });

  group('AnimatedReorderItem FLIP', () {
    testWidgets('顺序变化时从旧位置平滑滑入，动画结束后位移归零', (tester) async {
      var order = <String>['A', 'B'];
      late StateSetter setState;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return Column(
                  children: [
                    for (final id in order)
                      AnimatedReorderItem(
                        key: ValueKey('item-$id'),
                        child: SizedBox(
                          key: ValueKey('box-$id'),
                          height: 60,
                          child: Text(id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box-A'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('box-B'))).dy),
      );

      setState(() => order = <String>['B', 'A']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      final dyB = _translationYOf(tester, 'B');
      final dyA = _translationYOf(tester, 'A');
      expect(dyB, isNotNull);
      expect(dyB!.abs(), greaterThan(0.5));
      expect(dyB, greaterThan(0));
      expect(dyA, isNotNull);
      expect(dyA!.abs(), greaterThan(0.5));
      expect(dyA, lessThan(0));

      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box-B'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('box-A'))).dy),
      );
      final settledB = _translationYOf(tester, 'B');
      final settledA = _translationYOf(tester, 'A');
      expect(settledB == null || settledB.abs() < 0.01, isTrue);
      expect(settledA == null || settledA.abs() < 0.01, isTrue);
    });

    testWidgets('animateMovement=false 时立即落位且无中间位移', (tester) async {
      var order = <String>['A', 'B'];
      late StateSetter setState;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return Column(
                  children: [
                    for (final id in order)
                      AnimatedReorderItem(
                        key: ValueKey('item-$id'),
                        animateMovement: false,
                        child: SizedBox(
                          key: ValueKey('box-$id'),
                          height: 60,
                          child: Text(id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      setState(() => order = <String>['B', 'A']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(_translationYOf(tester, 'B'), isNull);
      expect(_translationYOf(tester, 'A'), isNull);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box-B'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('box-A'))).dy),
      );
    });
  });
}
