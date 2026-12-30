import '../../../l10n/l10n.dart';
import 'host_import_parser.dart';

/// 用户输入连接地址时的默认端口（协同电脑默认监听 18800）。
const int kDefaultGatewayHttpPort = 18800;

/// 规范化并补全用户输入的电脑连接地址：
/// - 去首尾空白，空串返回空串；
/// - 拒绝自定义链接 scheme（`kimiapp://` / `kimi-gateway://`）与内部空白；
/// - 没写协议头时自动补 `http://`（IPv6 裸地址自动补方括号）；
/// - `http` 且未写端口时补默认端口 `18800`；`https` 未写端口保持默认 443；
/// - 最终复用 [normalizeBaseUrl] 去掉尾部 `/` 与重复的 `/api/v1`。
///
/// 非法内容抛中文 [FormatException]。
String normalizeGatewayAddressInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final lower = trimmed.toLowerCase();
  if (lower.startsWith('kimiapp://') || lower.startsWith('kimi-gateway://')) {
    // 交给现有解析报错，保持与普通地址一致的错误文案。
    return normalizeBaseUrl(trimmed);
  }
  if (RegExp(r'\s').hasMatch(trimmed)) {
    throw FormatException(L10n.current.hostAddressInvalidFormat);
  }

  final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://').hasMatch(trimmed);
  String candidate;
  if (hasScheme) {
    final scheme = trimmed.substring(0, trimmed.indexOf('://')).toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      // 复用 normalizeBaseUrl 的错误文案（仅支持 http/https）。
      return normalizeBaseUrl(trimmed);
    }
    candidate = trimmed;
  } else {
    candidate = 'http://${_wrapBareIpv6(trimmed)}';
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null || uri.host.isEmpty) {
    throw FormatException(L10n.current.hostAddressMissingHost);
  }
  final hostPart = uri.host;
  if (RegExp(r'^\d+(\.\d+)*$').hasMatch(hostPart)) {
    final parts = hostPart.split('.');
    final validIpv4 =
        parts.length == 4 &&
        parts.every((p) {
          if (p.isEmpty || p.length > 3) return false;
          final n = int.tryParse(p);
          return n != null && n >= 0 && n <= 255;
        });
    if (!validIpv4) {
      throw FormatException(L10n.current.hostAddressIncompleteIp);
    }
  }
  if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
    throw FormatException(L10n.current.hostAddressInvalidFormat);
  }

  final scheme = uri.scheme.toLowerCase();
  if (!uri.hasPort && scheme == 'http') {
    final rebuilt = Uri(
      scheme: 'http',
      host: uri.host,
      port: kDefaultGatewayHttpPort,
      path: uri.path.isEmpty ? null : uri.path,
    );
    return normalizeBaseUrl(rebuilt.toString());
  }
  return normalizeBaseUrl(uri.toString());
}

/// 与 [normalizeGatewayAddressInput] 相同，但非法输入返回 `null`（供 UI 实时预览）。
String? tryNormalizeGatewayAddressInput(String raw) {
  try {
    final normalized = normalizeGatewayAddressInput(raw);
    return normalized.isEmpty ? null : normalized;
  } on FormatException {
    return null;
  }
}

/// 把无协议头的裸 IPv6 地址包成 `[addr]`；`host:port` / `[addr]:port` 保持原样。
String _wrapBareIpv6(String trimmed) {
  final authorityEnd = _firstIndexOfAny(trimmed, const ['/', '?', '#']);
  final authority = authorityEnd < 0
      ? trimmed
      : trimmed.substring(0, authorityEnd);
  final rest = authorityEnd < 0 ? '' : trimmed.substring(authorityEnd);
  if (authority.startsWith('[')) return trimmed;
  final colonCount = ':'.allMatches(authority).length;
  if (colonCount > 1) {
    return '[$authority]$rest';
  }
  return trimmed;
}

int _firstIndexOfAny(String text, List<String> needles) {
  var earliest = -1;
  for (final needle in needles) {
    final index = text.indexOf(needle);
    if (index < 0) continue;
    if (earliest < 0 || index < earliest) earliest = index;
  }
  return earliest;
}
