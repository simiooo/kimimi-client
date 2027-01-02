import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../app/di/app_providers.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/models.dart';
import '../../hosts/hosts_feature.dart';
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

bool _isAuthErrorCode(int? code) {
  if (code == null) return false;
  return code == 401 || code == 40101 || (code >= 40100 && code < 40200);
}

bool _isForbiddenErrorCode(int? code) {
  if (code == null) return false;
  return code == 403 || code == 42010 || (code >= 40300 && code < 40400);
}

bool _isAuthRequiredErrorObject(Object? error) {
  if (error is ProjectsApiException) {
    return error.httpStatus == 401 || _isAuthErrorCode(error.code);
  }
  if (error is CommandException) {
    return error.httpStatus == 401 || _isAuthErrorCode(error.code);
  }
  if (error is GatewayApiException) {
    return error.httpStatus == 401 ||
        error.kind == ApiErrorKind.unauthorized ||
        _isAuthErrorCode(error.code);
  }
  return false;
}

bool _isForbiddenErrorObject(Object? error) {
  if (error is ProjectsApiException) {
    return error.httpStatus == 403 ||
        error.isTenantForbidden ||
        _isForbiddenErrorCode(error.code);
  }
  if (error is CommandException) {
    return error.httpStatus == 403 || _isForbiddenErrorCode(error.code);
  }
  if (error is GatewayApiException) {
    return error.httpStatus == 403 ||
        error.kind == ApiErrorKind.forbidden ||
        _isForbiddenErrorCode(error.code);
  }
  return false;
}

int? _extractErrorCode(Object? error) {
  if (error is ProjectsApiException) return error.code;
  if (error is CommandException) return error.code;
  if (error is GatewayApiException) return error.code;
  return null;
}

/// 项目列表页状态。
class ProjectsListState {
  const ProjectsListState({
    this.items = const <ProjectItem>[],
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
    this.errorObject,
    this.errorCode,
    this.isOfflineLikeStale = false,
    this.showArchived = false,
    this.query = '',
    this.hasLoadedOnce = false,
    this.hostIds = const <String>[],
    this.hostErrors = const <String, Object>{},
    this.hostNames = const <String, String>{},
    this.hostBaseUrls = const <String, String>{},
  });

  final List<ProjectItem> items;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  /// 最近一次错误对象与业务码，供错误态区分未认证 / 无权限 / 网络失败。
  final Object? errorObject;
  final int? errorCode;

  /// 有缓存数据但刷新失败（顶部细提示，保留旧列表不清空）。
  final bool isOfflineLikeStale;
  final bool showArchived;
  final String query;
  final bool hasLoadedOnce;

  /// 多电脑聚合模式参与拉取的电脑（按添加顺序）；为空表示旧单数据源回退模式。
  final List<String> hostIds;

  /// 每台电脑拉取失败的错误对象（key 为 hostId）。
  final Map<String, Object> hostErrors;

  /// 电脑展示名与首选地址（key 为 hostId）。
  final Map<String, String> hostNames;
  final Map<String, String> hostBaseUrls;

  bool get hasCachedData => items.isNotEmpty;

  bool get isAuthRequiredError => _isAuthRequiredErrorObject(errorObject);

  bool get isForbiddenError =>
      !isAuthRequiredError && _isForbiddenErrorObject(errorObject);

  bool get isMultiHost => hostIds.isNotEmpty;

  Object? hostErrorOf(String hostId) => hostErrors[hostId];

  bool hostHasError(String hostId) => hostErrors.containsKey(hostId);

  bool hostAuthRequired(String hostId) =>
      _isAuthRequiredErrorObject(hostErrors[hostId]);

  bool hostForbidden(String hostId) =>
      !hostAuthRequired(hostId) && _isForbiddenErrorObject(hostErrors[hostId]);

  String hostNameOf(String hostId) {
    final name = hostNames[hostId]?.trim() ?? '';
    return name.isEmpty ? hostId : name;
  }

  ProjectsListState copyWith({
    List<ProjectItem>? items,
    bool? isLoading,
    bool? isRefreshing,
    Object? errorMessage = _unset,
    Object? errorObject = _unset,
    Object? errorCode = _unset,
    bool? isOfflineLikeStale,
    bool? showArchived,
    String? query,
    bool? hasLoadedOnce,
    List<String>? hostIds,
    Map<String, Object>? hostErrors,
    Map<String, String>? hostNames,
    Map<String, String>? hostBaseUrls,
  }) {
    return ProjectsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      errorObject: identical(errorObject, _unset)
          ? this.errorObject
          : errorObject,
      errorCode: identical(errorCode, _unset)
          ? this.errorCode
          : errorCode as int?,
      isOfflineLikeStale: isOfflineLikeStale ?? this.isOfflineLikeStale,
      showArchived: showArchived ?? this.showArchived,
      query: query ?? this.query,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      hostIds: hostIds ?? this.hostIds,
      hostErrors: hostErrors ?? this.hostErrors,
      hostNames: hostNames ?? this.hostNames,
      hostBaseUrls: hostBaseUrls ?? this.hostBaseUrls,
    );
  }
}

final projectsListProvider =
    NotifierProvider.autoDispose<ProjectsListNotifier, ProjectsListState>(
      ProjectsListNotifier.new,
    );

/// 单台电脑项目列表拉取的硬超时（含底层重试），限制离线设备拖累聚合收尾的时长。
const Duration kProjectsHostFetchTimeout = Duration(seconds: 6);

class ProjectsListSnapshot {
  const ProjectsListSnapshot({
    required this.items,
    required this.activityByKey,
    required this.hostIds,
    required this.hostNames,
    required this.hostBaseUrls,
  });

  final List<ProjectItem> items;
  final Map<String, int> activityByKey;
  final List<String> hostIds;
  final Map<String, String> hostNames;
  final Map<String, String> hostBaseUrls;
}

class ProjectsListSnapshotStore {
  ProjectsListSnapshot? last;
}

/// 跨 autoDispose 页面生命周期保留最近一次项目列表快照（内存级，不跨会话持久化）。
final projectsListSnapshotStoreProvider = Provider<ProjectsListSnapshotStore>((
  ref,
) {
  return ProjectsListSnapshotStore();
});

/// 项目复合活动 key：`hostId\u0001workspaceId`（与页面展开 key 一致）。
String projectActivityKey(ProjectItem project) =>
    '${project.hostId}\u0001${project.workspaceId}';

/// 项目列表排序：按最近会话活跃时间降序；无活跃记录时回退项目自身
/// `updatedAtMs`，同值保持原相对顺序（稳定排序）。
List<ProjectItem> sortProjectsByActivity(
  List<ProjectItem> items,
  Map<String, int> activityByKey, {
  String Function(ProjectItem project)? keyOf,
}) {
  if (items.length < 2) return List<ProjectItem>.unmodifiable(items);
  final resolveKey = keyOf ?? projectActivityKey;
  int activityOf(ProjectItem project) {
    final activity = activityByKey[resolveKey(project)];
    return activity ?? project.updatedAtMs;
  }

  final indexed = <({int index, ProjectItem item})>[
    for (var i = 0; i < items.length; i++) (index: i, item: items[i]),
  ];
  indexed.sort((a, b) {
    final byActivity = activityOf(b.item).compareTo(activityOf(a.item));
    if (byActivity != 0) return byActivity;
    return a.index.compareTo(b.index);
  });
  return List<ProjectItem>.unmodifiable([
    for (final entry in indexed) entry.item,
  ]);
}

class _HostFetchResult {
  const _HostFetchResult({required this.hostId, this.items, this.error});

  final String hostId;
  final List<ProjectItem>? items;
  final Object? error;
}

class ProjectsListNotifier extends Notifier<ProjectsListState> {
  /// 单台设备列表拉取硬超时，测试可缩短；默认 [kProjectsHostFetchTimeout]。
  static Duration hostFetchTimeout = kProjectsHostFetchTimeout;

  Timer? _searchDebounce;
  List<ProjectItem> _allItems = const <ProjectItem>[];
  List<ProjectItem> _haystackSource = const <ProjectItem>[];
  List<String> _haystackCache = const <String>[];
  Map<String, int> _activityByProject = const <String, int>{};
  bool _started = false;
  int _loadSeq = 0;
  int _localMutationEpoch = 0;
  final Map<int, int> _loadStartEpochs = <int, int>{};

  bool get _isMounted => ref.mounted;

  @override
  ProjectsListState build() {
    ref.onDispose(() {
      _searchDebounce?.cancel();
      _searchDebounce = null;
    });
    final snapshot = ref.read(projectsListSnapshotStoreProvider).last;
    if (snapshot != null && snapshot.items.isNotEmpty) {
      final items = _filterSnapshotToEnabledHosts(snapshot.items);
      if (items.isNotEmpty) {
        _allItems = items;
        _activityByProject = snapshot.activityByKey;
        final enabledIds = _enabledHostIdsOrNull();
        final hostIds = snapshot.hostIds.isEmpty || enabledIds == null
            ? snapshot.hostIds
            : <String>[
                for (final id in snapshot.hostIds)
                  if (enabledIds.contains(id)) id,
              ];
        return ProjectsListState(
          items: _applyFilter(items, ''),
          hasLoadedOnce: true,
          hostIds: hostIds,
          hostNames: snapshot.hostNames,
          hostBaseUrls: snapshot.hostBaseUrls,
        );
      }
    }
    return const ProjectsListState();
  }

  Set<String>? _enabledHostIdsOrNull() {
    try {
      final hosts = ref.read(hostsNotifierProvider).hosts;
      if (hosts.isEmpty) return null;
      return <String>{
        for (final h in hosts)
          if (h.enabled) h.hostId,
      };
    } catch (_) {
      return null;
    }
  }

  List<ProjectItem> _filterSnapshotToEnabledHosts(List<ProjectItem> items) {
    try {
      final hosts = ref.read(hostsNotifierProvider).hosts;
      if (hosts.isEmpty) return items;
      final enabled = <String>{
        for (final h in hosts)
          if (h.enabled) h.hostId,
      };
      return <ProjectItem>[
        for (final item in items)
          if (item.hostId.isEmpty || enabled.contains(item.hostId)) item,
      ];
    } catch (_) {
      return items;
    }
  }

  void _saveSnapshot(
    List<ProjectItem> merged,
    Map<String, int> activity,
    List<String> hostIds,
    Map<String, String> hostNames,
    Map<String, String> hostBaseUrls,
  ) {
    if (merged.isEmpty || state.showArchived) return;
    ref.read(projectsListSnapshotStoreProvider).last = ProjectsListSnapshot(
      items: List<ProjectItem>.unmodifiable(merged),
      activityByKey: Map<String, int>.unmodifiable(activity),
      hostIds: List<String>.unmodifiable(hostIds),
      hostNames: Map<String, String>.unmodifiable(hostNames),
      hostBaseUrls: Map<String, String>.unmodifiable(hostBaseUrls),
    );
  }

  /// 页面首次进入调用；只加载一次。
  Future<void> ensureLoaded() {
    if (_started || !ref.mounted) return Future<void>.value();
    _started = true;
    return load();
  }

  Future<void> refresh({bool background = false}) {
    _started = true;
    return load(background: background);
  }

  Future<void>? _inFlightLoad;
  bool _inFlightBackground = true;

  Future<List<AppHostProfile>> _readGatewayHosts() async {
    HostsState hostState;
    try {
      hostState = ref.read(hostsNotifierProvider);
    } catch (_) {
      // 主机依赖未配置（旧单测环境）时回退单数据源。
      return const <AppHostProfile>[];
    }
    if (hostState.hosts.isEmpty) {
      try {
        await ref.read(hostsNotifierProvider.notifier).load();
        if (!_isMounted) return const <AppHostProfile>[];
        hostState = ref.read(hostsNotifierProvider);
      } catch (_) {
        return const <AppHostProfile>[];
      }
    }
    return hostState.hosts
        .where((host) => host.enabled && host.mode == HostMode.gateway)
        .toList(growable: false);
  }

  Future<void> load({bool background = false}) {
    final inFlight = _inFlightLoad;
    if (inFlight != null && (background || !_inFlightBackground)) {
      return inFlight;
    }
    // 前台主动加载不合并到仍在慢速重试的后台加载上；新 seq 会使旧后台结果自动失效。
    _started = true;
    _inFlightBackground = background;
    late Future<void> tracked;
    tracked = _runLoad(background: background).whenComplete(() {
      if (identical(_inFlightLoad, tracked)) _inFlightLoad = null;
    });
    _inFlightLoad = tracked;
    return tracked;
  }

  Future<void> _runLoad({required bool background}) async {
    if (!_isMounted) return;
    final seq = ++_loadSeq;
    _loadStartEpochs[seq] = _localMutationEpoch;
    final isBackground =
        background && state.hasLoadedOnce && state.items.isNotEmpty;
    final hasCached = state.items.isNotEmpty;
    if (!isBackground) {
      state = state.copyWith(
        isLoading: !hasCached,
        isRefreshing: hasCached,
        errorMessage: null,
        errorObject: null,
        errorCode: null,
        isOfflineLikeStale: false,
      );
    }
    final hosts = await _readGatewayHosts();
    if (!_isMounted || seq != _loadSeq) return;
    try {
      if (hosts.isEmpty) {
        await _loadSingleSource(seq, background: isBackground);
        return;
      }
      await _loadMultiHost(seq, hosts, background: isBackground);
    } catch (_) {
      if (!_isMounted || seq != _loadSeq) return;
      if (!isBackground) {
        state = state.copyWith(isLoading: false, isRefreshing: false);
      }
    }
  }

  bool _abortedByLocalMutation(int seq) {
    final startEpoch = _loadStartEpochs[seq];
    if (startEpoch == null || _localMutationEpoch == startEpoch) return false;
    state = state.copyWith(isLoading: false, isRefreshing: false);
    unawaited(
      Future<void>.microtask(() {
        if (_isMounted) refresh(background: true);
      }),
    );
    return true;
  }

  Future<void> _loadSingleSource(int seq, {required bool background}) async {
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
      final activity = await _loadProjectActivityMs(merged);
      if (!_isMounted || seq != _loadSeq) return;
      if (_abortedByLocalMutation(seq)) return;
      _activityByProject = activity;
      _allItems = merged;
      _saveSnapshot(
        merged,
        activity,
        const <String>[],
        const <String, String>{},
        const <String, String>{},
      );
      state = state.copyWith(
        items: _applyFilter(merged, state.query),
        isLoading: false,
        isRefreshing: false,
        errorMessage: null,
        errorObject: null,
        errorCode: null,
        isOfflineLikeStale: false,
        hasLoadedOnce: true,
        hostIds: const <String>[],
        hostErrors: const <String, Object>{},
        hostNames: const <String, String>{},
        hostBaseUrls: const <String, String>{},
      );
    } catch (error) {
      if (!_isMounted || seq != _loadSeq) return;
      final authFailed = _isAuthRequiredErrorObject(error);
      if (background && !authFailed && state.items.isNotEmpty) {
        state = state.copyWith(isLoading: false, isRefreshing: false);
        return;
      }
      if (authFailed) _allItems = const <ProjectItem>[];
      final cached = !authFailed && state.items.isNotEmpty;
      state = state.copyWith(
        items: authFailed ? const <ProjectItem>[] : state.items,
        isLoading: false,
        isRefreshing: false,
        errorMessage: projectsErrorText(error),
        errorObject: error,
        errorCode: _extractErrorCode(error),
        isOfflineLikeStale: cached,
        hasLoadedOnce: true,
        hostIds: const <String>[],
        hostErrors: const <String, Object>{},
        hostNames: const <String, String>{},
        hostBaseUrls: const <String, String>{},
      );
    }
  }

  Future<void> _loadMultiHost(
    int seq,
    List<AppHostProfile> hosts, {
    required bool background,
  }) async {
    final includeArchived = state.showArchived;
    final hostIds = <String>[for (final host in hosts) host.hostId];
    final hostNames = <String, String>{
      for (final host in hosts) host.hostId: host.name,
    };
    final hostBaseUrls = <String, String>{
      for (final host in hosts) host.hostId: host.preferredBaseUrl ?? '',
    };
    final previous = _allItems;
    final completed = <String, _HostFetchResult>{};
    final results = await Future.wait<_HostFetchResult>([
      for (final host in hosts)
        _fetchHostWithTimeout(host, includeArchived: includeArchived).then((r) {
          completed[host.hostId] = r;
          _publishPartialMultiHost(
            seq: seq,
            hosts: hosts,
            previous: previous,
            completed: completed,
            background: background,
            hostIds: hostIds,
            hostNames: hostNames,
            hostBaseUrls: hostBaseUrls,
          );
          return r;
        }),
    ]);
    if (!_isMounted || seq != _loadSeq) return;

    final merged = <ProjectItem>[];
    final errors = <String, Object>{};
    var silentBackgroundFailure = false;
    for (final result in results) {
      final failedError = result.error;
      if (failedError == null) {
        merged.addAll(result.items ?? const <ProjectItem>[]);
        continue;
      }
      final authFailed = _isAuthRequiredErrorObject(failedError);
      final hasPrevious = previous.any((p) => p.hostId == result.hostId);
      if (background && !authFailed && hasPrevious) {
        silentBackgroundFailure = true;
      } else {
        errors[result.hostId] = failedError;
      }
      if (authFailed) {
        continue;
      }
      for (final cached in previous) {
        if (cached.hostId == result.hostId) merged.add(cached);
      }
    }
    if (silentBackgroundFailure && errors.isEmpty) {
      final activity = await _loadProjectActivityMs(merged);
      if (!_isMounted || seq != _loadSeq) return;
      if (_abortedByLocalMutation(seq)) return;
      _activityByProject = activity;
      _allItems = merged;
      _saveSnapshot(merged, activity, hostIds, hostNames, hostBaseUrls);
      state = state.copyWith(
        items: _applyFilter(merged, state.query),
        isLoading: false,
        isRefreshing: false,
      );
      return;
    }
    final allFailed = hosts.isNotEmpty && errors.length == hosts.length;
    if (allFailed && merged.isEmpty) {
      // 兼容只覆盖旧全局 projectsDataSourceProvider 的测试/装配环境。
      final legacyItems = await _loadLegacyFallback(includeArchived);
      if (!_isMounted || seq != _loadSeq) return;
      if (legacyItems != null && legacyItems.isNotEmpty) {
        final activity = await _loadProjectActivityMs(legacyItems);
        if (!_isMounted || seq != _loadSeq) return;
        if (_abortedByLocalMutation(seq)) return;
        _activityByProject = activity;
        _allItems = legacyItems;
        state = state.copyWith(
          items: _applyFilter(legacyItems, state.query),
          isLoading: false,
          isRefreshing: false,
          errorMessage: null,
          errorObject: null,
          errorCode: null,
          isOfflineLikeStale: false,
          hasLoadedOnce: true,
          hostIds: const <String>[],
          hostErrors: const <String, Object>{},
          hostNames: const <String, String>{},
          hostBaseUrls: const <String, String>{},
        );
        return;
      }
    }
    final globalError = allFailed ? errors.values.first : null;
    final activity = await _loadProjectActivityMs(merged);
    if (!_isMounted || seq != _loadSeq) return;
    if (_abortedByLocalMutation(seq)) return;
    _activityByProject = activity;
    _allItems = merged;
    _saveSnapshot(merged, activity, hostIds, hostNames, hostBaseUrls);
    state = state.copyWith(
      items: _applyFilter(merged, state.query),
      isLoading: false,
      isRefreshing: false,
      errorMessage: globalError == null ? null : projectsErrorText(globalError),
      errorObject: globalError,
      errorCode: _extractErrorCode(globalError),
      isOfflineLikeStale: globalError != null && merged.isNotEmpty,
      hasLoadedOnce: true,
      hostIds: hostIds,
      hostErrors: errors,
      hostNames: hostNames,
      hostBaseUrls: hostBaseUrls,
    );
  }

  Future<_HostFetchResult> _fetchHostWithTimeout(
    AppHostProfile host, {
    required bool includeArchived,
  }) {
    return _fetchHost(host, includeArchived: includeArchived).timeout(
      hostFetchTimeout,
      onTimeout: () => _HostFetchResult(
        hostId: host.hostId,
        error: TimeoutException(
          'Host projects fetch timed out',
          hostFetchTimeout,
        ),
      ),
    );
  }

  /// 单台设备结果一回来就立刻合并到可见列表（未完成设备沿用旧缓存占位），
  /// 不再等所有设备 `Future.wait` 完成才结束首屏骨架。终态仍由 `_loadMultiHost` 收尾。
  void _publishPartialMultiHost({
    required int seq,
    required List<AppHostProfile> hosts,
    required List<ProjectItem> previous,
    required Map<String, _HostFetchResult> completed,
    required bool background,
    required List<String> hostIds,
    required Map<String, String> hostNames,
    required Map<String, String> hostBaseUrls,
  }) {
    if (!_isMounted || seq != _loadSeq || completed.length >= hosts.length) {
      return;
    }
    final merged = <ProjectItem>[];
    final partialErrors = <String, Object>{};
    for (final host in hosts) {
      final r = completed[host.hostId];
      if (r == null) {
        for (final cached in previous) {
          if (cached.hostId == host.hostId) merged.add(cached);
        }
        continue;
      }
      final failedError = r.error;
      if (failedError == null) {
        merged.addAll(r.items ?? const <ProjectItem>[]);
        continue;
      }
      if (_isAuthRequiredErrorObject(failedError)) continue;
      final hostPrevious = <ProjectItem>[
        for (final cached in previous)
          if (cached.hostId == host.hostId) cached,
      ];
      final hasPrevious = hostPrevious.isNotEmpty;
      if (!(background && hasPrevious)) {
        partialErrors[host.hostId] = failedError;
      }
      merged.addAll(hostPrevious);
    }
    // 尚无可见数据时继续等（避免出现空态闪一下再出数据）；全量完成后走统一收尾。
    if (merged.isEmpty) return;

    _allItems = merged;
    _saveSnapshot(merged, _activityByProject, hostIds, hostNames, hostBaseUrls);
    state = state.copyWith(
      items: _applyFilter(merged, state.query),
      isLoading: false,
      isRefreshing: background ? state.isRefreshing : true,
      hasLoadedOnce: true,
      hostIds: hostIds,
      hostErrors: partialErrors,
      hostNames: hostNames,
      hostBaseUrls: hostBaseUrls,
      errorMessage: null,
      errorObject: null,
      errorCode: null,
      isOfflineLikeStale: false,
    );
  }

  Future<_HostFetchResult> _fetchHost(
    AppHostProfile host, {
    required bool includeArchived,
  }) async {
    try {
      final repo = ref.read(projectsRepositoryForHostProvider(host.hostId));
      DraftSummaryLoader? draftLoader;
      try {
        draftLoader = ref.read(draftSummaryForHostProvider(host.hostId));
      } catch (_) {
        draftLoader = null;
      }
      final fetched = await repo.listProjects(includeArchived: includeArchived);
      final merged = <ProjectItem>[];
      for (final project in fetched) {
        var hasDraft = project.hasDraft;
        if (draftLoader != null) {
          try {
            final drafts = await draftLoader(project.workspaceId);
            if (drafts.isNotEmpty) hasDraft = true;
          } catch (_) {
            // 草稿查询失败不影响该电脑的项目列表。
          }
        }
        merged.add(project.copyWith(hostId: host.hostId, hasDraft: hasDraft));
      }
      return _HostFetchResult(hostId: host.hostId, items: merged);
    } catch (error) {
      return _HostFetchResult(hostId: host.hostId, error: error);
    }
  }

  Future<List<ProjectItem>?> _loadLegacyFallback(bool includeArchived) async {
    try {
      final repo = ref.read(projectsRepositoryProvider);
      final fetched = await repo.listProjects(includeArchived: includeArchived);
      if (fetched.isEmpty) return null;
      DraftSummaryLoader? draftLoader;
      try {
        draftLoader = ref.read(draftSummaryProvider);
      } catch (_) {
        draftLoader = null;
      }
      final merged = <ProjectItem>[];
      for (final project in fetched) {
        var hasDraft = project.hasDraft;
        if (draftLoader != null) {
          try {
            final drafts = await draftLoader(project.workspaceId);
            if (drafts.isNotEmpty) hasDraft = true;
          } catch (_) {
            // 草稿查询失败不影响主列表。
          }
        }
        merged.add(project.copyWith(hasDraft: hasDraft));
      }
      return merged;
    } catch (_) {
      return null;
    }
  }

  /// 汇总各项目最近会话活跃时间（复合 key `hostId\u0001workspaceId`）。
  ///
  /// 来源：本地 `cached_sessions` 缓存（跨主机同步落库）+ 已加载到内存的会话
  /// 列表状态；读取失败时静默降级为项目自身 `updatedAtMs`。
  Future<Map<String, int>> _loadProjectActivityMs(
    List<ProjectItem> projects,
  ) async {
    final activity = <String, int>{};
    if (projects.isEmpty) return activity;
    final keys = <String>{
      for (final project in projects) projectActivityKey(project),
    };
    void record(String hostId, String workspaceId, int updatedAtMs) {
      if (updatedAtMs <= 0) return;
      final key = '$hostId\u0001$workspaceId';
      if (!keys.contains(key)) return;
      final existing = activity[key];
      if (existing == null || updatedAtMs > existing) {
        activity[key] = updatedAtMs;
      }
    }

    try {
      final services = ref.read(appServicesProvider);
      final rows = await services.db.select(services.db.cachedSessions).get();
      for (final row in rows) {
        final workspaceId = row.workspaceId?.trim() ?? '';
        if (workspaceId.isEmpty) continue;
        record(row.hostId, workspaceId, row.updatedAtMs);
      }
    } catch (_) {
      // 本地缓存不可用时仅使用已加载的会话状态。
    }
    for (final project in projects) {
      final hostId = project.hostId.trim();
      if (hostId.isNotEmpty) {
        try {
          final items = ref
              .read(
                sessionListForHostProvider((
                  hostId: hostId,
                  workspaceId: project.workspaceId,
                )),
              )
              .items;
          for (final item in items) {
            record(hostId, project.workspaceId, item.updatedAtMs);
          }
        } catch (_) {
          // 会话 provider 未装配时忽略。
        }
      } else {
        try {
          final items = ref
              .read(sessionListProvider(project.workspaceId))
              .items;
          for (final item in items) {
            record('', project.workspaceId, item.updatedAtMs);
          }
        } catch (_) {
          // 会话 provider 未装配时忽略。
        }
      }
    }
    return activity;
  }

  List<ProjectItem> _applyFilter(List<ProjectItem> source, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return sortProjectsByActivity(source, _activityByProject);
    }
    final haystacks = _haystacksFor(source);
    final filtered = <ProjectItem>[
      for (var i = 0; i < source.length; i++)
        if (haystacks[i].contains(query)) source[i],
    ];
    return sortProjectsByActivity(filtered, _activityByProject);
  }

  /// 按输入列表身份缓存小写搜索串，重复查询不重复拼接/小写化。
  List<String> _haystacksFor(List<ProjectItem> source) {
    final cached = _haystackCache;
    if (identical(source, _haystackSource) && cached.length == source.length) {
      return cached;
    }
    final haystacks = <String>[
      for (final project in source)
        '${project.name}\n${project.customName}\n${project.root}\n${project.additionalDirs.join('\n')}'
            .toLowerCase(),
    ];
    _haystackSource = source;
    _haystackCache = haystacks;
    return haystacks;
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

  int _matchIndex(List<ProjectItem> items, String workspaceId, String? hostId) {
    if (hostId == null) {
      return items.indexWhere((p) => p.workspaceId == workspaceId);
    }
    return items.indexWhere(
      (p) => p.hostId == hostId && p.workspaceId == workspaceId,
    );
  }

  ProjectsRepository _repoFor(String? hostId) {
    final id = hostId?.trim() ?? '';
    if (id.isEmpty) return ref.read(projectsRepositoryProvider);
    return ref.read(projectsRepositoryForHostProvider(id));
  }

  /// 乐观归档项目；失败回滚旧列表并记录错误。
  Future<bool> archiveProject(String workspaceId, {String? hostId}) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = _matchIndex(snapshot, workspaceId, hostId);
    if (index < 0) return false;
    final targetHostId = hostId ?? snapshot[index].hostId;
    final updated = List<ProjectItem>.of(snapshot);
    if (state.showArchived) {
      updated[index] = updated[index].copyWith(archived: true);
    } else {
      updated.removeAt(index);
    }
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
    try {
      await _repoFor(targetHostId).archiveProject(workspaceId);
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
  Future<bool> restoreProject(String workspaceId, {String? hostId}) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = _matchIndex(snapshot, workspaceId, hostId);
    if (index < 0) return false;
    final targetHostId = hostId ?? snapshot[index].hostId;
    final updated = List<ProjectItem>.of(snapshot);
    updated[index] = updated[index].copyWith(archived: false);
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
    try {
      await _repoFor(targetHostId).restoreProject(workspaceId);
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
  Future<bool> claimProject(String workspaceId, {String? hostId}) async {
    if (!_isMounted) return false;
    final snapshot = _allItems;
    final index = _matchIndex(snapshot, workspaceId, hostId);
    if (index < 0) return false;
    final targetHostId = hostId ?? snapshot[index].hostId;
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
      await _repoFor(targetHostId).claimProject(workspaceId);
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
    _localMutationEpoch++;
    final updated = List<ProjectItem>.of(_allItems);
    final savedHostId = saved.hostId;
    final index = savedHostId.isEmpty
        ? updated.indexWhere((p) => p.workspaceId == saved.workspaceId)
        : updated.indexWhere(
            (p) =>
                p.hostId == savedHostId && p.workspaceId == saved.workspaceId,
          );
    if (index >= 0) {
      updated[index] = saved;
    } else if (savedHostId.isEmpty || state.hostIds.isEmpty) {
      updated.insert(0, saved);
    } else {
      final savedRank = state.hostIds.indexOf(savedHostId);
      var insertAt = updated.length;
      if (savedRank >= 0) {
        for (var i = 0; i < updated.length; i++) {
          final rank = state.hostIds.indexOf(updated[i].hostId);
          if (rank > savedRank) {
            insertAt = i;
            break;
          }
        }
      } else {
        insertAt = 0;
      }
      updated.insert(insertAt, saved);
    }
    _allItems = updated;
    state = state.copyWith(items: _applyFilter(updated, state.query));
  }
}
