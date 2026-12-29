import 'dart:convert';
import 'dart:io' show HttpDate;
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'exceptions.dart';
import 'models.dart';

/// 上游 REST 包络 `{code, msg, data, request_id, details}` 解析结果。
class EnvelopeResponse {
  const EnvelopeResponse({
    required this.code,
    required this.msg,
    required this.data,
    this.requestId,
    this.details,
    this.httpStatus,
  });

  final int code;
  final String msg;
  final dynamic data;
  final String? requestId;
  final Map<String, dynamic>? details;
  final int? httpStatus;

  /// 解码 data；传入 [decode] 时对 data 做类型转换。
  T dataAs<T>([T Function(dynamic data)? decode]) {
    if (decode != null) return decode(data);
    return data as T;
  }

  Map<String, dynamic>? get dataMap {
    final raw = data;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  List<dynamic>? get dataList {
    final raw = data;
    if (raw is List) return List<dynamic>.from(raw);
    return null;
  }

  @override
  String toString() {
    return 'EnvelopeResponse(code: $code, msg: $msg, requestId: $requestId, '
        'httpStatus: $httpStatus, data: $data)';
  }
}

/// 兼容响应头非 application/json 但 body 确实是 JSON 字符串的情况。
/// 非 JSON（如 HTML 502 错误页）安全返回 null，绝不抛格式异常。
Map<String, dynamic>? tryDecodeJsonMap(dynamic body) {
  if (body == null) return null;
  if (body is Map) {
    try {
      return Map<String, dynamic>.from(body);
    } catch (_) {
      return null;
    }
  }
  if (body is Uint8List || body is List<int>) {
    try {
      final text = utf8.decode(
        body is Uint8List ? body : Uint8List.fromList(body as List<int>),
        allowMalformed: true,
      );
      return tryDecodeJsonMap(text);
    } catch (_) {
      return null;
    }
  }
  if (body is String) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('{')) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
  }
  return null;
}

int? extractEnvelopeCode(dynamic raw) {
  if (raw is int) return raw;
  if (raw is num) {
    if (raw.isFinite && raw == raw.truncateToDouble()) return raw.toInt();
  }
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

String? _stringOrNull(dynamic raw) {
  if (raw is String) return raw;
  if (raw == null) return null;
  return raw.toString();
}

Map<String, dynamic>? _asStringMap(dynamic raw) {
  if (raw is Map) {
    try {
      return Map<String, dynamic>.from(raw);
    } catch (_) {
      return null;
    }
  }
  return null;
}

String? _responseRequestId(Response response, Map<String, dynamic>? envelope) {
  final fromEnvelope = _stringOrNull(
    envelope?['request_id'] ?? envelope?['requestId'],
  );
  if (fromEnvelope != null && fromEnvelope.isNotEmpty) return fromEnvelope;
  final headerValue = response.headers.value('x-request-id');
  if (headerValue != null && headerValue.isNotEmpty) return headerValue;
  return null;
}

/// 解析 `Retry-After` 响应头：支持秒数与 HTTP-date。
Duration? parseRetryAfterHeader(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final seconds = int.tryParse(trimmed);
  if (seconds != null) {
    return Duration(seconds: seconds < 0 ? 0 : seconds);
  }
  try {
    final date = HttpDate.parse(trimmed);
    final delta = date.difference(DateTime.now().toUtc());
    return delta.isNegative ? Duration.zero : delta;
  } catch (_) {
    return null;
  }
}

Duration? _retryAfterFromResponse(Response response) {
  return parseRetryAfterHeader(response.headers.value('retry-after'));
}

String _summarizeRawBody(dynamic body) {
  if (body == null) return '';
  String text;
  if (body is String) {
    text = body;
  } else if (body is Uint8List || body is List<int>) {
    try {
      text = utf8.decode(
        body is Uint8List ? body : Uint8List.fromList(body as List<int>),
        allowMalformed: true,
      );
    } catch (_) {
      return '';
    }
  } else {
    text = body.toString();
  }
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= 160) return singleLine;
  return '${singleLine.substring(0, 160)}…';
}

/// 统一包络解析：
/// - HTTP 2xx 且包络 code == 0 → 返回 [EnvelopeResponse]；
/// - 包络 code 为非 0 整数（无论 HTTP 2xx 还是非 2xx）→ 抛 [GatewayApiException]；
/// - HTTP 非 2xx 无有效包络（如 HTML 502）→ 安全映射为 `code = -httpStatus`
///   的 [GatewayApiException]；
/// - HTTP 2xx 但 body 非包络（如二进制导出）→ 视为成功，data 保留原始响应体。
EnvelopeResponse parseEnvelopeResponse(Response response) {
  final status = response.statusCode;
  final okStatus = status != null && status >= 200 && status < 300;
  final envelope = tryDecodeJsonMap(response.data);
  final requestId = _responseRequestId(response, envelope);
  final details = _asStringMap(envelope?['details']);
  final retryAfter = _retryAfterFromResponse(response);

  if (envelope != null && envelope.containsKey('code')) {
    final code = extractEnvelopeCode(envelope['code']);
    if (code != null) {
      final msg = _stringOrNull(envelope['msg'] ?? envelope['message']) ?? '';
      if (code == 0 && okStatus) {
        return EnvelopeResponse(
          code: 0,
          msg: msg,
          data: envelope['data'],
          requestId: requestId,
          details: details,
          httpStatus: status,
        );
      }
      if (code != 0) {
        throw GatewayApiException(
          ApiError.fromEnvelope(
            code: code,
            msg: msg,
            requestId: requestId,
            details: details,
            httpStatus: status,
            retryAfter: retryAfter,
          ),
        );
      }
    }
  }

  if (okStatus) {
    return EnvelopeResponse(
      code: 0,
      msg: '',
      data: response.data,
      requestId: requestId,
      details: details,
      httpStatus: status,
    );
  }

  final envelopeMsg = envelope == null
      ? null
      : _stringOrNull(envelope['msg'] ?? envelope['message']);
  final summary = _summarizeRawBody(response.data);
  final fallbackMsg = (envelopeMsg != null && envelopeMsg.isNotEmpty)
      ? envelopeMsg
      : (response.statusMessage != null && response.statusMessage!.isNotEmpty
            ? response.statusMessage!
            : (summary.isNotEmpty
                  ? summary
                  : (status != null ? 'HTTP $status' : 'HTTP request failed')));

  throw GatewayApiException(
    ApiError.httpFallback(
      httpStatus: status,
      msg: fallbackMsg,
      requestId: requestId,
      details: details,
      retryAfter: retryAfter,
    ),
  );
}

/// 拦截器：将 HTTP 非 2xx 以及 HTTP 2xx 但包络 code != 0 的响应统一转成
/// 直接向调用方抛出的 [GatewayApiException]，保留 request_id 与 details。
class EnvelopeErrorInterceptor extends Interceptor {
  const EnvelopeErrorInterceptor();

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    try {
      parseEnvelopeResponse(response);
      handler.next(response);
    } on GatewayApiException catch (error) {
      handler.rejectCustom(error, response.requestOptions);
    } catch (_) {
      handler.next(response);
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final inner = err.error;
    if (inner is GatewayApiException) {
      handler.rejectCustom(inner, err.requestOptions);
      return;
    }
    final response = err.response;
    if (response != null) {
      try {
        parseEnvelopeResponse(response);
        handler.next(err);
      } on GatewayApiException catch (error) {
        handler.rejectCustom(error, err.requestOptions);
      } catch (_) {
        handler.next(err);
      }
      return;
    }
    handler.next(err);
  }
}
