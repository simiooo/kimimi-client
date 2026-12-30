import 'package:flutter/foundation.dart';

import '../../auth/domain/bootstrap_link.dart';
import '../../auth/domain/invite_link.dart';
import 'address_autofill.dart';

/// 统一二维码 / 深链载荷类别（与跨端冻结契约的 `kind` 字符串一一对应）。
enum ConnectionQrKind {
  bootstrap('bootstrap'),
  invite('invite'),
  address('address');

  const ConnectionQrKind(this.value);

  final String value;
}

/// 统一二维码 / 深链解析结果。
///
/// 三种格式等价于同一业务载荷：
/// - 初始化：`kimiapp://bootstrap?url=...&token=...` 或
///   `http(s)://<authority>/connect#b=<code>`；
/// - 邀请：`kimiapp://invite?url=...&code=...` 或
///   `http(s)://<authority>/connect#i=<code>`；
/// - 地址：普通 `http(s)` 地址或裸 IP / 域名（已规范化补全端口）。
@immutable
class ConnectionQrPayload {
  const ConnectionQrPayload({
    required this.kind,
    this.baseUrl = '',
    this.token,
    this.inviteCode,
    required this.raw,
  });

  final ConnectionQrKind kind;

  /// 规范化后的连接地址；初始化/邀请链接未携带地址时为空串。
  final String baseUrl;

  /// 初始化码（仅 `bootstrap` 有值）。
  final String? token;

  /// 邀请码（仅 `invite` 有值）。
  final String? inviteCode;

  /// 原始输入（已 trim）。
  final String raw;

  bool get isBootstrap => kind == ConnectionQrKind.bootstrap;
  bool get isInvite => kind == ConnectionQrKind.invite;
  bool get isAddress => kind == ConnectionQrKind.address;

  /// 日志安全字符串：不输出一次性初始化码与邀请码明文。
  @override
  String toString() =>
      'ConnectionQrPayload(kind: ${kind.value}, baseUrl: $baseUrl, '
      'hasToken: ${token != null}, hasInviteCode: ${inviteCode != null})';
}

const String _connectPath = '/connect';

/// 解析扫码 / 粘贴得到的二维码内容或深链。
///
/// 支持：
/// 1. `kimiapp://bootstrap?...`、`kimi-gateway://bootstrap?...`；
/// 2. `kimiapp://invite?...`、`kimi-gateway://invite?...`；
/// 3. `http(s)://<authority>/connect#b=<code>`（兼容 `bootstrap` / `token` 键）
///    与 `http(s)://<authority>/connect#i=<code>`（兼容 `invite` / `code` 键）；
///    无业务参数的 `/connect` 页面地址按普通地址处理，取 origin；
/// 4. 普通 `http(s)` 地址与裸 IP / 域名（补全默认端口）。
///
/// 无法识别（空串、短码 / 邀请码、非法 scheme 等）返回 `null`，由调用方兜底。
ConnectionQrPayload? parseConnectionQrPayload(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  if (isBootstrapLink(trimmed)) {
    try {
      final parsed = parseBootstrapLink(trimmed);
      final token = parsed.token.trim();
      if (token.isEmpty) return null;
      return ConnectionQrPayload(
        kind: ConnectionQrKind.bootstrap,
        baseUrl: parsed.baseUrl ?? '',
        token: token,
        raw: trimmed,
      );
    } on FormatException {
      return null;
    }
  }

  if (_isInviteSchemeLink(trimmed)) {
    try {
      final parsed = parseInviteLink(trimmed);
      final code = parsed.code.trim();
      if (code.isEmpty) return null;
      return ConnectionQrPayload(
        kind: ConnectionQrKind.invite,
        baseUrl: parsed.baseUrl ?? '',
        inviteCode: code,
        raw: trimmed,
      );
    } on FormatException {
      return null;
    }
  }

  final lower = trimmed.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    final origin = _normalizedOrigin(uri);
    final path = _stripTrailingSlashes(uri.path);

    if (path == _connectPath) {
      final params = _connectParams(uri);
      final bootstrapCode = _firstNonEmpty(params, const [
        'b',
        'bootstrap',
        'token',
      ]);
      if (bootstrapCode != null) {
        final token = bootstrapCode.replaceAll(RegExp(r'\s+'), '');
        if (token.isEmpty) return null;
        return ConnectionQrPayload(
          kind: ConnectionQrKind.bootstrap,
          baseUrl: origin ?? '',
          token: token,
          raw: trimmed,
        );
      }
      final inviteCode = _firstNonEmpty(params, const ['i', 'invite', 'code']);
      if (inviteCode != null) {
        final code = inviteCode.trim();
        if (code.isEmpty) return null;
        return ConnectionQrPayload(
          kind: ConnectionQrKind.invite,
          baseUrl: origin ?? '',
          inviteCode: code,
          raw: trimmed,
        );
      }
      if (origin == null || origin.isEmpty) return null;
      return ConnectionQrPayload(
        kind: ConnectionQrKind.address,
        baseUrl: origin,
        raw: trimmed,
      );
    }

    final normalized = tryNormalizeGatewayAddressInput(trimmed);
    if (normalized == null || normalized.isEmpty) return null;
    return ConnectionQrPayload(
      kind: ConnectionQrKind.address,
      baseUrl: normalized,
      raw: trimmed,
    );
  }

  if (trimmed.contains('://')) return null;
  if (RegExp(r'\s').hasMatch(trimmed)) return null;
  if (!_looksLikeHost(trimmed)) return null;
  final normalized = tryNormalizeGatewayAddressInput(trimmed);
  if (normalized == null || normalized.isEmpty) return null;
  return ConnectionQrPayload(
    kind: ConnectionQrKind.address,
    baseUrl: normalized,
    raw: trimmed,
  );
}

bool _isInviteSchemeLink(String raw) {
  if (!raw.contains('://')) return false;
  final uri = Uri.tryParse(raw);
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'kimiapp' && scheme != 'kimi-gateway') return false;
  return uri.host == 'invite' || uri.path.startsWith('/invite');
}

String? _normalizedOrigin(Uri uri) {
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  final origin = Uri(
    scheme: scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  ).toString();
  return tryNormalizeGatewayAddressInput(origin);
}

String _stripTrailingSlashes(String path) {
  var result = path;
  while (result.length > 1 && result.endsWith('/')) {
    result = result.substring(0, result.length - 1);
  }
  return result;
}

Map<String, String> _connectParams(Uri uri) {
  final params = <String, String>{};
  void merge(String rawQuery) {
    if (rawQuery.isEmpty) return;
    try {
      final parsed = Uri.splitQueryString(rawQuery);
      parsed.forEach((key, value) {
        params[key.trim().toLowerCase()] = value;
      });
    } catch (_) {
      // 非法 query / fragment 按无参数处理。
    }
  }

  if (uri.hasQuery) merge(uri.query);
  merge(uri.fragment);
  return params;
}

String? _firstNonEmpty(Map<String, String> params, List<String> keys) {
  for (final key in keys) {
    final value = params[key];
    if (value != null && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

bool _looksLikeHost(String trimmed) {
  final lower = trimmed.toLowerCase();
  if (trimmed.startsWith('[')) return true;
  if (trimmed.contains('.')) return true;
  if (trimmed.contains(':')) return true;
  if (lower == 'localhost' || lower.startsWith('localhost/')) return true;
  return false;
}
