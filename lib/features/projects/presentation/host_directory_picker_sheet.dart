import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../domain/project_models.dart';

/// 校验新建文件夹名称：非空、不含 `/`、`\`、`..`。返回错误文案；合法返回 null。
String? validateDirectoryName(String raw) {
  final l10n = L10n.current;
  final name = raw.trim();
  if (name.isEmpty) return l10n.projFolderNameEmpty;
  if (name.contains('..')) return l10n.projFolderNameDots;
  if (name.contains('/') || name.contains('\\')) {
    return l10n.projFolderNameSlash;
  }
  if (name == '.') return l10n.projFolderNameInvalid;
  return null;
}

/// 目录选择器错误文案。
String pickerErrorText(Object error) {
  final l10n = L10n.current;
  if (error is ProjectsApiException) {
    if (error.isPathForbidden || error.code == 42007) {
      return l10n.projFolderForbidden;
    }
    if (error.isNotFound) return l10n.projFolderNotFound;
    final msg = error.msg.trim();
    return msg.isEmpty ? l10n.projLoadFolderFailed : msg;
  }
  final text = projectsErrorText(error);
  return text.isEmpty ? l10n.projLoadFolderFailed : text;
}

/// 弹出宿主目录选择 BottomSheet，返回选中的绝对路径或 null（取消）。
Future<String?> showHostDirectoryPickerSheet(
  BuildContext context, {
  ProjectsDataSource? dataSource,
  String? initialPath,
}) {
  final ProjectsDataSource resolved =
      dataSource ??
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(projectsDataSourceProvider);
  final tokens = KimiTokens.of(context);
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: tokens.bgElevated,
    elevation: 0,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      side: BorderSide.none,
    ),
    builder: (sheetContext) {
      final height = MediaQuery.of(sheetContext).size.height;
      return SizedBox(
        height: height * 0.82,
        child: HostDirectoryPickerSheet(
          dataSource: resolved,
          initialPath: initialPath,
        ),
      );
    },
  );
}

/// 宿主目录选择器：通过 [ProjectsDataSource.browseDirectory] 浏览目录。
class HostDirectoryPickerSheet extends StatefulWidget {
  const HostDirectoryPickerSheet({
    super.key,
    required this.dataSource,
    this.initialPath,
  });

  final ProjectsDataSource dataSource;
  final String? initialPath;

  @override
  State<HostDirectoryPickerSheet> createState() =>
      _HostDirectoryPickerSheetState();
}

class _HostDirectoryPickerSheetState extends State<HostDirectoryPickerSheet> {
  final TextEditingController _manualController = TextEditingController();
  DirectoryBrowseResult? _result;
  String? _homePath;
  String? _failedPath;
  Object? _error;
  bool _loading = true;
  bool _manualExpanded = false;
  bool _creatingFolder = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load(widget.initialPath);
      _loadHome();
    });
  }

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _loadHome() async {
    try {
      final home = await widget.dataSource.fetchHome();
      if (!mounted) return;
      if (home.home.trim().isNotEmpty) {
        setState(() {
          _homePath = home.home.trim();
        });
      }
    } catch (_) {
      // 根目录提示失败不阻塞目录浏览。
    }
  }

  Future<void> _load(String? path, {bool showSpinner = true}) async {
    if (!mounted) return;
    setState(() {
      if (showSpinner) _loading = true;
      _error = null;
      _failedPath = null;
    });
    try {
      final result = await widget.dataSource.browseDirectory(path);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
        _error = null;
        _failedPath = null;
        if (_homePath == null && result.path.trim().isNotEmpty) {
          _homePath = result.path;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
        _failedPath = path;
        _result = null;
      });
    }
  }

  void _retry() {
    final target = _failedPath ?? _result?.path;
    _load(target);
  }

  Future<void> _openManual(String raw) async {
    final path = raw.trim();
    if (path.isEmpty) return;
    await _load(path);
  }

  Future<void> _createFolder() async {
    if (_creatingFolder || _result == null) return;
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const _CreateFolderDialog(),
      useRootNavigator: true,
    );
    if (!mounted || name == null) return;
    final parent = _result!.path;
    setState(() => _creatingFolder = true);
    try {
      await widget.dataSource.createDirectory(parent, name);
      if (!mounted) return;
      setState(() => _creatingFolder = false);
      await _load(parent, showSpinner: false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _creatingFolder = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            L10n.of(context).projCreateFolderFailed(pickerErrorText(error)),
          ),
        ),
      );
    }
  }

  void _confirmSelection() {
    final path = _result?.path;
    if (_loading || path == null || path.isEmpty) return;
    Navigator.of(context).pop(path);
  }

  Color _neutralDisabledBg(KimiTokens tokens) {
    return Color.alphaBlend(
      tokens.textPrimary.withValues(alpha: 0.06),
      tokens.bgCanvas,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final result = _result;
    final buttonShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide.none,
    );
    return Column(
      children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            key: const Key('picker-handle'),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: tokens.borderStrong,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.projChooseFolder,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                key: const Key('picker-close-button'),
                tooltip: l10n.commonClose,
                icon: const Icon(KimiLucideIcons.x, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgSurface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      result?.path ??
                          _failedPath ??
                          widget.initialPath ??
                          l10n.projDefaultDirectory,
                      key: const Key('picker-current-path'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                key: const Key('picker-home-button'),
                tooltip: l10n.projBackToStart,
                icon: const Icon(KimiLucideIcons.home, size: 20),
                onPressed: () => _load(_homePath),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: tokens.borderSubtle),
        Expanded(child: _buildBody(theme, scheme)),
        Divider(height: 1, color: tokens.borderSubtle),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              children: [
                FilledButton.icon(
                  key: const Key('picker-new-folder-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.bgSurface,
                    foregroundColor: tokens.textPrimary,
                    disabledBackgroundColor: tokens.bgSurface,
                    disabledForegroundColor: tokens.textTertiary,
                    minimumSize: const Size(0, 46),
                    padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                    elevation: 0,
                    shape: buttonShape,
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: (_creatingFolder || _result == null || _loading)
                      ? null
                      : _createFolder,
                  icon: const Icon(KimiLucideIcons.folderPlus, size: 16),
                  label: Text(
                    l10n.projNewFolder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('picker-confirm-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.brand,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _neutralDisabledBg(tokens),
                      disabledForegroundColor: tokens.textTertiary,
                      minimumSize: const Size.fromHeight(46),
                      padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                      elevation: 0,
                      shape: buttonShape,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: (_loading || result == null)
                        ? null
                        : _confirmSelection,
                    child: Text(
                      l10n.projSelectCurrentFolder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(ThemeData theme, ColorScheme scheme) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('picker-loading')),
      );
    }
    if (_error != null) {
      return _buildError(theme, scheme);
    }
    final result = _result;
    if (result == null) {
      return Center(child: Text(L10n.of(context).projNoFolders));
    }
    final entries = result.entries;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        if (result.parent != null && result.parent!.isNotEmpty)
          ListTile(
            key: const Key('picker-parent-entry'),
            dense: true,
            leading: const Icon(KimiLucideIcons.arrowUp, size: 18),
            title: const Text('..'),
            subtitle: Text(
              result.parent!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _load(result.parent),
          ),
        for (final entry in entries)
          ListTile(
            key: ValueKey('picker-entry-${entry.path}'),
            dense: true,
            enabled: entry.isDir,
            leading: Icon(
              entry.isDir ? KimiLucideIcons.folder : KimiLucideIcons.file,
              size: 18,
              color: entry.isDir
                  ? scheme.primary
                  : scheme.onSurface.withValues(alpha: 0.35),
            ),
            title: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: entry.isDir
                  ? null
                  : TextStyle(color: scheme.onSurface.withValues(alpha: 0.4)),
            ),
            trailing: entry.isDir
                ? const Icon(KimiLucideIcons.chevronRight, size: 16)
                : null,
            onTap: entry.isDir ? () => _load(entry.path) : null,
          ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                L10n.of(context).projFolderEmpty,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildError(ThemeData theme, ColorScheme scheme) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              color: tokens.bgSurface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.folder_off_outlined,
                        size: 20,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        pickerErrorText(_error!),
                        key: const Key('picker-error-text'),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 28),
                  child: Text(
                    l10n.pickerErrorHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        key: const Key('picker-retry-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.brand,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          elevation: 0,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(21),
                            side: BorderSide.none,
                          ),
                        ),
                        onPressed: _retry,
                        child: Text(l10n.commonRetry),
                      ),
                      TextButton(
                        key: const Key('picker-manual-toggle'),
                        onPressed: () =>
                            setState(() => _manualExpanded = !_manualExpanded),
                        child: Text(l10n.projManualPath),
                      ),
                    ],
                  ),
                ),
                if (_manualExpanded) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('picker-manual-field'),
                    controller: _manualController,
                    decoration: InputDecoration(
                      hintText: l10n.projManualPathHint,
                      suffixIcon: IconButton(
                        key: const Key('picker-manual-go'),
                        tooltip: l10n.projGo,
                        icon: const Icon(
                          KimiLucideIcons.chevronRight,
                          size: 18,
                        ),
                        onPressed: () => _openManual(_manualController.text),
                      ),
                    ),
                    onSubmitted: _openManual,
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

class _CreateFolderDialog extends StatefulWidget {
  const _CreateFolderDialog();

  @override
  State<_CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends State<_CreateFolderDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final error = validateDirectoryName(_controller.text);
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AlertDialog(
      title: Text(l10n.projNewFolder),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('new-folder-name-field'),
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: l10n.projFolderNameHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
            ),
            onSubmitted: (_) => _confirm(),
          ),
          if (_errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _errorText!,
                key: const Key('new-folder-name-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('new-folder-cancel-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('new-folder-confirm-button'),
          onPressed: _confirm,
          child: Text(l10n.commonConfirm),
        ),
      ],
    );
  }
}
