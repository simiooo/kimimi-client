import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// 助手正文 Markdown 渲染（`gpt_markdown` 1.4.2 封装）。
///
/// 关闭 reveal 动画避免流式未闭合代码块闪烁抖动；代码块提供语言标签、
/// 复制按钮与超长折叠。
class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown(
    this.data, {
    super.key,
    this.isStreaming = false,
    this.onLinkTap,
    this.padding = EdgeInsets.zero,
  });

  final String data;
  final bool isStreaming;
  final void Function(String url, String title)? onLinkTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = KimiTokens.of(context);
    final style =
        theme.textTheme.bodyMedium?.copyWith(
          fontSize: tokens.fontBase,
          color: tokens.textPrimary,
          height: 1.55,
        ) ??
        TextStyle(fontSize: tokens.fontBase, color: tokens.textPrimary);
    return Padding(
      padding: padding,
      child: GptMarkdown(
        data,
        style: style,
        isStreaming: isStreaming,
        animation: GptMarkdownAnimation.none,
        blockAnimation: GptMarkdownBlockAnimation.none,
        onLinkTap: onLinkTap,
        codeBuilder: (context, name, code, closed) => ChatCodeBlock(
          language: name,
          code: code,
          closed: closed,
          isStreaming: isStreaming,
        ),
        styleSheet: GptMarkdownStyleSheet(
          codeBlock: CodeBlockStyle(
            backgroundColor: tokens.codeBg,
            borderColor: tokens.borderSubtle,
            fontFamily: 'monospace',
            fontSize: tokens.fontBase - 2,
            textColor: tokens.textPrimary,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
      fontSize: tokens.fontBase - 2,
      height: 1.45,
      color: tokens.textPrimary,
    );
    final language = widget.language.trim().isEmpty
        ? 'code'
        : widget.language.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: tokens.codeBg,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    language,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
                TextButton(
                  key: ValueKey('code-copy-${widget.code.hashCode}'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(40, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.code));
                    setState(() => _copied = true);
                  },
                  child: Text(
                    _copied ? l10n.chatCopied : l10n.chatCopy,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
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
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? l10n.chatShowLess
                      : l10n.chatCodeExpandLines(lines.length),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.brand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
