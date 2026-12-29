/// 官方 `inlineLinks.ts` 中行内链接/附件扫描规则的 Dart 移植。
///
/// 上游基于 micromark 解析单行 `[label](dest)`；这里用等价的确定性扫描器实现：
/// 按行扫描（链接不跨换行），支持反斜杠转义、嵌套/转义方括号 label 与 `<...>` 角度目的地址，
/// 忽略 `![...]` 图片链接（上游对 mention/attachment 同样拒绝图片）。
library;

import 'link_codec.dart';
import 'wire_codec.dart';

class MentionLinkMatch {
  final int wireStart;
  final int wireEnd;
  final MentionAttrs attrs;
  final String rawDest;

  const MentionLinkMatch({
    required this.wireStart,
    required this.wireEnd,
    required this.attrs,
    required this.rawDest,
  });

  int get start => wireStart;
  int get end => wireEnd;

  @override
  String toString() =>
      'MentionLinkMatch($wireStart..$wireEnd, ${attrs.kind.wireName}, ${attrs.name})';
}

class AttachmentLinkMatch {
  final int wireStart;
  final int wireEnd;
  final String attId;
  final String name;
  final AttachmentKind kind;
  final String? comment;
  final String rawDest;

  const AttachmentLinkMatch({
    required this.wireStart,
    required this.wireEnd,
    required this.attId,
    required this.name,
    required this.kind,
    required this.rawDest,
    this.comment,
  });

  int get start => wireStart;
  int get end => wireEnd;

  AttachmentAttrs get attrs => AttachmentAttrs(
        attId: attId,
        name: name,
        kind: kind,
        comment: comment,
      );

  @override
  String toString() =>
      'AttachmentLinkMatch($wireStart..$wireEnd, attId: $attId, name: $name)';
}

class _LinkCandidate {
  final int start;
  final int end;
  final String rawText;
  final String rawDest;
  final bool angle;
  final bool image;

  const _LinkCandidate({
    required this.start,
    required this.end,
    required this.rawText,
    required this.rawDest,
    required this.angle,
    required this.image,
  });
}

const int _backslash = 0x5C;
const int _openBracket = 0x5B;
const int _closeBracket = 0x5D;
const int _openParen = 0x28;
const int _closeParen = 0x29;
const int _bang = 0x21;
const int _openAngle = 0x3C;
const int _closeAngle = 0x3E;
const int _space = 0x20;
const int _tab = 0x09;

List<_LinkCandidate> _walkLine(String text, int lineStart, int lineEnd) {
  final candidates = <_LinkCandidate>[];
  var i = lineStart;
  while (i < lineEnd) {
    final code = text.codeUnitAt(i);
    if (code == _backslash) {
      i += 2;
      continue;
    }
    if (code != _openBracket) {
      i++;
      continue;
    }
    final image = i > lineStart && text.codeUnitAt(i - 1) == _bang;

    var depth = 0;
    var j = i;
    int? labelEnd;
    while (j < lineEnd) {
      final c = text.codeUnitAt(j);
      if (c == _backslash) {
        j += 2;
        continue;
      }
      if (c == _openBracket) {
        depth++;
      } else if (c == _closeBracket) {
        depth--;
        if (depth == 0) {
          labelEnd = j;
          break;
        }
      }
      j++;
    }
    if (labelEnd == null ||
        labelEnd + 1 >= lineEnd ||
        text.codeUnitAt(labelEnd + 1) != _openParen) {
      i++;
      continue;
    }

    final destStart = labelEnd + 2;
    String? rawDest;
    int? closeParen;
    var angle = false;
    if (destStart < lineEnd && text.codeUnitAt(destStart) == _openAngle) {
      var m = destStart + 1;
      int? angleEnd;
      while (m < lineEnd) {
        final c = text.codeUnitAt(m);
        if (c == _backslash) {
          m += 2;
          continue;
        }
        if (c == _closeAngle) {
          angleEnd = m;
          break;
        }
        m++;
      }
      if (angleEnd != null &&
          angleEnd + 1 < lineEnd &&
          text.codeUnitAt(angleEnd + 1) == _closeParen) {
        angle = true;
        rawDest = text.substring(destStart + 1, angleEnd);
        closeParen = angleEnd + 1;
      }
    } else {
      var m = destStart;
      var hasWhitespace = false;
      int? endPos;
      while (m < lineEnd) {
        final c = text.codeUnitAt(m);
        if (c == _backslash) {
          m += 2;
          continue;
        }
        if (c == _closeParen) {
          endPos = m;
          break;
        }
        if (c == _space || c == _tab) {
          hasWhitespace = true;
        }
        m++;
      }
      if (endPos != null && !hasWhitespace) {
        rawDest = text.substring(destStart, endPos);
        closeParen = endPos;
      }
    }

    if (rawDest == null || rawDest.isEmpty || closeParen == null) {
      i++;
      continue;
    }

    final rawText = text.substring(i + 1, labelEnd);
    if (rawText.isNotEmpty) {
      candidates.add(
        _LinkCandidate(
          start: i,
          end: closeParen + 1,
          rawText: rawText,
          rawDest: rawDest,
          angle: angle,
          image: image,
        ),
      );
      i = closeParen + 1;
      continue;
    }
    i++;
  }
  return candidates;
}

List<_LinkCandidate> _walkLinkCandidates(String text) {
  if (!text.contains('](')) return const <_LinkCandidate>[];
  final candidates = <_LinkCandidate>[];
  var lineStart = 0;
  while (true) {
    final newline = text.indexOf('\n', lineStart);
    final lineEnd = newline == -1 ? text.length : newline;
    if (text.substring(lineStart, lineEnd).contains('](')) {
      candidates.addAll(_walkLine(text, lineStart, lineEnd));
    }
    if (newline == -1) break;
    lineStart = newline + 1;
  }
  return candidates;
}

MentionLinkMatch? _classifyMentionCandidate(_LinkCandidate candidate) {
  if (candidate.image) return null;
  final rawDest = candidate.rawDest;
  if (rawDest.startsWith(ATTACHMENT_LINK_BASE) &&
      rawDest.length > ATTACHMENT_LINK_BASE.length) {
    return null;
  }
  if (rawDest.startsWith(QUOTE_LINK_BASE) ||
      rawDest.startsWith(PASTED_TEXT_LINK_BASE) ||
      rawDest.startsWith(BROWSER_REFERENCE_LINK_BASE)) {
    return null;
  }
  if (rawDest.startsWith('http://') || rawDest.startsWith('https://')) {
    return null;
  }
  final kind = classifyMentionHref(rawDest);
  if (kind == null) return null;
  if (kind == MentionKind.skill) {
    final skill = decodeSkillMention(rawDest);
    return MentionLinkMatch(
      wireStart: candidate.start,
      wireEnd: candidate.end,
      rawDest: rawDest,
      attrs: MentionAttrs(kind: kind, name: skill.name, path: skill.path),
    );
  }
  if (kind == MentionKind.session) {
    final sessionId = decodeSessionMention(rawDest);
    if (sessionId == null) return null;
    return MentionLinkMatch(
      wireStart: candidate.start,
      wireEnd: candidate.end,
      rawDest: rawDest,
      attrs: MentionAttrs(
        kind: kind,
        name: unescapeLinkText(candidate.rawText),
        path: sessionId,
      ),
    );
  }
  if (kind == MentionKind.plugin) {
    return MentionLinkMatch(
      wireStart: candidate.start,
      wireEnd: candidate.end,
      rawDest: rawDest,
      attrs: MentionAttrs(
        kind: kind,
        name: unescapeLinkText(candidate.rawText),
        path: rawDest,
      ),
    );
  }
  return MentionLinkMatch(
    wireStart: candidate.start,
    wireEnd: candidate.end,
    rawDest: rawDest,
    attrs: MentionAttrs(
      kind: kind,
      name: unescapeLinkText(candidate.rawText),
      path: unescapeLinkDest(rawDest, candidate.angle),
    ),
  );
}

AttachmentLinkMatch? _classifyAttachmentCandidate(
  _LinkCandidate candidate,
  AttachmentKind? Function(String attId)? attachmentKindFor,
) {
  if (candidate.image) return null;
  final rawDest = candidate.rawDest;
  if (rawDest.startsWith(ATTACHMENT_LINK_BASE) &&
      rawDest.length > ATTACHMENT_LINK_BASE.length) {
    final name = unescapeLinkText(candidate.rawText);
    final attId = rawDest.substring(ATTACHMENT_LINK_BASE.length);
    final kind = attachmentKindFor?.call(attId) ??
        (name.endsWith('/') ? AttachmentKind.folder : AttachmentKind.file);
    return AttachmentLinkMatch(
      wireStart: candidate.start,
      wireEnd: candidate.end,
      attId: attId,
      name: name,
      kind: kind,
      rawDest: rawDest,
    );
  }
  return null;
}

AttachmentLinkMatch? _attachmentQuoteMatch(
  _LinkCandidate candidate,
  AttachmentKind? Function(String attId)? attachmentKindFor,
) {
  final rawDest = candidate.rawDest;
  if (!rawDest.startsWith(QUOTE_LINK_BASE) ||
      rawDest.length <= QUOTE_LINK_BASE.length) {
    return null;
  }
  final quote = decodeQuoteAttrs(rawDest.substring(QUOTE_LINK_BASE.length));
  if (quote.source != null && quote.source!.isNotEmpty) return null;
  if (!quote.text.contains(ATTACHMENT_LINK_BASE)) return null;
  final innerCandidates = _walkLinkCandidates(quote.text);
  if (innerCandidates.length != 1) return null;
  final inner = innerCandidates.first;
  if (inner.start != 0 || inner.end != quote.text.length) return null;
  final attachment = _classifyAttachmentCandidate(inner, attachmentKindFor);
  if (attachment == null) return null;
  final comment = quote.comment;
  return AttachmentLinkMatch(
    wireStart: candidate.start,
    wireEnd: candidate.end,
    attId: attachment.attId,
    name: attachment.name,
    kind: attachment.kind,
    comment: comment != null && comment.isNotEmpty ? comment : null,
    rawDest: rawDest,
  );
}

/// 解析文本中的 mention 链接（文件/文件夹/技能/会话/插件）。
///
/// 对应上游 `parseMentionLinks`。偏移均为 UTF-16 code unit，结果按出现顺序排列。
List<MentionLinkMatch> parseMentionLinks(String text) {
  final results = <MentionLinkMatch>[];
  for (final candidate in _walkLinkCandidates(text)) {
    final match = _classifyMentionCandidate(candidate);
    if (match != null) results.add(match);
  }
  return results;
}

/// 解析文本中的行内附件链接，对应上游 `parseAttachmentLinks`。
///
/// 支持直接 `[name](kimi-code-composer://attachments/<attId>)` 以及官方
/// quote 包装（带 comment 的附件引用）。`attachmentKindFor` 可按 attId 提供真实附件类型，
/// 缺省时与上游一致：label 以 `/` 结尾视为 folder，否则 file。
List<AttachmentLinkMatch> parseAttachmentLinks(
  String text, {
  AttachmentKind? Function(String attId)? attachmentKindFor,
}) {
  if (!text.contains(COMPOSER_LINK_SCHEME)) {
    return const <AttachmentLinkMatch>[];
  }
  final results = <AttachmentLinkMatch>[];
  for (final candidate in _walkLinkCandidates(text)) {
    final direct = _classifyAttachmentCandidate(candidate, attachmentKindFor);
    if (direct != null) {
      results.add(direct);
      continue;
    }
    final quoted = _attachmentQuoteMatch(candidate, attachmentKindFor);
    if (quoted != null) results.add(quoted);
  }
  return results;
}

/// 按出现顺序去重提取 wire 文本中行内引用的附件 `attId`。
List<String> orderedUniqueAttachmentIds(String wireText) {
  final seen = <String>{};
  final ordered = <String>[];
  for (final match in parseAttachmentLinks(wireText)) {
    if (seen.add(match.attId)) ordered.add(match.attId);
  }
  return ordered;
}
