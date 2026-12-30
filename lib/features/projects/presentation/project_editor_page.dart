import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/muse_ui.dart';
import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../data/projects_repository.dart';
import '../domain/project_models.dart';
import 'host_directory_picker_sheet.dart';

/// 项目保存错误文案（40006 重复目录 / 42007 越界等映射为中文提示）。
String projectEditorErrorText(Object error) {
  final l10n = L10n.current;
  if (error is ProjectsApiException) {
    if (error.isDuplicateDir) return l10n.projErrorDuplicateDir;
    if (error.isPathForbidden) return l10n.projErrorPathForbidden;
  }
  return projectsErrorText(error);
}

/// 项目新建/编辑多文件夹页。
///
/// 交互策略：主目录与附加目录优先在本地表单编辑（「设为主目录」仅本地交换
/// 主目录与附加目录项），点「保存」时一次提交：编辑模式若主目录变化先调
/// `setPrimaryDir`，再按差异调 `updateProject`，减少部分保存中间态。
class ProjectEditorPage extends ConsumerStatefulWidget {
  const ProjectEditorPage({super.key, this.project, this.onSaved, this.hostId});

  /// null 表示新建项目。
  final ProjectItem? project;
  final ValueChanged<ProjectItem>? onSaved;

  /// 目标电脑 hostId；为空时回退全局单数据源（兼容旧单测）。
  final String? hostId;

  @override
  ConsumerState<ProjectEditorPage> createState() => _ProjectEditorPageState();
}

class _ProjectEditorPageState extends ConsumerState<ProjectEditorPage> {
  late final TextEditingController _nameController;
  String? _rootPath;
  List<String> _additionalDirs = <String>[];
  String? _formError;
  String? _pendingIdempotencyKey;
  bool _saving = false;

  bool get _isEdit => widget.project != null;

  String get _hostId {
    final explicit = widget.hostId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    return widget.project?.hostId.trim() ?? '';
  }

  ProjectsDataSource _dataSource() {
    final hostId = _hostId;
    if (hostId.isEmpty) return ref.read(projectsDataSourceProvider);
    return ref.read(projectsDataSourceForHostProvider(hostId));
  }

  ProjectsRepository _repo() {
    final hostId = _hostId;
    if (hostId.isEmpty) return ref.read(projectsRepositoryProvider);
    return ref.read(projectsRepositoryForHostProvider(hostId));
  }

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _nameController = TextEditingController(
      text: project == null
          ? ''
          : (project.customName.trim().isNotEmpty
                ? project.customName
                : project.name),
    );
    _rootPath = project?.root;
    _additionalDirs = <String>[...?project?.additionalDirs];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _markChanged() {
    _pendingIdempotencyKey = null;
    if (_formError != null) _formError = null;
  }

  Future<void> _pickRoot() async {
    final selected = await showHostDirectoryPickerSheet(
      context,
      dataSource: _dataSource(),
      initialPath: _rootPath,
    );
    if (!mounted || selected == null) return;
    final normalized = normalizeDirPath(selected);
    if (normalized.isEmpty) return;
    setState(() {
      _rootPath = normalized;
      _additionalDirs = _additionalDirs
          .where((dir) => normalizeDirPath(dir) != normalized)
          .toList();
      _markChanged();
    });
  }

  Future<void> _addAdditionalDir() async {
    final selected = await showHostDirectoryPickerSheet(
      context,
      dataSource: _dataSource(),
    );
    if (!mounted || selected == null) return;
    final normalized = normalizeDirPath(selected);
    if (normalized.isEmpty) return;
    _appendAdditionalDir(normalized);
  }

  void _appendAdditionalDir(String normalized) {
    final rootNorm = normalizeDirPath(_rootPath ?? '');
    final duplicates =
        (rootNorm.isNotEmpty && normalized == rootNorm) ||
        _additionalDirs.any((dir) => normalizeDirPath(dir) == normalized);
    if (duplicates) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(L10n.of(context).projDirAlreadyAdded)),
        );
      return;
    }
    setState(() {
      _additionalDirs = <String>[..._additionalDirs, normalized];
      _markChanged();
    });
  }

  void _removeAdditionalDir(int index) {
    if (index < 0 || index >= _additionalDirs.length) return;
    setState(() {
      final next = List<String>.of(_additionalDirs)..removeAt(index);
      _additionalDirs = next;
      _markChanged();
    });
  }

  void _promoteToPrimary(int index) {
    if (index < 0 || index >= _additionalDirs.length) return;
    setState(() {
      final promoted = _additionalDirs[index];
      final next = List<String>.of(_additionalDirs)..removeAt(index);
      final oldRoot = _rootPath;
      if (oldRoot != null &&
          oldRoot.trim().isNotEmpty &&
          normalizeDirPath(oldRoot) != normalizeDirPath(promoted)) {
        final alreadyAdded = next.any(
          (dir) => normalizeDirPath(dir) == normalizeDirPath(oldRoot),
        );
        if (!alreadyAdded) next.insert(0, oldRoot);
      }
      _rootPath = normalizeDirPath(promoted);
      _additionalDirs = next;
      _markChanged();
    });
  }

  bool _sameDirSet(List<String> local, List<String> server, String root) {
    final rootNorm = normalizeDirPath(root);
    Set<String> normalize(Iterable<String> source) => source
        .map(normalizeDirPath)
        .where((dir) => dir.isNotEmpty && dir != rootNorm)
        .toSet();
    final left = normalize(local);
    final right = normalize(server);
    return left.length == right.length && left.containsAll(right);
  }

  Future<void> _save() async {
    if (_saving) return;
    final root = _rootPath?.trim() ?? '';
    if (root.isEmpty) {
      setState(() => _formError = L10n.of(context).projChooseDefaultDir);
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    final key = _pendingIdempotencyKey ??= newProjectIdempotencyKey();
    final repo = _repo();
    try {
      final ProjectItem rawSaved;
      if (!_isEdit) {
        final name = _nameController.text.trim();
        rawSaved = await repo.createProject(
          root: normalizeDirPath(root),
          additionalDirs: List<String>.of(_additionalDirs),
          name: name.isEmpty ? null : name,
          idempotencyKey: key,
        );
      } else {
        final original = widget.project!;
        var current = original;
        final rootNorm = normalizeDirPath(root);
        final rootChanged = rootNorm != normalizeDirPath(original.root);
        if (rootChanged) {
          current = await repo.setPrimaryDir(original.workspaceId, rootNorm);
        }
        final nameText = _nameController.text.trim();
        final nameChanged =
            nameText.isNotEmpty && nameText != original.name.trim();
        final dirsChanged = !_sameDirSet(
          _additionalDirs,
          current.additionalDirs,
          rootNorm,
        );
        if (nameChanged || dirsChanged) {
          current = await repo.updateProject(
            workspaceId: original.workspaceId,
            name: nameChanged ? nameText : null,
            additionalDirs: dirsChanged
                ? List<String>.of(_additionalDirs)
                : null,
            idempotencyKey: key,
          );
        }
        rawSaved = current;
      }
      final effectiveHostId = _hostId;
      final saved = effectiveHostId.isEmpty
          ? rawSaved
          : rawSaved.copyWith(hostId: effectiveHostId);
      if (!mounted) return;
      _pendingIdempotencyKey = null;
      setState(() => _saving = false);
      widget.onSaved?.call(saved);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = projectEditorErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return MuseScaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const Key('save-project-button'),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.commonSave),
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              kMusePagePaddingH,
              4,
              kMusePagePaddingH,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    _isEdit ? l10n.projEditProject : l10n.projNewProject,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextField(
                  key: const Key('project-name-field'),
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: l10n.projNameLabel,
                    hintText: l10n.projNameHint,
                  ),
                  onChanged: (_) => setState(_markChanged),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.projDefaultFolder,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: ShapeDecoration(
                    color: tokens.bgElevated,
                    shape: museSquircle(28),
                  ),
                  child: Row(
                    children: [
                      const Icon(KimiLucideIcons.folder, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _rootPath == null || _rootPath!.isEmpty
                              ? l10n.projNoFolderSelected
                              : _rootPath!,
                          key: const Key('project-root-path'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        key: const Key('pick-root-button'),
                        onPressed: _pickRoot,
                        child: Text(l10n.projChooseFolder),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.projOtherFolders(_additionalDirs.length),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_additionalDirs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            l10n.projNoOtherFolders,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      for (var i = 0; i < _additionalDirs.length; i++)
                        Container(
                          key: ValueKey('additional-dir-$i'),
                          margin: const EdgeInsets.only(bottom: kMuseItemGap),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: ShapeDecoration(
                            color: tokens.bgElevated,
                            shape: museSquircle(24),
                          ),
                          child: Row(
                            children: [
                              const Icon(KimiLucideIcons.folder, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _additionalDirs[i],
                                  key: ValueKey('additional-dir-path-$i'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              TextButton(
                                key: ValueKey('set-primary-$i'),
                                onPressed: () => _promoteToPrimary(i),
                                child: Text(l10n.projSetDefault),
                              ),
                              IconButton(
                                key: ValueKey('remove-additional-$i'),
                                tooltip: l10n.projRemoveFolder,
                                icon: const Icon(KimiLucideIcons.x, size: 18),
                                onPressed: () => _removeAdditionalDir(i),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const Key('add-additional-dir-button'),
                    onPressed: _addAdditionalDir,
                    icon: const Icon(KimiLucideIcons.plus, size: 16),
                    label: Text(l10n.projAddFolder),
                  ),
                ),
                if (_isEdit) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.projDefaultDirNotice,
                    key: const Key('primary-dir-notice'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (_formError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('project-form-error'),
                    padding: const EdgeInsets.all(12),
                    decoration: ShapeDecoration(
                      color: scheme.errorContainer,
                      shape: museSquircle(20),
                    ),
                    child: Text(
                      _formError!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
