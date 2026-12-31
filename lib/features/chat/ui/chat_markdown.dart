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
    final theme = Theme.of(context);
    final tokens = KimiTokens.of(context);
    final linkColor = kimiLinkColor(context);
    final base = theme.textTheme.bodyMedium ?? const TextStyle();
    final style = base.copyWith(
      fontSize: tokens.fontBase + 1,
      color: tokens.textPrimary,
      height: 1.6,
      fontWeight: FontWeight.w400,
    );
    TextStyle headingStyle(double size) => style.copyWith(
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: tokens.textPrimary,
    );
    final inlineCodeStyle = InlineCodeStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: kimiMonoFontFallback,
      fontSizeFactor: 0.92,
      fontWeight: FontWeight.w500,
      color: tokens.textPrimary,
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
        textStyle: style.copyWith(color: tokens.textSecondary, height: 1.55),
      ),
      heading: const HeadingStyle(
        showDivider: false,
        padding: EdgeInsets.only(top: 6, bottom: 2),
      ),
      link: LinkStyle(
        color: linkColor,
        hoverColor: linkColor,
        decoration: TextDecoration.underline,
        decorationThickness: 1,
        fontWeight: FontWeight.w500,
      ),
      list: ListStyle(
        bulletSize: 5,
        bulletColor: tokens.textSecondary,
        indent: 8,
        gapAfterMarker: 8,
        markerTextStyle: TextStyle(
          color: tokens.textSecondary,
          fontWeight: FontWeight.w400,
        ),
      ),
      codeBlock: CodeBlockStyle(
        backgroundColor: kimiChatCardSurfaceColor(context),
        borderColor: Colors.transparent,
        borderWidth: 0,
        borderRadius: const Radius.circular(24),
        fontFamily: 'monospace',
        fontSize: tokens.fontBase - 1,
        textColor: tokens.textPrimary,
      ),
      table: TableStyle(
        borderColor: tokens.borderSubtle,
        borderWidth: 1,
        borderRadius: const Radius.circular(8),
        cellPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        headerBackground: tokens.bgElevated,
        headerTextStyle: style.copyWith(
          fontSize: tokens.fontSm,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        rowStripeColor: Colors.transparent,
        overflow: TableOverflow.scroll,
      ),
      hr: HrStyle(
        thickness: 1,
        color: tokens.borderSubtle,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
    final markdownTheme = GptMarkdownThemeData(
      brightness: theme.brightness,
      h1: headingStyle(20),
      h2: headingStyle(18),
      h3: headingStyle(16.5),
      h4: headingStyle(15),
      h5: headingStyle(15),
      h6: headingStyle(15),
      autoAddDividerLineAfterH1: false,
      linkColor: linkColor,
      linkHoverColor: linkColor,
      hrLineThickness: 1,
      hrLineColor: tokens.borderSubtle,
      hrLinePadding: const EdgeInsets.symmetric(vertical: 12),
      styleSheet: styleSheet,
    );
    return Padding(
      padding: padding,
      child: GptMarkdownTheme(
        gptThemeData: markdownTheme,
        child: GptMarkdown(
          data,
          style: style,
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
          inlineCodeStyle: inlineCodeStyle,
          styleSheet: styleSheet,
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

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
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
    final lines = const LineSplitter().convert(widget.code);
    final tooLong = lines.length > widget.maxCollapsedLines;
    final displayCode = tooLong && !_expanded
        ? lines.take(widget.maxCollapsedLines).join('\n')
        : widget.code;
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
                      key: ValueKey('code-copy-${widget.code.hashCode}'),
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
                key: ValueKey('code-expand-${widget.code.hashCode}'),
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
