import 'dart:io';

import 'package:dio/dio.dart';

import 'models.dart';
import 'models.dart'
    as api_predicates
    show
        isTransientNetworkFailure,
        isNeverAutoRetryCode,
        isSpecialRecoverableCode;

/// 网络层统一抛给上层的异常，携带结构化不可变 [ApiError]。
///
/// 所有请求入口（GET/POST/PUT/PATCH/DELETE/upload）对外只抛本异常；
/// Dio 的传输层/取消/超时异常在 HostApiClient 内统一映射，调用方无需
/// 关心 Dio 细节。
class GatewayApiException implements Exception {
  const GatewayApiException(this.error);

  final ApiError error;

  int get code => error.code;
  String get msg => error.msg;
  String? get requestId => error.requestId;
  Map<String, dynamic>? get details => error.details;
  String? get reason => error.reason;
  int? get httpStatus => error.httpStatus;
  ApiErrorKind get kind => error.kind;
  Duration? get retryAfter => error.retryAfter;

  /// 冷却剩余毫秒数（仅 `rateLimitedBan` / 42901 封禁错误携带）。
  int? get remainingMs => error.remainingMs;

  bool get isTransientNetworkFailure =>
      api_predicates.isTransientNetworkFailure(error);

  bool get isNeverAutoRetry => api_predicates.isNeverAutoRetryCode(code);

  bool get isSpecialRecoverable =>
      api_predicates.isSpecialRecoverableCode(code);

  bool get isCancelled => error.kind == ApiErrorKind.cancelled;

  bool get isRateLimitedBan => error.kind == ApiErrorKind.rateLimitedBan;

  @override
  String toString() => 'GatewayApiException(${error.toString()})';
}

/// 将 Dio 传输层异常映射为 [ApiError]。
ApiError mapDioExceptionToApiError(DioException exception) {
  final inner = exception.error;
  if (inner is GatewayApiException) return inner.error;

  switch (exception.type) {
    case DioExceptionType.cancel:
      return ApiError.cancelled(msg: exception.message ?? 'Request cancelled');
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return ApiError.timeout(msg: exception.message ?? 'Request timed out');
    case DioExceptionType.connectionError:
    case DioExceptionType.badCertificate:
      return ApiError.network(
        msg: exception.message ?? 'Network connection failed',
      );
    case DioExceptionType.badResponse:
      final response = exception.response;
      if (response != null) {
        final status = response.statusCode;
        return ApiError.httpFallback(
          httpStatus: status,
          msg:
              response.statusMessage ??
              (status != null ? 'HTTP $status' : 'Bad response'),
          requestId: _firstHeaderValue(response.headers, 'x-request-id'),
        );
      }
      return ApiError.network(msg: exception.message ?? 'Bad response');
    case DioExceptionType.unknown:
      if (inner is SocketException ||
          inner is HttpException ||
          inner is HandshakeException ||
          inner is TlsException) {
        return ApiError.network(msg: inner.toString());
      }
      if (exception.response == null) {
        return ApiError.network(
          msg:
              inner?.toString() ?? exception.message ?? 'Unknown network error',
        );
      }
      return ApiError.httpFallback(
        httpStatus: exception.response?.statusCode,
        msg: exception.message ?? 'Unknown error',
      );
  }
}

String? _firstHeaderValue(Headers headers, String name) {
  final values = headers[name];
  if (values == null || values.isEmpty) return null;
  return values.first;
}
