import '../../../l10n/l10n.dart';
import '../domain/address_autofill.dart';
import '../domain/host_models.dart';

/// 面向用户的接入模式短标签（协同 / 直连）。
String hostModeLabel(HostMode mode, [AppLocalizations? l10n]) {
  final copy = l10n ?? L10n.current;
  return mode == HostMode.direct
      ? copy.hostModeDirectLabel
      : copy.hostModeGatewayLabel;
}

/// 面向用户的模式副标签（一句话说明适用场景）。
String hostModeHint(HostMode mode, [AppLocalizations? l10n]) {
  final copy = l10n ?? L10n.current;
  return mode == HostMode.direct
      ? copy.hostModeDirectHint
      : copy.hostModeGatewayHint;
}

/// 把探测与服务层返回的技术性错误清洗成普通用户能看懂的提示。
String friendlyHostError(String? raw, {String? fallback}) {
  final l10n = L10n.current;
  final fallbackText = fallback ?? l10n.hostErrorFallback;
  final text = (raw ?? '').trim();
  if (text.isEmpty) return fallbackText;
  final lower = text.toLowerCase();

  if (text.contains('不同的网关实例') ||
      text.contains('不同的电脑') ||
      lower.contains('different server instances') ||
      lower.contains('different computers')) {
    return l10n.hostErrorDifferentDevices;
  }
  if (text.contains('超时') ||
      lower.contains('timed out') ||
      lower.contains('timeout')) {
    return l10n.hostErrorTimeout;
  }
  if (text.contains('401') ||
      text.contains('鉴权失败') ||
      lower.contains('unauthorized') ||
      lower.contains('authentication failed')) {
    return l10n.hostErrorInvalidKey;
  }
  if (text.contains('403') ||
      text.contains('拒绝访问') ||
      lower.contains('refused access') ||
      lower.contains('denied access')) {
    return l10n.hostErrorForbidden;
  }
  if (text.contains('404') ||
      text.contains('未找到') ||
      text.contains('不是有效的') ||
      lower.contains("isn't a valid kimi service") ||
      lower.contains('not found')) {
    return l10n.hostErrorAddressUnreachable;
  }
  if (text.contains('无法连接') ||
      lower.contains('connection refused') ||
      lower.contains("can't connect") ||
      lower.contains("can't reach")) {
    return l10n.hostErrorCannotConnect;
  }
  if (text.contains('服务器地址') ||
      text.contains('连接地址') ||
      lower.contains('server address') ||
      lower.contains('enter an address')) {
    return l10n.hostErrorMissingAddress;
  }
  if (text.contains('直连访问令牌') ||
      text.contains('连接密钥') ||
      lower.contains('connection key')) {
    return l10n.hostErrorMissingKey;
  }
  if (text.contains('至少一个') || lower.contains('at least one')) {
    return l10n.hostErrorMissingAddress;
  }

  var cleaned = text
      .replaceAll('网关实例', '设备')
      .replaceAll('网关', '电脑')
      .replaceAll('主机', '电脑')
      .replaceAll('上游', '电脑端')
      .replaceAll('令牌', '密钥')
      .replaceAll('访问密钥', '连接密钥')
      .replaceAll('URL', '地址')
      .replaceAll('url', '地址')
      .replaceAll('Token', '密钥')
      .replaceAll('token', '密钥')
      .replaceAll(RegExp(r'[（(]\s*[a-zA-Z0-9._:-]+\s*[）)]'), '')
      .trim();
  if (cleaned.isEmpty) return fallbackText;
  if (RegExp(r'^[\x00-\x7F]+$').hasMatch(cleaned)) {
    return fallbackText;
  }
  return cleaned;
}

/// 表单地址输入容错：走统一的连接地址自动补全（补协议、补默认端口并清洗）。
String normalizeHostAddressInput(String raw) {
  return normalizeGatewayAddressInput(raw);
}
