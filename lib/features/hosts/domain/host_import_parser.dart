import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';

/// 导入文本的解析结果类型。
enum HostImportKind { url, linkWithToken, invite, json }

/// 粘贴 / 扫码导入解析结果。
///
/// [displayText] 是用于 UI 回显的安全字符串，**绝不包含 token 明文**。
@immutable
class HostImportResult {
  const HostImportResult({
    required this.kind,
    this.baseUrl,
    this.token,
    this.name,
    this.inviteUrl,
    this.inviteCode,
    required this.displayText,
  });

  final HostImportKind kind;

  /// 已规整的干净 base URL（不含 query / fragment / token）。
  final String? baseUrl;
  final String? token;
  final String? name;

  /// `kimiapp://invite` 链接携带的网关地址。
  final String? inviteUrl;

  /// `kimiapp://invite` 链接携带的邀请码。
  final String? inviteCode;

  final String displayText;

  bool get isInvite => kind == HostImportKind.invite;

  /// 防止 token 意外进入日志或调试输出。
  @override
  String toString() =>
      'HostImportResult(kind: $kind, baseUrl: $baseUrl, '
      'hasToken: ${token != null}, inviteCode: ${inviteCode != null})';
}

/// 规整主机 base URL：
/// - 只允许 `http` / `https`；
/// - 去掉尾部斜杠、重复的 `/api/v1` 后缀、query 与 fragment；
/// - 保留潜在反向代理路径前缀（如 `/gateway`）。
///
/// 例：`http://h:18800/` → `http://h:18800`；
/// `http://h:18800/api/v1` → `http://h:18800`；
/// `http://h:18800/api/v1/` → `http://h:18800`。
String normalizeBaseUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw FormatException(L10n.current.hostImportServerAddressRequired);
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null) {
    throw FormatException(L10n.current.hostAddressInvalidFormat);
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    if (scheme.isEmpty) {
      throw FormatException(L10n.current.hostImportSchemeRequired);
    }
    throw FormatException(L10n.current.hostImportUnsupportedScheme);
  }
  if (uri.host.isEmpty) {
    throw FormatException(L10n.current.hostAddressMissingHost);
  }
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  // 去掉重复的 /api/v1 后缀（用户可能复制了带路径前缀的接口地址）。
  while (path.endsWith('/api/v1')) {
    path = path.substring(0, path.length - '/api/v1'.length);
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
  }
  final normalized = Uri(
    scheme: scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: path.isEmpty ? null : path,
  );
  var text = normalized.toString();
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// 解析粘贴的链接 / 配对字符串 / 二维码内容。
///
/// 支持：
/// 1. 普通 URL：`http://192.168.1.2:18800`；
/// 2. 带 fragment / query token 的链接：`http://host:58627/#token=abcd`、
///    `http://host/?token=abcd`（提取 token 并剥离敏感片段）；
/// 3. 邀请/配对 scheme：`kimiapp://invite?url=<encoded>&code=<code>`；
/// 4. 自定义 JSON：`{"url":"...","token":"...","name":"..."}`（容错未知字段）。
///    JSON 里带 `code` 而无 `token` 时按邀请处理。
///
/// 非法 scheme（`javascript:` / `file:` 等）、空串一律抛中文 [FormatException]。
HostImportResult parseHostImportText(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    throw FormatException(L10n.current.hostImportEmpty);
  }

  if (trimmed.startsWith('{')) {
    return _parseJsonImport(trimmed);
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null) {
    throw FormatException(L10n.current.hostImportUnrecognized);
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme == 'kimiapp' || scheme == 'kimi-gateway') {
    return _parseInviteUri(uri);
  }
  if (scheme != 'http' && scheme != 'https') {
    if (scheme.isEmpty) {
      throw FormatException(L10n.current.hostImportSchemeRequired);
    }
    throw FormatException(L10n.current.hostImportUnsupportedSchemeOrInvite);
  }
  if (uri.host.isEmpty) {
    throw FormatException(L10n.current.hostAddressMissingHost);
  }

  final fragmentToken = _extractTokenFromFragment(uri.fragment);
  final queryToken = _queryValue(uri, 'token');
  final tokenRaw = fragmentToken ?? queryToken;
  final token = tokenRaw == null || tokenRaw.trim().isEmpty
      ? null
      : tokenRaw.trim();

  final cleanUri = Uri(
    scheme: scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path.isEmpty ? null : uri.path,
  );
  final baseUrl = normalizeBaseUrl(cleanUri.toString());

  return HostImportResult(
    kind: token == null ? HostImportKind.url : HostImportKind.linkWithToken,
    baseUrl: baseUrl,
    token: token,
    displayText: baseUrl,
  );
}

HostImportResult _parseInviteUri(Uri uri) {
  if (uri.host != 'invite' && !uri.path.startsWith('/invite')) {
    throw FormatException(L10n.current.hostImportInviteUnsupported);
  }
  final params = uri.queryParameters;
  final rawUrl = params['url']?.trim();
  final rawCode = _safeDecode(params['code']?.trim() ?? '');
  if (rawCode.isEmpty) {
    throw FormatException(L10n.current.hostImportInviteMissingCode);
  }
  String? inviteUrl;
  if (rawUrl != null && rawUrl.isNotEmpty) {
    inviteUrl = normalizeBaseUrl(rawUrl);
  }
  final code = rawCode.trim();
  if (code.isEmpty) {
    throw FormatException(L10n.current.hostImportInviteMissingCode);
  }
  return HostImportResult(
    kind: HostImportKind.invite,
    inviteUrl: inviteUrl,
    inviteCode: code,
    displayText: inviteUrl ?? L10n.current.hostImportInviteLinkLabel,
  );
}

HostImportResult _parseJsonImport(String raw) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw FormatException(L10n.current.hostImportQrInvalidJson);
  }
  if (decoded is! Map) {
    throw FormatException(L10n.current.hostImportQrNotObject);
  }
  final map = <String, dynamic>{};
  decoded.forEach((key, value) => map[key.toString()] = value);

  final rawUrl = _firstNonEmptyString(<Object?>[
    map['url'],
    map['lan'],
    map['public'],
    map['base_url'],
  ]);
  final name =
      map['name'] is String && (map['name'] as String).trim().isNotEmpty
      ? (map['name'] as String).trim()
      : null;
  final token =
      map['token'] is String && (map['token'] as String).trim().isNotEmpty
      ? (map['token'] as String).trim()
      : null;
  final code =
      map['code'] is String && (map['code'] as String).trim().isNotEmpty
      ? (map['code'] as String).trim()
      : null;

  if (rawUrl == null) {
    throw FormatException(L10n.current.hostImportQrMissingUrl);
  }
  final baseUrl = normalizeBaseUrl(rawUrl);

  if (token == null && code != null) {
    return HostImportResult(
      kind: HostImportKind.invite,
      inviteUrl: baseUrl,
      inviteCode: code,
      name: name,
      displayText: baseUrl,
    );
  }

  return HostImportResult(
    kind: HostImportKind.json,
    baseUrl: baseUrl,
    token: token,
    name: name,
    displayText: baseUrl,
  );
}

String? _firstNonEmptyString(List<Object?> values) {
  for (final value in values) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
  }
  return null;
}

String? _extractTokenFromFragment(String fragment) {
  if (fragment.isEmpty) return null;
  // 支持 `#token=abcd`、`token=abcd&foo=bar` 与 URL 编码值。
  final params = _parseKeyValues(fragment);
  return params['token'];
}

String? _queryValue(Uri uri, String key) {
  if (!uri.hasQuery) return null;
  final params = uri.queryParameters;
  return params[key];
}

Map<String, String> _parseKeyValues(String raw) {
  final result = <String, String>{};
  for (final pair in raw.split('&')) {
    if (pair.isEmpty) continue;
    final index = pair.indexOf('=');
    if (index <= 0) continue;
    final key = _safeDecode(pair.substring(0, index));
    final value = _safeDecode(pair.substring(index + 1));
    result[key] = value;
  }
  return result;
}

String _safeDecode(String value) {
  try {
    return Uri.decodeQueryComponent(value);
  } catch (_) {
    return value;
  }
}
