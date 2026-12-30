import 'package:kimi_protocol/commands.dart';

import '../../../core/api/exceptions.dart';
import '../../../core/api/models.dart';
import '../../../l10n/l10n.dart';

/// 将认证接口异常转换为面向用户的友好行内文案。
String friendlyAuthError(
  Object error, {
  String? unauthorizedMessage,
  String? networkMessage,
  String? fallbackMessage,
}) {
  final l10n = L10n.current;
  final unauthorized = unauthorizedMessage ?? l10n.authErrorInvalidCredentials;
  final network = networkMessage ?? l10n.authErrorNetwork;
  final fallback = fallbackMessage ?? l10n.authErrorFallback;
  if (error is GatewayApiException) {
    if (error.kind == ApiErrorKind.unauthorized ||
        error.httpStatus == 401 ||
        error.code == 401 ||
        (error.code >= 40100 && error.code < 40200)) {
      return unauthorized;
    }
    if (error.kind == ApiErrorKind.rateLimited ||
        error.kind == ApiErrorKind.rateLimitedBan ||
        error.httpStatus == 429) {
      final seconds = authRetryAfterSeconds(error) ?? 5;
      return l10n.authErrorRateLimited(seconds);
    }
    if (error.kind == ApiErrorKind.network ||
        error.kind == ApiErrorKind.timeout ||
        error.kind == ApiErrorKind.gatewayOrTimeout5xx) {
      return network;
    }
    if (error.kind == ApiErrorKind.forbidden) {
      return error.msg.isNotEmpty ? error.msg : l10n.authErrorForbidden;
    }
    if (error.kind == ApiErrorKind.validation) {
      return error.msg.isNotEmpty ? error.msg : l10n.authErrorValidation;
    }
    if (error.kind == ApiErrorKind.notFound) {
      return l10n.authErrorNotFound;
    }
    if (error.isCancelled) return l10n.authErrorCancelled;
    return error.msg.isNotEmpty ? error.msg : fallback;
  }
  if (error is CommandException) {
    if (error.httpStatus == 401 ||
        error.code == 401 ||
        (error.code >= 40100 && error.code < 40200)) {
      return unauthorized;
    }
    if (error.httpStatus == 429 || error.code == 42901) {
      return l10n.authErrorRateLimited(5);
    }
    if (error.httpStatus == 0 || error.code == kCommandInvalidResponseCode) {
      return network;
    }
    return error.message.isNotEmpty ? error.message : fallback;
  }
  if (error is FormatException) return error.message;
  return fallback;
}

/// 429 限流 / 封禁需要的倒计时秒数；非限流错误返回 null。
int? authRetryAfterSeconds(Object error) {
  if (error is GatewayApiException) {
    if (error.kind != ApiErrorKind.rateLimited &&
        error.kind != ApiErrorKind.rateLimitedBan &&
        error.httpStatus != 429) {
      return null;
    }
    if (error.retryAfter != null) {
      final ms = error.retryAfter!.inMilliseconds;
      if (ms <= 0) return 0;
      return (ms / 1000).ceil();
    }
    final remaining = error.remainingMs;
    if (remaining != null) {
      if (remaining <= 0) return 0;
      return (remaining / 1000).ceil();
    }
    return null;
  }
  if (error is CommandException &&
      (error.httpStatus == 429 || error.code == 42901)) {
    final raw = error.details?['remaining_ms'];
    if (raw is num && raw > 0) {
      return (raw / 1000).ceil();
    }
    final retryAfter = error.details?['retry_after'];
    if (retryAfter is num && retryAfter > 0) return retryAfter.ceil();
    return 5;
  }
  return null;
}

/// 是否为 429 限流错误（用于 UI 决定倒计时禁用按钮）。
bool isRateLimitedError(Object error) {
  if (error is GatewayApiException) {
    return error.kind == ApiErrorKind.rateLimited ||
        error.kind == ApiErrorKind.rateLimitedBan ||
        error.httpStatus == 429;
  }
  if (error is CommandException) {
    return error.httpStatus == 429 || error.code == 42901;
  }
  return false;
}
