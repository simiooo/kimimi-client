import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../data/draft_file_store.dart';
import '../domain/composer_models.dart';

/// 弹出全屏大图/附件预览（双指缩放 InteractiveViewer + PageView 翻页）。
Future<void> showAttachmentPreviewDialog(
  BuildContext context, {
  required List<ComposerAttachment> attachments,
  required DraftFileStore fileStore,
  int initialIndex = 0,
}) {
  if (attachments.isEmpty) return Future<void>.value();
  final safeIndex = initialIndex.clamp(0, attachments.length - 1);
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (_) => AttachmentPreviewDialog(
      attachments: attachments,
      fileStore: fileStore,
      initialIndex: safeIndex,
    ),
  );
}

class AttachmentPreviewDialog extends StatefulWidget {
  const AttachmentPreviewDialog({
    super.key,
    required this.attachments,
    required this.fileStore,
    this.initialIndex = 0,
  });

  final List<ComposerAttachment> attachments;
  final DraftFileStore fileStore;
  final int initialIndex;

  @override
  State<AttachmentPreviewDialog> createState() =>
      _AttachmentPreviewDialogState();
}

class _AttachmentPreviewDialogState extends State<AttachmentPreviewDialog> {
  late final PageController _pageController;
  late int _index;
  final Map<String, Future<File>> _fileFutures = <String, Future<File>>{};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<File> _fileFor(ComposerAttachment attachment) {
    return _fileFutures.putIfAbsent(
      attachment.attId,
      () => widget.fileStore.resolveFile(attachment.effectiveLocalRelPath),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.attachments[_index];
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(
                  key: const Key('attachment-preview-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
                Expanded(
                  child: Text(
                    current.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
                if (widget.attachments.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      '${_index + 1}/${widget.attachments.length}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: PageView.builder(
                key: const Key('attachment-preview-page-view'),
                controller: _pageController,
                itemCount: widget.attachments.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (context, index) {
                  final attachment = widget.attachments[index];
                  if (!attachment.isImage ||
                      attachment.effectiveLocalRelPath.isEmpty) {
                    return _NonImagePreview(attachment: attachment);
                  }
                  return FutureBuilder<File>(
                    future: _fileFor(attachment),
                    builder: (context, snapshot) {
                      final file = snapshot.data;
                      if (snapshot.hasError ||
                          (snapshot.hasData && !file!.existsSync())) {
                        return _MissingPreview(attachment: attachment);
                      }
                      if (file == null) {
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      }
                      return InteractiveViewer(
                        key: const Key('attachment-preview-viewer'),
                        minScale: 1,
                        maxScale: 5,
                        child: Center(
                          child: Image.file(
                            file,
                            errorBuilder: (_, _, _) =>
                                _MissingPreview(attachment: attachment),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NonImagePreview extends StatelessWidget {
  const _NonImagePreview({required this.attachment});

  final ComposerAttachment attachment;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.insert_drive_file, size: 64, color: Colors.white70),
          const SizedBox(height: 12),
          Text(
            attachment.displayName,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            formatFileSize(attachment.size),
            style: const TextStyle(color: Colors.white70),
          ),
        ],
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
