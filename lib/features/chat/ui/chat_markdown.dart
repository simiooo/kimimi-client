import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import 'chat_link_handler.dart';
import 'chat_markdown_image.dart';

/// 助手正文 Markdown 渲染（`gpt_markdown` 1.4.2 封装）。
///
/// 启用增量分段缓存上的流式 reveal（文字按词淡入、代码块/表格块级过渡），
/// 历史消息挂载即全量显示，已定型段落复用缓存不重建；代码块提供语言标签、
/// 复制按钮与超长折叠。
class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown(
    this.data, {
    super.key,
    this.isStreaming = false,
    this.onLinkTap,
    this.padding = EdgeInsets.zero,
    this.hostId,
    this.sessionId,
    this.workspaceId,
    this.imageBytesLoader,
  });

  final String data;
  final bool isStreaming;
  final void Function(String url, String title)? onLinkTap;
  final EdgeInsetsGeometry padding;
  final String? hostId;
  final String? sessionId;
  final String? workspaceId;
  final ChatImageBytesLoader? imageBytesLoader;

  @override
  Widget build(BuildContext context) {
    final markdown = _resolveMarkdownTheme(context);
    return Padding(
      padding: padding,
      child: GptMarkdownTheme(
        gptThemeData: markdown.themeData,
        child: GptMarkdown(
          data,
          style: markdown.style,
          isStreaming: isStreaming,
          animation: GptMarkdownAnimation.fade,
          blockAnimation: GptMarkdownBlockAnimation.growIn,
          charactersPerSecond: 320,
          revealFadeSeconds: 0.2,
          blockAnimationDuration: const Duration(milliseconds: 200),
          blockAnimationCurve: Curves.easeOutCubic,
          onLinkTap:
              onLinkTap ??
              (url, title) => unawaited(
                handleChatLinkTap(
                  context,
                  url,
                  sessionId: sessionId,
                  workspaceId: workspaceId,
                  hostId: hostId,
                ),
              ),
          imageBuilder: (context, imageUrl, width, height) => ChatMarkdownImage(
            src: imageUrl,
            hostId: hostId,
            sessionId: sessionId,
            workspaceId: workspaceId,
            loadBytes: imageBytesLoader,
            requestedWidth: width,
            requestedHeight: height,
          ),
          inlineCodeStyle: markdown.inlineCodeStyle,
          styleSheet: markdown.styleSheet,
          codeBuilder: (context, name, code, closed) => ChatCodeBlock(
            language: name,
            code: code,
            closed: closed,
            isStreaming: isStreaming,
          ),
          blockQuoteBuilder: (context, content, quoteStyle) => Container(
            key: const Key('chat-blockquote-card'),
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: ShapeDecoration(
              color: kimiChatCardSurfaceColor(context),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _MarkdownThemeInputs {
  const _MarkdownThemeInputs({
    required this.brightness,
    required this.baseStyle,
    required this.textPrimary,
    required this.textSecondary,
    required this.borderSubtle,
    required this.surface,
    required this.fontBase,
    required this.fontSm,
    required this.linkColor,
    required this.cardSurfaceColor,
  });

  final Brightness brightness;
  final TextStyle baseStyle;
  final Color textPrimary;
  final Color textSecondary;
  final Color borderSubtle;
  final Color surface;
  final double fontBase;
  final double fontSm;
  final Color linkColor;
  final Color cardSurfaceColor;

  @override
  bool operator ==(Object other) {
    return other is _MarkdownThemeInputs &&
        other.brightness == brightness &&
        other.baseStyle == baseStyle &&
        other.textPrimary == textPrimary &&
        other.textSecondary == textSecondary &&
        other.borderSubtle == borderSubtle &&
        other.surface == surface &&
        other.fontBase == fontBase &&
        other.fontSm == fontSm &&
        other.linkColor == linkColor &&
        other.cardSurfaceColor == cardSurfaceColor;
  }

  @override
  int get hashCode => Object.hash(
    brightness,
    baseStyle,
    textPrimary,
    textSecondary,
    borderSubtle,
    surface,
    fontBase,
    fontSm,
    linkColor,
    cardSurfaceColor,
  );
}

class _MarkdownThemeBundle {
  const _MarkdownThemeBundle({
    required this.inputs,
    required this.style,
    required this.inlineCodeStyle,
    required this.styleSheet,
    required this.themeData,
  });

  final _MarkdownThemeInputs inputs;
  final TextStyle style;
  final InlineCodeStyle inlineCodeStyle;
  final GptMarkdownStyleSheet styleSheet;
  final GptMarkdownThemeData themeData;
}

_MarkdownThemeBundle? _cachedMarkdownTheme;

_MarkdownThemeBundle _resolveMarkdownTheme(BuildContext context) {
  final theme = Theme.of(context);
  final tokens = KimiTokens.of(context);
  final inputs = _MarkdownThemeInputs(
    brightness: theme.brightness,
    baseStyle: theme.textTheme.bodyMedium ?? const TextStyle(),
    textPrimary: tokens.textPrimary,
    textSecondary: tokens.textSecondary,
    borderSubtle: tokens.borderSubtle,
    surface: tokens.bgElevated,
    fontBase: tokens.fontBase,
    fontSm: tokens.fontSm,
    linkColor: kimiLinkColor(context),
    cardSurfaceColor: kimiChatCardSurfaceColor(context),
  );
  final cached = _cachedMarkdownTheme;
  if (cached != null && cached.inputs == inputs) return cached;
  final bundle = _buildMarkdownTheme(inputs);
  _cachedMarkdownTheme = bundle;
  return bundle;
}

_MarkdownThemeBundle _buildMarkdownTheme(_MarkdownThemeInputs inputs) {
  final style = inputs.baseStyle.copyWith(
    fontSize: inputs.fontBase + 1,
    color: inputs.textPrimary,
    height: 1.6,
    fontWeight: FontWeight.w400,
  );
  TextStyle headingStyle(double size) => style.copyWith(
    fontSize: size,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: inputs.textPrimary,
  );
  final inlineCodeStyle = InlineCodeStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: kimiMonoFontFallback,
    fontSizeFactor: 0.92,
    fontWeight: FontWeight.w500,
    color: inputs.textPrimary,
    backgroundColor: Colors.transparent,
    borderColor: Colors.transparent,
    borderWidth: 0.0,
    borderRadius: Radius.zero,
    padding: const EdgeInsets.symmetric(horizontal: 1),
  );
  final styleSheet = GptMarkdownStyleSheet(
    blockQuote: BlockQuoteStyle(
      barWidth: 0,
      barColor: Colors.transparent,
      backgroundColor: Colors.transparent,
      padding: EdgeInsets.zero,
      margin: EdgeInsets.zero,
      textStyle: style.copyWith(color: inputs.textSecondary, height: 1.55),
    ),
    heading: const HeadingStyle(
      showDivider: false,
      padding: EdgeInsets.only(top: 6, bottom: 2),
    ),
    link: LinkStyle(
      color: inputs.linkColor,
      hoverColor: inputs.linkColor,
      decoration: TextDecoration.underline,
      decorationThickness: 1,
      fontWeight: FontWeight.w500,
    ),
    list: ListStyle(
      bulletSize: 5,
      bulletColor: inputs.textSecondary,
      indent: 8,
      gapAfterMarker: 8,
      markerTextStyle: TextStyle(
        color: inputs.textSecondary,
        fontWeight: FontWeight.w400,
      ),
    ),
    codeBlock: CodeBlockStyle(
      backgroundColor: inputs.cardSurfaceColor,
      borderColor: Colors.transparent,
      borderWidth: 0,
      borderRadius: const Radius.circular(24),
      fontFamily: 'monospace',
      fontSize: inputs.fontBase - 1,
      textColor: inputs.textPrimary,
    ),
    table: TableStyle(
      borderColor: inputs.borderSubtle,
      borderWidth: 1,
      borderRadius: const Radius.circular(8),
      cellPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      headerBackground: inputs.surface,
      headerTextStyle: style.copyWith(
        fontSize: inputs.fontSm,
        fontWeight: FontWeight.w600,
        color: inputs.textPrimary,
      ),
      rowStripeColor: Colors.transparent,
      overflow: TableOverflow.scroll,
    ),
    hr: HrStyle(
      thickness: 1,
      color: inputs.borderSubtle,
      padding: const EdgeInsets.symmetric(vertical: 12),
    ),
  );
  final themeData = GptMarkdownThemeData(
    brightness: inputs.brightness,
    h1: headingStyle(20),
    h2: headingStyle(18),
    h3: headingStyle(16.5),
    h4: headingStyle(15),
    h5: headingStyle(15),
    h6: headingStyle(15),
    autoAddDividerLineAfterH1: false,
    linkColor: inputs.linkColor,
    linkHoverColor: inputs.linkColor,
    hrLineThickness: 1,
    hrLineColor: inputs.borderSubtle,
    hrLinePadding: const EdgeInsets.symmetric(vertical: 12),
    styleSheet: styleSheet,
  );
  return _MarkdownThemeBundle(
    inputs: inputs,
    style: style,
    inlineCodeStyle: inlineCodeStyle,
    styleSheet: styleSheet,
    themeData: themeData,
  );
}

/// Markdown 围栏代码块：语言标签 + 复制按钮 + 超长折叠。
class ChatCodeBlock extends StatefulWidget {
  const ChatCodeBlock({
    super.key,
    required this.language,
    required this.code,
    this.closed = true,
    this.isStreaming = false,
    this.maxCollapsedLines = 12,
  });

  final String language;
  final String code;
  final bool closed;
  final bool isStreaming;
  final int maxCollapsedLines;

  @override
  State<ChatCodeBlock> createState() => _ChatCodeBlockState();
}

class _ChatCodeBlockState extends State<ChatCodeBlock> {
  bool _expanded = false;
  bool _copied = false;
  Timer? _copiedTimer;
  String? _linesCode;
  List<String> _lines = const <String>[];
  List<String>? _displayLines;
  bool _displayExpanded = false;
  int _displayMaxLines = 0;
  String _displayCode = '';

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  List<String> _linesFor(String code) {
    final cachedCode = _linesCode;
    if (cachedCode != null &&
        (identical(cachedCode, code) || cachedCode == code)) {
      return _lines;
    }
    final lines = const LineSplitter().convert(code);
    _linesCode = code;
    _lines = lines;
    return lines;
  }

  String _displayCodeFor(String code, List<String> lines, bool tooLong) {
    if (!tooLong || _expanded) return code;
    if (identical(_displayLines, lines) &&
        _displayExpanded == _expanded &&
        _displayMaxLines == widget.maxCollapsedLines) {
      return _displayCode;
    }
    final display = lines.take(widget.maxCollapsedLines).join('\n');
    _displayLines = lines;
    _displayExpanded = _expanded;
    _displayMaxLines = widget.maxCollapsedLines;
    _displayCode = display;
    return display;
  }

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: widget.code));
    _copiedTimer?.cancel();
    setState(() => _copied = true);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final lines = _linesFor(widget.code);
    final tooLong = lines.length > widget.maxCollapsedLines;
    final displayCode = _displayCodeFor(widget.code, lines, tooLong);
    final monoStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: kimiMonoFontFallback,
      fontSize: tokens.fontBase - 1,
      height: 1.45,
      color: tokens.textPrimary,
    );
    final language = widget.language.trim().isEmpty
        ? 'code'
        : widget.language.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: ShapeDecoration(
        color: kimiChatCardSurfaceColor(context),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    language,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: tokens.bgSurface,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: const ValueKey('code-copy'),
                      onTap: _copyCode,
                      customBorder: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              _copied
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              size: 13,
                              color: _copied
                                  ? tokens.success
                                  : tokens.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _copied ? l10n.chatCopied : l10n.chatCopy,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _copied
                                    ? tokens.success
                                    : tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Text(
              displayCode.isEmpty ? ' ' : displayCode,
              style: monoStyle,
              softWrap: false,
            ),
          ),
          if (tooLong)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('code-expand'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(40, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  foregroundColor: tokens.textSecondary,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? l10n.chatShowLess
                      : l10n.chatCodeExpandLines(lines.length),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
