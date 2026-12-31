import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../data/draft_file_store.dart';
import '../domain/composer_models.dart';

/// 输入框附件流式展示：Wrap 自动换行、容器最大宽度受限，内部文本一律单行不换行。
/// 图片为方形缩略图（点开大图查看器），非图片为紧凑单行芯片（点开详情/管理弹层）。
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({
    super.key,
    required this.attachments,
    required this.fileStore,
    required this.onRemove,
    required this.onRetry,
    required this.onPreview,
    required this.onEditImage,
    required this.onRestoreOriginal,
    this.maxContainerWidth = 520,
    this.maxContainerHeight = 216,
  });

  final List<ComposerAttachment> attachments;
  final DraftFileStore fileStore;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onRetry;
  final void Function(ComposerAttachment attachment, int index) onPreview;
  final ValueChanged<ComposerAttachment> onEditImage;
  final ValueChanged<ComposerAttachment> onRestoreOriginal;
  final double maxContainerWidth;
  final double maxContainerHeight;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final cap = math.min(
          maxContainerWidth,
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : maxContainerWidth,
        );
        return Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: cap,
              maxHeight: maxContainerHeight,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.zero,
              child: Wrap(
                key: const Key('composer-attachment-strip'),
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (var i = 0; i < attachments.length; i++)
                    if (attachments[i].isImage)
                      _ImageThumbTile(
                        attachment: attachments[i],
                        fileStore: fileStore,
                        onTap: () => onPreview(attachments[i], i),
                        onRetry: () => onRetry(attachments[i].attId),
                      )
                    else
                      _FileChipTile(
                        attachment: attachments[i],
                        onTap: () => onPreview(attachments[i], i),
                        onRetry: () => onRetry(attachments[i].attId),
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ImageThumbTile extends StatelessWidget {
  const _ImageThumbTile({
    required this.attachment,
    required this.fileStore,
    required this.onTap,
    required this.onRetry,
  });

  final ComposerAttachment attachment;
  final DraftFileStore fileStore;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(20),
    );
    final rel =
        attachment.thumbLocalPath != null &&
            attachment.thumbLocalPath!.isNotEmpty
        ? attachment.thumbLocalPath!
        : attachment.effectiveLocalRelPath;
    return GestureDetector(
      key: Key('attachment-card-${attachment.attId}'),
      onTap: onTap,
      child: SizedBox(
        width: 88,
        height: 88,
        child: Material(
          color: tokens.bgMuted,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (rel.isNotEmpty)
                _LocalImageThumb(fileStore: fileStore, relativePath: rel)
              else
                Container(
                  color: tokens.bgMuted,
                  child: Icon(
                    Icons.image_outlined,
                    color: tokens.textTertiary,
                    size: 26,
                  ),
                ),
              if (attachment.isUploading)
                Positioned.fill(
                  key: Key('attachment-loading-overlay-${attachment.attId}'),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.26),
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              if (attachment.isUploading)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    key: Key('attachment-progress-${attachment.attId}'),
                    value: attachment.uploadProgress,
                    minHeight: 3,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(tokens.brand),
                  ),
                ),
              if (attachment.hasUploadError)
                Positioned(
                  left: 4,
                  top: 4,
                  child: _MiniActionBadge(
                    key: Key('attachment-retry-${attachment.attId}'),
                    icon: Icons.refresh_rounded,
                    color: tokens.danger,
                    onTap: onRetry,
                  ),
                ),
              if (attachment.isMissingLocal)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: tokens.bgElevated.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 14,
                      color: tokens.warning,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileChipTile extends StatelessWidget {
  const _FileChipTile({
    required this.attachment,
    required this.onTap,
    required this.onRetry,
  });

  final ComposerAttachment attachment;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return GestureDetector(
      key: Key('attachment-card-${attachment.attId}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 208),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            color: tokens.bgMuted,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Icon(
                attachment.isVideo
                    ? Icons.videocam_outlined
                    : Icons.insert_drive_file_outlined,
                size: 18,
                color: tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  attachment.displayName,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (attachment.isUploading ||
                  attachment.hasUploadError ||
                  attachment.isMissingLocal) ...<Widget>[
                const SizedBox(width: 8),
                if (attachment.isUploading)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      key: Key('attachment-progress-${attachment.attId}'),
                      value: attachment.uploadProgress,
                      strokeWidth: 2,
                      color: tokens.brand,
                    ),
                  )
                else if (attachment.hasUploadError)
                  GestureDetector(
                    key: Key('attachment-retry-${attachment.attId}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onRetry,
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: Icon(
                          Icons.refresh_rounded,
                          size: 17,
                          color: tokens.danger,
                        ),
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: tokens.warning,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniActionBadge extends StatelessWidget {
  const _MiniActionBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }
}

class _LocalImageThumb extends StatelessWidget {
  const _LocalImageThumb({required this.fileStore, required this.relativePath});

  final DraftFileStore fileStore;
  final String relativePath;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return FutureBuilder<File>(
      future: fileStore.resolveFile(relativePath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (snapshot.hasError || (file != null && !file.existsSync())) {
          return _BrokenThumb(tokens: tokens);
        }
        if (file == null) {
          return Container(color: tokens.bgMuted);
        }
        return Image.file(
          file,
          fit: BoxFit.cover,
          cacheWidth: 264,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => _BrokenThumb(tokens: tokens),
        );
      },
    );
  }
}

class _BrokenThumb extends StatelessWidget {
  const _BrokenThumb({required this.tokens});

  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: tokens.bgMuted,
      child: Icon(
        Icons.broken_image_outlined,
        color: tokens.textTertiary,
        size: 24,
      ),
    );
  }
}
