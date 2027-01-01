import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/di/route_observers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../core/db/daos.dart';
import '../../../l10n/l10n.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/app_notification.dart';
import '../../sessions/domain/session_ids.dart';
import '../../sessions/presentation/kimi_lucide_icons.dart';
import '../../sessions/presentation/session_row.dart';
import '../../hosts/domain/host_auth_connection_status.dart';
import '../../hosts/hosts_feature.dart';
import '../../hosts/state/host_auth_summary_provider.dart';
import '../application/projects_providers.dart';
import '../data/expanded_projects_store.dart';
import '../data/projects_data_source.dart';
import '../data/projects_repository.dart';
import '../domain/project_models.dart';
import 'animated_reorder_item.dart';
import 'project_editor_page.dart';
import 'project_members_page.dart';
import 'widgets/project_inline_sessions.dart';
import 'widgets/projects_feedback.dart';

export 'widgets/project_inline_sessions.dart' show kProjectInlinePreviewLimit;

/// 加载错误态主按钮样式（品牌色圆角胶囊）。
ButtonStyle _primaryActionButtonStyle(KimiTokens tokens) {
  return FilledButton.styleFrom(
    backgroundColor: tokens.brand,
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.all(Radius.circular(23)),
    ),
  );
}

/// 项目列表页：Muse 风格可折叠项目卡片、内联会话列表与菜单操作。
class ProjectsListPage extends ConsumerStatefulWidget {
  const ProjectsListPage({
    super.key,
    required this.onOpenProject,
    this.isAdmin = false,
    this.onOpenProjectEditor,
    this.onOpenMembers,
    this.onOpenSession,
    this.onCreateDraftSession,
    this.onOpenArchived,
    this.onGoLogin,
    this.onReconnectRequested,
    this.onOpenProjectPermissionRules,
    this.onGoLoginForHost,
    this.onReconnectHostRequested,
    this.onCreateDraftSessionForHost,
    this.onCreateProjectForHost,
    this.expandedStore,
  });

  /// 打开项目全部会话（项目更多菜单「查看全部会话」触发）。
  final ValueChanged<ProjectItem> onOpenProject;

  /// 系统 admin 展示「认领项目」入口（普通成员不显示）。
  final bool isAdmin;

  /// 可选：由路由层接管新建/编辑项目页；为空时页面内 push [ProjectEditorPage]。
  final void Function(ProjectItem? project)? onOpenProjectEditor;

  /// 可选：由路由层接管成员/加入申请页；为空时页面内 push [ProjectMembersPage]。
  final void Function(ProjectItem project, ProjectMembersTab initialTab)?
  onOpenMembers;

  /// 可选：点击内联会话行回调；为空时回退到 [onOpenProject]。
  final void Function(String sessionId, ProjectItem project, String? title)?
  onOpenSession;

  /// 可选：项目卡片右上角「新建会话」按钮回调；为空时回退到 [onOpenProject]。
  final void Function(String draftUlid, String workspaceId)?
  onCreateDraftSession;

  /// 兼容兜底回调（已归档入口已迁移到设置页，本页不显示该按钮）。
  final VoidCallback? onOpenArchived;

  /// 未认证时跳转当前电脑登录页；为空时回退为刷新列表。
  final VoidCallback? onGoLogin;

  /// 「重新检查」先触发重连，再刷新列表。
  final Future<void> Function()? onReconnectRequested;

  /// 打开项目级权限规则说明；为空时菜单不显示该项。
  final void Function(ProjectItem project)? onOpenProjectPermissionRules;

  /// 多电脑模式下为指定电脑打开登录页（hostId + 首选地址）。
  final void Function(String hostId, String baseUrl)? onGoLoginForHost;

  /// 多电脑模式下重连指定电脑后再刷新列表。
  final Future<void> Function(String hostId)? onReconnectHostRequested;

  /// 多电脑模式下为指定电脑打开新建草稿会话（draftUlid, workspaceId, hostId）。
  final void Function(String draftUlid, String workspaceId, String hostId)?
  onCreateDraftSessionForHost;

  /// 多电脑模式下接管为指定电脑新建项目的路由跳转。
  final ValueChanged<String>? onCreateProjectForHost;

  /// 可选：项目卡片展开状态持久化实现；为空时自动解析设置表存储（不可用则内存兜底）。
  final ProjectExpandedStore? expandedStore;

  @override
  ConsumerState<ProjectsListPage> createState() => _ProjectsListPageState();
}

class _ProjectsListPageState extends ConsumerState<ProjectsListPage>
    with WidgetsBindingObserver, RouteAware {
  static const Duration _pollInterval = Duration(seconds: 15);
  static const Duration _eventDebounce = Duration(milliseconds: 900);

  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expanded = <String>{};
  late final ProjectExpandedStore _expandedStore;
  Timer? _expandedPersistTimer;
  final List<StreamSubscription<dynamic>> _rtSubs =
      <StreamSubscription<dynamic>>[];
  String _rtSubKey = '';
  ModalRoute<dynamic>? _subscribedRoute;
  Timer? _periodicTimer;
  Timer? _eventDebounceTimer;
  bool _appForeground = true;
  bool _routeCurrent = true;
  bool _wasVisibleInBuild = true;
  int _tickCount = 0;
  int _inlineRefreshTick = 0;
  final Map<String, String> _lastAuthSigByHost = <String, String>{};

  @override
  void initState() {
    super.initState();
    _expandedStore = _resolveExpandedStore();
    WidgetsBinding.instance.addObserver(this);
    _periodicTimer = Timer.periodic(_pollInterval, (_) => _onPeriodicTick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_restoreExpanded());
      ref.read(projectsListProvider.notifier).ensureLoaded();
      _reconcileRealtimeStreams();
    });
  }

  ProjectExpandedStore _resolveExpandedStore() {
    final injected = widget.expandedStore;
    if (injected != null) return injected;
    try {
      final services = ref.read(appServicesProvider);
      var hostId = 'device';
      try {
        final hosts = ref.read(hostsNotifierProvider).hosts;
        if (hosts.isNotEmpty) hostId = hosts.first.hostId;
      } catch (_) {
        hostId = 'device';
      }
      final ownerUserKey = services.ownerUserKeyFor(hostId);
      return SettingsProjectExpandedStore(
        SettingsRepository(services.db),
        ownerUserKey,
      );
    } catch (_) {
      return InMemoryProjectExpandedStore();
    }
  }

  Future<void> _restoreExpanded() async {
    Set<String> saved;
    try {
      saved = await _expandedStore.readExpanded();
    } catch (_) {
      return;
    }
    if (!mounted || saved.isEmpty) return;
    setState(() {
      _expanded.addAll(saved);
    });
  }

  void _persistExpanded() {
    _expandedPersistTimer?.cancel();
    _expandedPersistTimer = Timer(const Duration(milliseconds: 200), () {
      _expandedPersistTimer = null;
      _flushExpanded();
    });
  }

  void _flushExpanded() {
    final snapshot = Set<String>.unmodifiable(_expanded);
    unawaited(_writeExpandedSafely(snapshot));
  }

  Future<void> _writeExpandedSafely(Set<String> snapshot) async {
    try {
      await _expandedStore.writeExpanded(snapshot);
    } catch (_) {
      // 持久化失败不影响页面交互。
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _routeCurrent = route?.isCurrent ?? true;
    if (route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      if (route != null) appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    if (!mounted) return;
    unawaited(_refreshEverything(background: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appForeground = true;
      if (mounted) unawaited(_refreshEverything(background: true));
    } else if (state != AppLifecycleState.resumed) {
      _appForeground = false;
      _eventDebounceTimer?.cancel();
    }
  }

  bool get _isPageVisible => mounted && _appForeground && _routeCurrent;

  void _onPeriodicTick() {
    if (!_isPageVisible) return;
    _reconcileRealtimeStreams();
    _tickCount++;
    unawaited(
      _refreshEverything(background: true, includeSummaries: _tickCount.isEven),
    );
  }

  void _scheduleRealtimeRefresh() {
    if (!mounted) return;
    if (!_isPageVisible) return;
    _eventDebounceTimer?.cancel();
    _eventDebounceTimer = Timer(_eventDebounce, () {
      if (!_isPageVisible) return;
      unawaited(_refreshEverything(background: true, includeSummaries: false));
    });
  }

  Future<void> _refreshEverything({
    required bool background,
    bool includeSummaries = true,
  }) async {
    if (!mounted) return;
    try {
      await ref
          .read(projectsListProvider.notifier)
          .refresh(background: background);
    } catch (_) {}
    if (!mounted) return;
    if (_expanded.isNotEmpty) {
      setState(() {
        _inlineRefreshTick++;
      });
    } else {
      _inlineRefreshTick++;
    }
    if (includeSummaries) {
      _invalidateHostSummaries();
    }
  }

  void _invalidateHostSummaries() {
    if (!mounted) return;
    try {
      final hosts = ref.read(hostsNotifierProvider).hosts;
      for (final host in hosts) {
        if (host.mode == HostMode.gateway) {
          ref.invalidate(hostAuthSummaryProvider(host.hostId));
        }
      }
    } catch (_) {}
  }

  void _reconcileRealtimeStreams() {
    if (!mounted) return;
    try {
      final services = ref.read(appServicesProvider);
      final hosts = ref.read(hostsNotifierProvider).hosts;
      final runtimes = <dynamic>[];
      for (final host in hosts) {
        if (!host.enabled || host.mode != HostMode.gateway) continue;
        final rt = services.runtimeManager.runtimeFor(host.hostId);
        if (rt != null && rt.syncEngine != null) runtimes.add(rt);
      }
      final key = runtimes
          .map((rt) => identityHashCode(rt).toString())
          .join(',');
      if (key == _rtSubKey) return;
      _rtSubKey = key;
      for (final sub in _rtSubs) {
        unawaited(sub.cancel());
      }
      _rtSubs.clear();
      for (final rt in runtimes) {
        final syncEngine = rt.syncEngine;
        if (syncEngine != null) {
          _rtSubs.add(
            syncEngine.summaryUpdates.listen(
              (_) => _scheduleRealtimeRefresh(),
              onError: (_) {},
            ),
          );
        }
        final stream = rt.onConnected;
        _rtSubs.add(
          stream.listen((_) => _scheduleRealtimeRefresh(), onError: (_) {}),
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    _eventDebounceTimer?.cancel();
    _expandedPersistTimer?.cancel();
    _expandedPersistTimer = null;
    _flushExpanded();
    for (final sub in _rtSubs) {
      unawaited(sub.cancel());
    }
    _rtSubs.clear();
    if (_subscribedRoute != null) {
      appRouteObserver.unsubscribe(this);
      _subscribedRoute = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  String _expandKey(ProjectItem project) =>
      '${project.hostId}\u0001${project.workspaceId}';

  bool _isExpanded(ProjectItem project) =>
      _expanded.contains(_expandKey(project));

  void _toggleExpanded(ProjectItem project) {
    final key = _expandKey(project);
    setState(() {
      if (!_expanded.remove(key)) _expanded.add(key);
    });
    _persistExpanded();
  }

  void _startDraftForProject(ProjectItem project) {
    final draftUlid = generateDraftUlid();
    final hostId = project.hostId.trim();
    if (hostId.isNotEmpty) {
      final onCreateForHost = widget.onCreateDraftSessionForHost;
      if (onCreateForHost != null) {
        onCreateForHost(draftUlid, project.workspaceId, hostId);
        return;
      }
    }
    final onCreate = widget.onCreateDraftSession;
    if (onCreate == null) {
      widget.onOpenProject(project);
      return;
    }
    onCreate(draftUlid, project.workspaceId);
  }

  Future<void> _openEditor(ProjectItem? project, {String? hostId}) async {
    final effectiveHostId = (hostId ?? project?.hostId ?? '').trim();
    if (project != null && widget.onOpenProjectEditor != null) {
      widget.onOpenProjectEditor!(project);
      return;
    }
    if (project == null) {
      if (effectiveHostId.isNotEmpty && widget.onCreateProjectForHost != null) {
        widget.onCreateProjectForHost!(effectiveHostId);
        return;
      }
      if (effectiveHostId.isEmpty && widget.onOpenProjectEditor != null) {
        widget.onOpenProjectEditor!(null);
        return;
      }
    }
    final result = await Navigator.of(context).push<ProjectItem>(
      MaterialPageRoute<ProjectItem>(
        builder: (_) => ProjectEditorPage(
          project: project,
          hostId: effectiveHostId.isEmpty ? null : effectiveHostId,
        ),
      ),
    );
    if (!mounted || result == null) return;
    ref.read(projectsListProvider.notifier).upsertProject(result);
  }

  Future<void> _openCreateFlow() async {
    final state = ref.read(projectsListProvider);
    final hostIds = state.hostIds;
    if (hostIds.isEmpty) {
      await _openEditor(null);
      return;
    }
    if (hostIds.length == 1) {
      await _openEditor(null, hostId: hostIds.single);
      return;
    }
    final selected = await _showHostPickerSheet(hostIds, state);
    if (!mounted || selected == null) return;
    await _openEditor(null, hostId: selected);
  }

  Future<String?> _showHostPickerSheet(
    List<String> hostIds,
    ProjectsListState state,
  ) {
    final l10n = L10n.of(context);
    return showGentleSheet<String>(
      context,
      titleRow: Text(l10n.projComposeHostPickerTitle),
      child: Builder(
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final hostId in hostIds)
                _HostPickerRow(
                  key: ValueKey('project-host-picker-$hostId'),
                  hostId: hostId,
                  name: state.hostNameOf(hostId),
                  onTap: () => Navigator.of(sheetContext).pop(hostId),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openMembers(ProjectItem project, ProjectMembersTab tab) async {
    if (widget.onOpenMembers != null) {
      widget.onOpenMembers!(project, tab);
      return;
    }
    final hostId = project.hostId.trim();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProjectMembersPage(
          project: project,
          initialTab: tab,
          hostId: hostId.isEmpty ? null : hostId,
        ),
      ),
    );
    if (!mounted) return;
    await ref.read(projectsListProvider.notifier).refresh();
  }

  Future<void> _archiveProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .archiveProject(
          project.workspaceId,
          hostId: project.hostId.trim().isEmpty ? null : project.hostId,
        );
    if (!mounted) return;
    if (ok) {
      showProjectsSnack(context, L10n.of(context).projSnackArchived);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        showProjectsSnack(
          context,
          L10n.of(context).projSnackArchiveFailed(error),
        );
      }
    }
  }

  Future<void> _restoreProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .restoreProject(
          project.workspaceId,
          hostId: project.hostId.trim().isEmpty ? null : project.hostId,
        );
    if (!mounted) return;
    if (ok) {
      showProjectsSnack(context, L10n.of(context).projSnackRestored);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        showProjectsSnack(
          context,
          L10n.of(context).projSnackRestoreFailed(error),
        );
      }
    }
  }

  Future<void> _claimProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .claimProject(
          project.workspaceId,
          hostId: project.hostId.trim().isEmpty ? null : project.hostId,
        );
    if (!mounted) return;
    if (ok) {
      showProjectsSnack(context, L10n.of(context).projSnackClaimed);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        showProjectsSnack(
          context,
          L10n.of(context).projSnackClaimFailed(error),
        );
      }
    }
  }

  Future<void> _requestJoin(ProjectItem project) async {
    try {
      final hostId = project.hostId.trim();
      final ProjectsRepository repo = hostId.isEmpty
          ? ref.read(projectsRepositoryProvider)
          : ref.read(projectsRepositoryForHostProvider(hostId));
      await repo.createJoinRequest(
        project.workspaceId,
        requestedRole: 'viewer',
      );
      if (!mounted) return;
      showProjectsSnack(context, L10n.of(context).projSnackJoinRequested);
    } catch (error) {
      if (!mounted) return;
      showProjectsSnack(
        context,
        L10n.of(context).projSnackJoinFailed(projectsErrorText(error)),
      );
    }
  }

  Future<void> _showProjectMenu(ProjectItem project) async {
    final actions = <_ProjectMenuAction>[
      _ProjectMenuAction.viewSessions,
      if (project.canEditMetadata) _ProjectMenuAction.edit,
      if (project.myRole != 'none' || project.canViewMembers)
        _ProjectMenuAction.members,
      if (project.isOwnerOrAdmin) _ProjectMenuAction.joinRequests,
      if (project.isOwnerOrAdmin)
        project.archived
            ? _ProjectMenuAction.restore
            : _ProjectMenuAction.archive,
      if (widget.isAdmin && !project.claimed) _ProjectMenuAction.claim,
      if (project.myRole == 'none' && project.claimed && !widget.isAdmin)
        _ProjectMenuAction.requestJoin,
      if (widget.onOpenProjectPermissionRules != null)
        _ProjectMenuAction.permissionRules,
    ];
    final action = await showGentleSheet<_ProjectMenuAction>(
      context,
      titleRow: Text(
        project.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      child: Builder(
        builder: (sheetContext) {
          final l10n = L10n.of(sheetContext);
          final tokens = KimiTokens.of(sheetContext);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (project.root.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(
                    project.root,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
              for (final item in actions)
                KeyedSubtree(
                  key: item == _ProjectMenuAction.viewSessions
                      ? ValueKey(
                          'project-view-all-sessions-${project.workspaceId}',
                        )
                      : null,
                  child: MuseMenuRow(
                    key: ValueKey('project-action-${item.name}'),
                    icon: _menuIcon(item),
                    title: _menuLabel(item, project, l10n),
                    showChevron: false,
                    onTap: () => Navigator.of(sheetContext).pop(item),
                  ),
                ),
            ],
          );
        },
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _ProjectMenuAction.viewSessions:
        widget.onOpenProject(project);
      case _ProjectMenuAction.edit:
        await _openEditor(project, hostId: project.hostId);
      case _ProjectMenuAction.members:
        await _openMembers(project, ProjectMembersTab.members);
      case _ProjectMenuAction.joinRequests:
        await _openMembers(project, ProjectMembersTab.joinRequests);
      case _ProjectMenuAction.archive:
        await _archiveProject(project);
      case _ProjectMenuAction.restore:
        await _restoreProject(project);
      case _ProjectMenuAction.claim:
        await _claimProject(project);
      case _ProjectMenuAction.requestJoin:
        await _requestJoin(project);
      case _ProjectMenuAction.permissionRules:
        widget.onOpenProjectPermissionRules?.call(project);
    }
  }

  IconData _menuIcon(_ProjectMenuAction action) {
    switch (action) {
      case _ProjectMenuAction.viewSessions:
        return KimiLucideIcons.messageCircle;
      case _ProjectMenuAction.edit:
        return KimiLucideIcons.pencil;
      case _ProjectMenuAction.members:
        return KimiLucideIcons.users;
      case _ProjectMenuAction.joinRequests:
        return KimiLucideIcons.userPlus;
      case _ProjectMenuAction.archive:
        return KimiLucideIcons.archive;
      case _ProjectMenuAction.restore:
        return KimiLucideIcons.archiveRestore;
      case _ProjectMenuAction.claim:
        return KimiLucideIcons.shield;
      case _ProjectMenuAction.requestJoin:
        return KimiLucideIcons.userPlus;
      case _ProjectMenuAction.permissionRules:
        return Icons.shield_outlined;
    }
  }

  String _menuLabel(
    _ProjectMenuAction action,
    ProjectItem project,
    AppLocalizations l10n,
  ) {
    switch (action) {
      case _ProjectMenuAction.viewSessions:
        return l10n.projMenuViewSessions;
      case _ProjectMenuAction.edit:
        return l10n.projMenuEdit;
      case _ProjectMenuAction.members:
        return project.isOwnerOrAdmin
            ? l10n.projMenuMembers
            : l10n.projMenuViewMembers;
      case _ProjectMenuAction.joinRequests:
        return l10n.projMenuJoinRequests;
      case _ProjectMenuAction.archive:
        return l10n.sessionOptionsArchive;
      case _ProjectMenuAction.restore:
        return l10n.projMenuRestore;
      case _ProjectMenuAction.claim:
        return l10n.projMenuClaim;
      case _ProjectMenuAction.requestJoin:
        return l10n.projMenuRequestJoin;
      case _ProjectMenuAction.permissionRules:
        return l10n.permissionRulesTitle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (routeCurrent != _routeCurrent) {
      _routeCurrent = routeCurrent;
    }
    final visibleNow = _routeCurrent;
    if (!_wasVisibleInBuild && visibleNow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshEverything(background: true));
      });
    }
    _wasVisibleInBuild = visibleNow;
    ref.listen(notificationsControllerProvider.select((s) => s.unreadCount), (
      previous,
      next,
    ) {
      if (previous != next) _scheduleRealtimeRefresh();
    });
    ref.listen(
      hostsNotifierProvider.select(
        (s) => s.hosts
            .map((h) => '${h.hostId}|${h.preferredBaseUrl}|${h.enabled}')
            .join(','),
      ),
      (previous, next) {
        if (previous == next) return;
        _reconcileRealtimeStreams();
      },
    );
    try {
      final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
      for (final host in hosts) {
        if (!host.enabled || host.mode != HostMode.gateway) continue;
        final hid = host.hostId;
        ref.listen(hostAuthSummaryProvider(hid), (previous, next) {
          final summary = next.value;
          if (summary == null) return;
          final sig = '${summary.connectionState.name}|${summary.userId ?? ''}';
          final prevSig = _lastAuthSigByHost[hid];
          _lastAuthSigByHost[hid] = sig;
          if (prevSig != null && prevSig != sig) {
            unawaited(
              _refreshEverything(background: true, includeSummaries: false),
            );
          }
        });
      }
    } catch (_) {}
    final state = ref.watch(projectsListProvider);
    final notificationItems = ref.watch(
      notificationsControllerProvider.select((s) => s.items),
    );
    final notifier = ref.read(projectsListProvider.notifier);
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final renderContext = _ProjectsListRenderContext(
      tokens: tokens,
      l10n: l10n,
      unread: _UnreadNotificationIndex.from(notificationItems),
      animateReorder: state.hasLoadedOnce && visibleNow,
      projectOrderToken: state.items
          .map((p) => '${p.hostId}\u0001${p.workspaceId}')
          .join('|'),
    );
    return MuseScaffold(
      showBackWhenCanPop: false,
      headerActions: [
        MusePlainIconButton(
          key: const Key('create-project-button'),
          icon: KimiLucideIcons.plus,
          tooltip: l10n.projNewProject,
          onPressed: _openCreateFlow,
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kMusePagePaddingH,
              0,
              kMusePagePaddingH,
              kMuseGroupGap,
            ),
            child: TextField(
              key: const Key('projects-search-field'),
              controller: _searchController,
              onChanged: notifier.setSearchQuery,
              decoration: InputDecoration(
                filled: true,
                fillColor: tokens.bgElevated,
                hintText: l10n.projSearchHint,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                prefixIcon: Icon(
                  KimiLucideIcons.search,
                  size: 20,
                  color: tokens.textSecondary,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 44,
                ),
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(28)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (state.isRefreshing)
            LinearProgressIndicator(
              key: const Key('projects-refresh-indicator'),
              minHeight: 2,
              backgroundColor: tokens.bgCanvas,
            ),
          if (state.errorMessage != null && state.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kMusePagePaddingH,
                0,
                kMusePagePaddingH,
                kMuseGroupGap,
              ),
              child: Container(
                key: const Key('projects-stale-banner'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.projRefreshFailed(state.errorMessage ?? ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          color: tokens.warning,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('projects-stale-retry-button'),
                      onPressed: notifier.refresh,
                      child: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: _buildBody(state, notifier, renderContext)),
        ],
      ),
    );
  }

  /// 跳转登录：未指定 [hostId] 时优先取当前需要登录的电脑。
  Future<void> _handleLogin({String? hostId}) async {
    final state = ref.read(projectsListProvider);
    var targetHostId = hostId;
    if (targetHostId == null && state.hostIds.isNotEmpty) {
      targetHostId = state.hostIds.firstWhere(
        (id) => state.hostAuthRequired(id),
        orElse: () => state.hostIds.first,
      );
    }
    if (targetHostId != null) {
      final perHost = widget.onGoLoginForHost;
      if (perHost != null) {
        perHost(targetHostId, state.hostBaseUrls[targetHostId] ?? '');
        return;
      }
    }
    final callback = widget.onGoLogin;
    if (callback != null) {
      callback();
      return;
    }
    await ref.read(projectsListProvider.notifier).refresh();
  }

  /// 重新检查：先触发（指定电脑的）重连，再刷新项目列表。
  Future<void> _handleRetry({String? hostId}) async {
    if (hostId != null) {
      final reconnectHost = widget.onReconnectHostRequested;
      if (reconnectHost != null) {
        try {
          await reconnectHost(hostId);
        } catch (_) {
          // 重连失败时仍继续刷新该电脑列表。
        }
      }
    } else {
      final reconnect = widget.onReconnectRequested;
      if (reconnect != null) {
        try {
          await reconnect();
        } catch (_) {
          // 重连失败时仍继续刷新列表，由列表错误态给出反馈。
        }
      }
    }
    if (!mounted) return;
    await ref.read(projectsListProvider.notifier).refresh();
  }

  Widget _buildLoadError(
    ProjectsListState state,
    ProjectsListNotifier notifier,
  ) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final Widget icon;
    final String title;
    final String body;
    final Widget actions;
    if (state.isAuthRequiredError) {
      icon = Icon(Icons.lock_outline, size: 26, color: tokens.textSecondary);
      title = l10n.projAuthRequiredTitle;
      body = l10n.projAuthRequiredBody;
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            key: const ValueKey('projects-go-login-button'),
            onPressed: _handleLogin,
            style: _primaryActionButtonStyle(tokens),
            child: Text(l10n.projGoLogin),
          ),
          const SizedBox(height: 6),
          TextButton(
            key: const Key('projects-retry-button'),
            onPressed: _handleRetry,
            child: Text(l10n.projRecheck),
          ),
        ],
      );
    } else if (state.isForbiddenError) {
      icon = Icon(Icons.lock_outline, size: 26, color: tokens.textSecondary);
      title = l10n.projForbiddenMessage;
      body = '';
      actions = FilledButton(
        key: const Key('projects-retry-button'),
        onPressed: notifier.refresh,
        style: _primaryActionButtonStyle(tokens),
        child: Text(l10n.projReload),
      );
    } else {
      icon = Icon(
        Icons.error_outline_rounded,
        size: 26,
        color: tokens.textSecondary,
      );
      title = l10n.projLoadFailedRetry;
      body = '';
      actions = FilledButton(
        key: const Key('projects-retry-button'),
        onPressed: notifier.refresh,
        style: _primaryActionButtonStyle(tokens),
        child: Text(l10n.projReload),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kMusePagePaddingH,
        48,
        kMusePagePaddingH,
        24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MuseGroupCard(
            key: const Key('projects-load-error-card'),
            padding: const EdgeInsets.all(kMuseCardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: tokens.bgSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: icon),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  key: const Key('projects-load-error-title'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                    height: 1.35,
                  ),
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    body,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                actions,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pullRefreshable(Widget child) {
    return RefreshIndicator(
      onRefresh: () => ref.read(projectsListProvider.notifier).refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    ProjectsListState state,
    ProjectsListNotifier notifier,
    _ProjectsListRenderContext renderContext,
  ) {
    if (!state.hasLoadedOnce || (state.isLoading && state.items.isEmpty)) {
      return const _ProjectsSkeleton();
    }
    if (state.errorMessage != null && state.items.isEmpty) {
      return _pullRefreshable(_buildLoadError(state, notifier));
    }
    if (state.isMultiHost) {
      if (state.items.isEmpty && state.query.trim().isNotEmpty) {
        return _buildEmpty(state);
      }
      return _buildGroupedBody(state, notifier, renderContext);
    }
    if (state.items.isEmpty) {
      return _buildEmpty(state);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          final effectiveWidth = math.min(
            constraints.maxWidth - kMusePagePaddingH * 2,
            920.0,
          );
          final cardWidth = math.max(
            200.0,
            (effectiveWidth - kMuseGroupGap) / 2,
          );
          return RefreshIndicator(
            onRefresh: notifier.refresh,
            child: SingleChildScrollView(
              key: const Key('projects-grid'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                kMusePagePaddingH,
                8,
                kMusePagePaddingH,
                96,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Wrap(
                    spacing: kMuseGroupGap,
                    runSpacing: kMuseGroupGap,
                    crossAxisAlignment: WrapCrossAlignment.start,
                    children: [
                      for (final project in state.items)
                        SizedBox(
                          width: cardWidth,
                          child: _buildProjectCard(project, renderContext),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView(
            key: const Key('projects-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              kMusePagePaddingH,
              8,
              kMusePagePaddingH,
              96,
            ),
            children: [
              for (var i = 0; i < state.items.length; i++) ...[
                if (i > 0) const SizedBox(height: kMuseGroupGap),
                _buildProjectCard(state.items[i], renderContext),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildGroupedBody(
    ProjectsListState state,
    ProjectsListNotifier notifier,
    _ProjectsListRenderContext renderContext,
  ) {
    final itemsByHost = <String, List<ProjectItem>>{};
    for (final project in state.items) {
      itemsByHost
          .putIfAbsent(project.hostId, () => <ProjectItem>[])
          .add(project);
    }
    final queryEmpty = state.query.trim().isEmpty;
    final hostIds = [
      for (final hostId in state.hostIds)
        if (itemsByHost.containsKey(hostId) ||
            state.hostHasError(hostId) ||
            queryEmpty)
          hostId,
    ];
    if (hostIds.isEmpty) {
      return _buildEmpty(state);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        final effectiveWidth = math.min(
          constraints.maxWidth - kMusePagePaddingH * 2,
          920.0,
        );
        final cardWidth = math.max(200.0, (effectiveWidth - kMuseGroupGap) / 2);
        return RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView(
            key: Key(wide ? 'projects-grid' : 'projects-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              kMusePagePaddingH,
              8,
              kMusePagePaddingH,
              96,
            ),
            children: [
              for (var i = 0; i < hostIds.length; i++) ...[
                if (i > 0) const SizedBox(height: kMuseGroupGap * 1.5),
                _buildHostGroup(
                  state,
                  hostIds[i],
                  hostItems: itemsByHost[hostIds[i]] ?? const <ProjectItem>[],
                  wide: wide,
                  cardWidth: cardWidth,
                  renderContext: renderContext,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHostGroup(
    ProjectsListState state,
    String hostId, {
    required List<ProjectItem> hostItems,
    required bool wide,
    required double cardWidth,
    required _ProjectsListRenderContext renderContext,
  }) {
    final tokens = renderContext.tokens;
    final l10n = renderContext.l10n;
    final hasError = state.hostHasError(hostId);
    final authRequired = state.hostAuthRequired(hostId);
    final forbidden = state.hostForbidden(hostId);
    final hostName = state.hostNameOf(hostId);
    final groupHasUnread = renderContext.unread.hasHost(hostId);
    return Column(
      key: ValueKey('project-group-$hostId'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              Icon(
                Icons.computer_outlined,
                size: 16,
                color: tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              if (groupHasUnread) ...[
                _UnreadBlueDot(key: ValueKey('host-group-unread-dot-$hostId')),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  hostName,
                  key: ValueKey('project-group-name-$hostId'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              if (hasError && authRequired) ...[
                Text(
                  l10n.projGroupNeedsLogin,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
                TextButton(
                  key: ValueKey('project-group-login-$hostId'),
                  onPressed: () => _handleLogin(hostId: hostId),
                  child: Text(l10n.projGoLogin),
                ),
              ] else if (hasError) ...[
                Text(
                  forbidden
                      ? l10n.projGroupForbidden
                      : l10n.projGroupLoadFailed,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
                TextButton(
                  key: ValueKey('project-group-retry-$hostId'),
                  onPressed: () => _handleRetry(hostId: hostId),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ],
          ),
        ),
        if (hostItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              hasError ? '' : l10n.projEmpty,
              key: ValueKey('project-group-empty-$hostId'),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textTertiary,
              ),
            ),
          )
        else if (wide)
          Wrap(
            spacing: kMuseGroupGap,
            runSpacing: kMuseGroupGap,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              for (final project in hostItems)
                SizedBox(
                  width: cardWidth,
                  child: _buildProjectCard(project, renderContext),
                ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < hostItems.length; i++) ...[
                if (i > 0) const SizedBox(height: kMuseGroupGap),
                _buildProjectCard(hostItems[i], renderContext),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildEmpty(ProjectsListState state) =>
      _pullRefreshable(_buildEmptyBody(state));

  Widget _buildEmptyBody(ProjectsListState state) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    if (state.query.trim().isNotEmpty) {
      return Center(
        child: Text(
          l10n.projNoMatch,
          key: const Key('projects-no-match'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tokens.bgElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(
                KimiLucideIcons.folder,
                size: 30,
                color: tokens.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.projEmpty,
              key: const Key('projects-empty'),
              style: TextStyle(
                fontSize: tokens.fontLg,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('empty-create-project-button'),
              onPressed: _openCreateFlow,
              icon: const Icon(KimiLucideIcons.plus, size: 16),
              label: Text(l10n.projNewProject),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectCard(
    ProjectItem project,
    _ProjectsListRenderContext renderContext,
  ) {
    final tokens = renderContext.tokens;
    final l10n = renderContext.l10n;
    final wsId = project.workspaceId;
    final expanded = _isExpanded(project);
    final hasUnread = renderContext.unread.hasProject(
      project.hostId,
      workspaceId: wsId,
    );
    return KeyedSubtree(
      key: ValueKey('reorder-proj-${project.hostId}-$wsId'),
      child: AnimatedReorderItem(
        animateMovement: renderContext.animateReorder,
        orderToken: renderContext.projectOrderToken,
        child: MuseGroupCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                key: ValueKey('project-card-$wsId'),
                onTap: () => _toggleExpanded(project),
                onLongPress: () => _showProjectMenu(project),
                child: Padding(
                  padding: const EdgeInsets.only(left: 20, right: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  project.displayName,
                                  key: ValueKey('project-name-$wsId'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ),
                              if (hasUnread) ...[
                                const SizedBox(width: 6),
                                _UnreadBlueDot(
                                  key: ValueKey(
                                    'project-unread-dot-${project.hostId}-$wsId',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (project.busySessionCount > 0)
                        _ActivityBadge(
                          key: ValueKey('project-running-$wsId'),
                          icon: KimiLucideIcons.activitySquare,
                          color: tokens.brand,
                          count: project.busySessionCount,
                        ),
                      if (project.pendingInteractionCount > 0)
                        _ActivityBadge(
                          key: ValueKey('project-approval-$wsId'),
                          icon: KimiLucideIcons.shieldAlert,
                          color: tokens.warning,
                          count: project.pendingInteractionCount,
                        ),
                      if (project.hasDraft)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Tooltip(
                            message: l10n.projHasDraft,
                            child: Icon(
                              KimiLucideIcons.edit3,
                              key: ValueKey('project-draft-$wsId'),
                              size: 16,
                              color: kSessionDraftOrange,
                            ),
                          ),
                        ),
                      IconButton(
                        key: ValueKey('project-collapse-$wsId'),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 22,
                        ),
                        onPressed: () => _toggleExpanded(project),
                      ),
                      IconButton(
                        key: ValueKey('project-new-session-$wsId'),
                        tooltip: l10n.sessNewSession,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(40, 40),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: tokens.textSecondary,
                        ),
                        icon: const Icon(KimiLucideIcons.plus, size: 20),
                        onPressed: () => _startDraftForProject(project),
                      ),
                      IconButton(
                        key: ValueKey('project-menu-$wsId'),
                        tooltip: l10n.projMenuTooltip,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(
                          KimiLucideIcons.moreHorizontal,
                          size: 20,
                        ),
                        onPressed: () => _showProjectMenu(project),
                      ),
                    ],
                  ),
                ),
              ),
              FluidExpand(
                expanded: expanded,
                child: expanded
                    ? Column(
                        key: ValueKey('project-sessions-panel-$wsId'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ProjectInlineSessions(
                            refreshTick: _inlineRefreshTick,
                            workspaceId: wsId,
                            project: project,
                            onOpenSession: widget.onOpenSession,
                            onOpenProject: widget.onOpenProject,
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 单次 build 内复用的项目卡片渲染上下文（避免逐卡 O(n) 扫描与重复拼串）。
class _ProjectsListRenderContext {
  const _ProjectsListRenderContext({
    required this.tokens,
    required this.l10n,
    required this.unread,
    required this.animateReorder,
    required this.projectOrderToken,
  });

  final KimiTokens tokens;
  final AppLocalizations l10n;
  final _UnreadNotificationIndex unread;
  final bool animateReorder;
  final String projectOrderToken;
}

/// 未读通知索引：与 hasUnreadNotificationForHost / hasUnreadNotificationForProject
/// 保持相同的 trim 与空值判定语义。
class _UnreadNotificationIndex {
  const _UnreadNotificationIndex._(this._hostIds, this._projectKeys);

  factory _UnreadNotificationIndex.from(List<AppNotificationItem> items) {
    final hostIds = <String>{};
    final projectKeys = <String>{};
    for (final item in items) {
      if (!item.isUnread) continue;
      final hostId = item.hostId.trim();
      if (hostId.isEmpty) continue;
      hostIds.add(hostId);
      final workspaceId = item.workspaceId.trim();
      if (workspaceId.isEmpty) continue;
      projectKeys.add(_projectKey(hostId, workspaceId));
    }
    return _UnreadNotificationIndex._(hostIds, projectKeys);
  }

  final Set<String> _hostIds;
  final Set<String> _projectKeys;

  static String _projectKey(String hostId, String workspaceId) =>
      '$hostId\u0001$workspaceId';

  bool hasHost(String hostId) {
    final target = hostId.trim();
    return target.isNotEmpty && _hostIds.contains(target);
  }

  bool hasProject(String hostId, {required String workspaceId}) {
    final targetHost = hostId.trim();
    final targetWorkspace = workspaceId.trim();
    if (targetHost.isEmpty || targetWorkspace.isEmpty) return false;
    return _projectKeys.contains(_projectKey(targetHost, targetWorkspace));
  }
}

/// 卡片标题行右侧的轻度活动提示（icon + 小号计数）。
class _ActivityBadge extends StatelessWidget {
  const _ActivityBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 2),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HostPickerRow extends ConsumerWidget {
  const _HostPickerRow({
    super.key,
    required this.hostId,
    required this.name,
    required this.onTap,
  });

  final String hostId;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final summary = ref.watch(hostAuthSummaryProvider(hostId)).value;
    final status = summary == null
        ? ''
        : hostAuthConnectionLabel(summary.connectionState, l10n);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            Icon(
              Icons.computer_outlined,
              size: 20,
              color: tokens.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  fontWeight: FontWeight.w500,
                  color: tokens.textPrimary,
                ),
              ),
            ),
            if (status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _ProjectMenuAction {
  viewSessions,
  edit,
  members,
  joinRequests,
  archive,
  restore,
  claim,
  requestJoin,
  permissionRules,
}

class _ProjectsSkeleton extends StatelessWidget {
  const _ProjectsSkeleton();

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return ListView(
      key: const Key('projects-skeleton'),
      padding: const EdgeInsets.fromLTRB(
        kMusePagePaddingH,
        8,
        kMusePagePaddingH,
        24,
      ),
      children: [
        for (var i = 0; i < 6; i++)
          Container(
            height: 60,
            margin: const EdgeInsets.only(bottom: kMuseGroupGap),
            decoration: ShapeDecoration(
              color: tokens.bgElevated,
              shape: museSquircle(kMuseCardRadius),
            ),
          ),
      ],
    );
  }
}

/// 未读变化小蓝点（纯圆点，无外框与文字）。
class _UnreadBlueDot extends StatelessWidget {
  const _UnreadBlueDot({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: tokens.brand, shape: BoxShape.circle),
    );
  }
}
