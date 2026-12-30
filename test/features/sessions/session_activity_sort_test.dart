import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

SessionListItem _item(
  String id, {
  String title = '标题',
  int updatedAtMs = 0,
  bool pinned = false,
  String lastMessagePreview = '',
}) {
  return SessionListItem(
    id: id,
    workspaceId: 'ws1',
    title: title,
    updatedAtMs: updatedAtMs,
    pinned: pinned,
    lastMessagePreview: lastMessagePreview,
  );
}

void main() {
  group('SessionListItem.displayTitle', () {
    test('title 非空优先，不被 lastMessagePreview 覆盖', () {
      const item = SessionListItem(
        id: 's1',
        workspaceId: 'ws1',
        title: 'CLI标题',
        lastMessagePreview: 'prompt文本',
      );
      expect(item.displayTitle, 'CLI标题');
    });

    test('title 为空时回退 lastMessagePreview，再为空回退未命名会话', () {
      const preview = SessionListItem(
        id: 's1',
        workspaceId: 'ws1',
        title: '   ',
        lastMessagePreview: 'prompt文本',
      );
      expect(preview.displayTitle, 'prompt文本');

      const empty = SessionListItem(id: 's2', workspaceId: 'ws1');
      expect(empty.displayTitle, '未命名会话');
    });

    test('fromJson 解析 title 与 last_prompt 各自字段并正确展示', () {
      final titled = SessionListItem.fromJson({
        'id': 's1',
        'title': 'CLI标题',
        'last_prompt': 'prompt文本',
      });
      expect(titled.title, 'CLI标题');
      expect(titled.lastMessagePreview, 'prompt文本');
      expect(titled.displayTitle, 'CLI标题');

      final promptOnly = SessionListItem.fromJson({
        'id': 's2',
        'title': '',
        'last_prompt': 'prompt文本',
      });
      expect(promptOnly.title, '');
      expect(promptOnly.displayTitle, 'prompt文本');
    });
  });

  group('sortSessionsByActivity', () {
    test('置顶优先，其余按 updatedAtMs 降序，同值保持原相对顺序', () {
      final input = <SessionListItem>[
        _item('a', updatedAtMs: 100),
        _item('b', updatedAtMs: 300),
        _item('c', updatedAtMs: 100),
        _item('p', updatedAtMs: 50, pinned: true),
        _item('d', updatedAtMs: 100),
      ];
      final sorted = sortSessionsByActivity(input);
      expect(sorted.map((e) => e.id), ['p', 'b', 'a', 'c', 'd']);
      expect(input.map((e) => e.id), ['a', 'b', 'c', 'p', 'd']);
    });

    test('空列表与单条列表保持原样', () {
      expect(sortSessionsByActivity(const <SessionListItem>[]), isEmpty);
      final single = [_item('only')];
      expect(sortSessionsByActivity(single).single.id, 'only');
    });
  });

  group('会话列表按最近活跃排序', () {
    test('sessionListNotifier 在加载与 loadMore 后按活跃降序排列', () async {
      final dataSource =
          FakeSessionsListDataSource(
              items: [
                _item('old', updatedAtMs: 100),
                _item('new', updatedAtMs: 300),
                _item('mid', updatedAtMs: 200),
              ],
              hasMore: true,
              nextPageToken: 'p2',
            )
            ..pageTwoItems = [
              _item('mid', updatedAtMs: 200),
              _item('newest', updatedAtMs: 500),
              _item('pinned', updatedAtMs: 10, pinned: true),
            ];
      final container = ProviderContainer(
        overrides: [
          sessionsListDataSourceProvider.overrideWithValue(dataSource),
        ],
      );
      addTearDown(container.dispose);
      container.listen(
        sessionListProvider('ws1'),
        (_, _) {},
        fireImmediately: true,
      );
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      expect(
        container.read(sessionListProvider('ws1')).items.map((e) => e.id),
        ['new', 'mid', 'old'],
      );

      await notifier.loadMore();
      expect(
        container.read(sessionListProvider('ws1')).items.map((e) => e.id),
        ['pinned', 'newest', 'new', 'mid', 'old'],
      );
    });

    test('HttpSessionsListDataSource 请求显式携带 sort=updated_at_desc', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope(<String, dynamic>{'items': <dynamic>[]}),
        ],
      );
      final dataSource = HttpSessionsListDataSource(transport.send);
      await dataSource.fetchSessions(workspaceId: 'ws1');
      expect(transport.calls.single.queryParameters, {
        'workspace_id': 'ws1',
        'archived': 'false',
        'page_size': '50',
        'sort': 'updated_at_desc',
      });
    });
  });
}
