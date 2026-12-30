import 'package:flutter/foundation.dart';

import '../../hosts/domain/address_autofill.dart';
import '../../hosts/domain/host_import_parser.dart';
import '../../../l10n/l10n.dart';

/// 解析后的邀请链接 / 邀请码。
@immutable
class ParsedInviteLink {
  const ParsedInviteLink({this.baseUrl, required this.code, this.name});

  /// 邀请链接里携带的网关地址（纯邀请码时为 null）。
  final String? baseUrl;
  final String code;
  final String? name;

  bool get hasBaseUrl => baseUrl != null && baseUrl!.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ParsedInviteLink &&
      other.baseUrl == baseUrl &&
      other.code == code &&
      other.name == name;

  @override
  int get hashCode => Object.hash(baseUrl, code, name);

  @override
  String toString() => 'ParsedInviteLink(baseUrl: $baseUrl, code: $code)';
}

/// 解析邀请链接或纯邀请码：
/// - `kimiapp://invite?url=<encodedBaseUrl>&code=<code>`（兼容 `kimi-gateway://`）；
/// - 二维码 JSON `{"url": "...", "code": "..."}`；
/// - 纯邀请码字符串。
///
/// 非法内容抛中文 [FormatException]。
ParsedInviteLink parseInviteLink(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw FormatException(L10n.current.authInviteLinkEmptyInput);
  }

  if (trimmed.startsWith('{')) {
    try {
      final result = parseHostImportText(trimmed);
      if (result.inviteCode != null && result.inviteCode!.isNotEmpty) {
        return ParsedInviteLink(
          baseUrl: result.inviteUrl,
          code: result.inviteCode!,
          name: result.name,
        );
      }
    } on FormatException catch (error) {
      throw FormatException(
        L10n.current.authInviteLinkParseFailed(error.message),
      );
    }
    throw FormatException(L10n.current.authInviteLinkQrMissingCode);
  }

  if (trimmed.contains('://')) {
    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      throw FormatException(L10n.current.authInviteLinkInvalidFormat);
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'kimiapp' && scheme != 'kimi-gateway') {
      throw FormatException(L10n.current.authInviteLinkUnsupportedScheme);
    }
    if (uri.host != 'invite' && !uri.path.startsWith('/invite')) {
      throw FormatException(L10n.current.authInviteLinkUnsupported);
    }
    final params = uri.queryParameters;
    final rawCode = params['code'];
    if (rawCode == null || rawCode.trim().isEmpty) {
      throw FormatException(L10n.current.authInviteLinkMissingCode);
    }
    final code = extractInviteCode(rawCode);
    final rawUrl = params['url']?.trim();
    String? baseUrl;
    if (rawUrl != null && rawUrl.isNotEmpty) {
      baseUrl = normalizeGatewayAddressInput(rawUrl);
    }
    return ParsedInviteLink(baseUrl: baseUrl, code: code);
  }

  return ParsedInviteLink(code: extractInviteCode(trimmed));
}

/// 从任意字符串中容错提取邀请码（自动处理 URL 编码与 `?code=` 参数）。
String extractInviteCode(String raw) {
  var value = raw.trim();
  if (value.isEmpty) {
    throw FormatException(L10n.current.authInviteCodeEmpty);
  }
  if (value.contains('?')) {
    final index = value.indexOf('?');
    final query = value.substring(index + 1);
    try {
      final params = Uri.splitQueryString(query);
      final code = params['code'];
      if (code != null && code.trim().isNotEmpty) {
        value = code.trim();
      }
    } catch (_) {
      // 非法 query 按普通邀请码处理。
    }
  }
  // 容错 URL 编码（如 `ABC%2D123` / `ABC+123`）。
  String decoded = value;
  try {
    decoded = Uri.decodeComponent(value.replaceAll('+', ' '));
  } catch (_) {
    decoded = value;
  }
  decoded = decoded.trim();
  if (decoded.isEmpty) {
    throw FormatException(L10n.current.authInviteCodeEmpty);
  }
  if (decoded.contains('://')) {
    throw FormatException(L10n.current.authInviteCodeOrLinkInvalid);
  }
  return decoded;
}
