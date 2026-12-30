import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/host_scoped_providers.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/presentation/kimi_lucide_icons.dart';
import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../data/projects_repository.dart';
import '../domain/project_models.dart';

/// 独立已归档项目查看页：灰色画布、白色无边框大圆角卡片、逐项恢复。
class ArchivedProjectsPage extends ConsumerStatefulWidget {
  const ArchivedProjectsPage({super.key, this.onOpenProject, this.hostId});

  /// 可选：点击已归档项目卡片回调；为空时卡片只读。
  final ValueChanged<ProjectItem>? onOpenProject;

  /// 目标电脑 hostId；为空时回退全局单数据源（兼容旧单测）。
  final String? hostId;

  @override
  ConsumerState<ArchivedProjectsPage> createState() =>
      _ArchivedProjectsPageState();
}

class _ArchivedProjectsPageState extends ConsumerState<ArchivedProjectsPage> {
  List<ProjectItem> _items = <ProjectItem>[];
  bool _loading = true;
  String? _error;
  final Set<String> _restoring = <String>{};

  String get _hostId => widget.hostId?.trim() ?? '';

  ProjectsRepository _repoFor(String? hostId) {
    final id = hostId?.trim() ?? '';
    if (id.isEmpty) return ref.read(projectsRepositoryProvider);
    return ref.read(projectsRepositoryForHostProvider(id));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
    });
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _repoFor(_hostId).listProjects(includeArchived: true);
      if (!mounted) return;
      final hostId = _hostId;
      setState(() {
        _items = all
            .where((project) => project.archived)
            .map(
              (project) => hostId.isNotEmpty && project.hostId.isEmpty
                  ? project.copyWith(hostId: hostId)
                  : project,
            )
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = projectsErrorText(error);
      });
    }
  }

  Future<void> _restore(ProjectItem project) async {
    final wsId = project.workspaceId;
    if (_restoring.contains(wsId)) return;
    setState(() => _restoring.add(wsId));
    final l10n = L10n.of(context);
    try {
      final targetHost = project.hostId.isNotEmpty ? project.hostId : _hostId;
      await _repoFor(targetHost).restoreProject(wsId);
      if (!mounted) return;
      setState(() {
        _restoring.remove(wsId);
        _items = _items
            .where((item) => item.workspaceId != wsId)
            .toList(growable: false);
      });
      _showSnack(l10n.projSnackRestored);
    } catch (error) {
      if (!mounted) return;
      setState(() => _restoring.remove(wsId));
      _showSnack(l10n.projSnackRestoreFailed(projectsErrorText(error)));
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return MuseScaffold(child: _buildBody(context, l10n, tokens));
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    KimiTokens tokens,
  ) {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            key: ValueKey('archived-projects-loading'),
            strokeWidth: 2,
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: TextButton(
          key: const ValueKey('archived-projects-retry'),
          onPressed: _load,
          child: Text(l10n.projLoadFailedRetry),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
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
                KimiLucideIcons.archive,
                size: 28,
                color: tokens.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.archivedProjectsEmpty,
              key: const ValueKey('archived-projects-empty'),
              style: TextStyle(
                fontSize: tokens.fontLg,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      key: const ValueKey('archived-projects-list'),
      padding: const EdgeInsets.fromLTRB(
        kMusePagePaddingH,
        8,
        kMusePagePaddingH,
        120,
      ),
      itemCount: _items.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: kMuseGroupGap),
      itemBuilder: (context, index) => _buildCard(context, _items[index]),
    );
  }

  Widget _buildCard(BuildContext context, ProjectItem project) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final wsId = project.workspaceId;
    final restoring = _restoring.contains(wsId);
    return MuseGroupCard(
      child: InkWell(
        key: ValueKey('archived-project-card-$wsId'),
        onTap: widget.onOpenProject == null
            ? null
            : () => widget.onOpenProject!(project),
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 8),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    project.displayName,
                    key: ValueKey('archived-project-name-$wsId'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('archived-restore-$wsId'),
                tooltip: l10n.projMenuRestore,
                style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                ),
                onPressed: restoring ? null : () => _restore(project),
                icon: restoring
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(KimiLucideIcons.archiveRestore, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
