import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../domain/project_models.dart';
import 'project_editor_page.dart';
import 'project_members_page.dart';

const Color _kAmber = Color(0xFFD29922);
const Color _kOrange = Color(0xFFBC4C00);

/// 项目列表页：搜索、归档筛选、聚活动图标、长按/菜单操作与平板双列网格。
class ProjectsListPage extends ConsumerStatefulWidget {
  const ProjectsListPage({
    super.key,
    required this.onOpenProject,
    this.isAdmin = false,
    this.onOpenProjectEditor,
    this.onOpenMembers,
  });

  /// 点击项目卡片回调（由路由层跳转到该项目会话列表）。
  final ValueChanged<ProjectItem> onOpenProject;

  /// 系统 admin 展示「认领项目」入口（普通成员不显示）。
  final bool isAdmin;

  /// 可选：由路由层接管新建/编辑项目页；为空时页面内 push [ProjectEditorPage]。
  final void Function(ProjectItem? project)? onOpenProjectEditor;

  /// 可选：由路由层接管成员/加入申请页；为空时页面内 push [ProjectMembersPage]。
  final void Function(ProjectItem project, ProjectMembersTab initialTab)?
  onOpenMembers;

  @override
  ConsumerState<ProjectsListPage> createState() => _ProjectsListPageState();
}

class _ProjectsListPageState extends ConsumerState<ProjectsListPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(projectsListProvider.notifier).ensureLoaded();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openEditor(ProjectItem? project) async {
    if (widget.onOpenProjectEditor != null) {
      widget.onOpenProjectEditor!(project);
      return;
    }
    final result = await Navigator.of(context).push<ProjectItem>(
      MaterialPageRoute<ProjectItem>(
        builder: (_) => ProjectEditorPage(project: project),
      ),
    );
    if (!mounted || result == null) return;
    ref.read(projectsListProvider.notifier).upsertProject(result);
  }

  Future<void> _openMembers(ProjectItem project, ProjectMembersTab tab) async {
    if (widget.onOpenMembers != null) {
      widget.onOpenMembers!(project, tab);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProjectMembersPage(project: project, initialTab: tab),
      ),
    );
    if (!mounted) return;
    await ref.read(projectsListProvider.notifier).refresh();
  }

  Future<void> _archiveProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .archiveProject(project.workspaceId);
    if (!mounted) return;
    if (ok) {
      _showSnack(L10n.of(context).projSnackArchived);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        _showSnack(L10n.of(context).projSnackArchiveFailed(error));
      }
    }
  }

  Future<void> _restoreProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .restoreProject(project.workspaceId);
    if (!mounted) return;
    if (ok) {
      _showSnack(L10n.of(context).projSnackRestored);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        _showSnack(L10n.of(context).projSnackRestoreFailed(error));
      }
    }
  }

  Future<void> _claimProject(ProjectItem project) async {
    final ok = await ref
        .read(projectsListProvider.notifier)
        .claimProject(project.workspaceId);
    if (!mounted) return;
    if (ok) {
      _showSnack(L10n.of(context).projSnackClaimed);
    } else {
      final error = ref.read(projectsListProvider).errorMessage;
      if (error != null) {
        _showSnack(L10n.of(context).projSnackClaimFailed(error));
      }
    }
  }

  Future<void> _requestJoin(ProjectItem project) async {
    try {
      await ref
          .read(projectsRepositoryProvider)
          .createJoinRequest(project.workspaceId, requestedRole: 'viewer');
      if (!mounted) return;
      _showSnack(L10n.of(context).projSnackJoinRequested);
    } catch (error) {
      if (!mounted) return;
      _showSnack(
        L10n.of(context).projSnackJoinFailed(projectsErrorText(error)),
      );
    }
  }

  Future<void> _showProjectMenu(ProjectItem project) async {
    final actions = <_ProjectMenuAction>[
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
    ];
    if (actions.isEmpty) {
      actions.add(_ProjectMenuAction.members);
    }
    final action = await showModalBottomSheet<_ProjectMenuAction>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    project.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final action in actions)
                ListTile(
                  key: ValueKey('project-action-${action.name}'),
                  dense: true,
                  leading: Icon(_menuIcon(action), size: 20),
                  title: Text(
                    _menuLabel(action, project, L10n.of(sheetContext)),
                    style: action == _ProjectMenuAction.archive ? null : null,
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(action),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _ProjectMenuAction.edit:
        await _openEditor(project);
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
    }
  }

  IconData _menuIcon(_ProjectMenuAction action) {
    switch (action) {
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
    }
  }

  String _menuLabel(
    _ProjectMenuAction action,
    ProjectItem project,
    AppLocalizations l10n,
  ) {
    switch (action) {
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectsListProvider);
    final notifier = ref.read(projectsListProvider.notifier);
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navProjects),
        actions: [
          TextButton.icon(
            key: const Key('toggle-archived-button'),
            onPressed: () => notifier.toggleShowArchived(),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: Icon(
              state.showArchived
                  ? KimiLucideIcons.archiveRestore
                  : KimiLucideIcons.archive,
              size: 16,
            ),
            label: Text(
              state.showArchived ? l10n.projHideArchived : l10n.projArchived,
            ),
          ),
          IconButton(
            key: const Key('create-project-button'),
            tooltip: l10n.projNewProject,
            onPressed: () => _openEditor(null),
            icon: const Icon(KimiLucideIcons.plus),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              key: const Key('projects-search-field'),
              controller: _searchController,
              onChanged: notifier.setSearchQuery,
              decoration: InputDecoration(
                hintText: l10n.projSearchHint,
                prefixIcon: const Icon(KimiLucideIcons.search, size: 18),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          if (state.isRefreshing)
            const LinearProgressIndicator(
              key: Key('projects-refresh-indicator'),
              minHeight: 2,
            ),
          if (state.errorMessage != null && state.items.isNotEmpty)
            Container(
              key: const Key('projects-stale-banner'),
              width: double.infinity,
              color: const Color(0xFFFFF4CE),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.projRefreshFailed(state.errorMessage ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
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
          Expanded(child: _buildBody(state, notifier)),
        ],
      ),
    );
  }

  Widget _buildBody(ProjectsListState state, ProjectsListNotifier notifier) {
    final l10n = L10n.of(context);
    if (!state.hasLoadedOnce || (state.isLoading && state.items.isEmpty)) {
      return const _ProjectsSkeleton();
    }
    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: TextButton(
          key: const Key('projects-retry-button'),
          onPressed: notifier.refresh,
          child: Text(l10n.projLoadFailedRetry),
        ),
      );
    }
    if (state.items.isEmpty) {
      return _buildEmpty(state);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          return RefreshIndicator(
            onRefresh: notifier.refresh,
            child: GridView.builder(
              key: const Key('projects-grid'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 148,
              ),
              itemCount: state.items.length,
              itemBuilder: (context, index) =>
                  _buildProjectCard(state.items[index]),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView.builder(
            key: const Key('projects-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: state.items.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _buildProjectCard(state.items[index]),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmpty(ProjectsListState state) {
    final l10n = L10n.of(context);
    if (state.query.trim().isNotEmpty) {
      return Center(
        child: Text(
          l10n.projNoMatch,
          key: const Key('projects-no-match'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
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
                color: scheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                KimiLucideIcons.folder,
                size: 30,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.projEmpty,
              key: const Key('projects-empty'),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('empty-create-project-button'),
              onPressed: () => _openEditor(null),
              icon: const Icon(KimiLucideIcons.plus, size: 16),
              label: Text(l10n.projNewProject),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectCard(ProjectItem project) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _PressableCard(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
        elevation: 0,
        child: InkWell(
          key: ValueKey('project-card-${project.workspaceId}'),
          onTap: () => widget.onOpenProject(project),
          onLongPress: () => _showProjectMenu(project),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      KimiLucideIcons.folder,
                      size: 20,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        project.displayName,
                        key: ValueKey('project-name-${project.workspaceId}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (project.hasDraft)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Tooltip(
                          message: L10n.of(context).projHasDraft,
                          child: Icon(
                            KimiLucideIcons.edit3,
                            key: ValueKey(
                              'project-draft-${project.workspaceId}',
                            ),
                            size: 16,
                            color: _kOrange,
                          ),
                        ),
                      ),
                    IconButton(
                      key: ValueKey('project-menu-${project.workspaceId}'),
                      tooltip: L10n.of(context).projMenuTooltip,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        KimiLucideIcons.moreHorizontal,
                        size: 20,
                      ),
                      onPressed: () => _showProjectMenu(project),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    project.root,
                    key: ValueKey('project-root-${project.workspaceId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (project.archived)
                      _TagChip(
                        key: ValueKey(
                          'project-archived-${project.workspaceId}',
                        ),
                        label: L10n.of(context).projArchived,
                      ),
                    if (project.additionalDirs.isNotEmpty)
                      _TagChip(
                        key: ValueKey(
                          'project-additional-${project.workspaceId}',
                        ),
                        label: L10n.of(
                          context,
                        ).projAdditionalFolders(project.additionalDirs.length),
                      ),
                    if (project.myRole.isNotEmpty && project.myRole != 'none')
                      _TagChip(
                        key: ValueKey('project-role-${project.workspaceId}'),
                        label: roleLabel(project.myRole, L10n.of(context)),
                      ),
                    if (project.pendingInteractionCount > 0)
                      _ActivityCountChip(
                        key: ValueKey(
                          'project-approval-${project.workspaceId}',
                        ),
                        icon: KimiLucideIcons.shieldAlert,
                        color: _kAmber,
                        count: project.pendingInteractionCount,
                      ),
                    if (project.busySessionCount > 0)
                      _ActivityCountChip(
                        key: ValueKey('project-running-${project.workspaceId}'),
                        icon: KimiLucideIcons.activitySquare,
                        color: scheme.primary,
                        count: project.busySessionCount,
                      ),
                    if (project.sessionCount > 0 &&
                        project.pendingInteractionCount == 0 &&
                        project.busySessionCount == 0)
                      Text(
                        L10n.of(context).projSessionCount(project.sessionCount),
                        key: ValueKey(
                          'project-session-count-${project.workspaceId}',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PressableCard extends StatefulWidget {
  const _PressableCard({required this.child});

  final Widget child;

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

enum _ProjectMenuAction {
  edit,
  members,
  joinRequests,
  archive,
  restore,
  claim,
  requestJoin,
}

class _TagChip extends StatelessWidget {
  const _TagChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _ActivityCountChip extends StatelessWidget {
  const _ActivityCountChip({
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 3),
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

class _ProjectsSkeleton extends StatelessWidget {
  const _ProjectsSkeleton();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface
        .withValues(alpha: 0.08);
    return ListView(
      key: const Key('projects-skeleton'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        for (var i = 0; i < 6; i++)
          Container(
            height: 78,
            margin: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
      ],
    );
  }
}
