/// 官方 `pluginLinks.ts` 中插件深链解析规则的 Dart 移植。
library;

// ignore_for_file: constant_identifier_names

import 'link_codec.dart' show decodeUriComponentStrict;

const String PLUGIN_LINK_PREFIX = 'kimi-code://plugins/';
const String CANARY_PLUGIN_LINK_PREFIX = 'kimi-code-canary://plugins/';

final RegExp _validPluginId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$');
final RegExp _rawUrlPrefix = RegExp(
  r'^[A-Za-z][A-Za-z0-9+.-]*:\/\/[^/?#]+(\/[^?#]*)?',
);

class ParsedPluginDeepLink {
  final String pluginId;
  final String path;
  final String itemId;
  final Map<String, String> query;
  final String rawUrl;

  const ParsedPluginDeepLink({
    required this.pluginId,
    required this.path,
    required this.itemId,
    required this.query,
    required this.rawUrl,
  });

  @override
  String toString() =>
      'ParsedPluginDeepLink(pluginId: $pluginId, itemId: $itemId, path: $path, query: $query)';
}

bool isValidPluginDeepLinkId(String pluginId) {
  final match = _validPluginId.firstMatch(pluginId);
  return match != null && match.start == 0 && match.end == pluginId.length;
}

String? _decodeSegment(String raw) {
  final decoded = decodeUriComponentStrict(raw);
  if (decoded == null || decoded.contains('\u0000')) return null;
  return decoded;
}

/// 对应上游 `parsePluginDeepLink`。
ParsedPluginDeepLink? parsePluginDeepLink(String rawUrl) {
  if (rawUrl.isEmpty || rawUrl.contains('\u0000')) return null;
  final rawMatch = _rawUrlPrefix.firstMatch(rawUrl);
  final rawPathname = rawMatch?.group(1) ?? '';
  if (rawPathname.isEmpty || rawPathname.contains('//')) return null;
  for (final rawSeg in rawPathname.split('/').where((s) => s.isNotEmpty)) {
    final decodedSeg = _decodeSegment(rawSeg);
    if (decodedSeg == null ||
        decodedSeg == '.' ||
        decodedSeg == '..' ||
        decodedSeg.contains('/')) {
      return null;
    }
  }
  final Uri parsed;
  try {
    parsed = Uri.parse(rawUrl);
  } catch (_) {
    return null;
  }
  final proto = parsed.scheme.toLowerCase();
  if (proto != 'kimi-code' && proto != 'kimi-code-canary') return null;
  if (parsed.host.toLowerCase() != 'plugins') return null;
  if (parsed.userInfo.isNotEmpty) return null;

  final rawSegments =
      parsed.path.split('/').where((seg) => seg.isNotEmpty).toList();
  if (rawSegments.isEmpty) return null;

  final pluginId = _decodeSegment(rawSegments.first);
  if (pluginId == null || !isValidPluginDeepLinkId(pluginId)) return null;

  final restDecoded = <String>[];
  for (final seg in rawSegments.skip(1)) {
    final decoded = _decodeSegment(seg);
    if (decoded == null || decoded == '.' || decoded == '..') return null;
    restDecoded.add(decoded);
  }

  final itemId = restDecoded.join('/');
  final path = restDecoded.isEmpty ? '/' : '/$itemId';
  final query = <String, String>{};
  try {
    parsed.queryParameters.forEach((key, value) {
      query[key] = value;
    });
  } catch (_) {
    // 上游 URLSearchParams 对畸形百分号转义宽容解析，解析失败时视为无 query。
  }

  return ParsedPluginDeepLink(
    pluginId: pluginId,
    path: path,
    itemId: itemId,
    query: query,
    rawUrl: rawUrl,
  );
}

/// 对应上游 `decodePluginMention`：合法且 itemId 非空时返回原 href，否则返回 null。
String? decodePluginMention(String dest) {
  if (!dest.startsWith(PLUGIN_LINK_PREFIX) &&
      !dest.startsWith(CANARY_PLUGIN_LINK_PREFIX)) {
    return null;
  }
  final parsed = parsePluginDeepLink(dest);
  if (parsed == null || parsed.itemId.isEmpty) return null;
  return dest;
}

/// 对应上游 `encodePluginItemUrl`（默认 `kimi-code` scheme）。
String encodePluginItemUrl(
  String pluginId,
  String itemId, {
  bool canary = false,
}) {
  final prefix = canary ? CANARY_PLUGIN_LINK_PREFIX : PLUGIN_LINK_PREFIX;
  final encodedPlugin = Uri.encodeComponent(pluginId);
  final encodedItem = itemId
      .split('/')
      .map((segment) => Uri.encodeComponent(segment))
      .join('/');
  return '$prefix$encodedPlugin/$encodedItem';
}
