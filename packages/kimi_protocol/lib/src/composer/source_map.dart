/// 显示层字符串与底层 wire 文本的双向区间映射（对应官方 `sourceMappedText.ts` 思路）。
///
/// 所有偏移均为 UTF-16 code unit（与 Dart `String.length` / `TextEditingController` 一致）。
library;

import '../wire/inline_links.dart';
import '../wire/wire_codec.dart';

enum ComposerSegmentKind { text, mention, inlineAttachment }

/// display 文本中 token 的展示规则（文档化契约）：
/// - mention：`@` + 解析后的 label（如 `@login.ts`、`@技能名`）；
/// - 行内附件：`📎` + 附件显示名（如 `📎截图.png`）；
/// - 普通文本段：原样保留。
///
/// 段边界由 `segments` 表显式给出，不依赖 display 字符串内容反推；
/// 任一段的 `displayEnd == 下一段 displayStart`，`wireEnd == 下一段 wireStart`。
const String kMentionDisplayPrefix = '@';
const String kAttachmentDisplayPrefix = '📎';

class ComposerSegment {
  final ComposerSegmentKind kind;
  final String displayText;
  final int wireStart;
  final int wireEnd;
  final int displayStart;
  final int displayEnd;

  /// mention 链接地址（rawDest）或行内附件链接地址；文本段为空串。
  final String href;

  /// mention 的显示 label 或附件显示名；文本段为空串。
  final String label;

  /// 额外结构化信息：mention 含 `path`；附件含 `attId` 与 `kind`（及可选 `comment`）。
  final Map<String, Object?>? extra;

  /// mention 类型；附件与文本段为 null。
  final MentionKind? mentionKind;

  const ComposerSegment({
    required this.kind,
    required this.displayText,
    required this.wireStart,
    required this.wireEnd,
    required this.displayStart,
    required this.displayEnd,
    this.href = '',
    this.label = '',
    this.extra,
    this.mentionKind,
  });

  bool get isToken => kind != ComposerSegmentKind.text;
  int get wireLength => wireEnd - wireStart;
  int get displayLength => displayEnd - displayStart;

  ComposerSegment copyWith({
    ComposerSegmentKind? kind,
    String? displayText,
    int? wireStart,
    int? wireEnd,
    int? displayStart,
    int? displayEnd,
    String? href,
    String? label,
    Map<String, Object?>? extra,
    MentionKind? mentionKind,
  }) {
    return ComposerSegment(
      kind: kind ?? this.kind,
      displayText: displayText ?? this.displayText,
      wireStart: wireStart ?? this.wireStart,
      wireEnd: wireEnd ?? this.wireEnd,
      displayStart: displayStart ?? this.displayStart,
      displayEnd: displayEnd ?? this.displayEnd,
      href: href ?? this.href,
      label: label ?? this.label,
      extra: extra ?? this.extra,
      mentionKind: mentionKind ?? this.mentionKind,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ComposerSegment &&
        other.kind == kind &&
        other.displayText == displayText &&
        other.wireStart == wireStart &&
        other.wireEnd == wireEnd &&
        other.displayStart == displayStart &&
        other.displayEnd == displayEnd &&
        other.href == href &&
        other.label == label &&
        other.mentionKind == mentionKind &&
        _mapEquals(other.extra, extra);
  }

  @override
  int get hashCode => Object.hash(
        kind,
        displayText,
        wireStart,
        wireEnd,
        displayStart,
        displayEnd,
        href,
        label,
        mentionKind,
      );

  @override
  String toString() =>
      'ComposerSegment(${kind.name}, "$displayText", wire $wireStart..$wireEnd, '
      'display $displayStart..$displayEnd)';
}

bool _mapEquals(Map<String, Object?>? a, Map<String, Object?>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) return false;
  }
  return true;
}

class ComposerSourceMap {
  final String wireText;
  final String displayText;
  final List<ComposerSegment> segments;

  const ComposerSourceMap._({
    required this.wireText,
    required this.displayText,
    required this.segments,
  });

  int get wireLength => wireText.length;
  int get displayLength => displayText.length;

  factory ComposerSourceMap.parse(String wireText) {
    final tokens = <_Token>[];
    for (final match in parseMentionLinks(wireText)) {
      final label = match.attrs.name;
      tokens.add(
        _Token(
          start: match.wireStart,
          end: match.wireEnd,
          displayText: '$kMentionDisplayPrefix$label',
          href: match.rawDest,
          label: label,
          extra: <String, Object?>{'path': match.attrs.path},
          mentionKind: match.attrs.kind,
        ),
      );
    }
    for (final match in parseAttachmentLinks(wireText)) {
      final label = match.name;
      tokens.add(
        _Token(
          start: match.wireStart,
          end: match.wireEnd,
          displayText: '$kAttachmentDisplayPrefix$label',
          href: match.rawDest,
          label: label,
          extra: <String, Object?>{
            'attId': match.attId,
            'kind': match.kind.wireName,
            if (match.comment != null) 'comment': match.comment,
          },
        ),
      );
    }
    tokens.sort((a, b) => a.start.compareTo(b.start));

    final segments = <ComposerSegment>[];
    var wireCursor = 0;
    var displayCursor = 0;

    void addText(int start, int end) {
      if (end <= start) return;
      final text = wireText.substring(start, end);
      segments.add(
        ComposerSegment(
          kind: ComposerSegmentKind.text,
          displayText: text,
          wireStart: start,
          wireEnd: end,
          displayStart: displayCursor,
          displayEnd: displayCursor + text.length,
        ),
      );
      displayCursor += text.length;
    }

    for (final token in tokens) {
      if (token.start < wireCursor || token.end > wireText.length) continue;
      addText(wireCursor, token.start);
      segments.add(
        ComposerSegment(
          kind: token.mentionKind != null
              ? ComposerSegmentKind.mention
              : ComposerSegmentKind.inlineAttachment,
          displayText: token.displayText,
          wireStart: token.start,
          wireEnd: token.end,
          displayStart: displayCursor,
          displayEnd: displayCursor + token.displayText.length,
          href: token.href,
          label: token.label,
          extra: token.extra,
          mentionKind: token.mentionKind,
        ),
      );
      displayCursor += token.displayText.length;
      wireCursor = token.end;
    }
    addText(wireCursor, wireText.length);

    final displayText = segments.map((segment) => segment.displayText).join();
    return ComposerSourceMap._(
      wireText: wireText,
      displayText: displayText,
      segments: List<ComposerSegment>.unmodifiable(segments),
    );
  }

  /// 显示层偏移 → wire 偏移。
  ///
  /// 入参自动 clamp 到 `[0, displayText.length]`；结果严格单调递增、段边界对齐
  /// （token 内部按比例向下取整映射到 wire 区间内部，两端精确对齐）。
  int displayToWire(int displayOffset) {
    final offset = displayOffset.clamp(0, displayText.length);
    if (segments.isEmpty) return 0;
    for (final segment in segments) {
      if (offset >= segment.displayStart && offset <= segment.displayEnd) {
        final fromLen = segment.displayLength;
        final toLen = segment.wireLength;
        if (offset <= segment.displayStart) return segment.wireStart;
        if (offset >= segment.displayEnd) return segment.wireEnd;
        if (fromLen <= 0) return segment.wireStart;
        if (fromLen == toLen) {
          return segment.wireStart + (offset - segment.displayStart);
        }
        return segment.wireStart +
            ((offset - segment.displayStart) * toLen) ~/ fromLen;
      }
    }
    return wireText.length;
  }

  /// wire 偏移 → 显示层偏移。
  ///
  /// 入参自动 clamp 到 `[0, wireText.length]`；结果单调不减、段边界对齐
  /// （token 内部向上取整，保证与 [displayToWire] 在显示层偏移上可精确往返）。
  int wireToDisplay(int wireOffset) {
    final offset = wireOffset.clamp(0, wireText.length);
    if (segments.isEmpty) return 0;
    for (final segment in segments) {
      if (offset >= segment.wireStart && offset <= segment.wireEnd) {
        final fromLen = segment.wireLength;
        final toLen = segment.displayLength;
        if (offset <= segment.wireStart) return segment.displayStart;
        if (offset >= segment.wireEnd) return segment.displayEnd;
        if (fromLen <= 0) return segment.displayStart;
        if (fromLen == toLen) {
          return segment.displayStart + (offset - segment.wireStart);
        }
        return segment.displayStart +
            (((offset - segment.wireStart) * toLen) + fromLen - 1) ~/ fromLen;
      }
    }
    return displayText.length;
  }

  /// 若显示层删除区间碰到任何 token 的一部分，扩展到该 token 的完整显示区间，
  /// 并返回对应的 wire 区间（可供 `Y.Text.delete` 整颗删除）。
  ({int wireStart, int wireEnd, int displayStart, int displayEnd})
      expandDeletionToTokens(int displayStart, int displayEnd) {
    var ds = displayStart.clamp(0, displayText.length);
    var de = displayEnd.clamp(0, displayText.length);
    if (de < ds) {
      final tmp = ds;
      ds = de;
      de = tmp;
    }
    if (de > ds) {
      var changed = true;
      while (changed) {
        changed = false;
        for (final segment in segments) {
          if (!segment.isToken) continue;
          final overlaps = ds < segment.displayEnd && de > segment.displayStart;
          if (!overlaps) continue;
          final fullyCovers =
              ds <= segment.displayStart && de >= segment.displayEnd;
          if (fullyCovers) continue;
          if (ds > segment.displayStart) {
            ds = segment.displayStart;
            changed = true;
          }
          if (de < segment.displayEnd) {
            de = segment.displayEnd;
            changed = true;
          }
        }
      }
    }
    return (
      wireStart: displayToWire(ds),
      wireEnd: displayToWire(de),
      displayStart: ds,
      displayEnd: de,
    );
  }

  /// 若光标落在 token 显示区间内部（不含边界），吸附到最近的 token 边界；
  /// 距离相等取左边界；普通文本内位置原样返回。
  int snapCursorToTokenBoundary(int displayOffset) {
    final offset = displayOffset.clamp(0, displayText.length);
    for (final segment in segments) {
      if (!segment.isToken) continue;
      if (offset > segment.displayStart && offset < segment.displayEnd) {
        final left = offset - segment.displayStart;
        final right = segment.displayEnd - offset;
        return left <= right ? segment.displayStart : segment.displayEnd;
      }
    }
    return offset;
  }

  @override
  bool operator ==(Object other) {
    if (other is! ComposerSourceMap) return false;
    if (other.wireText != wireText || other.displayText != displayText) {
      return false;
    }
    if (other.segments.length != segments.length) return false;
    for (var i = 0; i < segments.length; i++) {
      if (other.segments[i] != segments[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(wireText, displayText, segments.length);

  @override
  String toString() =>
      'ComposerSourceMap(wire: ${wireText.length}, display: "$displayText", '
      'segments: ${segments.length})';
}

class _Token {
  final int start;
  final int end;
  final String displayText;
  final String href;
  final String label;
  final Map<String, Object?> extra;
  final MentionKind? mentionKind;

  const _Token({
    required this.start,
    required this.end,
    required this.displayText,
    required this.href,
    required this.label,
    required this.extra,
    this.mentionKind,
  });
}
