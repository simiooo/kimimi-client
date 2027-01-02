import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

class _FakeHostsNotifier extends HostsNotifier {
  _FakeHostsNotifier(this.hosts);

  final List<AppHostProfile> hosts;

  @override
  HostsState build() => HostsState(hosts: hosts);

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> probeHost(String hostId) async {}
}

AppHostProfile _host(String hostId) {
  return AppHostProfile(
    hostId: hostId,
    name: '电脑 $hostId',
    mode: HostMode.gateway,
    lanBaseUrl: 'http://192.168.1.${hostId == 'a' ? 10 : 20}:18800',
    activeBaseUrl: 'http://192.168.1.${hostId == 'a' ? 10 : 20}:18800',
    createdAtMs: 1000,
  );
}

ProjectItem _project(String workspaceId, String hostId) {
  return ProjectItem(
    workspaceId: workspaceId,
    hostId: hostId,
    projectId: workspaceId,
    name: '项目-$workspaceId',
    root: '/home/u/$workspaceId',
    myRole: 'owner',
    archived: false,
    claimed: true,
    isMember: true,
    updatedAtMs: 1000,
  );
}

class _ScriptedProjectsSource extends FakeProjectsDataSource {
  _ScriptedProjectsSource(this.onList);

  final Future<List<ProjectItem>> Function(int call) onList;
  int calls = 0;

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) {
    calls++;
    return onList(calls);
  }
}

void main() {
  ProviderContainer makeContainer({
    required Map<String, ProjectsDataSource> sources,
  }) {
    final hosts = [_host('a'), _host('b')];
    final container = ProviderContainer(
      overrides: [
        hostsNotifierProvider.overrideWith(() => _FakeHostsNotifier(hosts)),
        projectsDataSourceForHostProvider.overrideWith(
          (ref, hostId) => sources[hostId]!,
        ),
        draftSummaryForHostProvider.overrideWith(
          (ref, hostId) =>
              (String ws) async => const <String, String>{},
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    ProjectsListNotifier.hostFetchTimeout = const Duration(milliseconds: 120);
  });

  tearDown(() {
    ProjectsListNotifier.hostFetchTimeout = kProjectsHostFetchTimeout;
  });

  test('一台设备挂起时健康设备项目立即渐进展示，超时后仅记录该设备错误', () async {
    final hanging = Completer<List<ProjectItem>>();
    final container = makeContainer(
      sources: {
        'a': _ScriptedProjectsSource((_) async => [_project('ws-a', 'a')]),
        'b': _ScriptedProjectsSource((_) => hanging.future),
      },
    );
    final sub = container.listen(
      projectsListProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(sub.close);

    final loadFuture = container
        .read(projectsListProvider.notifier)
        .ensureLoaded();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // 离线/挂起设备尚未返回也未超时，健康设备的项目已经可见，不卡骨架。
    var state = container.read(projectsListProvider);
    expect(state.items.map((p) => p.workspaceId), contains('ws-a'));
    expect(state.items.where((p) => p.hostId == 'a'), isNotEmpty);
    expect(state.isLoading, isFalse);
    expect(state.hasLoadedOnce, isTrue);

    await loadFuture;
    state = container.read(projectsListProvider);
    expect(state.items.where((p) => p.hostId == 'a'), isNotEmpty);
    expect(state.hostErrors.containsKey('b'), isTrue);
    expect(state.isLoading, isFalse);
    hanging.complete(const <ProjectItem>[]);
  });

  test('前台主动刷新不合并到挂起的后台加载上，可直接拉到新数据', () async {
    final bgGate = Completer<List<ProjectItem>>();
    // 第 1 次首屏返回，第 2 次模拟后台挂起，第 3 次模拟前台快速返回。
    final sourceA = _ScriptedProjectsSource((call) {
      if (call == 1) return Future.value([_project('ws-a1', 'a')]);
      if (call == 2) return bgGate.future;
      return Future.value([_project('ws-a2', 'a')]);
    });
    final sourceB = _ScriptedProjectsSource(
      (_) async => [_project('ws-b1', 'b')],
    );
    final container = makeContainer(sources: {'a': sourceA, 'b': sourceB});
    final sub = container.listen(
      projectsListProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(sub.close);

    await container.read(projectsListProvider.notifier).ensureLoaded();
    final bgFuture = container
        .read(projectsListProvider.notifier)
        .refresh(background: true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(sourceA.calls, 2);

    // 后台第 2 次请求仍挂在 gate 上，前台请求应当独立发起并拿到第 3 次结果。
    await container.read(projectsListProvider.notifier).load();
    final ids = container
        .read(projectsListProvider)
        .items
        .map((p) => p.workspaceId)
        .toSet();
    expect(ids, containsAll(<String>['ws-a2', 'ws-b1']));

    bgGate.complete(const <ProjectItem>[]);
    await bgFuture;
  });

  test('provider 被 autoDispose 销毁重建后预填上次快照，不闪全屏空骨架', () async {
    final container = makeContainer(
      sources: {
        'a': _ScriptedProjectsSource((_) async => [_project('ws-a', 'a')]),
        'b': _ScriptedProjectsSource((_) async => [_project('ws-b', 'b')]),
      },
    );
    var sub = container.listen(
      projectsListProvider,
      (_, _) {},
      fireImmediately: true,
    );
    await container.read(projectsListProvider.notifier).ensureLoaded();
    expect(container.read(projectsListProvider).items, hasLength(2));
    sub.close();

    // 给 autoDispose 一个事件循环周期完成释放。
    await Future<void>.delayed(Duration.zero);

    final freshState = container.read(projectsListProvider);
    expect(freshState.hasLoadedOnce, isTrue);
    expect(freshState.isLoading, isFalse);
    expect(freshState.items, hasLength(2));
  });
}
