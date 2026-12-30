import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

Widget _wrapArchived(
  FakeProjectsDataSource dataSource, {
  ValueChanged<ProjectItem>? onOpenProject,
}) {
  return ProviderScope(
    overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
    child: MaterialApp(
      home: ArchivedProjectsPage(onOpenProject: onOpenProject),
    ),
  );
}

ProjectItem _project(String id, {required String name, bool archived = false}) {
  return ProjectItem(
    workspaceId: id,
    projectId: id,
    name: name,
    root: '/home/u/$id',
    myRole: 'owner',
    archived: archived,
    claimed: true,
    isMember: true,
  );
}

void main() {
  group('ArchivedProjectsPage', () {
    testWidgets('只列出已归档项目并请求 includeArchived=true', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Active One'),
          _project('ws2', name: 'Old One', archived: true),
          _project('ws3', name: 'Old Two', archived: true),
        ];
      await tester.pumpWidget(_wrapArchived(dataSource));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('archived-projects-list')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('archived-project-name-ws2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('archived-project-name-ws3')),
        findsOneWidget,
      );
      expect(find.text('Active One'), findsNothing);
      expect(find.text('Old One'), findsOneWidget);
      expect(dataSource.listArgs.last.includeArchived, isTrue);
    });

    testWidgets('点击恢复调 restoreProject、移除卡片并提示已恢复', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Old One', archived: true)];
      await tester.pumpWidget(_wrapArchived(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('archived-restore-ws2')));
      await tester.pumpAndSettle();
      expect(dataSource.restoreCalls, ['ws2']);
      expect(find.text('Old One'), findsNothing);
      expect(
        find.byKey(const ValueKey('archived-projects-empty')),
        findsOneWidget,
      );
      expect(find.text('已恢复项目'), findsOneWidget);
    });

    testWidgets('恢复失败保留卡片并提示失败', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Old One', archived: true)]
        ..restoreError = Exception('restore boom');
      await tester.pumpWidget(_wrapArchived(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('archived-restore-ws2')));
      await tester.pumpAndSettle();
      expect(dataSource.restoreCalls, ['ws2']);
      expect(find.text('Old One'), findsOneWidget);
      expect(find.textContaining('恢复失败'), findsOneWidget);
    });

    testWidgets('没有已归档项目时显示空态', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws1', name: 'Active One')];
      await tester.pumpWidget(_wrapArchived(dataSource));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('archived-projects-empty')),
        findsOneWidget,
      );
      expect(find.text('没有已归档的项目'), findsOneWidget);
    });

    testWidgets('加载失败显示重试态，重试成功后渲染列表', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Old One', archived: true)]
        ..failListTimes = 1;
      await tester.pumpWidget(_wrapArchived(dataSource));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('archived-projects-retry')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('archived-projects-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Old One'), findsOneWidget);
    });

    testWidgets('点击卡片回调 onOpenProject', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [_project('ws2', name: 'Old One', archived: true)];
      ProjectItem? opened;
      await tester.pumpWidget(
        _wrapArchived(dataSource, onOpenProject: (project) => opened = project),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('archived-project-card-ws2')));
      await tester.pump();
      expect(opened?.workspaceId, 'ws2');
    });
  });
}
