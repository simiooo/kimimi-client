import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../domain/project_models.dart';

/// 校验新建文件夹名称：非空、不含 `/`、`\`、`..`。返回错误文案；合法返回 null。
String? validateDirectoryName(String raw) {
  final name = raw.trim();
  if (name.isEmpty) return '文件夹名称不能为空';
  if (name.contains('..')) return '文件夹名称不能包含 ..';
  if (name.contains('/') || name.contains('\\')) {
    return '文件夹名称不能包含 / 或 \\';
  }
  if (name == '.') return '文件夹名称不合法';
  return null;
}

/// 目录选择器错误文案。
String pickerErrorText(Object error) {
  if (error is ProjectsApiException) {
    if (error.isPathForbidden || error.code == 42007) {
      return '该目录不在允许访问范围内（${error.code == 42007 ? 42007 : error.code}）';
    }
    if (error.isNotFound) return '目录不存在（${error.code}）';
    final msg = error.msg.trim();
    return msg.isEmpty ? '加载目录失败（${error.code}）' : msg;
  }
  final text = projectsErrorText(error);
  return text.isEmpty ? '加载目录失败' : text;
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
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
        SnackBar(content: Text('新建文件夹失败：${pickerErrorText(error)}')),
      );
    }
  }

  void _confirmSelection() {
    final path = _result?.path;
    if (_loading || path == null || path.isEmpty) return;
    Navigator.of(context).pop(path);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = _result;
    return Column(
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '选择宿主文件夹',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(KimiLucideIcons.x, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    result?.path ?? _failedPath ?? widget.initialPath ?? '默认目录',
                    key: const Key('picker-current-path'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                key: const Key('picker-home-button'),
                onPressed: () => _load(_homePath),
                icon: const Icon(KimiLucideIcons.home, size: 16),
                label: const Text('回到允许根目录'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildBody(theme, scheme)),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  key: const Key('picker-new-folder-button'),
                  onPressed: (_creatingFolder || _result == null || _loading)
                      ? null
                      : _createFolder,
                  icon: const Icon(KimiLucideIcons.folderPlus, size: 16),
                  label: const Text('新建文件夹'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('picker-confirm-button'),
                    onPressed: (_loading || result == null)
                        ? null
                        : _confirmSelection,
                    child: const Text('选择当前文件夹'),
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
      return const Center(child: Text('暂无目录'));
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
                '此文件夹为空',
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(KimiLucideIcons.lock, size: 36, color: scheme.error),
          const SizedBox(height: 12),
          Text(
            pickerErrorText(_error!),
            key: const Key('picker-error-text'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton(
                key: const Key('picker-retry-button'),
                onPressed: _retry,
                child: const Text('重试'),
              ),
              TextButton(
                key: const Key('picker-manual-toggle'),
                onPressed: () =>
                    setState(() => _manualExpanded = !_manualExpanded),
                child: const Text('手动输入路径'),
              ),
            ],
          ),
          if (_manualExpanded) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('picker-manual-field'),
              controller: _manualController,
              decoration: InputDecoration(
                hintText: '输入绝对路径',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  key: const Key('picker-manual-go'),
                  tooltip: '前往',
                  icon: const Icon(KimiLucideIcons.chevronRight, size: 18),
                  onPressed: () => _openManual(_manualController.text),
                ),
              ),
              onSubmitted: _openManual,
            ),
          ],
        ],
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
    return AlertDialog(
      title: const Text('新建文件夹'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('new-folder-name-field'),
            controller: _controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '文件夹名称',
              border: OutlineInputBorder(),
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
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('new-folder-confirm-button'),
          onPressed: _confirm,
          child: const Text('确定'),
        ),
      ],
    );
  }
}
