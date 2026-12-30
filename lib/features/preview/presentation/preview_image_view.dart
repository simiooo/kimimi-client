import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_paths.dart';
import '../state/preview_session_controller.dart';
import 'preview_widgets.dart';

class PreviewImageView extends StatefulWidget {
  const PreviewImageView({
    super.key,
    required this.controller,
    required this.tab,
  });

  final PreviewSessionController controller;
  final PreviewTab tab;

  @override
  State<PreviewImageView> createState() => _PreviewImageViewState();
}

class _PreviewImageViewState extends State<PreviewImageView> {
  final TransformationController _transformationController =
      TransformationController();

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if (scale > 1.05) {
      _transformationController.value = Matrix4.identity();
    } else {
      _transformationController.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final manifest = widget.tab.manifest;
    if (manifest == null) return const PreviewLoadingSkeleton();
    final vs = widget.tab.viewState;
    final bytes = vs.imageBytes;

    if (vs.isLoadingImage && bytes == null) {
      return Center(
        key: const ValueKey('preview-image-loading'),
        child: Container(
          width: 240,
          height: 180,
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            border: Border.all(color: tokens.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  value: 0.35,
                  color: tokens.brand,
                ),
              ),
              SizedBox(height: tokens.space2),
              Text(
                l10n.prevLoadingImage,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontSm,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (bytes == null || bytes.isEmpty) {
      final message = vs.imageError ?? l10n.prevImageLoadFailed;
      return Center(
        key: const ValueKey('preview-image-error'),
        child: Padding(
          padding: EdgeInsets.all(tokens.space5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.broken_image_outlined, size: 42, color: tokens.danger),
              SizedBox(height: tokens.space3),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontSm,
                ),
              ),
              SizedBox(height: tokens.space3),
              OutlinedButton.icon(
                key: const ValueKey('preview-image-retry-button'),
                onPressed: () {
                  widget.controller.retryContent();
                },
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(l10n.commonRetry),
              ),
            ],
          ),
        ),
      );
    }

    final artifact = manifest.artifacts.primaryImage;
    final fileName = previewFileNameForTarget(widget.tab.target);
    final width = vs.imageWidth ?? artifact?.width;
    final height = vs.imageHeight ?? artifact?.height;
    final size = artifact?.size ?? manifest.size;
    final mime = (vs.imageMime ?? artifact?.mime ?? manifest.mime ?? '')
        .toLowerCase();
    final isSvg = mime.contains('svg');

    return Column(
      children: <Widget>[
        Container(
          key: const ValueKey('preview-image-info'),
          width: double.infinity,
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: tokens.space3,
            vertical: tokens.space2,
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.image_outlined, size: 16, color: tokens.textSecondary),
              SizedBox(width: tokens.space2),
              Expanded(
                child: Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (width != null &&
                  height != null &&
                  width > 0 &&
                  height > 0) ...[
                SizedBox(width: tokens.space2),
                Text(
                  '$width×$height',
                  key: const ValueKey('preview-image-dimensions'),
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: tokens.fontXs,
                  ),
                ),
              ],
              SizedBox(width: tokens.space2),
              Text(
                formatFileSize(size),
                key: const ValueKey('preview-image-size'),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontXs,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ColoredBox(
            color: tokens.bgMuted,
            child: GestureDetector(
              key: const ValueKey('preview-image-gesture'),
              behavior: HitTestBehavior.opaque,
              onDoubleTap: _toggleZoom,
              child: SizedBox.expand(
                child: InteractiveViewer(
                  key: const ValueKey('preview-image-viewer'),
                  transformationController: _transformationController,
                  minScale: 0.5,
                  maxScale: 8.0,
                  panEnabled: true,
                  scaleEnabled: true,
                  child: Center(
                    child: isSvg
                        ? SvgPicture.memory(bytes, fit: BoxFit.contain)
                        : Image.memory(
                            bytes,
                            key: const ValueKey('preview-image-bytes'),
                            gaplessPlayback: true,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return _decodeErrorBox(context, tokens);
                            },
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _decodeErrorBox(BuildContext context, KimiTokens tokens) {
    final l10n = L10n.of(context);
    return Container(
      key: const ValueKey('preview-image-decode-error'),
      padding: EdgeInsets.all(tokens.space4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.broken_image_outlined, size: 42, color: tokens.danger),
          SizedBox(height: tokens.space2),
          Text(
            l10n.prevImageDecodeFailed,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: tokens.fontSm,
            ),
          ),
          SizedBox(height: tokens.space2),
          OutlinedButton(
            key: const ValueKey('preview-image-retry-button'),
            onPressed: () {
              widget.controller.retryContent();
            },
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    );
  }
}
