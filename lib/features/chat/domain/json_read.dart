/// 内部 JSON 安全读取工具。
///
/// 领域层模型全部在“信任边界”解析 WS/REST JSON，对缺失或类型不符字段一律返回
/// null/默认值而不抛未捕获异常；解析出的 Map/List 统一深冻结为不可变结构，
/// 防止调用方或下游 UI 意外修改共享状态（PLAN §20.7 不可变纪律）。
library;

/// 深冻结任意 JSON 值（Map/List 递归不可变，标量原样返回）。
Object? readAny(Object? value) {
  if (value is Map) {
    return Map<String, dynamic>.unmodifiable(
      value.map(
        (key, entry) =>
            MapEntry<String, dynamic>(key.toString(), readAny(entry)),
      ),
    );
  }
  if (value is Iterable) {
    return List<dynamic>.unmodifiable(value.map(readAny));
  }
  return value;
}

String? readString(Object? value) {
  if (value is String) return value;
  return null;
}

String? readNonEmptyString(Object? value) {
  final text = readString(value);
  if (text == null || text.isEmpty) return null;
  return text;
}

int? readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? readDouble(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

bool? readBool(Object? value) {
  if (value is bool) return value;
  return null;
}

/// 从 ISO-8601 字符串或 Unix 毫秒整数读取毫秒时间戳。
int? readTimestampMs(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  final iso = readString(value);
  if (iso == null || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.millisecondsSinceEpoch;
}

/// 读取并深冻结一个 JSON 对象；非 Map 返回 null。
Map<String, dynamic>? readMap(Object? value) {
  if (value is Map) {
    final frozen = readAny(value);
    if (frozen is Map<String, dynamic>) return frozen;
  }
  return null;
}

Map<String, dynamic> readMapOrEmpty(Object? value) {
  return readMap(value) ?? const <String, dynamic>{};
}

/// 读取一个 JSON 数组并深冻结；非 List 返回空常量列表。
List<dynamic> readList(Object? value) {
  if (value is Iterable) {
    final frozen = readAny(value);
    if (frozen is List<dynamic>) return frozen;
  }
  return const <dynamic>[];
}

/// 读取数组中的对象元素，忽略非对象项。
List<Map<String, dynamic>> readMapList(Object? value) {
  final result = <Map<String, dynamic>>[];
  for (final entry in readList(value)) {
    final map = readMap(entry);
    if (map != null) result.add(map);
  }
  return List<Map<String, dynamic>>.unmodifiable(result);
}

List<String> readStringList(Object? value) {
  final result = <String>[];
  for (final entry in readList(value)) {
    final text = readString(entry);
    if (text != null) result.add(text);
  }
  return List<String>.unmodifiable(result);
}

/// 对 Map 做浅合并并重新冻结，用于 `item.updated` 的 `set` 浅合并。
Map<String, dynamic> freezeMap(Map<String, dynamic> map) {
  return Map<String, dynamic>.unmodifiable(map);
}
