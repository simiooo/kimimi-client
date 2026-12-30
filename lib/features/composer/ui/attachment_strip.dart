import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/draft_file_store.dart';
import '../domain/composer_models.dart';

/// 输入框横滑附件条。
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
  });

  final List<ComposerAttachment> attachments;
  final DraftFileStore fileStore;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onRetry;
  final void Function(ComposerAttachment attachment, int index) onPreview;
  final ValueChanged<ComposerAttachment> onEditImage;
  final ValueChanged<ComposerAttachment> onRestoreOriginal;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 104,
      child: ListView.separated(
        key: const Key('composer-attachment-strip'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final attachment = attachments[index];
          return _AttachmentCard(
            attachment: attachment,
            fileStore: fileStore,
            index: index,
            onRemove: () => onRemove(attachment.attId),
            onRetry: () => onRetry(attachment.attId),
            onTap: () => onPreview(attachment, index),
            onEditImage: () => onEditImage(attachment),
            onRestoreOriginal: () => onRestoreOriginal(attachment),
          );
        },
      ),
    );
  }
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.attachment,
    required this.fileStore,
    required this.index,
    required this.onRemove,
    required this.onRetry,
    required this.onTap,
    required this.onEditImage,
    required this.onRestoreOriginal,
  });

  final ComposerAttachment attachment;
  final DraftFileStore fileStore;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback onRetry;
  final VoidCallback onTap;
  final VoidCallback onEditImage;
  final VoidCallback onRestoreOriginal;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final isImage = attachment.isImage;
    return GestureDetector(
      key: Key('attachment-card-${attachment.attId}'),
      onTap: onTap,
      child: Container(
        width: isImage ? 104 : 168,
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          borderRadius: BorderRadius.circular(tokens.radiusLg),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (isImage && attachment.effectiveLocalRelPath.isNotEmpty)
                    _LocalImageThumb(
                      fileStore: fileStore,
                      relativePath: attachment.effectiveLocalRelPath,
                    )
                  else
                    Container(
                      color: tokens.bgMuted,
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            attachment.isVideo
                                ? Icons.videocam_outlined
                                : Icons.insert_drive_file_outlined,
                            color: tokens.textSecondary,
                            size: 24,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            attachment.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: tokens.fontXs,
                              color: tokens.textPrimary,
                            ),
                          ),
                          Text(
                            formatFileSize(attachment.size),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: tokens.fontXs - 1,
                              color: tokens.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (attachment.isUploading)
                    Positioned.fill(
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: 0.24),
                        child: Center(
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              key: Key(
                                'attachment-loading-overlay-${attachment.attId}',
                              ),
                              strokeWidth: 2.6,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: _MiniIconButton(
                      key: Key('attachment-delete-${attachment.attId}'),
                      icon: Icons.close,
                      color: tokens.danger,
                      onTap: onRemove,
                    ),
                  ),
                  if (isImage)
                    Positioned(
                      top: 2,
                      left: 2,
                      child: _MiniIconButton(
                        key: Key('attachment-edit-${attachment.attId}'),
                        icon: Icons.edit_outlined,
                        color: tokens.brand,
                        onTap: onEditImage,
                      ),
                    ),
                  if (isImage && attachment.hasEditedImage)
                    Positioned(
                      bottom: 2,
                      left: 2,
                      child: _MiniIconButton(
                        key: Key('attachment-restore-${attachment.attId}'),
                        icon: Icons.restore,
                        color: tokens.textSecondary,
                        onTap: onRestoreOriginal,
                      ),
                    ),
                ],
              ),
            ),
            _StatusBar(attachment: attachment, onRetry: onRetry),
          ],
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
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
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xCCFFFFFF),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: color),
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

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.attachment, required this.onRetry});

  final ComposerAttachment attachment;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    if (attachment.isUploading) {
      return Container(
        height: 4,
        color: tokens.borderSubtle,
        child: LinearProgressIndicator(
          key: Key('attachment-progress-${attachment.attId}'),
          value: attachment.uploadProgress,
          minHeight: 4,
          backgroundColor: tokens.borderSubtle,
          valueColor: AlwaysStoppedAnimation<Color>(tokens.brand),
        ),
      );
    }
    if (attachment.hasUploadError) {
      return Container(
        height: 22,
        color: tokens.danger.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: <Widget>[
            Icon(Icons.error_outline, size: 12, color: tokens.danger),
            const SizedBox(width: 2),
            Expanded(
              child: Text(
                l10n.compUploadFailed,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontXs - 2,
                  color: tokens.danger,
                ),
              ),
            ),
            GestureDetector(
              key: Key('attachment-retry-${attachment.attId}'),
              onTap: onRetry,
              child: Text(
                l10n.compRetryUpload,
                style: TextStyle(
                  fontSize: tokens.fontXs - 2,
                  color: tokens.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (attachment.isMissingLocal) {
      return Container(
        height: 22,
        color: tokens.warning.withValues(alpha: 0.12),
        alignment: Alignment.center,
        child: Text(
          l10n.compLocalFileCleaned,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: tokens.fontXs - 2, color: tokens.warning),
        ),
      );
    }
    return const SizedBox(height: 4);
  }
}
