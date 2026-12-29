import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sessions/application/sessions_providers.dart';
import '../data/projects_data_source.dart';
import '../data/projects_repository.dart';
import '../domain/project_models.dart';

/// 装配层必须 override：注入项目/成员/目录浏览 HTTP 数据源。
final projectsDataSourceProvider = Provider<ProjectsDataSource>((ref) {
  throw UnimplementedError('override projectsDataSourceProvider in app scope');
});

/// 项目命令仓库（由 [projectsDataSourceProvider] 派生，负责固定幂等键）。
final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) {
  return ProjectsRepository(ref.watch(projectsDataSourceProvider));
});

const Object _unset = Object();

/// 项目列表页状态。
class ProjectsListState {
  const ProjectsListState({
    this.items = const <ProjectItem>[],
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
    this.isOfflineLikeStale = false,
    this.showArchived = false,
    this.query = '',
    this.hasLoadedOnce = false,
  });

  final List<ProjectItem> items;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  /// 有缓存数据但刷新失败（顶部细提示，保留旧列表不清空）。
  final bool isOfflineLikeStale;
  final bool showArchived;
  final String query;
  final bool hasLoadedOnce;

  bool get hasCachedData => items.isNotEmpty;

  ProjectsListState copyWith({
    List<ProjectItem>? items,
    bool? isLoading,
    bool? isRefreshing,
    Object? errorMessage = _unset,
    bool? isOfflineLikeStale,
    bool? showArchived,
    String? query,
    bool? hasLoadedOnce,
  }) {
    return ProjectsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      isOfflineLikeStale: isOfflineLikeStale ?? this.isOfflineLikeStale,
      showArchived: showArchived ?? this.showArchived,
      query: query ?? this.query,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }
}

final projectsListProvider =
    NotifierProvider.autoDispose<ProjectsListNotifier, ProjectsListState>(
      ProjectsListNotifier.new,
    );

class ProjectsListNotifier extends Notifier<ProjectsListState> {
  Timer? _searchDebounce;
  List<ProjectItem> _allItems = const <ProjectItem>[];
  bool _started = false;
  bool _disposed = false;
  int _loadSeq = 0;

  bool get _isMounted => !_disposed && ref.mounted;

  @override
  ProjectsListState build() {
    ref.onDispose(() {
      _disposed = true;
      _searchDebounce?.cancel();
      _searchDebounce = null;
    });
    return const ProjectsListState();
  }

  /// 页面首次进入调用；只加载一次。
  Future<void> ensureLoaded() {
    if (_started || _disposed) return Future<void>.value();
    _started = true;
    return load();
  }

  Future<void> refresh() {
    _started = true;
    return load();
  }

  Future<void> load() async {
    if (!_isMounted) return;
    final seq = ++_loadSeq;
    final hasCached = state.items.isNotEmpty;
    state = state.copyWith(
      isLoading: !hasCached,
      isRefreshing: hasCached,
      errorMessage: null,
      isOfflineLikeStale: false,
    );
    final repo = ref.read(projectsRepositoryProvider);
    try {
      final fetched = await repo.listProjects(
        includeArchived: state.showArchived,
      );
      if (!_isMounted || seq != _loadSeq) return;

      final draftLoader = ref.read(draftSummaryProvider);
      final merged = <ProjectItem>[];
      for (final project in fetched) {
        var hasDraft = project.hasDraft;
        try {
          final drafts = await draftLoader(project.workspaceId);
          if (drafts.isNotEmpty) hasDraft = true;
        } catch (_) {
          // 草稿查询失败不影响主列表。
        }
        if (!_isMounted || seq != _loadSeq) return;
        merged.add(project.copyWith(hasDraft: hasDraft));
      }
      _allItems = merged;
      state = state.copyWith(
        items: _applyFilter(merged, state.query),
        isLoading: false,
        isRefreshing: false,
        errorMessage: null,
        isOfflineLikeStale: false,
        hasLoadedOnce: true,
      );
    } catch (error) {
      if (!_isMounted || seq != _loadSeq) return;
      final cached = state.items.isNotEmpty;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: projectsErrorText(error),
        isOfflineLikeStale: cached,
        hasLoadedOnce: true,
      );
    }
  }

  List<ProjectItem> _applyFilter(List<ProjectItem> source, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return List<ProjectItem>.unmodifiable(source);
    return List<ProjectItem>.unmodifiable(
      source.where((project) {
        final haystack =
            '${project.name}\n${project.customName}\n${project.root}\n${project.additionalDirs.join('\n')}'
                .toLowerCase();
        return haystack.contains(query);
      }),
    );
  }

  /// 搜索输入 150ms 防抖（Timer 在 dispose 时取消）。
  void setSearchQuery(String raw) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!_isMounted) return;
      state = state.copyWith(query: raw, items: _applyFilter(_allItems, raw));
    });
  }

  void applySearchImmediately(String raw) {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    if (!_isMounted) return;
    state = state.copyWith(query: raw, items: _applyFilter(_allItems, raw));
  }

  /// 切换「显示已归档」并重新拉取（该参数影响服务端过滤）。
  Future<void> toggleShowArchived() async {
    if (!_isMounted) return;
    state = state.copyWith(showArchived: !state.showArchived);
    _started = true;
    await load();
  }

  /// 乐观归档项目；失败回滚旧列表并记录错误。
  Future<bool> archiveProject(String workspaceId) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = snapshot.indexWhere((p) => p.workspaceId == workspaceId);
    if (index < 0) return false;
    final updated = List<ProjectItem>.of(snapshot);
    if (state.showArchived) {
      updated[index] = updated[index].copyWith(archived: true);
    } else {
      updated.removeAt(index);
    }
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
    try {
      await ref.read(projectsRepositoryProvider).archiveProject(workspaceId);
      return true;
    } catch (error) {
      if (!_isMounted) return false;
      _allItems = snapshot;
      state = state.copyWith(
        items: _applyFilter(snapshot, state.query),
        errorMessage: projectsErrorText(error),
        isOfflineLikeStale: snapshot.isNotEmpty,
      );
      return false;
    }
  }

  /// 恢复归档项目（乐观更新，失败回滚）。
  Future<bool> restoreProject(String workspaceId) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = snapshot.indexWhere((p) => p.workspaceId == workspaceId);
    if (index < 0) return false;
    final updated = List<ProjectItem>.of(snapshot);
    updated[index] = updated[index].copyWith(archived: false);
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
    try {
      await ref.read(projectsRepositoryProvider).restoreProject(workspaceId);
      return true;
    } catch (error) {
      if (!_isMounted) return false;
      _allItems = snapshot;
      state = state.copyWith(
        items: _applyFilter(snapshot, state.query),
        errorMessage: projectsErrorText(error),
        isOfflineLikeStale: snapshot.isNotEmpty,
      );
      return false;
    }
  }

  /// 认领未认领项目（仅 admin 可见入口），乐观更新角色与 claimed。
  Future<bool> claimProject(String workspaceId) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = snapshot.indexWhere((p) => p.workspaceId == workspaceId);
    if (index < 0) return false;
    final updated = List<ProjectItem>.of(snapshot);
    updated[index] = updated[index].copyWith(
      claimed: true,
      unclaimed: false,
      isMember: true,
      myRole: 'owner',
    );
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
    try {
      await ref.read(projectsRepositoryProvider).claimProject(workspaceId);
      return true;
    } catch (error) {
      if (!_isMounted) return false;
      _allItems = snapshot;
      state = state.copyWith(
        items: _applyFilter(snapshot, state.query),
        errorMessage: projectsErrorText(error),
        isOfflineLikeStale: snapshot.isNotEmpty,
      );
      return false;
    }
  }

  /// 项目创建/编辑返回后合并结果到本地列表。
  void upsertProject(ProjectItem saved) {
    if (!_isMounted) return;
    final updated = List<ProjectItem>.of(_allItems);
    final index = updated.indexWhere((p) => p.workspaceId == saved.workspaceId);
    if (index >= 0) {
      updated[index] = saved;
    } else {
      updated.insert(0, saved);
    }
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
  }
}
