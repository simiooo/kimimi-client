import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_icons.dart';
import '../../../app/theme/kimi_tokens.dart';
import '../domain/preview_models.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_paths.dart';
import '../state/preview_session_controller.dart';

IconData previewIconForKind(PreviewKind kind) {
  switch (kind) {
    case PreviewKind.markdown:
      return Icons.article_outlined;
    case PreviewKind.image:
      return Icons.image_outlined;
    case PreviewKind.source:
      return Icons.code;
    case PreviewKind.officeDoc:
      return Icons.description_outlined;
    case PreviewKind.officeSheet:
      return Icons.table_chart_outlined;
    case PreviewKind.officeSlide:
      return Icons.slideshow_outlined;
    case PreviewKind.cadDrawing:
      return Icons.architecture_outlined;
    case PreviewKind.pdf:
      return Icons.picture_as_pdf_outlined;
    case PreviewKind.unknown:
      return Icons.insert_drive_file_outlined;
  }
}

/// 静态骨架屏（不带动画，避免无限动画阻塞测试与滚动）。
class PreviewLoadingSkeleton extends StatelessWidget {
  const PreviewLoadingSkeleton({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final label = this.label ?? L10n.of(context).prevLoadingPreview;
    final barColor = tokens.borderSubtle.withValues(alpha: 0.6);
    Widget bar(double widthFactor, {double height = 14}) {
      return FractionallySizedBox(
        widthFactor: widthFactor,
        alignment: Alignment.centerLeft,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(tokens.radiusSm),
          ),
        ),
      );
    }

    return Padding(
      key: const ValueKey('preview-loading-skeleton'),
      padding: EdgeInsets.all(tokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: 0.35,
                  color: tokens.brand,
                ),
              ),
              SizedBox(width: tokens.space2),
              Text(
                label,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontSm,
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.space4),
          bar(0.6, height: 18),
          SizedBox(height: tokens.space3),
          bar(0.95),
          SizedBox(height: tokens.space2),
          bar(0.88),
          SizedBox(height: tokens.space2),
          bar(0.72),
          SizedBox(height: tokens.space2),
          bar(0.9),
          SizedBox(height: tokens.space2),
          bar(0.5),
        ],
      ),
    );
  }
}

class PreviewErrorView extends StatelessWidget {
  const PreviewErrorView({
    super.key,
    required this.error,
    required this.onRetry,
    this.forbidden = false,
  });

  final PreviewErrorInfo error;
  final VoidCallback? onRetry;
  final bool forbidden;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Center(
      key: const ValueKey('preview-error-view'),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(tokens.space5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              forbidden ? KimiIcons.lock : Icons.error_outline,
              size: 40,
              color: forbidden ? tokens.warning : tokens.danger,
            ),
            SizedBox(height: tokens.space3),
            Text(
              error.message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: tokens.fontBase,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (error.code != null) ...<Widget>[
              SizedBox(height: tokens.space1),
              Text(
                error.code!,
                style: TextStyle(
                  color: tokens.textTertiary,
                  fontSize: tokens.fontXs,
                ),
              ),
            ],
            if (error.retryable) ...<Widget>[
              SizedBox(height: tokens.space4),
              OutlinedButton.icon(
                key: const ValueKey('preview-error-retry-button'),
                onPressed: onRetry,
                icon: const Icon(KimiIcons.refreshCw, size: 16),
                label: Text(l10n.commonRetry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PreviewEmptyFilePlaceholder extends StatelessWidget {
  const PreviewEmptyFilePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Center(
      key: const ValueKey('preview-empty-file'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.insert_drive_file_outlined,
            size: 36,
            color: tokens.textTertiary,
          ),
          SizedBox(height: tokens.space2),
          Text(
            L10n.of(context).prevEmptyFile,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: tokens.fontBase,
            ),
          ),
        ],
      ),
    );
  }
}

/// 大文件截断提示 + 已加载进度 + 「加载更多」按钮。
class PreviewTruncationFooter extends StatelessWidget {
  const PreviewTruncationFooter({
    super.key,
    required this.viewState,
    required this.onLoadMore,
  });

  final PreviewViewState viewState;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final total = viewState.totalSize;
    final loaded = viewState.loadedBytes;
    final canLoadMore = viewState.canLoadMore;
    final warningColor = tokens.warning;
    return Container(
      key: const ValueKey('preview-truncation-banner'),
      width: double.infinity,
      margin: EdgeInsets.all(tokens.space3),
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: warningColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: warningColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            canLoadMore
                ? l10n.prevFileTooLargeTruncated(formatFileSize(loaded))
                : l10n.prevFileTooLargeLoaded(formatFileSize(loaded)),
            style: TextStyle(
              color: warningColor,
              fontSize: tokens.fontSm,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (total != null && total > 0) ...<Widget>[
            SizedBox(height: tokens.space1),
            Text(
              l10n.prevLoadedOfTotal(
                formatFileSize(loaded),
                formatFileSize(total),
              ),
              key: const ValueKey('preview-loaded-progress'),
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: tokens.fontXs,
              ),
            ),
          ],
          if (viewState.loadMoreError != null) ...<Widget>[
            SizedBox(height: tokens.space2),
            Text(
              l10n.prevLoadMoreError('${viewState.loadMoreError}'),
              key: const ValueKey('preview-load-more-error'),
              style: TextStyle(color: tokens.danger, fontSize: tokens.fontXs),
            ),
          ],
          if (canLoadMore || viewState.isLoadingMore) ...<Widget>[
            SizedBox(height: tokens.space2),
            OutlinedButton(
              key: const ValueKey('preview-load-more-button'),
              onPressed: viewState.isLoadingMore ? null : onLoadMore,
              child: Text(
                viewState.isLoadingMore
                    ? l10n.commonLoading
                    : l10n.prevLoadMore,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PreviewChunkProgressBar extends StatelessWidget {
  const PreviewChunkProgressBar({super.key, required this.viewState});

  final PreviewViewState viewState;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final total = viewState.totalSize;
    final loaded = viewState.loadedBytes;
    final value = (total != null && total > 0)
        ? (loaded / total).clamp(0.0, 1.0)
        : 0.0;
    return Container(
      key: const ValueKey('preview-chunk-progress'),
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space3,
        vertical: tokens.space1,
      ),
      color: tokens.bgSurface,
      child: Row(
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(tokens.radiusPill),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 3,
                backgroundColor: tokens.borderSubtle,
                color: tokens.brand,
              ),
            ),
          ),
          SizedBox(width: tokens.space2),
          Text(
            total != null && total > 0
                ? l10n.prevLoadedOfTotal(
                    formatFileSize(loaded),
                    formatFileSize(total),
                  )
                : l10n.prevLoadedSize(formatFileSize(loaded)),
            style: TextStyle(
              color: tokens.textTertiary,
              fontSize: tokens.fontXs,
            ),
          ),
        ],
      ),
    );
  }
}
