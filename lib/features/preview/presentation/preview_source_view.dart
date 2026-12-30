import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_icons.dart';
import '../../../app/theme/kimi_theme.dart';
import '../domain/preview_models.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_paths.dart';
import '../state/preview_session_controller.dart';
import 'preview_code_highlighter.dart';
import 'preview_widgets.dart';

class PreviewSourceView extends StatefulWidget {
  const PreviewSourceView({
    super.key,
    required this.controller,
    required this.tab,
  });

  final PreviewSessionController controller;
  final PreviewTab tab;

  @override
  State<PreviewSourceView> createState() => _PreviewSourceViewState();
}

class _PreviewSourceViewState extends State<PreviewSourceView> {
  late final ScrollController _scrollController;
  final TextEditingController _jumpController = TextEditingController();
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    final vs = widget.tab.viewState;
    _scrollController = ScrollController(initialScrollOffset: vs.scrollOffset);
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeHandlePendingJump();
    });
  }

  @override
  void didUpdateWidget(covariant PreviewSourceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tab, widget.tab)) {
      widget.controller.updateScrollOffset(_scrollController.offset);
    }
    if (widget.tab.viewState.pendingJumpLine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeHandlePendingJump();
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    widget.controller.updateScrollOffset(_scrollController.offset);
  }

  void _maybeHandlePendingJump() {
    if (!mounted) return;
    if (widget.controller.activeTab != widget.tab) return;
    final pending = widget.controller.consumePendingJump();
    if (pending != null) {
      _applyJump(pending);
    }
  }

  List<String> _linesOf(String text) {
    final lines = text.split('\n');
    if (lines.length > 1 && lines.last.isEmpty) {
      lines.removeLast();
    }
    return lines;
  }

  void _handleJumpInput(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return;
    _applyJump(parsed);
  }

  void _applyJump(int requestedLine) {
    final lines = _linesOf(widget.tab.viewState.text);
    final lineCount = lines.isEmpty ? 1 : lines.length;
    final clamped = requestedLine < 1
        ? 1
        : (requestedLine > lineCount ? lineCount : requestedLine);
    widget.controller.setHighlightedLine(clamped);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      if (widget.controller.viewState?.highlightedLine == clamped) {
        widget.controller.setHighlightedLine(null);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      const estimatedLineHeight = 21.0;
      final target = (clamped - 1) * estimatedLineHeight;
      final maxExtent = _scrollController.position.maxScrollExtent;
      final clampedOffset = maxExtent <= 0
          ? 0.0
          : target.clamp(0.0, maxExtent).toDouble();
      try {
        _scrollController.jumpTo(clampedOffset);
      } catch (_) {
        // 极端布局变化下忽略滚动异常。
      }
    });
  }

  Future<void> _copyAll() async {
    final text = widget.tab.viewState.text;
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // 测试或平台未提供剪贴板通道时静默忽略。
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(content: Text(L10n.of(context).prevCopiedAll)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final manifest = widget.tab.manifest;
    if (manifest == null) {
      return const PreviewLoadingSkeleton();
    }
    final vs = widget.tab.viewState;
    final lines = _linesOf(vs.text);
    final lineCount = lines.isEmpty ? 1 : lines.length;
    final gutterWidth = sourceLineNumberWidth(lineCount);
    final baseStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: kimiMonoFontFallback,
      fontSize: 13,
      height: 1.45,
      color: tokens.textPrimary,
    );
    final palette = PreviewCodePalette(
      base: tokens.textPrimary,
      keyword: tokens.brand,
      string: tokens.success,
      comment: tokens.textTertiary,
      number: tokens.warning,
      punctuation: tokens.textSecondary,
    );
    final languageId = manifest.languageId;
    final path = widget.tab.target.source.path;
    final maxLineChars = vs.maxLineChars > 0
        ? vs.maxLineChars
        : manifest.maxLineChars;
    final highlightAllowed = manifest.limits?.highlightEnabled ?? true;
    final highlightEnabled = vs.highlightEnabled && highlightAllowed;
    final highlightedLine = vs.highlightedLine;

    Widget buildLine(BuildContext context, int index) {
      final lineNumber = index + 1;
      final rawLine = lines[index];
      final expanded = vs.expandedLongLines.contains(lineNumber);
      final isLong = rawLine.length > maxLineChars;
      String displayLine;
      if (isLong && !expanded) {
        displayLine = rawLine.substring(0, maxLineChars);
      } else if (isLong && expanded && rawLine.length > 50000) {
        displayLine = rawLine.substring(0, 50000);
      } else {
        displayLine = rawLine;
      }
      final span = PreviewCodeHighlighter.buildLineSpan(
        displayLine,
        baseStyle: baseStyle,
        palette: palette,
        languageId: languageId,
        path: path,
        highlight: highlightEnabled,
      );
      final softWrap = vs.wordWrap;
      Widget codeWidget = softWrap
          ? Text.rich(span, style: baseStyle, softWrap: true)
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text.rich(
                span,
                style: baseStyle,
                softWrap: false,
                maxLines: 1,
              ),
            );
      final isHighlighted = highlightedLine == lineNumber;
      return Container(
        key: ValueKey('preview-source-line-$lineNumber'),
        color: isHighlighted ? tokens.brandSoft : null,
        padding: EdgeInsets.only(right: tokens.space2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: gutterWidth,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  '$lineNumber',
                  textAlign: TextAlign.right,
                  style: baseStyle.copyWith(
                    color: tokens.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  codeWidget,
                  if (isLong)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              expanded
                                  ? (rawLine.length > 50000
                                        ? l10n.prevLongLineExpandedTruncated
                                        : l10n.prevLongLineExpanded)
                                  : l10n.prevLongLineTruncated,
                              key: ValueKey(
                                'preview-long-line-notice-$lineNumber',
                              ),
                              style: TextStyle(
                                color: tokens.warning,
                                fontSize: tokens.fontXs,
                              ),
                            ),
                          ),
                          TextButton(
                            key: ValueKey('preview-expand-line-$lineNumber'),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              minimumSize: const Size(0, 28),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              widget.controller.toggleLongLineExpanded(
                                lineNumber,
                              );
                            },
                            child: Text(
                              expanded
                                  ? l10n.prevCollapseLine
                                  : l10n.prevExpandLine,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: <Widget>[
        _buildToolbar(context, tokens, manifest, vs, highlightAllowed),
        if (vs.truncatedByCap || vs.isLoadingMore)
          PreviewChunkProgressBar(viewState: vs),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: EdgeInsets.symmetric(vertical: tokens.space1),
            itemCount: lines.length + (vs.truncatedByCap ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= lines.length) {
                return PreviewTruncationFooter(
                  viewState: vs,
                  onLoadMore: () {
                    unawaited(widget.controller.loadMore());
                  },
                );
              }
              return buildLine(context, index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    KimiTokens tokens,
    PreviewManifestModel manifest,
    PreviewViewState vs,
    bool highlightAllowed,
  ) {
    final l10n = L10n.of(context);
    final languageLabel = previewLanguageLabel(
      languageId: manifest.languageId,
      path: widget.tab.target.source.path,
    );
    final compactStyle = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: TextStyle(fontSize: tokens.fontXs),
    );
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
      child: Wrap(
        spacing: tokens.space1,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Container(
            key: const ValueKey('preview-language-chip'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: tokens.brandSoft,
              borderRadius: BorderRadius.circular(tokens.radiusPill),
            ),
            child: Text(
              languageLabel,
              style: TextStyle(
                color: tokens.brand,
                fontSize: tokens.fontXs,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            key: const ValueKey('preview-source-word-wrap-toggle'),
            style: compactStyle,
            onPressed: widget.controller.toggleWordWrap,
            icon: Icon(
              vs.wordWrap ? Icons.wrap_text : Icons.linear_scale,
              size: 15,
              color: tokens.textSecondary,
            ),
            label: Text(
              vs.wordWrap ? l10n.prevWrapOn : l10n.prevWrapOff,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: tokens.fontXs,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('preview-source-highlight-toggle'),
            style: compactStyle,
            onPressed: highlightAllowed
                ? widget.controller.toggleHighlight
                : null,
            child: Text(
              highlightAllowed && vs.highlightEnabled
                  ? l10n.prevHighlightOn
                  : l10n.prevHighlightOff,
              style: TextStyle(
                color: highlightAllowed
                    ? tokens.textSecondary
                    : tokens.textTertiary,
                fontSize: tokens.fontXs,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 64,
                child: TextField(
                  key: const ValueKey('preview-jump-line-input'),
                  controller: _jumpController,
                  keyboardType: TextInputType.number,
                  onSubmitted: _handleJumpInput,
                  style: TextStyle(fontSize: tokens.fontXs),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.prevLineNumberHint,
                    hintStyle: TextStyle(
                      color: tokens.textTertiary,
                      fontSize: tokens.fontXs,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusSm),
                      borderSide: BorderSide(color: tokens.borderSubtle),
                    ),
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('preview-jump-line-button'),
                style: compactStyle,
                onPressed: () => _handleJumpInput(_jumpController.text),
                child: Text(
                  l10n.prevJump,
                  style: TextStyle(
                    color: tokens.brand,
                    fontSize: tokens.fontXs,
                  ),
                ),
              ),
            ],
          ),
          TextButton.icon(
            key: const ValueKey('preview-copy-all-button'),
            style: compactStyle,
            onPressed: _copyAll,
            icon: Icon(
              KimiIcons.clipboard,
              size: 15,
              color: tokens.textSecondary,
            ),
            label: Text(
              l10n.prevCopy,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: tokens.fontXs,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
