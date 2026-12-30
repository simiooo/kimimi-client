import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/di/route_observers.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/application/sessions_providers.dart';

import 'fakes.dart';

class _EmptyHostsNotifier extends HostsNotifier {
  @override
  HostsState build() => const HostsState();

  @override
  Future<void> load() async {}
}

ProjectItem _p(String id, String name) {
  return ProjectItem(
    workspaceId: id,
    projectId: id,
    name: name,
    root: '/home/u/$id',
    myRole: 'owner',
    claimed: true,
    isMember: true,
  );
}

Widget _wrap(ProjectsDataSource ds, {bool withRouteObserver = false}) {
  return ProviderScope(
    overrides: [
      hostsNotifierProvider.overrideWith(_EmptyHostsNotifier.new),
      projectsDataSourceProvider.overrideWithValue(ds),
      draftSummaryProvider.overrideWithValue(
        (workspaceId) async => const <String, String>{},
      ),
    ],
    child: MaterialApp(
      navigatorObservers: withRouteObserver
          ? <NavigatorObserver>[appRouteObserver]
          : const [],
      home: ProjectsListPage(onOpenProject: (_) {}),
    ),
  );
}

void main() {
  testWidgets('从子路由 pop 返回项目页时 didPopNext 自动静默刷新新数据', (tester) async {
    final ds = FakeProjectsDataSource()..projects = [_p('ws1', 'Alpha')];
    await tester.pumpWidget(_wrap(ds, withRouteObserver: true));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);

    final ctx = tester.element(find.text('Alpha'));
    unawaited(
      Navigator.of(ctx).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('子页面')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    ds.projects = [_p('ws1', 'Alpha'), _p('ws2', 'Beta')];
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();

    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('15 秒周期轮询静默刷新：请求挂起时也不闪顶部进度条、保留旧数据并更新列表', (tester) async {
    final gate = Completer<List<ProjectItem>>();
    final ds = _GatedProjectsSource(gate);
    await tester.pumpWidget(_wrap(ds));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(ds.listCalls, 1);

    await tester.pump(const Duration(seconds: 16));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(ds.listCalls, greaterThanOrEqualTo(2), reason: '周期定时器应触发第二次拉取');
    expect(find.byKey(const Key('projects-refresh-indicator')), findsNothing);
    expect(find.text('Alpha'), findsOneWidget, reason: '后台刷新期间应继续展示已有内容');

    gate.complete(<ProjectItem>[_p('ws1', 'Alpha'), _p('ws2', 'Beta')]);
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('应用从后台恢复前台立即刷新项目列表', (tester) async {
    final ds = FakeProjectsDataSource()..projects = [_p('ws1', 'Alpha')];
    await tester.pumpWidget(_wrap(ds));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);

    ds.projects = [_p('ws1', 'Alpha'), _p('ws3', 'Gamma')];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Gamma'), findsOneWidget);
  });

  testWidgets('加载失败页支持下拉手势刷新恢复数据', (tester) async {
    final ds = FakeProjectsDataSource()
      ..projects = [_p('ws1', 'Alpha')]
      ..listError = Exception('network down')
      ..failListTimes = 1;
    await tester.pumpWidget(_wrap(ds));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('projects-load-error-card')), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('projects-load-error-card')),
      const Offset(0, 300),
      1200,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('projects-load-error-card')), findsNothing);
    expect(find.text('Alpha'), findsOneWidget);
  });
}

class _GatedProjectsSource extends FakeProjectsDataSource {
  _GatedProjectsSource(this.gate);

  final Completer<List<ProjectItem>> gate;

  @override
  Future<List<ProjectItem>> listProjects({
    bool includeArchived = false,
    String? query,
  }) async {
    listCalls++;
    if (listCalls == 1) return [_p('ws1', 'Alpha')];
    return gate.future;
  }
}
