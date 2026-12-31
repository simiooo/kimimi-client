import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

ProjectItem _project(
  String id, {
  String? name,
  String root = '/home/u/p',
  bool archived = false,
  bool claimed = true,
  String role = 'owner',
  List<String> additionalDirs = const [],
}) {
  return ProjectItem(
    workspaceId: id,
    projectId: id,
    name: name ?? id,
    root: root,
    additionalDirs: additionalDirs,
    archived: archived,
    claimed: claimed,
    isMember: claimed,
    unclaimed: !claimed,
    myRole: role,
    sessionCount: 1,
  );
}

void main() {
  group('projectsListProvider', () {
    late FakeProjectsDataSource dataSource;
    late ProviderContainer container;

    ProviderContainer createContainer({
      Future<Map<String, String>> Function(String workspaceId)? draftLoader,
    }) {
      final c = ProviderContainer(
        overrides: [
          projectsDataSourceProvider.overrideWithValue(dataSource),
          if (draftLoader != null)
            draftSummaryProvider.overrideWithValue(draftLoader),
        ],
      );
      c.listen(projectsListProvider, (_, _) {}, fireImmediately: true);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      dataSource = FakeProjectsDataSource();
    });

    test('首次加载成功并合并项目草稿标记', () async {
      dataSource.projects = [
        _project('ws1', name: 'Alpha'),
        _project('ws2', name: 'Beta'),
      ];
      container = createContainer(
        draftLoader: (ws) async =>
            ws == 'ws2' ? <String, String>{'s1': '草稿内容'} : <String, String>{},
      );
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      final state = container.read(projectsListProvider);
      expect(state.hasLoadedOnce, isTrue);
      expect(state.isLoading, isFalse);
      expect(state.items.map((e) => e.workspaceId), ['ws1', 'ws2']);
      expect(state.items[0].hasDraft, isFalse);
      expect(state.items[1].hasDraft, isTrue);
      expect(dataSource.listArgs.single.includeArchived, isFalse);
    });

    test('ensureLoaded 只触发一次请求', () async {
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await Future.wait([notifier.ensureLoaded(), notifier.ensureLoaded()]);
      expect(dataSource.listCalls, 1);
    });

    test('首次加载失败后 errorMessage 设置，再次 refresh 成功清空错误', () async {
      dataSource.projects = [_project('ws1', name: 'Alpha')];
      dataSource.failListTimes = 1;
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      var state = container.read(projectsListProvider);
      expect(state.errorMessage, isNotNull);
      expect(state.items, isEmpty);
      expect(state.hasLoadedOnce, isTrue);

      await notifier.refresh();
      state = container.read(projectsListProvider);
      expect(state.errorMessage, isNull);
      expect(state.items, hasLength(1));
    });

    test('有缓存时刷新失败保留旧列表并标记 isOfflineLikeStale', () async {
      dataSource.projects = [_project('ws1', name: 'Alpha')];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(projectsListProvider).items, hasLength(1));

      dataSource.failListTimes = 1;
      await notifier.refresh();
      final state = container.read(projectsListProvider);
      expect(state.items, hasLength(1));
      expect(state.items.single.displayName, 'Alpha');
      expect(state.isOfflineLikeStale, isTrue);
      expect(state.errorMessage, isNotNull);
    });

    test('归档乐观更新失败回滚旧列表与条目', () async {
      dataSource.projects = [
        _project('ws1', name: 'Alpha'),
        _project('ws2', name: 'Beta'),
      ];
      dataSource.archiveError = const ProjectsApiException(
        code: 42010,
        msg: 'forbidden',
      );
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      final ok = await notifier.archiveProject('ws1');
      expect(ok, isFalse);
      final state = container.read(projectsListProvider);
      expect(state.items.map((e) => e.workspaceId), ['ws1', 'ws2']);
      expect(state.errorMessage, 'forbidden');
      expect(state.isOfflineLikeStale, isTrue);
    });

    test('归档成功后从当前列表移除；显示已归档开关刷新数据源参数', () async {
      dataSource.projects = [
        _project('ws1', name: 'Alpha'),
        _project('ws2', name: 'Beta', archived: true),
      ];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      expect(
        container.read(projectsListProvider).items.map((e) => e.workspaceId),
        ['ws1'],
      );

      await notifier.toggleShowArchived();
      expect(dataSource.listArgs.last.includeArchived, isTrue);
      expect(
        container.read(projectsListProvider).items.map((e) => e.workspaceId),
        ['ws1', 'ws2'],
      );

      final ok = await notifier.archiveProject('ws2');
      expect(ok, isTrue);
      final after = container.read(projectsListProvider).items;
      expect(after.firstWhere((e) => e.workspaceId == 'ws2').archived, isTrue);
      expect(dataSource.archiveCalls, ['ws2']);
    });

    test('restoreProject 与 claimProject 乐观更新并记录调用', () async {
      dataSource.projects = [
        _project('ws1', name: 'Archived', archived: true),
        _project('ws2', name: 'Unclaimed', claimed: false, role: 'admin'),
      ];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      await notifier.toggleShowArchived();
      final restored = await notifier.restoreProject('ws1');
      expect(restored, isTrue);
      expect(dataSource.restoreCalls, ['ws1']);
      expect(
        container
            .read(projectsListProvider)
            .items
            .firstWhere((e) => e.workspaceId == 'ws1')
            .archived,
        isFalse,
      );

      final claimed = await notifier.claimProject('ws2');
      expect(claimed, isTrue);
      final ws2 = container
          .read(projectsListProvider)
          .items
          .firstWhere((e) => e.workspaceId == 'ws2');
      expect(ws2.claimed, isTrue);
      expect(ws2.myRole, 'owner');
      expect(dataSource.claimCalls.single.workspaceId, 'ws2');
    });

    test('本地搜索过滤标题与路径并在 150ms 防抖后生效', () async {
      dataSource.projects = [
        _project('ws1', name: 'Alpha', root: '/home/u/alpha'),
        _project('ws2', name: 'Beta', root: '/home/u/beta'),
      ];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      notifier.setSearchQuery('beta');
      expect(container.read(projectsListProvider).items, hasLength(2));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final state = container.read(projectsListProvider);
      expect(state.query, 'beta');
      expect(state.items.single.workspaceId, 'ws2');

      notifier.applySearchImmediately('alpha');
      expect(
        container.read(projectsListProvider).items.single.workspaceId,
        'ws1',
      );
    });

    test('401 错误标记 isAuthRequiredError 并保留 errorCode，刷新成功清空', () async {
      dataSource.projects = [_project('ws1', name: 'Alpha')];
      dataSource.listError = const ProjectsApiException(
        code: 40101,
        msg: 'unauthorized',
        httpStatus: 401,
      );
      dataSource.failListTimes = 1;
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      var state = container.read(projectsListProvider);
      expect(state.errorObject, isA<ProjectsApiException>());
      expect(state.errorCode, 40101);
      expect(state.isAuthRequiredError, isTrue);
      expect(state.isForbiddenError, isFalse);

      await notifier.refresh();
      state = container.read(projectsListProvider);
      expect(state.errorMessage, isNull);
      expect(state.errorObject, isNull);
      expect(state.errorCode, isNull);
      expect(state.isAuthRequiredError, isFalse);
      expect(state.items, hasLength(1));
    });

    test('403 错误标记 isForbiddenError', () async {
      dataSource.listError = const ProjectsApiException(
        code: 42010,
        msg: 'forbidden',
        httpStatus: 403,
      );
      dataSource.failListTimes = 1;
      container = createContainer();
      await container.read(projectsListProvider.notifier).ensureLoaded();
      final state = container.read(projectsListProvider);
      expect(state.errorCode, 42010);
      expect(state.isForbiddenError, isTrue);
      expect(state.isAuthRequiredError, isFalse);
    });

    test('普通异常不视为未认证或权限错误', () async {
      dataSource.listError = Exception('network down');
      dataSource.failListTimes = 1;
      container = createContainer();
      await container.read(projectsListProvider.notifier).ensureLoaded();
      final state = container.read(projectsListProvider);
      expect(state.errorObject, isNotNull);
      expect(state.errorCode, isNull);
      expect(state.isAuthRequiredError, isFalse);
      expect(state.isForbiddenError, isFalse);
    });

    test('upsertProject 插入或更新本地条目', () async {
      dataSource.projects = [_project('ws1', name: 'Alpha')];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      notifier.upsertProject(_project('ws1', name: 'Alpha Renamed'));
      expect(
        container.read(projectsListProvider).items.single.name,
        'Alpha Renamed',
      );
      notifier.upsertProject(_project('ws3', name: 'Gamma'));
      expect(container.read(projectsListProvider).items, hasLength(2));
    });
    test('后台拉取进行中本地 upsert 不被迟到旧快照覆盖并自动补拉', () async {
      final gated = _GateProjectsDataSource();
      dataSource = gated;
      gated.projects = [_project('ws1', name: 'Alpha')];
      container = createContainer();
      final notifier = container.read(projectsListProvider.notifier);
      await notifier.ensureLoaded();
      expect(container.read(projectsListProvider).items.first.name, 'Alpha');

      gated.gate = Completer<void>();
      gated.snapshotToServe = [_project('ws1', name: 'OldSnapshot')];
      final pending = notifier.refresh(background: true);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      notifier.upsertProject(_project('ws1', name: 'LocalEdited'));
      expect(
        container.read(projectsListProvider).items.first.name,
        'LocalEdited',
      );

      gated.snapshotToServe = [_project('ws1', name: 'LocalEdited')];
      gated.gate!.complete();
      await pending;
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (container.read(projectsListProvider).isRefreshing &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(
        container.read(projectsListProvider).items.first.name,
        'LocalEdited',
      );
    });
  });
}

class _GateProjectsDataSource extends FakeProjectsDataSource {
  Completer<void>? gate;
  List<ProjectItem>? snapshotToServe;

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    listCalls++;
    final snap = snapshotToServe ?? projects;
    final g = gate;
    if (g != null) await g.future;
    return List<ProjectItem>.of(snap);
  }
}
