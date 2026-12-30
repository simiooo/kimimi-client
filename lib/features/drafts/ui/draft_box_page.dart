import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../../composer/domain/draft_scope.dart';
import '../application/draft_box_controller.dart';
import '../data/draft_cloud_loader.dart';
import '../domain/draft_box_models.dart';

String _shortId(String raw) {
  final value = raw.trim();
  if (value.length <= 8) return value;
  return value.substring(0, 8);
}

String _resolveDraftTitle(
  DraftBoxItem item,
  String? Function(String sessionId)? sessionTitleResolver,
  AppLocalizations l10n,
) {
  final parts = item.parts;
  if (parts.kind == DraftScopeKind.session) {
    final sessionId = parts.sessionId!;
    final resolved = sessionTitleResolver?.call(sessionId);
    if (resolved != null && resolved.trim().isNotEmpty) {
      return resolved.trim();
    }
    return l10n.draftTitleSession(_shortId(sessionId));
  }
  if (parts.kind == DraftScopeKind.newSession) {
    final workspaceId = parts.workspaceId ?? '';
    if (workspaceId.isNotEmpty) {
      return l10n.draftTitleNewSession(_shortId(workspaceId));
    }
    return l10n.draftTitleNewSessionPlain;
  }
  final cloudTitle = item.cloudTitle;
  if (cloudTitle != null && cloudTitle.trim().isNotEmpty) {
    return cloudTitle.trim();
  }
  return l10n.draftTitleFallback(_shortId(item.scopeKey));
}

void _applyIncludeArchived(DraftBoxController controller, bool value) {
  controller.setIncludeArchived(value);
}

Future<void> _confirmAndDeleteDraft(
  BuildContext context,
  DraftBoxController controller,
  DraftBoxItem item,
) async {
  final l10n = L10n.of(context);
  final isSharedLocal = item.isShared && !item.isCloudOnly;
  final content = item.isCloudOnly
      ? l10n.draftDeleteCloudOnlyBody
      : isSharedLocal
      ? l10n.draftDeleteSharedBody
      : l10n.draftDeleteBody;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        isSharedLocal ? l10n.draftRemoveSharedTitle : l10n.draftDeleteTitle,
      ),
      content: Text(content),
      actions: [
        TextButton(
          key: const Key('draft-delete-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('draft-delete-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            isSharedLocal ? l10n.draftRemoveLocalOnly : l10n.commonDelete,
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  final ok = await controller.deleteDraft(item);
  if (!context.mounted) return;
  if (!ok) {
    final message =
        controller.lastDeleteError ?? L10n.of(context).draftDeleteFailed;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// 草稿箱列表页（手机单列 / 平板内容最大宽 900 居中）。
class DraftBoxPage extends StatefulWidget {
  const DraftBoxPage({
    super.key,
    required this.controller,
    required this.onOpenDraft,
    this.onNewDraft,
    this.sessionTitleResolver,
  }) : _disposeController = false;

  const DraftBoxPage._({
    super.key,
    required this.controller,
    required this.onOpenDraft,
    this.onNewDraft,
    this.sessionTitleResolver,
    required bool disposeController,
    // ignore: prefer_initializing_formals
  }) : _disposeController = disposeController;

  /// 便利工厂：显式传入依赖由页面自建并持有 [DraftBoxController]。
  factory DraftBoxPage.fromDependencies({
    Key? key,
    required AppDatabase database,
    required String hostId,
    required String ownerUserKey,
    required void Function(DraftBoxItem item, DraftScope draftScope)
    onOpenDraft,
    VoidCallback? onNewDraft,
    String? Function(String sessionId)? sessionTitleResolver,
    DraftCloudLoader? cloudDraftsLoader,
    Future<void> Function(String scopeKey)? onCloudRoomCleanup,
    DateTime Function()? clock,
    bool includeArchived = false,
  }) {
    return DraftBoxPage._(
      key: key,
      controller: DraftBoxController(
        draftsRepo: DraftRepository(database),
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        cloudDraftsLoader: cloudDraftsLoader,
        onCloudRoomCleanup: onCloudRoomCleanup,
        clock: clock,
        includeArchived: includeArchived,
      ),
      onOpenDraft: onOpenDraft,
      onNewDraft: onNewDraft,
      sessionTitleResolver: sessionTitleResolver,
      disposeController: true,
    );
  }

  final DraftBoxController controller;

  /// 点击草稿条目回调：携带合并视图与供 Composer 直接使用的 [DraftScope]。
  final void Function(DraftBoxItem item, DraftScope draftScope) onOpenDraft;
  final VoidCallback? onNewDraft;
  final String? Function(String sessionId)? sessionTitleResolver;
  final bool _disposeController;

  @override
  State<DraftBoxPage> createState() => _DraftBoxPageState();
}

class _DraftBoxPageState extends State<DraftBoxPage> {
  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  void _maybeLoad() {
    final controller = widget.controller;
    if (!controller.hasLoaded && !controller.isLoading) {
      unawaited(controller.load());
    }
  }

  @override
  void dispose() {
    if (widget._disposeController) widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => MuseScaffold(
        headerActions: [
          MusePlainIconButton(
            key: const Key('draft-box-refresh'),
            icon: Icons.refresh,
            tooltip: l10n.draftRefresh,
            onPressed: widget.controller.isLoading
                ? null
                : () => unawaited(widget.controller.refresh()),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.navDrafts,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _DraftBoxContent(
                controller: widget.controller,
                onOpenDraft: widget.onOpenDraft,
                onNewDraft: widget.onNewDraft,
                sessionTitleResolver: widget.sessionTitleResolver,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 底部弹窗形态的草稿箱。
class DraftBoxSheet extends StatefulWidget {
  const DraftBoxSheet({
    super.key,
    required this.controller,
    required this.onOpenDraft,
    this.onNewDraft,
    this.sessionTitleResolver,
    this.onClose,
  }) : _disposeController = false;

  const DraftBoxSheet._({
    super.key,
    required this.controller,
    required this.onOpenDraft,
    this.onNewDraft,
    this.sessionTitleResolver,
    this.onClose,
    required bool disposeController,
    // ignore: prefer_initializing_formals
  }) : _disposeController = disposeController;

  factory DraftBoxSheet.fromDependencies({
    Key? key,
    required AppDatabase database,
    required String hostId,
    required String ownerUserKey,
    required void Function(DraftBoxItem item, DraftScope draftScope)
    onOpenDraft,
    VoidCallback? onNewDraft,
    String? Function(String sessionId)? sessionTitleResolver,
    DraftCloudLoader? cloudDraftsLoader,
    Future<void> Function(String scopeKey)? onCloudRoomCleanup,
    DateTime Function()? clock,
    bool includeArchived = false,
    VoidCallback? onClose,
  }) {
    return DraftBoxSheet._(
      key: key,
      controller: DraftBoxController(
        draftsRepo: DraftRepository(database),
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        cloudDraftsLoader: cloudDraftsLoader,
        onCloudRoomCleanup: onCloudRoomCleanup,
        clock: clock,
        includeArchived: includeArchived,
      ),
      onOpenDraft: onOpenDraft,
      onNewDraft: onNewDraft,
      sessionTitleResolver: sessionTitleResolver,
      onClose: onClose,
      disposeController: true,
    );
  }

  final DraftBoxController controller;
  final void Function(DraftBoxItem item, DraftScope draftScope) onOpenDraft;
  final VoidCallback? onNewDraft;
  final String? Function(String sessionId)? sessionTitleResolver;
  final VoidCallback? onClose;
  final bool _disposeController;

  @override
  State<DraftBoxSheet> createState() => _DraftBoxSheetState();
}

class _DraftBoxSheetState extends State<DraftBoxSheet> {
  @override
  void initState() {
    super.initState();
    final controller = widget.controller;
    if (!controller.hasLoaded && !controller.isLoading) {
      unawaited(controller.load());
    }
  }

  @override
  void dispose() {
    if (widget._disposeController) widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => Column(
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.navDrafts,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  key: const Key('draft-box-refresh'),
                  tooltip: l10n.draftRefresh,
                  onPressed: widget.controller.isLoading
                      ? null
                      : () => unawaited(widget.controller.refresh()),
                  icon: const Icon(Icons.refresh),
                ),
                if (widget.onClose != null)
                  IconButton(
                    key: const Key('draft-box-close'),
                    tooltip: l10n.commonClose,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _DraftBoxContent(
              controller: widget.controller,
              onOpenDraft: widget.onOpenDraft,
              onNewDraft: widget.onNewDraft,
              sessionTitleResolver: widget.sessionTitleResolver,
            ),
          ),
        ],
      ),
    );
  }
}

/// 弹出草稿箱底部弹窗。
Future<void> showDraftBoxSheet(
  BuildContext context, {
  required DraftBoxController controller,
  required void Function(DraftBoxItem item, DraftScope draftScope) onOpenDraft,
  VoidCallback? onNewDraft,
  String? Function(String sessionId)? sessionTitleResolver,
  VoidCallback? onClose,
}) {
  final tokens = KimiTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.bgElevated,
    elevation: 0,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(tokens.radiusXl),
      ),
    ),
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.of(sheetContext).size.height * 0.85,
      child: DraftBoxSheet(
        controller: controller,
        onOpenDraft: onOpenDraft,
        onNewDraft: onNewDraft,
        sessionTitleResolver: sessionTitleResolver,
        onClose: onClose ?? () => Navigator.of(sheetContext).maybePop(),
      ),
    ),
  );
}

class _DraftBoxContent extends StatelessWidget {
  const _DraftBoxContent({
    required this.controller,
    required this.onOpenDraft,
    required this.onNewDraft,
    required this.sessionTitleResolver,
  });

  final DraftBoxController controller;
  final void Function(DraftBoxItem item, DraftScope draftScope) onOpenDraft;
  final VoidCallback? onNewDraft;
  final String? Function(String sessionId)? sessionTitleResolver;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildFilterRow(context),
        if (controller.cloudError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                controller.cloudError!,
                key: const Key('draft-box-cloud-error'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: KimiTokens.of(context).warning),
              ),
            ),
          ),
        Expanded(child: _buildBody(context)),
      ],
    );
  }

  Widget _buildFilterRow(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              L10n.of(context).draftShowBoundRecords,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.textSecondary),
            ),
          ),
          Switch(
            key: const Key('draft-box-include-archived-switch'),
            value: controller.includeArchived,
            onChanged: (value) => _applyIncludeArchived(controller, value),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (controller.isLoading && !controller.hasLoaded) {
      return const Center(
        key: Key('draft-box-loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (controller.loadError != null) {
      return _buildErrorState(context);
    }
    final items = controller.items;
    if (items.isEmpty) return _buildEmptyState(context);
    final tokens = KimiTokens.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _buildDismissibleItem(context, tokens, item);
          },
        ),
      ),
    );
  }

  Widget _buildDismissibleItem(
    BuildContext context,
    KimiTokens tokens,
    DraftBoxItem item,
  ) {
    final title = _resolveDraftTitle(
      item,
      sessionTitleResolver,
      L10n.of(context),
    );
    return Dismissible(
      key: ValueKey('draft-dismissible-${item.scopeKey}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.only(right: 24),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: tokens.danger,
          borderRadius: BorderRadius.circular(tokens.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete_outline, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              L10n.of(context).commonDelete,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
      confirmDismiss: (_) async {
        await _confirmAndDeleteDraft(context, controller, item);
        return false;
      },
      child: _DraftCard(
        item: item,
        title: title,
        updatedLabel: formatDraftUpdatedTime(
          item.updatedAtMs,
          now: controller.now(),
        ),
        onTap: () => onOpenDraft(item, item.toDraftScope()),
        onDelete: () =>
            unawaited(_confirmAndDeleteDraft(context, controller, item)),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: tokens.danger),
            const SizedBox(height: 12),
            Text(
              controller.loadError ?? L10n.of(context).draftLoadError,
              key: const Key('draft-box-error'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('draft-box-retry'),
              onPressed: () => unawaited(controller.load()),
              icon: const Icon(Icons.refresh),
              label: Text(L10n.of(context).commonRetry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          key: const Key('draft-box-empty'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 56,
              color: tokens.textTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              L10n.of(context).draftEmptyTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              L10n.of(context).draftEmptySubtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
            if (onNewDraft != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('draft-box-new-draft'),
                onPressed: onNewDraft,
                icon: const Icon(Icons.note_add_outlined),
                label: Text(L10n.of(context).draftNewDraft),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.item,
    required this.title,
    required this.updatedLabel,
    required this.onTap,
    required this.onDelete,
  });

  final DraftBoxItem item;
  final String title;
  final String updatedLabel;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final parts = item.parts;
    final IconData leadingIcon;
    if (parts.kind == DraftScopeKind.newSession) {
      leadingIcon = Icons.note_add_outlined;
    } else if (parts.isSideChat) {
      leadingIcon = Icons.forum_outlined;
    } else if (parts.kind == DraftScopeKind.session) {
      leadingIcon = Icons.chat_bubble_outline;
    } else {
      leadingIcon = Icons.description_outlined;
    }

    final chips = <Widget>[
      if (parts.kind == DraftScopeKind.newSession)
        _DraftTag(
          label: l10n.draftTagUnsent,
          foreground: tokens.brand,
          background: tokens.brandSoft,
          key: ValueKey('draft-tag-unsent-${item.scopeKey}'),
        ),
      if (parts.isSideChat)
        _DraftTag(
          label: l10n.draftTagSideChat,
          foreground: tokens.textSecondary,
          background: tokens.bgSurface,
          key: ValueKey('draft-tag-sidechat-${item.scopeKey}'),
        ),
      if (item.isShared)
        _DraftTag(
          label: l10n.draftTagShared,
          foreground: tokens.thinking,
          background: tokens.mentionSkillBg,
          key: ValueKey('draft-tag-shared-${item.scopeKey}'),
        ),
      if (item.isCloudOnly)
        _DraftTag(
          label: l10n.draftTagCloud,
          foreground: tokens.brand,
          background: tokens.brandSoft,
          key: ValueKey('draft-tag-cloud-${item.scopeKey}'),
        ),
      if (item.isArchivedBound)
        _DraftTag(
          label: l10n.draftTagBound,
          foreground: tokens.textSecondary,
          background: tokens.bgSurface,
          key: ValueKey('draft-tag-archived-${item.scopeKey}'),
        ),
      if (item.configLabel != null && item.configLabel!.isNotEmpty)
        _DraftTag(
          label: item.configLabel!,
          foreground: tokens.textSecondary,
          background: tokens.bgSurface,
          key: ValueKey('draft-tag-config-${item.scopeKey}'),
        ),
      if (item.attachmentCount > 0)
        _DraftTag(
          key: ValueKey('draft-attachment-count-${item.scopeKey}'),
          foreground: tokens.textSecondary,
          background: tokens.bgSurface,
          leading: Icon(
            Icons.attach_file,
            size: 13,
            color: tokens.textSecondary,
          ),
          label: '${item.attachmentCount}',
        ),
    ];

    return Card(
      key: ValueKey('draft-card-${item.scopeKey}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: tokens.bgElevated,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('draft-open-${item.scopeKey}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: parts.kind == DraftScopeKind.newSession
                      ? tokens.brandSoft
                      : tokens.bgSurface,
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                ),
                child: Icon(
                  leadingIcon,
                  color: parts.kind == DraftScopeKind.newSession
                      ? tokens.brand
                      : tokens.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (item.hasPreview)
                      Text(
                        item.preview,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      )
                    else
                      Text(
                        l10n.draftEmptyWithAttachments,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textTertiary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 4, children: chips),
                    ],
                    if (updatedLabel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        updatedLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('draft-delete-${item.scopeKey}'),
                tooltip: item.isShared
                    ? l10n.draftRemoveSharedTooltip
                    : l10n.draftDeleteTooltip,
                onPressed: onDelete,
                icon: Icon(Icons.delete_outline, color: tokens.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftTag extends StatelessWidget {
  const _DraftTag({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.leading,
  });

  final String label;
  final Color foreground;
  final Color background;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?leading,
          if (leading != null) const SizedBox(width: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
