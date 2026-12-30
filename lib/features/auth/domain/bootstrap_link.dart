import 'package:flutter/foundation.dart';

import '../../hosts/domain/address_autofill.dart';
import '../../hosts/domain/host_import_parser.dart';
import '../../../l10n/l10n.dart';

/// 解析后的初始化链接：`kimiapp://bootstrap?url=...&token=...`。
@immutable
class ParsedBootstrapLink {
  const ParsedBootstrapLink({this.baseUrl, required this.token});

  /// 链接里携带的连接地址（纯初始化码时为 null）。
  final String? baseUrl;
  final String token;

  bool get hasBaseUrl => baseUrl != null && baseUrl!.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ParsedBootstrapLink &&
      other.baseUrl == baseUrl &&
      other.token == token;

  @override
  int get hashCode => Object.hash(baseUrl, token);

  @override
  String toString() =>
      'ParsedBootstrapLink(baseUrl: $baseUrl, hasToken: ${token.isNotEmpty})';
}

/// 是否为初始化深链：`kimiapp://bootstrap` / `kimi-gateway://bootstrap`。
bool isBootstrapLink(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || !trimmed.contains('://')) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'kimiapp' && scheme != 'kimi-gateway') return false;
  return uri.host == 'bootstrap' || uri.path.startsWith('/bootstrap');
}

/// 解析初始化深链：`kimiapp://bootstrap?url=<encodedAddress>&token=<code>`，
/// 兼容 `kimi-gateway://` scheme、`baseUrl` 参数与 `code` 别名。
///
/// 非法内容抛中文 [FormatException]。
ParsedBootstrapLink parseBootstrapLink(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw FormatException(L10n.current.authBootstrapCodeRequired);
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null) {
    throw FormatException(L10n.current.authBootstrapLinkInvalidFormat);
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'kimiapp' && scheme != 'kimi-gateway') {
    throw FormatException(L10n.current.authBootstrapLinkUnsupportedScheme);
  }
  if (uri.host != 'bootstrap' && !uri.path.startsWith('/bootstrap')) {
    throw FormatException(L10n.current.authBootstrapLinkUnsupported);
  }
  final params = uri.queryParameters;
  final rawToken = (params['token'] ?? params['code'] ?? '').trim();
  if (rawToken.isEmpty) {
    throw FormatException(L10n.current.authBootstrapLinkMissingCode);
  }
  final token = rawToken.replaceAll(RegExp(r'\s+'), '');
  final rawUrl = (params['url'] ?? params['baseUrl'] ?? '').trim();
  String? baseUrl;
  if (rawUrl.isNotEmpty) {
    baseUrl =
        tryNormalizeGatewayAddressInput(rawUrl) ??
        normalizeBaseUrl('http://$rawUrl');
  }
  return ParsedBootstrapLink(baseUrl: baseUrl, token: token);
}

/// 初始化码提交前清理：去掉首尾与内部普通空白，不改大小写与横线
/// （Gateway 服务端统一归一化比对）。
String sanitizeBootstrapCodeForSubmit(String raw) {
  return raw.trim().replaceAll(RegExp(r'\s+'), '');
}

/// 初始化码本地轻量校验：非空且去除空白/横线后至少 6 位；
/// 真正的有效性交给服务端返回。
String? validateBootstrapCodeInput(String raw, [AppLocalizations? l10n]) {
  final copy = l10n ?? L10n.current;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return copy.authBootstrapCodeRequired;
  final compact = trimmed.replaceAll(RegExp(r'[\s\-]'), '');
  if (compact.length < 6) return copy.authBootstrapCodeTooShort;
  return null;
}

/// 根据粘贴/扫码内容提取初始化码：支持初始化链接或纯初始化码文本。
String extractBootstrapCode(String raw) {
  final trimmed = raw.trim();
  if (isBootstrapLink(trimmed)) {
    return parseBootstrapLink(trimmed).token;
  }
  return trimmed.replaceAll(RegExp(r'\s+'), '');
}
