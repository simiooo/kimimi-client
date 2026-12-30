import 'package:kimi_protocol/commands.dart';

import '../../../core/api/exceptions.dart';
import '../../../core/api/models.dart';

/// 将认证接口异常转换为中文友好行内文案。
String friendlyAuthError(
  Object error, {
  String unauthorizedMessage = '用户名或密码错误',
  String networkMessage = '无法连接服务器，请检查连接地址与网络',
  String fallbackMessage = '操作失败，请稍后重试',
}) {
  if (error is GatewayApiException) {
    if (error.kind == ApiErrorKind.unauthorized ||
        error.httpStatus == 401 ||
        error.code == 401 ||
        (error.code >= 40100 && error.code < 40200)) {
      return unauthorizedMessage;
    }
    if (error.kind == ApiErrorKind.rateLimited ||
        error.kind == ApiErrorKind.rateLimitedBan ||
        error.httpStatus == 429) {
      final seconds = authRetryAfterSeconds(error) ?? 5;
      return '尝试过于频繁，请 $seconds 秒后重试';
    }
    if (error.kind == ApiErrorKind.network ||
        error.kind == ApiErrorKind.timeout ||
        error.kind == ApiErrorKind.gatewayOrTimeout5xx) {
      return networkMessage;
    }
    if (error.kind == ApiErrorKind.forbidden) {
      return error.msg.isNotEmpty ? error.msg : '没有权限执行此操作';
    }
    if (error.kind == ApiErrorKind.validation) {
      return error.msg.isNotEmpty ? error.msg : '输入信息有误，请检查后重试';
    }
    if (error.kind == ApiErrorKind.notFound) {
      return '服务器未找到该接口，请检查连接地址是否正确';
    }
    if (error.isCancelled) return '请求已取消';
    return error.msg.isNotEmpty ? error.msg : fallbackMessage;
  }
  if (error is CommandException) {
    if (error.httpStatus == 401 ||
        error.code == 401 ||
        (error.code >= 40100 && error.code < 40200)) {
      return unauthorizedMessage;
    }
    if (error.httpStatus == 429 || error.code == 42901) {
      return '尝试过于频繁，请 5 秒后重试';
    }
    if (error.httpStatus == 0 || error.code == kCommandInvalidResponseCode) {
      return networkMessage;
    }
    return error.message.isNotEmpty ? error.message : fallbackMessage;
  }
  if (error is FormatException) return error.message;
  return fallbackMessage;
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
