import 'dart:convert';
import 'dart:typed_data';

/// Markdown 内联图片的来源类别（纯数据分类，便于单测）。
enum ChatImageSourceKind {
  /// `data:image/...;base64,...` 内联数据。
  data,

  /// 与当前电脑连接地址同源的 http(s) 地址。
  sameOriginHttp,

  /// 跨域外部 http(s) 地址。
  remoteHttp,

  /// 同源接口路径（`/api/...`、`/files/...`）。
  apiPath,

  /// 电脑本地文件路径（Windows / POSIX 绝对路径或相对路径）。
  hostPath,
}

class ChatImageSource {
  const ChatImageSource({required this.kind, required this.value});

  final ChatImageSourceKind kind;
  final String value;

  @override
  String toString() => 'ChatImageSource($kind, $value)';
}

/// 清洗 Markdown 图片地址：去首尾空白、剥去 `<...>` 包裹、非 data URL 时
/// 解码 `%20` 等百分号转义（解码失败保留原文）。
String cleanChatImageSrc(String raw) {
  var value = raw.trim();
  if (value.length >= 2 && value.startsWith('<') && value.endsWith('>')) {
    value = value.substring(1, value.length - 1).trim();
  }
  if (value.isEmpty) return value;
  if (value.toLowerCase().startsWith('data:')) return value;
  if (value.contains('%')) {
    try {
      value = Uri.decodeComponent(value);
    } catch (_) {
      // 非法百分号编码保留原始文本。
    }
  }
  return value.trim();
}

int _effectivePort(Uri uri) {
  if (uri.hasPort) return uri.port;
  return uri.scheme.toLowerCase() == 'https' ? 443 : 80;
}

/// 判断两个地址是否严格同源（scheme + host + 有效端口）。
bool isSameOriginUrl(String a, String b) {
  final ua = Uri.tryParse(a.trim());
  final ub = Uri.tryParse(b.trim());
  if (ua == null || ub == null) return false;
  final sa = ua.scheme.toLowerCase();
  final sb = ub.scheme.toLowerCase();
  if (sa != sb) return false;
  if (sa != 'http' && sa != 'https') return false;
  if (ua.host.isEmpty || ub.host.isEmpty) return false;
  if (ua.host.toLowerCase() != ub.host.toLowerCase()) return false;
  return _effectivePort(ua) == _effectivePort(ub);
}

bool _isApiPath(String path) {
  final lower = path.toLowerCase();
  return lower == '/api' ||
      lower.startsWith('/api/') ||
      lower == '/files' ||
      lower.startsWith('/files/');
}

/// 把 Markdown 图片地址归类到具体的加载通道。
ChatImageSource classifyChatImageSource(String raw, {String? baseUrl}) {
  final cleaned = cleanChatImageSrc(raw);
  final lower = cleaned.toLowerCase();
  final origin = (baseUrl ?? '').trim();

  if (lower.startsWith('data:')) {
    return ChatImageSource(kind: ChatImageSourceKind.data, value: cleaned);
  }
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    final sameOrigin = origin.isNotEmpty && isSameOriginUrl(cleaned, origin);
    return ChatImageSource(
      kind: sameOrigin
          ? ChatImageSourceKind.sameOriginHttp
          : ChatImageSourceKind.remoteHttp,
      value: cleaned,
    );
  }
  if (cleaned.startsWith('//')) {
    final scheme = Uri.tryParse(origin)?.scheme ?? 'https';
    final absolute = '$scheme:$cleaned';
    final sameOrigin = origin.isNotEmpty && isSameOriginUrl(absolute, origin);
    return ChatImageSource(
      kind: sameOrigin
          ? ChatImageSourceKind.sameOriginHttp
          : ChatImageSourceKind.remoteHttp,
      value: absolute,
    );
  }
  if (_isApiPath(cleaned)) {
    return ChatImageSource(kind: ChatImageSourceKind.apiPath, value: cleaned);
  }
  return ChatImageSource(kind: ChatImageSourceKind.hostPath, value: cleaned);
}

String _stripQueryAndFragment(String value) {
  var cut = value.length;
  final hash = value.indexOf('#');
  if (hash >= 0 && hash < cut) cut = hash;
  final query = value.indexOf('?');
  if (query >= 0 && query < cut) cut = query;
  return value.substring(0, cut);
}

/// 是否按 SVG 处理（`data:image/svg+xml` 或 `.svg` 后缀，忽略 query）。
bool isSvgChatImageSrc(String raw) {
  final cleaned = cleanChatImageSrc(raw).toLowerCase();
  if (cleaned.isEmpty) return false;
  if (cleaned.startsWith('data:')) return cleaned.contains('image/svg+xml');
  final path = _stripQueryAndFragment(cleaned);
  return path.endsWith('.svg');
}

/// 以字节内容兜底识别 SVG（部分接口不返回可信后缀/MIME）。
bool looksLikeSvgBytes(Uint8List bytes) {
  if (bytes.isEmpty) return false;
  final length = bytes.length < 512 ? bytes.length : 512;
  final head = utf8
      .decode(bytes.sublist(0, length), allowMalformed: true)
      .trimLeft()
      .toLowerCase();
  return head.startsWith('<') && head.contains('<svg');
}

/// 解析 `data:image/...;base64,...`（或百分号编码的 SVG）为原始字节。
Uint8List decodeChatDataUrl(String src) {
  final cleaned = cleanChatImageSrc(src);
  final comma = cleaned.indexOf(',');
  if (comma <= 0) {
    throw const FormatException('invalid data url');
  }
  final meta = cleaned.substring(5, comma).toLowerCase();
  final payload = cleaned.substring(comma + 1).trim();
  if (payload.isEmpty) {
    throw const FormatException('empty data url');
  }
  if (meta.contains(';base64')) {
    return base64Decode(payload.replaceAll(RegExp(r'\s+'), ''));
  }
  return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
}

/// 从地址/路径提取用于失败卡与查看器的简短文件名。
String chatImageFileName(String raw) {
  final cleaned = cleanChatImageSrc(raw);
  if (cleaned.isEmpty) return '';
  if (cleaned.toLowerCase().startsWith('data:')) return '';
  final withoutFragment = _stripQueryAndFragment(cleaned);
  final slash = withoutFragment.lastIndexOf('/');
  final backslash = withoutFragment.lastIndexOf('\\');
  final cut = slash > backslash ? slash : backslash;
  final name = cut >= 0 ? withoutFragment.substring(cut + 1) : withoutFragment;
  return name.trim();
}
