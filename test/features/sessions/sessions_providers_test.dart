import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

import 'fakes.dart';

SessionListItem _item(
  String id, {
  String title = 'Title',
  bool busy = false,
  bool hasDraft = false,
  String draftPreview = '',
  int unread = 0,
  String preview = '',
}) {
  return SessionListItem(
    id: id,
    workspaceId: 'ws1',
    title: title,
    isBusy: busy,
    hasDraft: hasDraft,
    draftPreview: draftPreview,
    unreadCount: unread,
    lastMessagePreview: preview,
  );
}

void main() {
  group('sessionListProvider', () {
    late FakeSessionsListDataSource dataSource;

    ProviderContainer createContainer({DraftSummaryLoader? draftLoader}) {
      final c = ProviderContainer(
        overrides: [
          sessionsListDataSourceProvider.overrideWithValue(dataSource),
          if (draftLoader != null)
            draftSummaryProvider.overrideWithValue(draftLoader),
        ],
      );
      c.listen(sessionListProvider('ws1'), (_, _) {}, fireImmediately: true);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      dataSource = FakeSessionsListDataSource();
    });

    test('首次加载成功并合并本地草稿 preview', () async {
      dataSource.items = [
        _item('s1', title: 'Alpha'),
        _item('s2', title: 'Beta'),
      ];
      final container = createContainer(
        draftLoader: (ws) async => {if (ws == 'ws1') 's2': '草稿预览内容'},
      );
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      final state = container.read(sessionListProvider('ws1'));
      expect(state.hasLoadedOnce, isTrue);
      expect(state.isLoading, isFalse);
      expect(state.items.map((e) => e.id), ['s1', 's2']);
      expect(state.items[0].hasDraft, isFalse);
      expect(state.items[1].hasDraft, isTrue);
      expect(state.items[1].draftPreview, '草稿预览内容');
      expect(dataSource.fetchArgs.single.workspaceId, 'ws1');
    });

    test('草稿查询失败不影响会话列表加载', () async {
      dataSource.items = [_item('s1')];
      final container = createContainer(
        draftLoader: (_) async => throw Exception('db error'),
      );
      await container.read(sessionListProvider('ws1').notifier).ensureLoaded();
      final state = container.read(sessionListProvider('ws1'));
      expect(state.items, hasLength(1));
      expect(state.errorMessage, isNull);
    });

    test('首次加载失败设置错误；再次 refresh 成功清空错误', () async {
      dataSource.items = [_item('s1')];
      dataSource.failFetchTimes = 1;
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      var state = container.read(sessionListProvider('ws1'));
      expect(state.errorMessage, isNotNull);
      expect(state.items, isEmpty);
      expect(state.hasStaleError, isFalse);
      expect(state.hasLoadedOnce, isTrue);

      await notifier.refresh(silent: false);
      state = container.read(sessionListProvider('ws1'));
      expect(state.errorMessage, isNull);
      expect(state.items, hasLength(1));
    });

    test('silent 刷新保留旧列表并标记 isRefreshing，完成后恢复', () async {
      dataSource.items = [_item('s1')];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();

      dataSource.fetchGate = Completer<void>();
      final future = notifier.refresh();
      final during = container.read(sessionListProvider('ws1'));
      expect(during.isRefreshing, isTrue);
      expect(during.isLoading, isFalse);
      expect(during.items, hasLength(1));
      dataSource.fetchGate!.complete();
      await future;
      final after = container.read(sessionListProvider('ws1'));
      expect(after.isRefreshing, isFalse);
      expect(after.items, hasLength(1));
    });

    test('有缓存数据刷新失败保留旧列表并标记 hasStaleError', () async {
      dataSource.items = [_item('s1', title: 'Old')];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();

      dataSource.failFetchTimes = 1;
      await notifier.refresh();
      final state = container.read(sessionListProvider('ws1'));
      expect(state.items, hasLength(1));
      expect(state.items.single.title, 'Old');
      expect(state.hasStaleError, isTrue);
      expect(state.errorMessage, isNotNull);
    });

    test('搜索 150ms 防抖后生效并过滤标题/草稿/摘要', () async {
      dataSource.items = [
        _item('s1', title: 'Fix Login'),
        _item(
          's2',
          title: 'Other',
          draftPreview: 'login draft',
          hasDraft: true,
        ),
        _item('s3', title: 'Third', preview: 'some login preview'),
      ];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      notifier.setSearchQuery('login');
      expect(
        container.read(sessionListProvider('ws1')).visibleItems,
        hasLength(3),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final state = container.read(sessionListProvider('ws1'));
      expect(state.searchQuery, 'login');
      expect(state.visibleItems.map((e) => e.id), ['s1', 's2', 's3']);
    });

    test('本地筛选 chips: 运行中/草稿', () async {
      dataSource.items = [
        _item('s1', busy: true),
        _item('s2', hasDraft: true, draftPreview: 'd'),
        _item('s3'),
      ];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      notifier.setFilter(SessionFilter.running);
      expect(
        container
            .read(sessionListProvider('ws1'))
            .visibleItems
            .map((e) => e.id),
        ['s1'],
      );
      notifier.setFilter(SessionFilter.draft);
      expect(
        container
            .read(sessionListProvider('ws1'))
            .visibleItems
            .map((e) => e.id),
        ['s2'],
      );
      notifier.setFilter(SessionFilter.all);
      expect(
        container.read(sessionListProvider('ws1')).visibleItems,
        hasLength(3),
      );
    });

    test('markRead 立即清未读并后台请求；失败不回滚蓝点', () async {
      dataSource.items = [_item('s1', unread: 3), _item('s2', unread: 2)];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      notifier.markRead('s1');
      final immediate = container.read(sessionListProvider('ws1'));
      expect(immediate.items[0].unreadCount, 0);
      expect(immediate.items[1].unreadCount, 2);
      await Future<void>.delayed(Duration.zero);
      expect(dataSource.markReadSessionIds, ['s1']);

      dataSource.failMarkReadTimes = 1;
      dataSource.markReadError = Exception('mark read failed');
      notifier.markRead('s2');
      expect(
        container.read(sessionListProvider('ws1')).items[1].unreadCount,
        0,
      );
      await Future<void>.delayed(Duration.zero);
      expect(dataSource.markReadSessionIds, ['s1', 's2']);
      expect(
        container.read(sessionListProvider('ws1')).items[1].unreadCount,
        0,
      );
    });

    test('loadMore 追加下一页并按 id 去重', () async {
      dataSource.items = [_item('s1'), _item('s2')];
      dataSource.hasMore = true;
      dataSource.nextPageToken = 'token-2';
      dataSource.pageTwoItems = [_item('s2'), _item('s3')];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      expect(container.read(sessionListProvider('ws1')).hasMore, isTrue);
      await notifier.loadMore();
      final state = container.read(sessionListProvider('ws1'));
      expect(state.items.map((e) => e.id), ['s1', 's2', 's3']);
      expect(state.hasMore, isFalse);
      expect(dataSource.fetchArgs.last.pageToken, 'token-2');
    });

    test('replaceItem/removeItem/insertOrReplaceItem 本地更新', () async {
      dataSource.items = [_item('s1'), _item('s2')];
      final container = createContainer();
      final notifier = container.read(sessionListProvider('ws1').notifier);
      await notifier.ensureLoaded();
      notifier.replaceItem(_item('s1', title: 'Renamed', busy: true));
      expect(
        container.read(sessionListProvider('ws1')).items.first.title,
        'Renamed',
      );
      notifier.removeItem('s2');
      expect(container.read(sessionListProvider('ws1')).items, hasLength(1));
      notifier.insertOrReplaceItem(_item('s2', title: 'Back'), index: 0);
      expect(
        container.read(sessionListProvider('ws1')).items.map((e) => e.id),
        ['s2', 's1'],
      );
    });

    test('sessionListForHostProvider 按 hostId+workspaceId 隔离并走宿主数据源', () async {
      final fakeH1 = FakeSessionsListDataSource()
        ..items = [_item('s1', title: 'On H1')];
      final fakeH2 = FakeSessionsListDataSource()
        ..items = [_item('s2', title: 'On H2')];
      final global = FakeSessionsListDataSource()
        ..items = [_item('s-global', title: 'Global')];
      final container = ProviderContainer(
        overrides: [
          sessionsListDataSourceForHostProvider.overrideWith(
            (ref, hostId) => hostId == 'h1' ? fakeH1 : fakeH2,
          ),
          draftSummaryForHostProvider.overrideWith(
            (ref, hostId) =>
                (ws) async => hostId == 'h1'
                ? <String, String>{'s1': 'draft h1'}
                : const <String, String>{},
          ),
          sessionsListDataSourceProvider.overrideWithValue(global),
          draftSummaryProvider.overrideWithValue(
            (_) async => const <String, String>{},
          ),
        ],
      );
      addTearDown(container.dispose);
      const key1 = (hostId: 'h1', workspaceId: 'ws1');
      const key2 = (hostId: 'h2', workspaceId: 'ws1');
      container.listen(
        sessionListForHostProvider(key1),
        (_, _) {},
        fireImmediately: true,
      );
      container.listen(
        sessionListForHostProvider(key2),
        (_, _) {},
        fireImmediately: true,
      );
      await container
          .read(sessionListForHostProvider(key1).notifier)
          .ensureLoaded();
      final state1 = container.read(sessionListForHostProvider(key1));
      expect(state1.items.map((e) => e.id), ['s1']);
      expect(state1.items.single.hasDraft, isTrue);
      expect(state1.items.single.draftPreview, 'draft h1');
      expect(container.read(sessionListForHostProvider(key2)).items, isEmpty);
      expect(fakeH1.fetchArgs.single.workspaceId, 'ws1');
      expect(fakeH2.fetchCalls, 0);
      expect(global.fetchCalls, 0);

      await container
          .read(sessionListForHostProvider(key2).notifier)
          .ensureLoaded();
      expect(
        container.read(sessionListForHostProvider(key2)).items.map((e) => e.id),
        ['s2'],
      );
      container.read(sessionListForHostProvider(key1).notifier).markRead('s1');
      await Future<void>.delayed(Duration.zero);
      expect(fakeH1.markReadSessionIds, ['s1']);
      expect(fakeH2.markReadSessionIds, isEmpty);
      expect(global.markReadSessionIds, isEmpty);
    });

    test('不同 workspaceId 的 family 状态相互隔离', () async {
      dataSource.items = [_item('s1')];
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
      container.listen(
        sessionListProvider('ws2'),
        (_, _) {},
        fireImmediately: true,
      );
      await container.read(sessionListProvider('ws1').notifier).ensureLoaded();
      expect(container.read(sessionListProvider('ws1')).items, hasLength(1));
      expect(container.read(sessionListProvider('ws2')).items, isEmpty);
      expect(dataSource.fetchArgs.map((e) => e.workspaceId), ['ws1']);
    });
  });
}
