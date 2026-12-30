import 'dart:async';
import 'dart:typed_data';

import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../domain/preview_models.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_paths.dart';
import '../state/preview_session_controller.dart';
import 'preview_source_view.dart';
import 'preview_widgets.dart';

class PreviewMarkdownSegment {
  const PreviewMarkdownSegment.text(this.text)
    : isImage = false,
      alt = null,
      url = null;

  const PreviewMarkdownSegment.image(this.alt, this.url)
    : isImage = true,
      text = null;

  final bool isImage;
  final String? text;
  final String? alt;
  final String? url;
}

final RegExp _markdownImagePattern = RegExp(
  r'!\[([^\]]*)\]\(\s*([^\s)]+)(?:\s+"[^"]*")?\s*\)',
);

/// 把 Markdown 文本拆成普通文本段与图片段（忽略代码围栏内的图片语法）。
///
/// 图片单独成段渲染，从而可以拦截相对路径图片走带票 manifest 加载，
/// 外部/data 图片只显示安全占位，不把任意 URL 交给网络层。
List<PreviewMarkdownSegment> splitMarkdownSegments(String source) {
  final segments = <PreviewMarkdownSegment>[];
  final buffer = StringBuffer();

  void flushText() {
    if (buffer.isEmpty) return;
    final text = buffer.toString();
    buffer.clear();
    if (text.trim().isEmpty) return;
    segments.add(PreviewMarkdownSegment.text(text));
  }

  var fenceMarker = '';
  final lines = source.split('\n');
  for (final line in lines) {
    final trimmedLeft = line.trimLeft();
    final isFenceLine =
        trimmedLeft.startsWith('```') || trimmedLeft.startsWith('~~~');
    if (fenceMarker.isNotEmpty) {
      buffer.writeln(line);
      if (isFenceLine && trimmedLeft.startsWith(fenceMarker)) {
        fenceMarker = '';
      }
      continue;
    }
    if (isFenceLine) {
      fenceMarker = trimmedLeft.startsWith('```') ? '```' : '~~~';
      buffer.writeln(line);
      continue;
    }
    if (line.contains('![')) {
      var cursor = 0;
      for (final match in _markdownImagePattern.allMatches(line)) {
        if (match.start > cursor) {
          buffer.write(line.substring(cursor, match.start));
        }
        final alt = match.group(1) ?? '';
        final url = (match.group(2) ?? '').trim();
        if (url.isNotEmpty) {
          flushText();
          segments.add(PreviewMarkdownSegment.image(alt, url));
        } else if (match.start <= cursor) {
          buffer.write(line.substring(match.start, match.end));
        }
        cursor = match.end;
      }
      if (cursor < line.length) {
        buffer.write(line.substring(cursor));
      }
      buffer.writeln();
    } else {
      buffer.writeln(line);
    }
  }
  flushText();
  if (segments.isEmpty) {
    return <PreviewMarkdownSegment>[PreviewMarkdownSegment.text(source)];
  }
  return segments;
}

class PreviewMarkdownView extends StatefulWidget {
  const PreviewMarkdownView({
    super.key,
    required this.controller,
    required this.tab,
    this.onOpenExternalUrl,
  });

  final PreviewSessionController controller;
  final PreviewTab tab;
  final ValueChanged<String>? onOpenExternalUrl;

  @override
  State<PreviewMarkdownView> createState() => _PreviewMarkdownViewState();
}

class _PreviewMarkdownViewState extends State<PreviewMarkdownView> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(
      initialScrollOffset: widget.tab.viewState.scrollOffset,
    );
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    widget.controller.updateScrollOffset(_scrollController.offset);
  }

  void _handleLinkTap(String url, String title) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    final lower = trimmed.toLowerCase();
    final isExternal =
        lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('tel:');
    if (isExternal) {
      final callback = widget.onOpenExternalUrl;
      if (callback != null) {
        callback(trimmed);
      } else if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(L10n.of(context).prevOpenLinkExternally(trimmed)),
          ),
        );
      }
      return;
    }
    if (lower.startsWith('javascript:') ||
        lower.startsWith('vbscript:') ||
        lower.startsWith('data:') ||
        lower.startsWith('file:')) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(L10n.of(context).prevIgnoredUnsafeLink)),
        );
      }
      return;
    }
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(L10n.of(context).prevDocumentLink(trimmed))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final manifest = widget.tab.manifest;
    if (manifest == null) return const PreviewLoadingSkeleton();
    final vs = widget.tab.viewState;
    final modes = manifest.modes;
    var allowRendered =
        modes == null ||
        modes.isEmpty ||
        modes.contains('rendered') ||
        !modes.contains('source');
    var allowSource =
        modes == null ||
        modes.isEmpty ||
        modes.contains('source') ||
        !modes.contains('rendered');
    if (!allowRendered && !allowSource) {
      allowRendered = true;
      allowSource = true;
    }
    PreviewMarkdownMode mode = vs.markdownMode;
    if (mode == PreviewMarkdownMode.rendered && !allowRendered) {
      mode = PreviewMarkdownMode.source;
    } else if (mode == PreviewMarkdownMode.source && !allowSource) {
      mode = PreviewMarkdownMode.rendered;
    }

    return Column(
      children: <Widget>[
        _buildModeSwitch(context, tokens, mode, allowRendered, allowSource),
        if (mode == PreviewMarkdownMode.source)
          Expanded(
            child: PreviewSourceView(
              key: ValueKey('markdown-source-${widget.tab.id}'),
              controller: widget.controller,
              tab: widget.tab,
            ),
          )
        else
          Expanded(child: _buildRendered(context, tokens, vs)),
      ],
    );
  }

  Widget _buildModeSwitch(
    BuildContext context,
    KimiTokens tokens,
    PreviewMarkdownMode mode,
    bool allowRendered,
    bool allowSource,
  ) {
    final l10n = L10n.of(context);
    Widget button({
      required Key key,
      required String label,
      required bool selected,
      required PreviewMarkdownMode targetMode,
    }) {
      return TextButton(
        key: key,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: selected ? tokens.brandSoft : Colors.transparent,
          foregroundColor: selected ? tokens.brand : tokens.textSecondary,
          textStyle: TextStyle(
            fontSize: tokens.fontSm,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        onPressed: () => widget.controller.setMarkdownMode(targetMode),
        child: Text(label),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space2,
        vertical: tokens.space1,
      ),
      child: Row(
        children: <Widget>[
          if (allowRendered)
            button(
              key: const ValueKey('preview-markdown-rendered-tab'),
              label: l10n.prevModeRendered,
              selected: mode == PreviewMarkdownMode.rendered,
              targetMode: PreviewMarkdownMode.rendered,
            ),
          if (allowSource)
            button(
              key: const ValueKey('preview-markdown-source-tab'),
              label: l10n.prevModeSource,
              selected: mode == PreviewMarkdownMode.source,
              targetMode: PreviewMarkdownMode.source,
            ),
        ],
      ),
    );
  }

  Widget _buildRendered(
    BuildContext context,
    KimiTokens tokens,
    PreviewViewState vs,
  ) {
    final segments = splitMarkdownSegments(vs.text);
    final baseStyle = TextStyle(
      color: tokens.textPrimary,
      fontSize: tokens.fontBase,
      height: 1.55,
    );
    return Column(
      children: <Widget>[
        if (vs.truncatedByCap || vs.isLoadingMore)
          PreviewChunkProgressBar(viewState: vs),
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.all(tokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final segment in segments)
                  if (!segment.isImage)
                    Padding(
                      padding: EdgeInsets.only(bottom: tokens.space2),
                      child: GptMarkdown(
                        segment.text ?? '',
                        style: baseStyle,
                        styleSheet: const GptMarkdownStyleSheet(
                          blockSpacing: 8,
                        ),
                        html: false,
                        isStreaming: false,
                        onLinkTap: _handleLinkTap,
                      ),
                    )
                  else
                    _MarkdownImageBlock(
                      controller: widget.controller,
                      baseTarget: widget.tab.target,
                      segment: segment,
                      onOpenExternalUrl: widget.onOpenExternalUrl,
                    ),
                if (vs.truncatedByCap)
                  PreviewTruncationFooter(
                    viewState: vs,
                    onLoadMore: () {
                      unawaited(widget.controller.loadMore());
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MarkdownImageBlock extends StatelessWidget {
  const _MarkdownImageBlock({
    required this.controller,
    required this.baseTarget,
    required this.segment,
    this.onOpenExternalUrl,
  });

  final PreviewSessionController controller;
  final PreviewTargetModel baseTarget;
  final PreviewMarkdownSegment segment;
  final ValueChanged<String>? onOpenExternalUrl;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final rawUrl = (segment.url ?? '').trim();
    final lower = rawUrl.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('//')) {
      return _placeholder(
        context,
        key: const ValueKey('preview-markdown-external-image'),
        icon: Icons.image_outlined,
        message: l10n.prevExternalImageNotLoaded(rawUrl),
        action: onOpenExternalUrl == null
            ? null
            : TextButton(
                onPressed: () => onOpenExternalUrl!(rawUrl),
                child: Text(l10n.prevOpenInBrowser),
              ),
      );
    }
    if (lower.startsWith('data:')) {
      return _placeholder(
        context,
        key: const ValueKey('preview-markdown-data-image'),
        icon: Icons.image_outlined,
        message: l10n.prevDataImageNotLoaded,
      );
    }
    final resolvedPath = resolveRelativePath(
      baseTarget.source.path ?? '',
      rawUrl,
    );
    return _RelativeMarkdownImage(
      controller: controller,
      baseTarget: baseTarget,
      alt: segment.alt ?? '',
      rawUrl: rawUrl,
      resolvedPath: resolvedPath,
    );
  }

  Widget _placeholder(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String message,
    Widget? action,
  }) {
    final tokens = KimiTokens.of(context);
    return Container(
      key: key,
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: tokens.space1),
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: tokens.textTertiary),
          SizedBox(width: tokens.space2),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: tokens.fontXs,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _RelativeMarkdownImage extends StatefulWidget {
  const _RelativeMarkdownImage({
    required this.controller,
    required this.baseTarget,
    required this.alt,
    required this.rawUrl,
    required this.resolvedPath,
  });

  final PreviewSessionController controller;
  final PreviewTargetModel baseTarget;
  final String alt;
  final String rawUrl;
  final String resolvedPath;

  @override
  State<_RelativeMarkdownImage> createState() => _RelativeMarkdownImageState();
}

class _RelativeMarkdownImageState extends State<_RelativeMarkdownImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.controller.loadMarkdownImage(
      widget.baseTarget,
      widget.rawUrl,
    );
  }

  @override
  void didUpdateWidget(covariant _RelativeMarkdownImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawUrl != widget.rawUrl ||
        oldWidget.baseTarget.tabKey != widget.baseTarget.tabKey) {
      _future = widget.controller.loadMarkdownImage(
        widget.baseTarget,
        widget.rawUrl,
      );
    }
  }

  void _retry() {
    widget.controller.invalidateMarkdownImage(widget.baseTarget, widget.rawUrl);
    setState(() {
      _future = widget.controller.loadMarkdownImage(
        widget.baseTarget,
        widget.rawUrl,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: ValueKey('preview-markdown-image-${widget.resolvedPath}'),
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: tokens.space2),
      padding: EdgeInsets.all(tokens.space2),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: FutureBuilder<Uint8List>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Container(
              key: const ValueKey('preview-markdown-image-loading'),
              height: 96,
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      value: 0.4,
                      color: tokens.brand,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.prevLoadingImage,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: tokens.fontXs,
                    ),
                  ),
                ],
              ),
            );
          }
          final data = snapshot.data;
          if (snapshot.hasError || data == null || data.isEmpty) {
            return _errorBox(
              context,
              tokens,
              l10n.prevRelativeImageFailed(widget.resolvedPath),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: Image.memory(
                  data,
                  key: ValueKey(
                    'preview-markdown-image-bytes-${widget.resolvedPath}',
                  ),
                  gaplessPlayback: true,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return _errorBox(
                      context,
                      tokens,
                      l10n.prevImageDecodeFailed,
                    );
                  },
                ),
              ),
              if (widget.alt.trim().isNotEmpty) ...<Widget>[
                SizedBox(height: tokens.space1),
                Text(
                  widget.alt,
                  style: TextStyle(
                    color: tokens.textTertiary,
                    fontSize: tokens.fontXs,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _errorBox(BuildContext context, KimiTokens tokens, String message) {
    return Row(
      key: const ValueKey('preview-markdown-image-error'),
      children: <Widget>[
        Icon(Icons.broken_image_outlined, size: 20, color: tokens.danger),
        SizedBox(width: tokens.space2),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: tokens.fontXs,
            ),
          ),
        ),
        TextButton(
          key: const ValueKey('preview-markdown-image-retry'),
          onPressed: _retry,
          child: Text(L10n.of(context).commonRetry),
        ),
      ],
    );
  }
}
