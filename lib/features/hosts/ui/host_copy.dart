import '../domain/host_models.dart';

/// 面向用户的接入模式短标签（协同 / 直连）。
String hostModeLabelZh(HostMode mode) {
  return mode == HostMode.direct ? '直连' : '协同';
}

/// 面向用户的模式副标签（一句话说明适用场景）。
String hostModeHintZh(HostMode mode) {
  return mode == HostMode.direct ? '单机快速连接' : '多人 / 远程';
}

/// 把探测与服务层返回的技术性错误清洗成普通用户能看懂的中文提示。
String friendlyHostError(String? raw, {String fallback = '请检查地址与网络后重试'}) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return fallback;
  final lower = text.toLowerCase();

  if (text.contains('不同的网关实例') || text.contains('不同的电脑')) {
    return '这两个地址属于不同的电脑，不能保存为同一台设备';
  }
  if (text.contains('超时') || lower.contains('timeout')) {
    return '连接超时，请检查地址或网络';
  }
  if (text.contains('401') ||
      text.contains('鉴权失败') ||
      lower.contains('unauthorized')) {
    return '密钥不正确，请检查后重试';
  }
  if (text.contains('403') || text.contains('拒绝访问')) {
    return '电脑端拒绝了这次连接';
  }
  if (text.contains('404') || text.contains('未找到') || text.contains('不是有效的')) {
    return '地址无法访问，请检查是否填写正确';
  }
  if (text.contains('无法连接') || lower.contains('connection refused')) {
    return '无法连接这台电脑，请检查地址与网络';
  }
  if (text.contains('服务器地址')) return '请填写连接地址';
  if (text.contains('直连访问令牌')) return '请输入连接密钥';
  if (text.contains('至少一个')) return '请填写连接地址';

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
  if (cleaned.isEmpty) return fallback;
  if (RegExp(r'^[\x00-\x7F]+$').hasMatch(cleaned)) {
    return fallback;
  }
  return cleaned;
}

/// 表单地址输入容错：没写协议头时自动补 `http://`（完整地址保持原样）。
String normalizeHostAddressInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.contains('://')) return trimmed;
  return 'http://$trimmed';
}
