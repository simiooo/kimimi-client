/// 官方 `wireCodec.ts`（mention / attachment / quote 链接编解码）的 Dart 移植。
library;

// ignore_for_file: constant_identifier_names

import 'link_codec.dart';
import 'plugin_links.dart';

const String SESSION_LINK_PREFIX = 'kimi-code://sessions/';
const String LEGACY_SESSION_LINK_BASE = 'kimi-code://session/';
const String SKILL_LINK_BASE = 'kimi-code://skill/';
const String SKILL_LINK_PREFIX = SKILL_LINK_BASE;

const String COMPOSER_LINK_SCHEME = 'kimi-code-composer://';
const String ATTACHMENT_LINK_BASE = '${COMPOSER_LINK_SCHEME}attachments/';
const String COMPOSER_ATTACHMENT_LINK_PREFIX = ATTACHMENT_LINK_BASE;
const String BROWSER_REFERENCE_LINK_BASE =
    '${COMPOSER_LINK_SCHEME}browser-references/';
const String QUOTE_LINK_BASE = '${COMPOSER_LINK_SCHEME}quote/';
const String PASTED_TEXT_LINK_BASE = '${COMPOSER_LINK_SCHEME}pasted-text/';

const int QUOTE_LABEL_MAX = 12;

/// 与上游 `type MentionKind = 'file' | 'folder' | 'skill' | 'session' | 'plugin'` 对应。
enum MentionKind {
  file('file'),
  folder('folder'),
  skill('skill'),
  session('session'),
  plugin('plugin');

  final String wireName;
  const MentionKind(this.wireName);

  static MentionKind? fromWireName(String value) {
    for (final kind in MentionKind.values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

/// 与上游 `AttachmentKind` 对应。
enum AttachmentKind {
  file('file'),
  folder('folder'),
  image('image'),
  video('video');

  final String wireName;
  const AttachmentKind(this.wireName);

  static AttachmentKind? fromWireName(String value) {
    for (final kind in AttachmentKind.values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

class MentionAttrs {
  final MentionKind kind;
  final String name;
  final String path;
  final String? rawDest;

  const MentionAttrs({
    required this.kind,
    required this.name,
    required this.path,
    this.rawDest,
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind.wireName,
        'name': name,
        'path': path,
        if (rawDest != null) 'rawDest': rawDest,
      };

  @override
  bool operator ==(Object other) =>
      other is MentionAttrs &&
      other.kind == kind &&
      other.name == name &&
      other.path == path &&
      other.rawDest == rawDest;

  @override
  int get hashCode => Object.hash(kind, name, path, rawDest);

  @override
  String toString() =>
      'MentionAttrs(kind: ${kind.wireName}, name: $name, path: $path)';
}

class SkillMention {
  final String name;
  final String path;

  const SkillMention({required this.name, required this.path});

  @override
  bool operator ==(Object other) =>
      other is SkillMention && other.name == name && other.path == path;

  @override
  int get hashCode => Object.hash(name, path);

  @override
  String toString() => 'SkillMention(name: $name, path: $path)';
}

class AttachmentAttrs {
  final String attId;
  final String name;
  final AttachmentKind kind;
  final String? comment;

  const AttachmentAttrs({
    required this.attId,
    required this.name,
    required this.kind,
    this.comment,
  });

  @override
  bool operator ==(Object other) =>
      other is AttachmentAttrs &&
      other.attId == attId &&
      other.name == name &&
      other.kind == kind &&
      other.comment == comment;

  @override
  int get hashCode => Object.hash(attId, name, kind, comment);

  @override
  String toString() =>
      'AttachmentAttrs(attId: $attId, name: $name, kind: ${kind.wireName})';
}

class QuoteAttrs {
  final String text;
  final String? comment;
  final String? source;

  const QuoteAttrs({required this.text, this.comment, this.source});

  @override
  bool operator ==(Object other) =>
      other is QuoteAttrs &&
      other.text == text &&
      other.comment == comment &&
      other.source == source;

  @override
  int get hashCode => Object.hash(text, comment, source);
}

String? _legacySessionId(List<String> segments) {
  if (segments.length != 2) return null;
  if (segments.any((segment) => segment.isEmpty || segment.contains('/'))) {
    return null;
  }
  return segments[1];
}

String? _decodeLegacySessionMention(String dest) {
  return _legacySessionId(
    dest
        .substring(LEGACY_SESSION_LINK_BASE.length)
        .split('/')
        .map(decodeURIComponentOrRaw)
        .toList(),
  );
}

/// 对应上游 `decodeSessionMention`。
String? decodeSessionMention(String dest) {
  if (dest.startsWith(LEGACY_SESSION_LINK_BASE)) {
    return _decodeLegacySessionMention(dest);
  }
  if (!dest.startsWith(SESSION_LINK_PREFIX)) return null;
  final tail = dest.substring(SESSION_LINK_PREFIX.length);
  if (tail.isEmpty || RegExp(r'[/?#]').hasMatch(tail)) return null;
  final sessionId = decodeURIComponentOrRaw(tail);
  if (sessionId.isEmpty || sessionId.contains('/')) return null;
  return sessionId;
}

/// 对应上游 `sessionIdFromMentionPath`。
String sessionIdFromMentionPath(String path) {
  final legacy = _legacySessionId(path.split('/'));
  return legacy ?? path;
}

final RegExp _uriSchemePattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');
final RegExp _windowsDrivePattern = RegExp(
  r'^[a-zA-Z]:(?:[\\/]|%5c)',
  caseSensitive: false,
);
final RegExp _bareFileLinePattern = RegExp(
  r'^[^/\\:]+\.[a-z0-9]+:\d+$',
  caseSensitive: false,
);
final RegExp _bareFileLineNamedPattern = RegExp(
  r'^(?:Makefile|LICENSE|README|Dockerfile|Jenkinsfile|Vagrantfile|Gemfile|Rakefile|Procfile|BUILD|WORKSPACE):\d+$',
);
final RegExp _trailingBackslashPattern = RegExp(
  r'%5c$',
  caseSensitive: false,
);

/// 对应上游 `classifyMentionHref`。
MentionKind? classifyMentionHref(String href) {
  if (href.isEmpty) return null;
  if (href.startsWith(SKILL_LINK_BASE) &&
      href.length > SKILL_LINK_BASE.length) {
    return MentionKind.skill;
  }
  if (decodeSessionMention(href) != null) return MentionKind.session;
  if (decodePluginMention(href) != null) return MentionKind.plugin;
  if (href.startsWith('#')) return null;
  if (href.startsWith('?')) return null;
  if (href.startsWith('//')) return null;
  final hasUriScheme = _uriSchemePattern.hasMatch(href);
  final isWindowsDrive = _windowsDrivePattern.hasMatch(href);
  final isBareFileLine = _bareFileLinePattern.hasMatch(href) ||
      _bareFileLineNamedPattern.hasMatch(href);
  if (hasUriScheme && !isWindowsDrive && !isBareFileLine) return null;
  return href.endsWith('/') ||
          href.endsWith('\\') ||
          _trailingBackslashPattern.hasMatch(href)
      ? MentionKind.folder
      : MentionKind.file;
}

/// 对应上游 `mentionActionPath`。
String mentionActionPath(String path) {
  final cut = path.indexOf(RegExp(r'[#?]'));
  final base = cut > 0 ? path.substring(0, cut) : path;
  return base.replaceFirst(RegExp(r':\d+$'), '');
}

/// 对应上游 `mentionActionLine`；上游返回 `number | undefined`，这里返回 `int?`。
int? mentionActionLine(String path) {
  final cut = path.indexOf(RegExp(r'[#?]'));
  final actionPath = cut > 0 ? path.substring(0, cut) : path;
  final colonMatch = RegExp(r':(\d+)$').firstMatch(actionPath);
  final colonLine = colonMatch?.group(1);
  String? hashLine;
  if (cut > 0 &&
      !RegExp(r'\.html?$', caseSensitive: false).hasMatch(actionPath)) {
    final hashMatch = RegExp(r'^#L?(\d+)$', caseSensitive: false)
        .firstMatch(path.substring(cut));
    hashLine = hashMatch?.group(1);
  }
  final lineRaw = colonLine ?? hashLine;
  if (lineRaw == null) return null;
  final line = int.tryParse(lineRaw);
  if (line == null || line <= 0) return null;
  return line;
}

/// 对应上游 `mentionActionSuffix`。
String mentionActionSuffix(String path) {
  final cut = path.indexOf(RegExp(r'[#?]'));
  return cut > 0 ? path.substring(cut) : '';
}

String _decodeQueryComponent(String raw) {
  return decodeURIComponentOrRaw(raw.replaceAll('+', ' '));
}

Map<String, String> _parseQueryParams(String query) {
  final result = <String, String>{};
  if (query.isEmpty) return result;
  for (final pair in query.split('&')) {
    if (pair.isEmpty) continue;
    final eq = pair.indexOf('=');
    final rawKey = eq == -1 ? pair : pair.substring(0, eq);
    final rawValue = eq == -1 ? '' : pair.substring(eq + 1);
    result[_decodeQueryComponent(rawKey)] = _decodeQueryComponent(rawValue);
  }
  return result;
}

/// 对应上游 `decodeSkillMention`。
SkillMention decodeSkillMention(String dest) {
  final tail = dest.substring(SKILL_LINK_BASE.length);
  final queryAt = tail.indexOf('?');
  final rawName = queryAt == -1 ? tail : tail.substring(0, queryAt);
  final name = decodeURIComponentOrRaw(rawName);
  final params =
      _parseQueryParams(queryAt == -1 ? '' : tail.substring(queryAt + 1));
  return SkillMention(name: name, path: params['path'] ?? '');
}

/// 对应上游 `decodeSkillName`。
String decodeSkillName(String dest) => decodeSkillMention(dest).name;

/// 对应上游 `serializeMention`。
String serializeMention(MentionAttrs attrs) {
  final text = escapeLinkText(attrs.name);
  if (attrs.kind == MentionKind.skill) {
    final query = <String>[];
    if (attrs.path.isNotEmpty) {
      query.add('path=${encodeWireComponent(attrs.path)}');
    }
    final suffix = query.isEmpty ? '' : '?${query.join('&')}';
    return '[$text]($SKILL_LINK_BASE${encodeWireComponent(attrs.name)}$suffix)';
  }
  if (attrs.kind == MentionKind.session) {
    return '[$text]($SESSION_LINK_PREFIX${encodeWireComponent(attrs.path)})';
  }
  if (attrs.kind == MentionKind.plugin) {
    final dest = attrs.path.startsWith(PLUGIN_LINK_PREFIX) ||
            attrs.path.startsWith(CANARY_PLUGIN_LINK_PREFIX)
        ? attrs.path
        : '$PLUGIN_LINK_PREFIX${attrs.path}';
    final safe = RegExp(r'\s').hasMatch(dest) ? '<$dest>' : dest;
    return '[$text]($safe)';
  }
  final rawDest = attrs.rawDest;
  if (rawDest != null) {
    final safe = RegExp(r'\s').hasMatch(rawDest) ? '<$rawDest>' : rawDest;
    return '[$text]($safe)';
  }
  final path = attrs.kind == MentionKind.folder &&
          !attrs.path.endsWith('/') &&
          !attrs.path.endsWith('\\')
      ? '${attrs.path}/'
      : attrs.path;
  return '[$text](${escapeLinkDest(path)})';
}

/// 构造与 `classifyMentionHref` 互逆的 mention href（不含 label 括号）。
///
/// - `file` / `folder`：`target` 为文件路径，folder 自动补尾部 `/`，经 `escapeLinkDest` 编码；
/// - `skill`：`target` 为技能名，可选 `path` 写入 `?path=` query；
/// - `session`：`target` 为 sessionId；
/// - `plugin`：`target` 为 item 路径（自动补 `PLUGIN_LINK_PREFIX`）或完整 plugin 深链。
String buildMentionHref(MentionKind kind, String target, {String? path}) {
  switch (kind) {
    case MentionKind.file:
      return escapeLinkDest(target);
    case MentionKind.folder:
      final folderPath =
          target.endsWith('/') || target.endsWith('\\') ? target : '$target/';
      return escapeLinkDest(folderPath);
    case MentionKind.skill:
      final query = path != null && path.isNotEmpty
          ? '?path=${encodeWireComponent(path)}'
          : '';
      return '$SKILL_LINK_BASE${encodeWireComponent(target)}$query';
    case MentionKind.session:
      return '$SESSION_LINK_PREFIX${encodeWireComponent(target)}';
    case MentionKind.plugin:
      final dest = target.startsWith(PLUGIN_LINK_PREFIX) ||
              target.startsWith(CANARY_PLUGIN_LINK_PREFIX)
          ? target
          : '$PLUGIN_LINK_PREFIX$target';
      return dest;
  }
}

/// 把 label 与已构造好的 mention href 编码成 wire 链接 `[label](href)`。
///
/// 与 `classifyMentionHref` 配合可逆：`classifyMentionHref(href) == kind`。
/// 含空白的非 skill/session href 会按上游规则用 `<...>` 包裹。
String encodeMentionLink(String label, String href) {
  final text = escapeLinkText(label);
  final noAngle = href.startsWith(SKILL_LINK_BASE) ||
      href.startsWith(SESSION_LINK_PREFIX) ||
      href.startsWith(LEGACY_SESSION_LINK_BASE);
  final safe = !noAngle && RegExp(r'\s').hasMatch(href) ? '<$href>' : href;
  return '[$text]($safe)';
}

/// 用 rune 级近似实现上游 grapheme 截断（quote pill 展示用，不参与 CRDT 索引）。
String _truncateApproxGraphemes(String value, int max) {
  final runes = value.runes.toList();
  if (runes.length <= max) return value;
  return String.fromCharCodes(runes.take(max));
}

/// 对应上游 `quotePillLabel`（grapheme 截断为 rune 级近似）。
String quotePillLabel(String text) {
  final lines = text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  var source = lines.isNotEmpty ? lines.first : '';
  if (source.startsWith('|') &&
      lines.length > 1 &&
      RegExp(r'^\|(?:\s*:?-+:?\s*\|)+$').hasMatch(lines[1])) {
    final rowLine = lines.length > 2 ? lines[2] : source;
    if (rowLine.startsWith('|') && rowLine.endsWith('|')) {
      source = rowLine.substring(1, rowLine.length - 1).trim();
    }
  }
  final label = _truncateApproxGraphemes(source, QUOTE_LABEL_MAX);
  return label.isNotEmpty ? label : '…';
}

/// 对应上游 `serializeQuote`。
String serializeQuote(QuoteAttrs attrs) {
  final source = attrs.source != null && attrs.source!.isNotEmpty
      ? '?source=${encodeWireComponent(attrs.source!)}'
      : '';
  final comment = attrs.comment != null && attrs.comment!.isNotEmpty
      ? '?comment=${encodeWireComponent(attrs.comment!)}'
      : '';
  return '[${escapeLinkText(quotePillLabel(attrs.text))}]'
      '($QUOTE_LINK_BASE${encodeWireComponent(attrs.text)}$source$comment)';
}

/// 对应上游 `decodeQuoteAttrs`。
QuoteAttrs decodeQuoteAttrs(String encoded) {
  final sourceAt = encoded.indexOf('?source=');
  final commentAt = encoded.indexOf('?comment=');
  final params = <int>[sourceAt, commentAt].where((i) => i >= 0).toList()
    ..sort();
  final firstParam = params.isEmpty ? -1 : params.first;
  final textRaw = firstParam == -1 ? encoded : encoded.substring(0, firstParam);
  String? source;
  String? comment;
  if (sourceAt >= 0) {
    final end = commentAt > sourceAt ? commentAt : encoded.length;
    source = decodeURIComponentOrRaw(
      encoded.substring(sourceAt + '?source='.length, end),
    );
  }
  if (commentAt >= 0) {
    final end = sourceAt > commentAt ? sourceAt : encoded.length;
    comment = decodeURIComponentOrRaw(
      encoded.substring(commentAt + '?comment='.length, end),
    );
  }
  return QuoteAttrs(
    text: decodeURIComponentOrRaw(textRaw),
    source: source,
    comment: comment,
  );
}

/// 对应上游 `serializeAttachment`。
String serializeAttachment(AttachmentAttrs attrs) {
  final text =
      '[${escapeLinkText(attrs.name)}]($ATTACHMENT_LINK_BASE${attrs.attId})';
  final comment = attrs.comment;
  if (comment != null && comment.isNotEmpty) {
    return serializeQuote(QuoteAttrs(text: text, comment: comment));
  }
  return text;
}
