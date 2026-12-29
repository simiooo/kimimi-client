/// 官方 `linkCodec.ts` 的 Dart 移植。
library;

import 'dart:convert';

bool _isUnreservedCodeUnit(int unit) {
  if (unit >= 0x30 && unit <= 0x39) return true;
  if (unit >= 0x41 && unit <= 0x5A) return true;
  if (unit >= 0x61 && unit <= 0x7A) return true;
  return unit == 0x2D || unit == 0x2E || unit == 0x5F || unit == 0x7E;
}

/// 对应上游 `encodeWireComponent`：非 ASCII 原样保留，未保留 ASCII 做 `%XX` 大写转义。
String encodeWireComponent(String value) {
  final out = StringBuffer();
  for (var i = 0; i < value.length; i++) {
    final unit = value.codeUnitAt(i);
    if (unit > 0x7F || _isUnreservedCodeUnit(unit)) {
      out.writeCharCode(unit);
    } else {
      out.write('%');
      out.write(unit.toRadixString(16).toUpperCase().padLeft(2, '0'));
    }
  }
  return out.toString();
}

/// 对应上游 `escapeLinkDest`：按 `/` 分段编码，保留 Windows 盘符与尾部斜杠。
String escapeLinkDest(String value) {
  final parts = value.split('/');
  final destParts = <String>[];
  for (var index = 0; index < parts.length; index++) {
    final part = parts[index];
    if (index != 0) {
      destParts.add(encodeWireComponent(part));
      continue;
    }
    final drive = RegExp(r'^([A-Za-z]:)(\\.*)?$').firstMatch(part);
    if (drive == null || (drive.group(2) == null && parts.length == 1)) {
      destParts.add(encodeWireComponent(part));
    } else {
      destParts
          .add('${drive.group(1)}${encodeWireComponent(drive.group(2) ?? '')}');
    }
  }
  final dest = destParts.join('/');
  if (dest.startsWith('//')) {
    return '/%2F${dest.substring(2)}';
  }
  return dest;
}

/// 对应上游 `escapeLinkText`。
String escapeLinkText(String value) {
  return value
      .replaceAll('%', '%25')
      .replaceAll('&', '%26')
      .replaceAll('<', '%3C')
      .replaceAll('>', '%3E')
      .replaceAllMapped(RegExp(r'([\\\[\]])'), (m) => '\\${m.group(1)}')
      .replaceAll('\n', '%0A')
      .replaceAll('\r', '%0D');
}

/// 对应上游 `unescapeLinkText`。
String unescapeLinkText(String value) {
  return value
      .replaceAllMapped(RegExp(r'\\([\\\[\]])'), (m) => m.group(1)!)
      .replaceAll('%0A', '\n')
      .replaceAll('%0D', '\r')
      .replaceAll('%26', '&')
      .replaceAll('%3C', '<')
      .replaceAll('%3E', '>')
      .replaceAll('%25', '%');
}

/// 对应上游 `unescapeRenderedLinkText`。
String unescapeRenderedLinkText(String value) {
  return value
      .replaceAll('%0A', '\n')
      .replaceAll('%0D', '\r')
      .replaceAll('%26', '&')
      .replaceAll('%3C', '<')
      .replaceAll('%3E', '>')
      .replaceAll('%25', '%');
}

/// 对应上游 `unescapeLinkDest`。
String unescapeLinkDest(String value, bool angle) {
  final dest = angle
      ? value.replaceAllMapped(RegExp(r'\\([\\<>])'), (m) => m.group(1)!)
      : value.replaceAllMapped(RegExp(r'\\([\\()])'), (m) => m.group(1)!);
  return decodeURIComponentOrRaw(dest);
}

int _hexDigit(int unit) {
  if (unit >= 0x30 && unit <= 0x39) return unit - 0x30;
  if (unit >= 0x41 && unit <= 0x46) return unit - 0x41 + 10;
  if (unit >= 0x61 && unit <= 0x66) return unit - 0x61 + 10;
  return -1;
}

String _decodePercentEscapes(String value) {
  if (!value.contains('%')) return value;
  final out = StringBuffer();
  var i = 0;
  while (i < value.length) {
    if (value.codeUnitAt(i) != 0x25) {
      out.writeCharCode(value.codeUnitAt(i));
      i++;
      continue;
    }
    final bytes = <int>[];
    while (i < value.length && value.codeUnitAt(i) == 0x25) {
      if (i + 2 >= value.length) {
        throw const FormatException('truncated percent escape');
      }
      final hi = _hexDigit(value.codeUnitAt(i + 1));
      final lo = _hexDigit(value.codeUnitAt(i + 2));
      if (hi < 0 || lo < 0) {
        throw const FormatException('invalid percent escape');
      }
      bytes.add((hi << 4) | lo);
      i += 3;
    }
    out.write(utf8.decode(bytes));
  }
  return out.toString();
}

/// 对应上游 `decodeURIComponentOrRaw`：非法百分号转义时原样返回。
///
/// 与 JS `decodeURIComponent` 对齐：未转义的非 ASCII 字符原样保留，
/// 连续 `%XX` 字节按 UTF-8 解码。
String decodeURIComponentOrRaw(String value) {
  try {
    return _decodePercentEscapes(value);
  } catch (_) {
    return value;
  }
}

/// 严格版百分号解码：非法转义或非法 UTF-8 返回 null（对应上游 try/catch 的 decodeSegment）。
String? decodeUriComponentStrict(String value) {
  try {
    return _decodePercentEscapes(value);
  } catch (_) {
    return null;
  }
}
