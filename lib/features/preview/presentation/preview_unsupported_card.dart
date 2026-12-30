import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../domain/preview_models.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_paths.dart';
import '../state/preview_session_controller.dart';
import 'preview_widgets.dart';

typedef PreviewArtifactCallback = void Function(String url, String name);

/// Office / CAD / PDF / 二进制 / 未知 kind / 缺少渲染插件时的统一占位卡。
class PreviewUnsupportedCard extends StatefulWidget {
  const PreviewUnsupportedCard({
    super.key,
    required this.controller,
    required this.tab,
    this.onDownloadFile,
    this.onOpenExternal,
    this.onRetry,
    this.titleOverride,
    this.messageOverride,
  });

  final PreviewSessionController controller;
  final PreviewTab tab;
  final PreviewArtifactCallback? onDownloadFile;
  final PreviewArtifactCallback? onOpenExternal;
  final VoidCallback? onRetry;
  final String? titleOverride;
  final String? messageOverride;

  @override
  State<PreviewUnsupportedCard> createState() => _PreviewUnsupportedCardState();
}

class _PreviewUnsupportedCardState extends State<PreviewUnsupportedCard> {
  String? _status;
  bool _downloading = false;

  Future<void> _handleDownload(
    PreviewManifestModel manifest,
    String name,
  ) async {
    final url = manifest.artifacts.download?.url ?? '';
    if (widget.onDownloadFile != null) {
      widget.onDownloadFile!(url, name);
      return;
    }
    if (url.trim().isEmpty) {
      setState(() => _status = L10n.of(context).prevNoDownloadable);
      return;
    }
    setState(() {
      _downloading = true;
      _status = L10n.of(context).prevDownloading;
    });
    try {
      final bytes = await widget.controller.downloadCurrentFile();
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _status = L10n.of(context).prevDownloaded(formatFileSize(bytes.length));
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _status = mapPreviewError(error).message;
      });
    }
  }

  void _handleOpenExternal(PreviewManifestModel manifest, String name) {
    final url =
        manifest.artifacts.download?.url ?? widget.tab.target.source.url ?? '';
    if (widget.onOpenExternal != null) {
      widget.onOpenExternal!(url, name);
      return;
    }
    setState(() => _status = L10n.of(context).prevReadyInOtherApp);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final manifest = widget.tab.manifest;
    if (manifest == null) return const PreviewLoadingSkeleton();
    final target = widget.tab.target;
    final fileName =
        widget.titleOverride ??
        previewFileNameForTarget(target, fallback: l10n.prevUntitledFile);
    final size = manifest.size ?? manifest.artifacts.download?.size;
    final mime = manifest.mime ?? manifest.artifacts.download?.mime;
    final unsupported = manifest.unsupported;
    final message =
        (widget.messageOverride != null &&
            widget.messageOverride!.trim().isNotEmpty)
        ? widget.messageOverride!
        : (unsupported?.message?.trim().isNotEmpty ?? false)
        ? unsupported!.message!.trim()
        : l10n.prevUnsupportedOnline;
    final rawAction = unsupported?.suggestedAction;
    final action = rawAction == PreviewSuggestedAction.unknown
        ? null
        : rawAction;
    final hasDownload = (manifest.artifacts.download?.url ?? '')
        .trim()
        .isNotEmpty;
    final showDownload =
        action == PreviewSuggestedAction.download ||
        (action == null && hasDownload);
    final showOpenExternal = action == PreviewSuggestedAction.openExternal;
    final showRetry = action == PreviewSuggestedAction.retry || action == null;
    final icon = previewIconForKind(manifest.kind);

    return SingleChildScrollView(
      key: const ValueKey('preview-unsupported-card'),
      padding: EdgeInsets.all(tokens.space5),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tokens.bgSurface,
                  borderRadius: BorderRadius.circular(tokens.radiusXl),
                  border: Border.all(color: tokens.borderSubtle),
                ),
                child: Icon(icon, size: 32, color: tokens.textSecondary),
              ),
              SizedBox(height: tokens.space3),
              Text(
                fileName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: tokens.fontLg,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: tokens.space1),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: tokens.space2,
                children: <Widget>[
                  Text(
                    formatFileSize(size),
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: tokens.fontXs,
                    ),
                  ),
                  if (mime != null && mime.trim().isNotEmpty)
                    Text(
                      mime,
                      style: TextStyle(
                        color: tokens.textTertiary,
                        fontSize: tokens.fontXs,
                      ),
                    ),
                ],
              ),
              SizedBox(height: tokens.space4),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontBase,
                  height: 1.45,
                ),
              ),
              SizedBox(height: tokens.space5),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: tokens.space2,
                runSpacing: tokens.space2,
                children: <Widget>[
                  if (showDownload)
                    FilledButton.icon(
                      key: const ValueKey(
                        'preview-unsupported-download-button',
                      ),
                      onPressed: _downloading
                          ? null
                          : () {
                              unawaited(_handleDownload(manifest, fileName));
                            },
                      icon: const Icon(Icons.download, size: 18),
                      label: Text(l10n.prevDownload),
                    ),
                  if (showOpenExternal)
                    FilledButton.icon(
                      key: const ValueKey(
                        'preview-unsupported-open-external-button',
                      ),
                      onPressed: () => _handleOpenExternal(manifest, fileName),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(l10n.prevOpenInOtherApp),
                    ),
                  if (showRetry)
                    OutlinedButton.icon(
                      key: const ValueKey('preview-unsupported-retry-button'),
                      onPressed:
                          widget.onRetry ??
                          () {
                            unawaited(
                              widget.controller.load(forceReload: true),
                            );
                          },
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(l10n.commonRetry),
                    ),
                ],
              ),
              if (_status != null) ...<Widget>[
                SizedBox(height: tokens.space3),
                Text(
                  _status!,
                  key: const ValueKey('preview-unsupported-status'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: tokens.fontSm,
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

/// 未来 Office/CAD 异步转换状态占位（queued/converting/failed）。
class PreviewConversionCard extends StatelessWidget {
  const PreviewConversionCard({
    super.key,
    required this.controller,
    required this.tab,
    this.onDownloadFile,
  });

  final PreviewSessionController controller;
  final PreviewTab tab;
  final PreviewArtifactCallback? onDownloadFile;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final manifest = tab.manifest;
    if (manifest == null) return const PreviewLoadingSkeleton();
    final conversion = manifest.conversion;
    if (conversion == null) {
      return PreviewUnsupportedCard(
        controller: controller,
        tab: tab,
        onDownloadFile: onDownloadFile,
      );
    }
    final fileName = previewFileNameForTarget(
      tab.target,
      fallback: l10n.prevUntitledFile,
    );
    if (conversion.state == PreviewConversionState.failed) {
      final message = conversion.error?.message?.trim().isNotEmpty ?? false
          ? conversion.error!.message!.trim()
          : l10n.prevConversionFailed;
      return SingleChildScrollView(
        key: const ValueKey('preview-conversion-card'),
        padding: EdgeInsets.all(tokens.space5),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.error_outline, size: 40, color: tokens.danger),
              SizedBox(height: tokens.space3),
              Text(
                fileName,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: tokens.fontLg,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: tokens.space2),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontSm,
                ),
              ),
              SizedBox(height: tokens.space4),
              Wrap(
                spacing: tokens.space2,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const ValueKey('preview-conversion-refresh-button'),
                    onPressed: () {
                      unawaited(controller.pollConversion());
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(l10n.commonRetry),
                  ),
                  if (onDownloadFile != null &&
                      (manifest.artifacts.download?.url ?? '').isNotEmpty)
                    FilledButton.icon(
                      onPressed: () {
                        onDownloadFile!(
                          manifest.artifacts.download!.url!,
                          fileName,
                        );
                      },
                      icon: const Icon(Icons.download, size: 16),
                      label: Text(l10n.prevDownloadOriginal),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final progress = (conversion.progress ?? 0).clamp(0, 100);
    final progressValue = progress / 100.0;
    final engine = conversion.engine?.trim();
    return SingleChildScrollView(
      key: const ValueKey('preview-conversion-card'),
      padding: EdgeInsets.all(tokens.space5),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.hourglass_top_rounded, size: 44, color: tokens.brand),
              SizedBox(height: tokens.space3),
              Text(
                fileName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: tokens.fontLg,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: tokens.space3),
              Text(
                conversion.state == PreviewConversionState.queued
                    ? l10n.prevConversionQueued
                    : l10n.prevConversionConverting,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: tokens.fontBase,
                ),
              ),
              SizedBox(height: tokens.space3),
              ClipRRect(
                borderRadius: BorderRadius.circular(tokens.radiusPill),
                child: LinearProgressIndicator(
                  key: const ValueKey('preview-conversion-progress'),
                  value: progressValue,
                  minHeight: 6,
                  backgroundColor: tokens.borderSubtle,
                  color: tokens.brand,
                ),
              ),
              SizedBox(height: tokens.space2),
              Text(
                '$progress%',
                key: const ValueKey('preview-conversion-percent'),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontSm,
                ),
              ),
              if (engine != null && engine.isNotEmpty) ...<Widget>[
                SizedBox(height: tokens.space1),
                Text(
                  l10n.prevConversionEngine(engine),
                  style: TextStyle(
                    color: tokens.textTertiary,
                    fontSize: tokens.fontXs,
                  ),
                ),
              ],
              SizedBox(height: tokens.space4),
              OutlinedButton.icon(
                key: const ValueKey('preview-conversion-refresh-button'),
                onPressed: () {
                  unawaited(controller.pollConversion());
                },
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(l10n.prevRefreshStatus),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
