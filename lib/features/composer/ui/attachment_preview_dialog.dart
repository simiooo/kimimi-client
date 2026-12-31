import 'dart:io';

import 'package:go_router/go_router.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/draft_file_store.dart';
import '../domain/composer_models.dart';

typedef AttachmentActionCallback = Future<void> Function(String attId);

/// 弹出全屏图片查看器：双指缩放、双击缩放切换、左右翻页、底部管理操作（删除/编辑/恢复原图）。
Future<void> showAttachmentPreviewDialog(
  BuildContext context, {
  required List<ComposerAttachment> attachments,
  required DraftFileStore fileStore,
  int initialIndex = 0,
  AttachmentActionCallback? onDelete,
  Future<void> Function(ComposerAttachment attachment)? onEdit,
  AttachmentActionCallback? onRestoreOriginal,
  List<ComposerAttachment> Function()? attachmentsResolver,
}) {
  if (attachments.isEmpty) return Future<void>.value();
  final safeIndex = initialIndex.clamp(0, attachments.length - 1);
  final dialog = AttachmentPreviewDialog(
    attachments: attachments,
    fileStore: fileStore,
    initialIndex: safeIndex,
    onDelete: onDelete,
    onEdit: onEdit,
    onRestoreOriginal: onRestoreOriginal,
    attachmentsResolver: attachmentsResolver,
  );
  if (GoRouter.maybeOf(context) != null) {
    return context.push<void>('/image-preview', extra: dialog);
  }
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (_) => AttachmentPreviewDialog(
      attachments: attachments,
      fileStore: fileStore,
      initialIndex: safeIndex,
      onDelete: onDelete,
      onEdit: onEdit,
      onRestoreOriginal: onRestoreOriginal,
      attachmentsResolver: attachmentsResolver,
    ),
    useRootNavigator: true,
  );
}

class AttachmentPreviewDialog extends StatefulWidget {
  const AttachmentPreviewDialog({
    super.key,
    required this.attachments,
    required this.fileStore,
    this.initialIndex = 0,
    this.onDelete,
    this.onEdit,
    this.onRestoreOriginal,
    this.attachmentsResolver,
  });

  final List<ComposerAttachment> attachments;
  final DraftFileStore fileStore;
  final int initialIndex;
  final AttachmentActionCallback? onDelete;
  final Future<void> Function(ComposerAttachment attachment)? onEdit;
  final AttachmentActionCallback? onRestoreOriginal;
  final List<ComposerAttachment> Function()? attachmentsResolver;

  @override
  State<AttachmentPreviewDialog> createState() =>
      _AttachmentPreviewDialogState();
}

class _AttachmentPreviewDialogState extends State<AttachmentPreviewDialog> {
  late final PageController _pageController;
  late List<ComposerAttachment> _items;
  late int _index;
  final Map<String, TransformationController> _transforms =
      <String, TransformationController>{};
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    final all = widget.attachments;
    final tapped = all[widget.initialIndex.clamp(0, all.length - 1)].attId;
    _items = all.where((a) => a.isImage).toList(growable: false);
    final foundIndex = _items.indexWhere((a) => a.attId == tapped);
    _index = foundIndex >= 0
        ? foundIndex
        : _items.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, _items.length - 1);
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final c in _transforms.values) {
      c.dispose();
    }
    _transforms.clear();
    super.dispose();
  }

  TransformationController _transformFor(String attId) {
    return _transforms.putIfAbsent(attId, TransformationController.new);
  }

  Future<File> _fileFor(ComposerAttachment attachment) {
    return widget.fileStore.resolveFile(attachment.effectiveLocalRelPath);
  }

  void _toggleZoom(String attId) {
    final controller = _transformFor(attId);
    final current = controller.value.getMaxScaleOnAxis();
    if (current > 1.05) {
      controller.value = Matrix4.identity();
    } else {
      controller.value = Matrix4.diagonal3Values(2.5, 2.5, 1);
    }
  }

  List<ComposerAttachment> _freshItems() {
    final resolved = widget.attachmentsResolver?.call() ?? _items;
    return resolved.where((a) => a.isImage).toList(growable: false);
  }

  void _replaceItems(List<ComposerAttachment> next, int preferredIndex) {
    final liveIds = next.map((e) => e.attId).toSet();
    _transforms.removeWhere((key, controller) {
      if (liveIds.contains(key)) return false;
      controller.dispose();
      return true;
    });
    setState(() {
      _items = next;
      _index = preferredIndex.clamp(0, next.isEmpty ? 0 : next.length - 1);
    });
    if (next.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients || _items.isEmpty) return;
        final target = _index.clamp(0, _items.length - 1);
        try {
          if ((_pageController.page ?? _index.toDouble()).round() != target) {
            _pageController.jumpToPage(target);
          }
        } catch (_) {}
      });
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _actionBusy = false);
      return;
    }
    if (!mounted) return;
    setState(() => _actionBusy = false);
  }

  Future<void> _handleDelete(String attId) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await widget.onDelete?.call(attId);
    } catch (_) {
      if (mounted) setState(() => _actionBusy = false);
      return;
    }
    if (!mounted) return;
    final next = _freshItems()
        .where((item) => item.attId != attId)
        .toList(growable: false);
    final preferred = next.isEmpty
        ? 0
        : (_index < next.length ? _index : next.length - 1);
    _replaceItems(next, preferred);
    if (!mounted) return;
    if (next.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _actionBusy = false);
  }

  Future<void> _handleEdit(ComposerAttachment current) async {
    final callback = widget.onEdit;
    if (callback == null || _actionBusy) return;
    await _runAction(() => callback(current));
    if (!mounted) return;
    final next = _freshItems();
    if (next.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    final idx = next.indexWhere((a) => a.attId == current.attId);
    _replaceItems(next, idx >= 0 ? idx : _index);
  }

  Future<void> _handleRestore(String attId) async {
    final callback = widget.onRestoreOriginal;
    if (callback == null || _actionBusy) return;
    await _runAction(() => callback(attId));
    if (!mounted) return;
    final next = _freshItems();
    if (next.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    final idx = next.indexWhere((a) => a.attId == attId);
    _replaceItems(next, idx >= 0 ? idx : _index);
  }

  Future<void> _confirmDelete(BuildContext context, String attId) async {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.compAttDeleteTitle),
        content: Text(l10n.compAttDeleteBody),
        actions: <Widget>[
          TextButton(
            key: const Key('attachment-preview-delete-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('attachment-preview-delete-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
      useRootNavigator: true,
    );
    if (confirmed == true && mounted) {
      await _handleDelete(attId);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: IconButton(
              key: const Key('attachment-preview-close'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
        ),
      );
    }
    final safeIndex = _index.clamp(0, _items.length - 1);
    final current = _items[safeIndex];
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: PageView.builder(
                key: const Key('attachment-preview-page-view'),
                controller: _pageController,
                itemCount: _items.length,
                onPageChanged: (value) {
                  if (mounted) setState(() => _index = value);
                },
                itemBuilder: (context, index) {
                  final attachment = _items[index];
                  return KeyedSubtree(
                    key: ValueKey('preview-page-${attachment.attId}'),
                    child: _buildPage(attachment),
                  );
                },
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      key: const Key('attachment-preview-close'),
                      onPressed: _actionBusy
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        current.displayName,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    if (_items.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 14, left: 8),
                        child: Text(
                          '${safeIndex + 1}/${_items.length}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: const Color(0xFF222222).withValues(alpha: 0.88),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (_actionBusy)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        )
                      else ...<Widget>[
                        if (current.isImage &&
                            current.originalLocalPath.isNotEmpty &&
                            widget.onEdit != null)
                          _ViewerAction(
                            key: Key('attachment-edit-${current.attId}'),
                            icon: Icons.edit_outlined,
                            tooltip: L10n.of(context).compEditImage,
                            color: Colors.white,
                            onTap: () => _handleEdit(current),
                          ),
                        if (current.hasEditedImage &&
                            widget.onRestoreOriginal != null)
                          _ViewerAction(
                            key: Key('attachment-restore-${current.attId}'),
                            icon: Icons.restore,
                            tooltip: L10n.of(context).compRestoreOriginalImage,
                            color: Colors.white,
                            onTap: () => _handleRestore(current.attId),
                          ),
                        if (widget.onDelete != null)
                          _ViewerAction(
                            key: const Key('attachment-preview-delete'),
                            icon: Icons.delete_outline,
                            label: L10n.of(context).commonDelete,
                            tooltip: L10n.of(context).compAttDeleteAttachment,
                            color: const Color(0xFFFF7070),
                            onTap: () => _confirmDelete(context, current.attId),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage(ComposerAttachment attachment) {
    if (attachment.effectiveLocalRelPath.isEmpty) {
      return _MissingPreview(attachment: attachment);
    }
    return FutureBuilder<File>(
      future: _fileFor(attachment),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (snapshot.hasError || (file != null && !file.existsSync())) {
          return _MissingPreview(attachment: attachment);
        }
        if (file == null) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 56, 0, 76),
          child: GestureDetector(
            onDoubleTap: () => _toggleZoom(attachment.attId),
            child: InteractiveViewer(
              key: const Key('attachment-preview-viewer'),
              transformationController: _transformFor(attachment.attId),
              minScale: 1,
              maxScale: 6,
              child: Center(
                child: Image.file(
                  file,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      _MissingPreview(attachment: attachment),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ViewerAction extends StatelessWidget {
  const _ViewerAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
    this.label,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: color),
              if (label != null) ...<Widget>[
                const SizedBox(width: 5),
                Text(
                  label!,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MissingPreview extends StatelessWidget {
  const _MissingPreview({required this.attachment});

  final ComposerAttachment attachment;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.broken_image_outlined,
            size: 64,
            color: Colors.white54,
          ),
          const SizedBox(height: 12),
          Text(
            L10n.of(context)
                .compLocalFileCleanedWithName(attachment.displayName),
            style: const TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
