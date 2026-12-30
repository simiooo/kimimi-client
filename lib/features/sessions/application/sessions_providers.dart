import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../../../l10n/l10n.dart';
import '../data/sessions_data_source.dart';
import '../domain/session_models.dart';

/// 草稿摘要查询函数：给定 `workspaceId` 返回 `sessionId -> preview`。
typedef DraftSummaryLoader = Future<Map<String, String>> Function(
  String workspaceId,
);

/// 装配层必须 override：注入会话命令适配器（Gateway / Direct）。
final sessionCommandPortProvider = Provider<SessionCommandPort>((ref) {
  throw UnimplementedError('override sessionCommandPortProvider in app scope');
});

/// 装配层必须 override：注入会话列表数据源。
final sessionsListDataSourceProvider = Provider<SessionsListDataSource>((ref) {
  throw UnimplementedError(
    'override sessionsListDataSourceProvider in app scope',
  );
});

/// 草稿摘要提供者：默认返回空 map，不报错。
final draftSummaryProvider = Provider<DraftSummaryLoader>(
  (ref) =>
      (_) async => const <String, String>{},
);

/// 会话列表本地筛选 chip。
enum SessionFilter {
  all,
  running,
  draft;

  String label(AppLocalizations l10n) {
    switch (this) {
      case SessionFilter.all:
        return l10n.sessFilterAll;
      case SessionFilter.running:
        return l10n.sessFilterRunning;
      case SessionFilter.draft:
        return l10n.sessFilterDraft;
    }
  }
}

const Object _unset = Object();

/// 会话列表页状态（按 workspaceId 隔离）。
class SessionListState {
  const SessionListState({
    this.items = const <SessionListItem>[],
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.hasStaleError = false,
    this.hasMore = false,
    this.nextPageToken,
    this.searchQuery = '',
    this.filter = SessionFilter.all,
    this.hasLoadedOnce = false,
  });

  final List<SessionListItem> items;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? errorMessage;

  /// 有缓存数据但刷新失败（顶部细提示，保留旧列表）。
  final bool hasStaleError;
  final bool hasMore;
  final String? nextPageToken;
  final String searchQuery;
  final SessionFilter filter;
  final bool hasLoadedOnce;

  bool get hasCachedData => items.isNotEmpty;

  /// 应用本地筛选与搜索后的可见列表。
  List<SessionListItem> get visibleItems {
    final query = searchQuery.trim().toLowerCase();
    return items
        .where((session) {
          if (filter == SessionFilter.running && !session.isRunning) {
            return false;
          }
          if (filter == SessionFilter.draft && !session.hasDraft) return false;
          if (query.isNotEmpty) {
            final haystack =
                '${session.title}\n${session.draftPreview}\n${session.lastMessagePreview}'
                    .toLowerCase();
            if (!haystack.contains(query)) return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  SessionListState copyWith({
    List<SessionListItem>? items,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    Object? errorMessage = _unset,
    bool? hasStaleError,
    bool? hasMore,
    Object? nextPageToken = _unset,
    String? searchQuery,
    SessionFilter? filter,
    bool? hasLoadedOnce,
  }) {
    return SessionListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      hasStaleError: hasStaleError ?? this.hasStaleError,
      hasMore: hasMore ?? this.hasMore,
      nextPageToken: identical(nextPageToken, _unset)
          ? this.nextPageToken
          : nextPageToken as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }
}

/// 会话列表错误文案。
String sessionErrorText(Object error) {
  if (error is CommandException) {
    final msg = error.message.trim();
    return msg.isEmpty ? L10n.current.sessErrorRequestFailed(error.code) : msg;
  }
  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length);
  }
  return text;
}

/// 会话列表控制器共同接口（按 workspaceId 与按 hostId+workspaceId 共用）。
abstract class SessionListController {
  Future<void> ensureLoaded();

  Future<void> refresh({bool silent = true});

  Future<void> loadMore();

  void setSearchQuery(String raw);

  void applySearchImmediately(String raw);

  void setFilter(SessionFilter filter);

  void markRead(String sessionId);

  void replaceItem(SessionListItem item);

  void removeItem(String sessionId);

  void insertOrReplaceItem(SessionListItem item, {int? index});
}

/// 按 workspaceId 隔离的会话列表 provider（离开页面自动销毁并取消防抖 Timer）。
final sessionListProvider = NotifierProvider.autoDispose
    .family<SessionListNotifier, SessionListState, String>(
      SessionListNotifier.new,
    );

/// 按 `(hostId, workspaceId)` 联合隔离的会话列表 provider。
final sessionListForHostProvider = NotifierProvider.autoDispose
    .family<
      SessionListForHostNotifier,
      SessionListState,
      ({String hostId, String workspaceId})
    >(SessionListForHostNotifier.new);

class SessionListNotifier extends Notifier<SessionListState>
    with _SessionListControllerMixin {
  SessionListNotifier(this.workspaceId);

  final String workspaceId;

  @override
  String get controllerWorkspaceId => workspaceId;

  @override
  SessionsListDataSource readDataSource() =>
      ref.read(sessionsListDataSourceProvider);

  @override
  DraftSummaryLoader readDraftLoader() => ref.read(draftSummaryProvider);
}

class SessionListForHostNotifier extends Notifier<SessionListState>
    with _SessionListControllerMixin {
  SessionListForHostNotifier(this.scope);

  final ({String hostId, String workspaceId}) scope;

  @override
  String get controllerWorkspaceId => scope.workspaceId;

  @override
  SessionsListDataSource readDataSource() =>
      ref.read(sessionsListDataSourceForHostProvider(scope.hostId));

  @override
  DraftSummaryLoader readDraftLoader() =>
      ref.read(draftSummaryForHostProvider(scope.hostId));
}

mixin _SessionListControllerMixin on Notifier<SessionListState>
    implements SessionListController {
  String get controllerWorkspaceId;

  SessionsListDataSource readDataSource();

  DraftSummaryLoader readDraftLoader();

  Timer? _searchDebounce;
  bool _started = false;
  bool _disposed = false;
  int _loadSeq = 0;

  bool get _isMounted => !_disposed && ref.mounted;

  @override
  SessionListState build() {
    ref.onDispose(() {
      _disposed = true;
      _searchDebounce?.cancel();
      _searchDebounce = null;
    });
    return const SessionListState();
  }

  /// 页面首次进入时调用；只触发一次加载（不在 build 中做副作用）。
  @override
  Future<void> ensureLoaded() {
    if (_started || _disposed) return Future<void>.value();
    _started = true;
    return _load(initial: true, silent: false);
  }

  /// 刷新（silent 默认 true：不闪全屏骨架，只显示顶部细进度条）。
  @override
  Future<void> refresh({bool silent = true}) {
    _started = true;
    return _load(initial: false, silent: silent);
  }

  Future<void> _load({required bool initial, required bool silent}) async {
    if (!_isMounted) return;
    final seq = ++_loadSeq;
    final hasCached = state.items.isNotEmpty;
    if (initial) {
      state = state.copyWith(
        isLoading: !hasCached,
        isRefreshing: hasCached && !silent,
        errorMessage: null,
        hasStaleError: false,
      );
    } else if (silent && hasCached) {
      state = state.copyWith(
        isRefreshing: true,
        isLoading: false,
        errorMessage: null,
        hasStaleError: false,
      );
    } else {
      state = state.copyWith(
        isLoading: !hasCached,
        isRefreshing: hasCached,
        errorMessage: null,
        hasStaleError: false,
      );
    }

    try {
      final result = await readDataSource().fetchSessions(
        workspaceId: controllerWorkspaceId,
        includeArchived: false,
      );
      if (!_isMounted || seq != _loadSeq) return;

      Map<String, String> drafts = const <String, String>{};
      try {
        drafts = await readDraftLoader()(controllerWorkspaceId);
      } catch (_) {
        drafts = const <String, String>{};
      }
      if (!_isMounted || seq != _loadSeq) return;

      final merged = sortSessionsByActivity(<SessionListItem>[
        for (final session in result.items)
          _mergeDraft(session, drafts[session.id]),
      ]);

      state = state.copyWith(
        items: merged,
        isLoading: false,
        isRefreshing: false,
        isLoadingMore: false,
        errorMessage: null,
        hasStaleError: false,
        hasMore: result.hasMore,
        nextPageToken: result.nextPageToken,
        hasLoadedOnce: true,
      );
    } catch (error) {
      if (!_isMounted || seq != _loadSeq) return;
      final cached = state.items.isNotEmpty;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        isLoadingMore: false,
        errorMessage: sessionErrorText(error),
        hasStaleError: cached,
        hasLoadedOnce: true,
      );
    }
  }

  SessionListItem _mergeDraft(SessionListItem session, String? preview) {
    if (preview == null || preview.trim().isEmpty) return session;
    return session.copyWith(hasDraft: true, draftPreview: preview.trim());
  }

  /// 上拉加载下一页（上游 `has_more` + `next_page_token`）。
  @override
  Future<void> loadMore() async {
    if (!_isMounted || state.isLoadingMore || !state.hasMore) return;
    final seq = _loadSeq;
    state = state.copyWith(isLoadingMore: true);
    try {
      final result = await readDataSource().fetchSessions(
        workspaceId: controllerWorkspaceId,
        includeArchived: false,
        pageToken: state.nextPageToken,
      );
      if (!_isMounted || seq != _loadSeq) return;
      final existingIds = {for (final item in state.items) item.id};
      final appended = sortSessionsByActivity(<SessionListItem>[
        ...state.items,
        for (final session in result.items)
          if (!existingIds.contains(session.id)) session,
      ]);
      state = state.copyWith(
        items: appended,
        isLoadingMore: false,
        hasMore: result.hasMore,
        nextPageToken: result.nextPageToken,
        errorMessage: null,
        hasStaleError: false,
      );
    } catch (error) {
      if (!_isMounted || seq != _loadSeq) return;
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: sessionErrorText(error),
        hasStaleError: state.items.isNotEmpty,
      );
    }
  }

  /// 搜索输入 150ms 防抖；Timer 在 dispose 时于 `ref.onDispose` 取消。
  @override
  void setSearchQuery(String raw) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!_isMounted) return;
      state = state.copyWith(searchQuery: raw);
    });
  }

  /// 立即应用搜索词（供外部事件/测试使用）。
  @override
  void applySearchImmediately(String raw) {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    if (!_isMounted) return;
    state = state.copyWith(searchQuery: raw);
  }

  @override
  void setFilter(SessionFilter filter) {
    if (!_isMounted) return;
    state = state.copyWith(filter: filter);
  }

  /// 本地立即清未读蓝点并后台发送已读请求；失败只记日志不回滚蓝点。
  @override
  void markRead(String sessionId) {
    if (!_isMounted) return;
    final index = state.items.indexWhere((item) => item.id == sessionId);
    if (index < 0) return;
    final current = state.items[index];
    if (current.unreadCount > 0) {
      final updated = List<SessionListItem>.of(state.items);
      updated[index] = current.copyWith(unreadCount: 0);
      state = state.copyWith(items: updated);
    }
    unawaited(
      Future<void>.microtask(() async {
        try {
          await readDataSource().markRead(sessionId);
        } catch (error) {
          debugPrint('session markRead failed ($sessionId): $error');
        }
      }),
    );
  }

  /// 乐观更新/回滚单个会话项。
  @override
  void replaceItem(SessionListItem item) {
    if (!_isMounted) return;
    final index = state.items.indexWhere((entry) => entry.id == item.id);
    if (index < 0) return;
    final updated = List<SessionListItem>.of(state.items);
    updated[index] = item;
    state = state.copyWith(items: updated);
  }

  /// 从列表移除单个会话（删除成功/失败回滚用）。
  @override
  void removeItem(String sessionId) {
    if (!_isMounted) return;
    final updated = state.items
        .where((entry) => entry.id != sessionId)
        .toList(growable: false);
    if (updated.length == state.items.length) return;
    state = state.copyWith(items: updated);
  }

  /// 插入或更新单个会话（失败回滚恢复时使用）。
  @override
  void insertOrReplaceItem(SessionListItem item, {int? index}) {
    if (!_isMounted) return;
    final updated = List<SessionListItem>.of(state.items);
    final existing = updated.indexWhere((entry) => entry.id == item.id);
    if (existing >= 0) {
      updated[existing] = item;
    } else if (index != null && index >= 0 && index <= updated.length) {
      updated.insert(index, item);
    } else {
      updated.add(item);
    }
    state = state.copyWith(items: updated);
  }
}
