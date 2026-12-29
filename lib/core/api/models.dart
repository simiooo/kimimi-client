import 'dart:math' as math;

/// 错误语义分类。映射只依据 HTTP 状态码与整数业务 [ApiError.code]，
/// 不解析 msg 文案，保证纯函数可单测。
enum ApiErrorKind {
  /// 传输层失败（DNS/连接被重置/SocketException 等），本地合成错误 code 为 -1。
  network,

  /// 连接/发送/接收超时（Dio connectionTimeout/sendTimeout/receiveTimeout）。
  timeout,

  /// 调用方主动取消（CancelToken / close）。绝不可重试。
  cancelled,

  /// 上游鉴权失败封禁：HTTP 429 且包络 code == 42901。
  /// 来源 IP 会被封 60s，客户端对 host 冷却 65–70s 且期间零发包。
  rateLimitedBan,

  /// 普通限流 HTTP 429（包络 code != 42901），按 Retry-After 或 5s/10s/20s 退避。
  rateLimited,

  /// HTTP 401 或 code 401xx（access token 过期/鉴权失败）。
  unauthorized,

  /// HTTP 403 或权限类业务码（42007/42010/42012 等）。
  forbidden,

  /// HTTP 409 或 409xx 业务冲突（如 40901 SESSION_BUSY、40922 PAGE_TOKEN_MISMATCH）。
  conflict,

  /// HTTP 404 或 404xx（会话/prompt/interaction 不存在）。
  notFound,

  /// HTTP 400/422 或 40001 等参数校验错误。
  validation,

  /// HTTP 408/502/503/504（以及其它 5xx）。
  gatewayOrTimeout5xx,

  /// HTTP 2xx 但包络 code 非 0 的其它业务错误。
  business,

  /// 无法归类的 HTTP 错误。
  unknownHttp,
}

/// 42901 AUTH_RATE_LIMIT_CODE：上游鉴权失败封禁来源 IP 60s（见 PLAN §4.4(A)）。
const int codeAuthRateLimitBan = 42901;

/// 永不自动重试的业务码清单（PLAN §4.3 / §4.4(B)）：
/// - `40001` 参数不合法、`40006` 目录重复；
/// - `403` 权限拒绝，以及 Gateway 权限类业务码 `42007`/`42010`/`42012`；
/// - `40401`/`40402`/`40404` 资源不存在、`40407` FILE_NOT_FOUND；
/// - `40902` 交互已结束、`40927` prompt ID 冲突；
/// - `41001`/`41002` 审批/问题过期、`41003` FILE_EXPIRED；
/// - `41307` 请求体过大；
/// - `42901` 鉴权封禁（由 HostBanGuard 冷却处理，绝不重试）；
/// - `40922` PAGE_TOKEN_MISMATCH 与 `40932` SESSION_STALE 由上层特殊自愈
///   （丢弃旧 page_token / Gateway `:reload`），网络层不盲重发；
/// - 文件过期 `41003`/`40407` 客户端不盲目重发 prompt body（由 Gateway 或上层预检处理）。
const Set<int> neverAutoRetryCodes = <int>{
  40001,
  40006,
  403,
  40401,
  40402,
  40404,
  40407,
  40902,
  40922,
  40927,
  40932,
  41001,
  41002,
  41003,
  41307,
  42007,
  42010,
  42012,
  42901,
};

/// 特殊单次自愈错误码：40922 丢弃旧 page_token 重拉第 1 页；
/// 40932 由 Gateway 服务端执行 `:reload`。网络层只打标，不盲重发。
const Set<int> specialRecoverableCodes = <int>{40922, 40932};

/// 权限类业务码（HTTP 状态可能随上游变化，按 code 也判为 forbidden）。
const Set<int> forbiddenPermissionCodes = <int>{403, 42007, 42010, 42012};

/// 永不可自动重试的业务码谓词。
bool isNeverAutoRetryCode(int code) => neverAutoRetryCodes.contains(code);

/// 特殊自愈错误码谓词（40922 / 40932）。
bool isSpecialRecoverableCode(int code) =>
    specialRecoverableCodes.contains(code);

/// 只依据 HTTP 状态码与整数 code 映射错误大类。
ApiErrorKind classifyApiErrorKind({int? httpStatus, required int code}) {
  if (code == codeAuthRateLimitBan) return ApiErrorKind.rateLimitedBan;
  if (httpStatus == 429 || (code > 0 && code ~/ 100 == 429)) {
    return ApiErrorKind.rateLimited;
  }
  if (httpStatus == 401 || code == 401 || (code >= 40100 && code < 40200)) {
    return ApiErrorKind.unauthorized;
  }
  if (httpStatus == 403 ||
      code == 403 ||
      forbiddenPermissionCodes.contains(code) ||
      (code >= 40300 && code < 40400)) {
    return ApiErrorKind.forbidden;
  }
  if (httpStatus == 404 || (code >= 40400 && code < 40500)) {
    return ApiErrorKind.notFound;
  }
  if (httpStatus == 408 ||
      httpStatus == 502 ||
      httpStatus == 503 ||
      httpStatus == 504 ||
      (httpStatus != null && httpStatus >= 500)) {
    return ApiErrorKind.gatewayOrTimeout5xx;
  }
  if (httpStatus == 400 ||
      httpStatus == 422 ||
      code == 40001 ||
      (code >= 40000 && code < 40100) ||
      (code >= 41300 && code < 41400)) {
    return ApiErrorKind.validation;
  }
  if (httpStatus == 409 || (code >= 40900 && code < 41000)) {
    return ApiErrorKind.conflict;
  }
  if ((code >= 41000 && code < 41100) || (code >= 41200 && code < 41300)) {
    return ApiErrorKind.conflict;
  }
  if (httpStatus != null && httpStatus >= 200 && httpStatus < 300) {
    return ApiErrorKind.business;
  }
  return ApiErrorKind.unknownHttp;
}

/// 不可变错误值对象。
///
/// `code < 0` 表示响应体没有有效整数包络 code：取值 `-httpStatus`
/// （无 HTTP 状态时取 `-1`），此时以 [httpStatus] 与 [kind] 判定。
class ApiError {
  ApiError({
    required this.code,
    this.msg = '',
    this.requestId,
    Map<String, dynamic>? details,
    String? reason,
    this.httpStatus,
    required this.kind,
    this.retryAfter,
  }) : details = details == null
           ? null
           : Map<String, dynamic>.unmodifiable(
               Map<String, dynamic>.from(details),
             ),
       reason = reason ?? _extractReason(details);

  /// 业务错误码；`< 0` 为非标准包络 HTTP 错误（`-httpStatus`）或本地合成错误。
  final int code;
  final String msg;
  final String? requestId;
  final Map<String, dynamic>? details;
  final String? reason;
  final int? httpStatus;
  final ApiErrorKind kind;

  /// 普通 HTTP 429 的 `Retry-After` 解析结果（若响应头存在）。
  final Duration? retryAfter;

  static String? _extractReason(Map<String, dynamic>? details) {
    if (details == null) return null;
    final raw = details['reason'];
    return raw is String ? raw : null;
  }

  /// 从上游包络 `{code, msg, data, request_id, details}` 构造。
  factory ApiError.fromEnvelope({
    required int code,
    String msg = '',
    String? requestId,
    Map<String, dynamic>? details,
    int? httpStatus,
    Duration? retryAfter,
  }) {
    return ApiError(
      code: code,
      msg: msg,
      requestId: requestId,
      details: details,
      httpStatus: httpStatus,
      kind: classifyApiErrorKind(httpStatus: httpStatus, code: code),
      retryAfter: retryAfter,
    );
  }

  /// 非标准包络（HTML 502、无 body 等）HTTP 错误：
  /// `code = httpStatus > 0 ? -httpStatus : -1`。
  factory ApiError.httpFallback({
    int? httpStatus,
    String msg = '',
    String? requestId,
    Map<String, dynamic>? details,
    Duration? retryAfter,
  }) {
    final code = (httpStatus != null && httpStatus > 0) ? -httpStatus : -1;
    return ApiError(
      code: code,
      msg: msg,
      requestId: requestId,
      details: details,
      httpStatus: httpStatus,
      kind: classifyApiErrorKind(httpStatus: httpStatus, code: code),
      retryAfter: retryAfter,
    );
  }

  factory ApiError.cancelled({String msg = 'Request cancelled'}) {
    return ApiError(code: -1, msg: msg, kind: ApiErrorKind.cancelled);
  }

  factory ApiError.network({String msg = 'Network connection failed'}) {
    return ApiError(code: -1, msg: msg, kind: ApiErrorKind.network);
  }

  factory ApiError.timeout({String msg = 'Request timed out'}) {
    return ApiError(code: -1, msg: msg, kind: ApiErrorKind.timeout);
  }

  /// 42901 封禁冷却错误：带剩余冷却毫秒数，供 UI 倒计时。
  factory ApiError.hostBanned({
    required int remainingMs,
    required int cooldownUntilMs,
  }) {
    return ApiError(
      code: codeAuthRateLimitBan,
      msg: 'Host is cooling down after auth rate limit ban',
      details: <String, dynamic>{
        'remaining_ms': remainingMs,
        'cooldown_until_ms': cooldownUntilMs,
      },
      httpStatus: 429,
      kind: ApiErrorKind.rateLimitedBan,
    );
  }

  int? get remainingMs {
    final raw = details?['remaining_ms'];
    return raw is int ? raw : (raw is num ? raw.toInt() : null);
  }

  bool get isBanError => kind == ApiErrorKind.rateLimitedBan;

  bool get isCancelled => kind == ApiErrorKind.cancelled;

  ApiError copyWith({
    int? code,
    String? msg,
    String? requestId,
    Map<String, dynamic>? details,
    String? reason,
    int? httpStatus,
    ApiErrorKind? kind,
    Duration? retryAfter,
  }) {
    return ApiError(
      code: code ?? this.code,
      msg: msg ?? this.msg,
      requestId: requestId ?? this.requestId,
      details: details ?? this.details,
      reason: reason ?? this.reason,
      httpStatus: httpStatus ?? this.httpStatus,
      kind: kind ?? this.kind,
      retryAfter: retryAfter ?? this.retryAfter,
    );
  }

  @override
  String toString() {
    return 'ApiError(code: $code, kind: ${kind.name}, httpStatus: $httpStatus, '
        'msg: $msg, requestId: $requestId, details: $details)';
  }
}

/// 可自动重试的瞬时传输类失败：
/// 网络连接异常 / 超时 / HTTP 408、502、503、504。
/// 普通 429（`rateLimited`）单独由重试策略按 Retry-After 退避，不在此列。
bool isTransientNetworkFailure(ApiError error) {
  if (error.kind == ApiErrorKind.network ||
      error.kind == ApiErrorKind.timeout) {
    return true;
  }
  final status = error.httpStatus;
  return status == 408 || status == 502 || status == 503 || status == 504;
}

/// Full Jitter 退避：`sleep = random_uniform(0, min(cap, base * 2^attempt))`。
/// [attempt] 从 0 开始（首次重试）。
Duration fullJitterBackoff({
  required int attempt,
  required Duration base,
  required Duration cap,
  required math.Random random,
}) {
  final safeAttempt = math.max(0, attempt);
  final upperUs = math.min(
    cap.inMicroseconds.toDouble(),
    base.inMicroseconds * math.pow(2, safeAttempt).toDouble(),
  );
  if (upperUs <= 0) return Duration.zero;
  final pickedUs = (random.nextDouble() * upperUs).floor();
  return Duration(microseconds: pickedUs);
}
