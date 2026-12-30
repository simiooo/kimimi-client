import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/projects/data/expanded_projects_store.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

class _FakeProjectExpandedStore implements ProjectExpandedStore {
  _FakeProjectExpandedStore([Set<String>? initial])
    : keys = <String>{...?initial};

  final Set<String> keys;
  int writeCalls = 0;
  int readCalls = 0;

  @override
  Future<Set<String>> readExpanded() async {
    readCalls++;
    return <String>{...keys};
  }

  @override
  Future<void> writeExpanded(Set<String> keys) async {
    writeCalls++;
    this.keys
      ..clear()
      ..addAll(keys);
  }
}

ProjectItem _project(String id, {String? name}) {
  return ProjectItem(
    workspaceId: id,
    projectId: id,
    name: name ?? id,
    root: '/home/u/$id',
    myRole: 'owner',
    claimed: true,
    isMember: true,
  );
}

Widget _wrapPage({
  required FakeProjectsDataSource dataSource,
  required ProjectExpandedStore expandedStore,
}) {
  return ProviderScope(
    overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
    child: MaterialApp(
      home: ProjectsListPage(
        onOpenProject: (_) {},
        expandedStore: expandedStore,
      ),
    ),
  );
}

void main() {
  group('SettingsProjectExpandedStore', () {
    late AppDatabase db;
    late SettingsRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = SettingsRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('坏 JSON 或结构不符时容错返回空集', () async {
      final store = SettingsProjectExpandedStore(repo, 'u1');
      await repo.upsertSetting(
        key: SettingsProjectExpandedStore.settingKey,
        ownerUserKey: 'u1',
        value: '{not json',
        nowMs: 1,
      );
      expect(await store.readExpanded(), isEmpty);

      for (final bad in <String>[
        '[]',
        '{"version":1,"keys":123}',
        '{"version":1}',
        '{}',
      ]) {
        await repo.upsertSetting(
          key: SettingsProjectExpandedStore.settingKey,
          ownerUserKey: 'u1',
          value: bad,
          nowMs: 2,
        );
        expect(await store.readExpanded(), isEmpty, reason: bad);
      }

      await repo.upsertSetting(
        key: SettingsProjectExpandedStore.settingKey,
        ownerUserKey: 'u1',
        value: '{"version":1,"keys":["h\\u0001ws1", 5, "", "  ", "ws2"]}',
        nowMs: 3,
      );
      expect(await store.readExpanded(), {'h\u0001ws1', 'ws2'});
    });

    test('写入后新实例读出相同集合，跨 hostId 复合 key 互不混淆', () async {
      final store = SettingsProjectExpandedStore(repo, 'u1');
      const expected = {'h1\u0001ws1', 'h2\u0001ws1', '\u0001ws1'};
      await store.writeExpanded(expected);

      final reopened = SettingsProjectExpandedStore(
        SettingsRepository(db),
        'u1',
      );
      expect(await reopened.readExpanded(), expected);

      final raw = await repo.getSetting(
        key: SettingsProjectExpandedStore.settingKey,
        ownerUserKey: 'u1',
        hostId: '',
      );
      expect(raw, isNotNull);
      expect(raw, contains('"version":1'));

      final otherUser = SettingsProjectExpandedStore(
        SettingsRepository(db),
        'u2',
      );
      expect(await otherUser.readExpanded(), isEmpty);
    });

    test('超过上限 300 条时截断只保留最新写入的尾部', () async {
      final store = SettingsProjectExpandedStore(repo, 'u1');
      final keys = <String>{for (var i = 0; i < 320; i++) 'h\u0001ws$i'};
      await store.writeExpanded(keys);
      final read = await store.readExpanded();
      expect(read, hasLength(SettingsProjectExpandedStore.maxKeys));
      expect(read, isNot(contains('h\u0001ws0')));
      expect(read, contains('h\u0001ws319'));
    });
  });

  group('ProjectsListPage 展开状态持久化', () {
    testWidgets('预置展开自动恢复；切换后防抖写入；卸载重进仍展开', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..projects = [
          _project('ws1', name: 'Alpha'),
          _project('ws2', name: 'Beta'),
        ];
      final store = _FakeProjectExpandedStore(<String>{'\u0001ws1'});

      await tester.pumpWidget(
        _wrapPage(dataSource: dataSource, expandedStore: store),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws2')),
        findsNothing,
      );
      expect(store.writeCalls, 0);

      await tester.tap(find.byKey(const ValueKey('project-card-ws2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(store.writeCalls, 0);
      expect(store.keys, isNot(contains('\u0001ws2')));

      await tester.pump(const Duration(milliseconds: 150));
      expect(store.writeCalls, 1);
      expect(store.keys, contains('\u0001ws2'));
      expect(store.keys, contains('\u0001ws1'));

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(store.writeCalls, greaterThanOrEqualTo(2));

      await tester.pumpWidget(
        _wrapPage(dataSource: dataSource, expandedStore: store),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('project-sessions-panel-ws2')),
        findsOneWidget,
      );
    });
  });
}
