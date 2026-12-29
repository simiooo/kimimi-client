import 'transport.dart';

/// 客户端本地错误码：响应结构异常/缺少必需字段（非上游业务码）。
const int kCommandInvalidResponseCode = -1;

/// 命令适配器统一的业务异常。
///
/// 所有判断只依赖 [code]（整数）与 [httpStatus]，绝不解析 [message] 文本；
/// 语义标签统一从 `details['reason']` 读取（见 [reason]）。
class CommandException implements Exception {
  const CommandException({
    required this.code,
    required this.message,
    this.httpStatus,
    this.details,
  });

  /// 上游 / Gateway 透传的业务数字 code；本地响应异常为 [kCommandInvalidResponseCode]。
  final int code;

  final String message;
  final int? httpStatus;
  final Map<String, dynamic>? details;

  /// `details['reason']` 语义标签（非字符串时为 null）。
  String? get reason {
    final raw = details?['reason'];
    return raw is String ? raw : null;
  }

  /// 40402 PROMPT_NOT_FOUND（prompt 已被消费或已不在队列）。
  bool get isPromptGone => code == 40402;

  /// 40911 SESSION_UNDO_UNAVAILABLE（撤销遇到压缩边界或不可撤销）。
  bool get isUndoBoundary => code == 40911;

  /// 40421 TURN_NOT_FOUND。
  bool get isTurnNotFound => code == 40421;

  /// 40901 SESSION_BUSY（压缩/其他历史锁占用等）。
  bool get isSessionBusy => code == 40901;

  /// 40943 WORKTREE_STATE_INVALID。
  bool get isWorktreeStateInvalid => code == 40943;

  /// 42002 IDEMPOTENCY_KEY_REUSED（同幂等键不同 body）。
  bool get isIdempotencyKeyReused => code == 42002;

  /// 42003 FIELD_CONFLICT（profile 字段级版本冲突）。
  bool get isFieldConflict => code == 42003;

  /// 42004 QUEUE_VERSION_CONFLICT。
  bool get isQueueVersionConflict => code == 42004;

  @override
  String toString() => 'CommandException(code: $code, httpStatus: $httpStatus, '
      'message: $message, details: $details)';
}

/// 将任意 JSON Map 规范化为 `Map<String, dynamic>`；非 Map 返回 null。
Map<String, dynamic>? asStringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, val) => MapEntry(key.toString(), val));
  }
  return null;
}

/// 将 JSON 对象安全映射为 String key 的 Map 列表。
List<Map<String, dynamic>> asMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  final result = <Map<String, dynamic>>[];
  for (final entry in value) {
    final map = asStringKeyedMap(entry);
    if (map != null) result.add(map);
  }
  return result;
}

CommandException _exceptionFromEnvelope(
  int code,
  int httpStatus,
  Map<String, dynamic> map,
) {
  return CommandException(
    code: code,
    httpStatus: httpStatus,
    message: _asText(map['msg']) ??
        _asText(map['message']) ??
        'request failed with code $code',
    details: asStringKeyedMap(map['details']),
  );
}

String? _asText(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

/// 统一解包 Gateway / 上游响应包络并返回业务 data。
///
/// 规则：
/// * body 是含 `code` 的 Map 且 `code != 0` → 抛 [CommandException]；
/// * body 是含 `code == 0` 与 `data` 的 Map → 返回 `data`；
/// * `statusCode >= 400` 且 body 是含 `code` 的 Map → 抛 [CommandException]；
/// * 普通 Map（已被上层解包过的 data）且 `statusCode` 为 2xx → 直接返回该 Map；
/// * 其余非 2xx 响应也抛 [CommandException]（[kCommandInvalidResponseCode]）。
Object? unwrapEnvelope(TransportResponse response, {String? operation}) {
  final raw = response.body;
  final map = asStringKeyedMap(raw);
  if (map != null) {
    final rawCode = map['code'];
    if (rawCode is int) {
      if (rawCode != 0) {
        throw _exceptionFromEnvelope(rawCode, response.statusCode, map);
      }
      if (response.statusCode >= 400) {
        throw _exceptionFromEnvelope(rawCode, response.statusCode, map);
      }
      if (map.containsKey('data')) return map['data'];
      return map;
    }
    if (response.statusCode >= 400) {
      throw _exceptionFromEnvelope(
        kCommandInvalidResponseCode,
        response.statusCode,
        map,
      );
    }
    return map;
  }

  if (response.statusCode >= 400) {
    final message = _asText(raw) ?? 'HTTP ${response.statusCode}';
    throw CommandException(
      code: kCommandInvalidResponseCode,
      httpStatus: response.statusCode,
      message: operation == null ? message : '$operation: $message',
    );
  }
  return raw;
}
