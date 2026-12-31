import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'kimi_lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../application/sessions_providers.dart';
import '../domain/session_ids.dart';
import '../domain/session_models.dart';

/// Options BottomSheet 各菜单项回调（统一对象便于页面对接与纯 Widget 测试）。
class SessionOptionsCallbacks {
  const SessionOptionsCallbacks({
    required this.onPin,
    required this.onRename,
    required this.onFork,
    required this.onSideChat,
    required this.onArchive,
    required this.onRestore,
    required this.onDelete,
  });

  final VoidCallback onPin;
  final VoidCallback onRename;
  final VoidCallback onFork;
  final VoidCallback onSideChat;
  final VoidCallback onArchive;
  final VoidCallback onRestore;
  final VoidCallback onDelete;
}

/// 弹出官方截图风格的 Options BottomSheet。
Future<void> showSessionOptionsSheet(
  BuildContext context, {
  required SessionListItem session,
  required SessionOptionsCallbacks callbacks,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: SessionOptionsSheet(session: session, callbacks: callbacks),
      );
    },
  );
}

/// 纯 Widget Options BottomSheet（顺序严格对齐截图）：
/// Pin/Unpin、Rename、Fork session、Side Chat、Archive/Restore、Delete（红色）。
class SessionOptionsSheet extends StatelessWidget {
  const SessionOptionsSheet({
    super.key,
    required this.session,
    required this.callbacks,
  });

  final SessionListItem session;
  final SessionOptionsCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = L10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Text(
            l10n.sessionOptionsTitle,
            key: const Key('session-options-title'),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _buildItem(
          context,
          key: const Key('options-item-pin'),
          labelKey: const Key('options-label-pin'),
          icon: KimiLucideIcons.pin,
          label: session.pinned
              ? l10n.sessOptionsUnpin
              : l10n.sessionOptionsPin,
          danger: false,
          onTap: callbacks.onPin,
        ),
        _buildItem(
          context,
          key: const Key('options-item-rename'),
          labelKey: const Key('options-label-rename'),
          icon: KimiLucideIcons.pencil,
          label: l10n.sessionOptionsRename,
          danger: false,
          onTap: callbacks.onRename,
        ),
        _buildItem(
          context,
          key: const Key('options-item-fork'),
          labelKey: const Key('options-label-fork'),
          icon: KimiLucideIcons.gitFork,
          label: l10n.sessionOptionsFork,
          danger: false,
          onTap: callbacks.onFork,
        ),
        _buildItem(
          context,
          key: const Key('options-item-side-chat'),
          labelKey: const Key('options-label-side-chat'),
          icon: KimiLucideIcons.messageCircle,
          label: l10n.sessionOptionsSideChat,
          danger: false,
          onTap: callbacks.onSideChat,
        ),
        _buildItem(
          context,
          key: const Key('options-item-archive'),
          labelKey: const Key('options-label-archive'),
          icon: session.isArchived
              ? KimiLucideIcons.archiveRestore
              : KimiLucideIcons.archive,
          label: session.isArchived
              ? l10n.sessionOptionsRestore
              : l10n.sessionOptionsArchive,
          danger: false,
          onTap: session.isArchived ? callbacks.onRestore : callbacks.onArchive,
        ),
        _buildItem(
          context,
          key: const Key('options-item-delete'),
          labelKey: const Key('options-label-delete'),
          icon: KimiLucideIcons.trash2,
          label: l10n.sessionOptionsDelete,
          danger: true,
          onTap: callbacks.onDelete,
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildItem(
    BuildContext context, {
    required Key key,
    required Key labelKey,
    required IconData icon,
    required String label,
    required bool danger,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = danger ? scheme.error : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
            Future<void>.microtask(onTap);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 12),
                  Text(
                    label,
                    key: labelKey,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      color: color,
                      fontWeight: danger ? FontWeight.w500 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 弹出重命名对话框；成功返回新标题，取消返回 null。
Future<String?> showRenameSessionDialog(
  BuildContext context, {
  required SessionListItem session,
  required SessionCommandPort commandPort,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        RenameSessionDialog(session: session, commandPort: commandPort),
    useRootNavigator: true,
  );
}

/// 重命名对话框：预填原标题，空标题禁用保存，失败 Snackbar 且保留输入。
class RenameSessionDialog extends StatefulWidget {
  const RenameSessionDialog({
    super.key,
    required this.session,
    required this.commandPort,
  });

  final SessionListItem session;
  final SessionCommandPort commandPort;

  @override
  State<RenameSessionDialog> createState() => _RenameSessionDialogState();
}

class _RenameSessionDialogState extends State<RenameSessionDialog> {
  late final TextEditingController _controller;
  bool _saving = false;
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.session.title);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);
    try {
      final idempotencyKey = _idempotencyKey ??=
          generateCommandIdempotencyKey();
      await widget.commandPort.renameSession(
        sessionId: widget.session.id,
        title: title,
        idempotencyKey: idempotencyKey,
      );
      if (!mounted) return;
      Navigator.of(context).pop(title);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final l10n = L10n.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.sessRenameFailed(sessionErrorText(error))),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final canSave = !_saving && _controller.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(l10n.sessionOptionsRename),
      content: TextField(
        key: const Key('rename-title-field'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: l10n.sessRenameHint,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (_controller.value.composing.isValid) return;
          if (canSave) _submit();
        },
      ),
      actions: [
        TextButton(
          key: const Key('rename-cancel-button'),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('rename-save-button'),
          onPressed: canSave ? _submit : null,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

/// 弹出 Fork 对话框；成功返回 [ForkResult]（由上层传入 onForkRequested 时返回 null）。
Future<ForkResult?> showForkSessionDialog(
  BuildContext context, {
  required SessionListItem session,
  SessionCommandPort? commandPort,
  Future<void> Function(ForkMode mode)? onForkRequested,
}) {
  return showDialog<ForkResult?>(
    context: context,
    builder: (_) => ForkSessionDialog(
      session: session,
      commandPort: commandPort,
      onForkRequested: onForkRequested,
    ),
    useRootNavigator: true,
  );
}

/// Fork 三模式对话框（§20.4）：
/// `fork_after` 保留到此轮结束 / `fork_to_edit` 修改这条问题重新问 / `clone` 克隆当前进度。
class ForkSessionDialog extends StatefulWidget {
  const ForkSessionDialog({
    super.key,
    required this.session,
    this.commandPort,
    this.onForkRequested,
  });

  final SessionListItem session;

  /// 内置逻辑使用的命令端口（未传 [onForkRequested] 时必须提供）。
  final SessionCommandPort? commandPort;

  /// 上层接管入口：传入时优先由上层处理而不是调用 [commandPort]。
  final Future<void> Function(ForkMode mode)? onForkRequested;

  @override
  State<ForkSessionDialog> createState() => _ForkSessionDialogState();
}

class _ForkSessionDialogState extends State<ForkSessionDialog> {
  final TextEditingController _titleController = TextEditingController();
  late ForkMode _mode;
  bool _saving = false;
  String? _hint;
  String? _idempotencyKey;

  bool get _hasTurnId {
    final id = widget.session.lastTurnId?.trim() ?? '';
    return id.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _mode = _hasTurnId ? ForkMode.forkToEdit : ForkMode.clone;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _selectMode(ForkMode mode) {
    if (mode != ForkMode.clone && !_hasTurnId) {
      setState(() => _hint = L10n.of(context).sessForkNeedTurn);
      return;
    }
    setState(() {
      _mode = mode;
      _hint = null;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_mode != ForkMode.clone && !_hasTurnId) {
      setState(() => _hint = L10n.of(context).sessForkNeedTurn);
      return;
    }
    setState(() {
      _saving = true;
      _hint = null;
    });
    final title = _titleController.text.trim();
    try {
      if (widget.onForkRequested != null) {
        await widget.onForkRequested!(_mode);
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }
      final port = widget.commandPort;
      if (port == null) {
        throw StateError('SessionCommandPort not provided');
      }
      final input = ForkInput(
        sessionId: widget.session.id,
        mode: _mode,
        turnId: _mode == ForkMode.clone ? null : widget.session.lastTurnId,
        title: title.isEmpty ? null : title,
        idempotencyKey: _idempotencyKey ??= generateCommandIdempotencyKey(),
      );
      final result = await port.forkSession(input);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final l10n = L10n.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.sessForkFailed(sessionErrorText(error)))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = L10n.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.sessionOptionsFork),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildOption(
              theme,
              scheme,
              mode: ForkMode.forkAfter,
              title: l10n.sessForkAfterTitle,
              subtitle: l10n.sessForkAfterSubtitle,
              enabled: _hasTurnId,
            ),
            const SizedBox(height: 8),
            _buildOption(
              theme,
              scheme,
              mode: ForkMode.forkToEdit,
              title: l10n.sessForkEditTitle,
              subtitle: l10n.sessForkEditSubtitle,
              enabled: _hasTurnId,
            ),
            const SizedBox(height: 8),
            _buildOption(
              theme,
              scheme,
              mode: ForkMode.clone,
              title: l10n.sessForkCloneTitle,
              subtitle: l10n.sessForkCloneSubtitle,
              enabled: true,
            ),
            if (!_hasTurnId)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.sessForkCloneOnlyHint,
                  key: const Key('fork-turn-hint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (_hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _hint!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('fork-title-field'),
              controller: _titleController,
              decoration: InputDecoration(
                labelText: l10n.sessForkTitleField,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('fork-cancel-button'),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('fork-confirm-button'),
          onPressed: _saving ? null : _submit,
          child: Text(l10n.sessForkConfirm),
        ),
      ],
    );
  }

  Widget _buildOption(
    ThemeData theme,
    ColorScheme scheme, {
    required ForkMode mode,
    required String title,
    required String subtitle,
    required bool enabled,
  }) {
    final selected = _mode == mode;
    final cardColor = selected
        ? scheme.primaryContainer.withValues(alpha: 0.45)
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);
    return InkWell(
      key: ValueKey('fork-mode-${mode.wireValue}'),
      borderRadius: BorderRadius.circular(20),
      onTap: () => _selectMode(mode),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected ? KimiLucideIcons.check : KimiLucideIcons.circle,
              size: 18,
              color: selected
                  ? scheme.primary
                  : scheme.onSurface.withValues(alpha: enabled ? 0.4 : 0.2),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: enabled
                          ? scheme.onSurface
                          : scheme.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(
                        alpha: enabled ? 1 : 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 删除会话二次确认对话框。
Future<bool?> showDeleteSessionConfirmDialog(
  BuildContext context, {
  required String sessionTitle,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => DeleteSessionConfirmDialog(sessionTitle: sessionTitle),
    useRootNavigator: true,
  );
}

class DeleteSessionConfirmDialog extends StatelessWidget {
  const DeleteSessionConfirmDialog({super.key, required this.sessionTitle});

  final String sessionTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = L10n.of(context);
    final title = sessionTitle.trim().isEmpty
        ? l10n.sessUntitledSession
        : sessionTitle.trim();
    return AlertDialog(
      title: Text(l10n.sessDeleteTitle),
      content: Text(
        l10n.sessDeleteMessage(title),
        key: const Key('delete-confirm-message'),
      ),
      actions: [
        TextButton(
          key: const Key('delete-cancel-button'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('delete-confirm-button'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.commonDelete),
        ),
      ],
    );
  }
}
