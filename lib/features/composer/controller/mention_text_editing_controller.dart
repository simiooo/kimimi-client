// ignore_for_file: prefer_initializing_formals
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../domain/composer_models.dart';

/// 输入框专用 `TextEditingController`：重写 [buildTextSpan] 用纯文本样式
/// 绘制 mention/行内附件胶囊与远端协作者选区高亮。
///
/// 不采用 `WidgetSpan`，以保证系统文本光标、选区手柄、IME composing 区间
/// 全部原生正常工作。
class MentionTextEditingController extends TextEditingController {
  MentionTextEditingController({
    String? text,
    ComposerSourceMap? sourceMap,
    List<EditorPresence> remotePresences = const <EditorPresence>[],
  }) : _sourceMap = sourceMap ?? ComposerSourceMap.parse(text ?? ''),
       _remotePresences = remotePresences,
       super(text: sourceMap?.displayText ?? text ?? '');

  ComposerSourceMap _sourceMap;
  List<EditorPresence> _remotePresences;

  ComposerSourceMap get sourceMap => _sourceMap;
  List<EditorPresence> get remotePresences => _remotePresences;

  /// 更新视觉数据并触发重绘（不触碰文本/选区）。
  void updateVisuals({
    ComposerSourceMap? sourceMap,
    List<EditorPresence>? remotePresences,
  }) {
    var changed = false;
    if (sourceMap != null && sourceMap != _sourceMap) {
      _sourceMap = sourceMap;
      changed = true;
    }
    if (remotePresences != null &&
        !identical(remotePresences, _remotePresences)) {
      _remotePresences = remotePresences;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final tokens = KimiTokens.of(context);
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final text = value.text;
    if (text.isEmpty) {
      return TextSpan(style: baseStyle, text: text);
    }

    final hasAlignedMap = _sourceMap.displayText == text;
    final composingRange = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;

    final remoteRanges = <({int start, int end, Color color})>[];
    for (final presence in _remotePresences) {
      if (!presence.isOnline) continue;
      final start = presence.selectionStart.clamp(0, text.length);
      final end = presence.selectionEnd.clamp(0, text.length);
      final lo = start <= end ? start : end;
      final hi = start <= end ? end : start;
      if (hi <= lo) continue;
      remoteRanges.add((
        start: lo,
        end: hi,
        color: Color(presence.colorValue).withValues(alpha: 0.18),
      ));
    }

    final boundaries = <int>{0, text.length};
    final tokenSegments = <ComposerSegment>[];
    if (hasAlignedMap) {
      for (final segment in _sourceMap.segments) {
        if (segment.isToken) {
          tokenSegments.add(segment);
          boundaries.add(segment.displayStart.clamp(0, text.length));
          boundaries.add(segment.displayEnd.clamp(0, text.length));
        }
      }
    }
    for (final range in remoteRanges) {
      boundaries.add(range.start);
      boundaries.add(range.end);
    }
    if (composingRange.isValid && !composingRange.isCollapsed) {
      boundaries.add(composingRange.start.clamp(0, text.length));
      boundaries.add(composingRange.end.clamp(0, text.length));
    }
    final sorted = boundaries.toList()..sort();

    final children = <InlineSpan>[];
    for (var i = 0; i + 1 < sorted.length; i++) {
      final start = sorted[i];
      final end = sorted[i + 1];
      if (end <= start) continue;
      final chunk = text.substring(start, end);
      TextStyle? chunkStyle;
      ComposerSegment? token;
      if (hasAlignedMap) {
        for (final segment in tokenSegments) {
          if (start >= segment.displayStart && end <= segment.displayEnd) {
            token = segment;
            break;
          }
        }
      }
      if (token != null) {
        final isSkill =
            token.kind == ComposerSegmentKind.mention &&
            token.mentionKind == MentionKind.skill;
        final background = isSkill
            ? tokens.mentionSkillBg
            : tokens.mentionFileBg;
        final foreground = isSkill ? tokens.thinking : tokens.brand;
        chunkStyle = baseStyle.copyWith(
          backgroundColor: background,
          color: foreground,
          fontWeight: FontWeight.w500,
        );
      }
      for (final range in remoteRanges) {
        if (start >= range.start && end <= range.end) {
          chunkStyle = (chunkStyle ?? baseStyle).copyWith(
            backgroundColor: range.color,
          );
          break;
        }
      }
      if (composingRange.isValid &&
          !composingRange.isCollapsed &&
          start >= composingRange.start &&
          end <= composingRange.end) {
        chunkStyle = (chunkStyle ?? baseStyle).copyWith(
          decoration: TextDecoration.underline,
        );
      }
      children.add(TextSpan(text: chunk, style: chunkStyle));
    }
    return TextSpan(style: baseStyle, children: children);
  }
}
