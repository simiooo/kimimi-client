import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'auth_refresh.dart';
import 'ban_guard.dart';
import 'envelope.dart';
import 'exceptions.dart';
import 'inflight_get_deduper.dart';
import 'models.dart';
import 'retry_policy.dart';
import '../../l10n/l10n.dart';

/// 42901 冷却拦截器：位于 Dio 拦截器链最前面，冷却期内直接本地
/// reject（不发网络请求），与 [HostApiClient] 入口前置检查双保险。
class HostBanInterceptor extends Interceptor {
  HostBanInterceptor({required this.hostKey, required this.banGuard});

  final String hostKey;
  final HostBanGuard banGuard;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      banGuard.checkAllowed(hostKey);
      handler.next(options);
    } on GatewayApiException catch (error) {
      handler.rejectCustom(error, options);
    }
  }
}

/// 只注入当前 Bearer token 的轻量拦截器；绝不生成幂等键或 prompt_id。
/// 支持 `extra['skip_auth'] == true` 跳过鉴权头，以及 401 刷新后通过
/// `extra['__auth_token_override']` 强制使用新 token 重放。
class AuthHeaderInterceptor extends Interceptor {
  AuthHeaderInterceptor({
    this.accessTokenProvider,
    this.skipAuthExtraKey = HostApiClient.extraSkipAuth,
    this.tokenOverrideExtraKey = HostApiClient.extraAuthTokenOverride,
  });

  final String? Function()? accessTokenProvider;
  final String skipAuthExtraKey;
  final String tokenOverrideExtraKey;

  static const String authorizationHeader = 'Authorization';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[skipAuthExtraKey] == true) {
      handler.next(options);
      return;
    }
    final override = options.extra[tokenOverrideExtraKey];
    final String? token;
    if (override is String && override.isNotEmpty) {
      token = override;
    } else {
      token = accessTokenProvider?.call();
    }
    if (token != null && token.isNotEmpty) {
      options.headers[authorizationHeader] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// 按当前应用语言附加 `Accept-Language`（网关据此返回对应语言的错误消息）。
class AcceptLanguageInterceptor extends Interceptor {
  const AcceptLanguageInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!options.headers.containsKey('Accept-Language')) {
      options.headers['Accept-Language'] =
          L10n.current.localeName.toLowerCase().startsWith('en') ? 'en' : 'zh';
    }
    handler.next(options);
  }
}

class _RequestSpec {
  const _RequestSpec({
    required this.method,
    required this.path,
    this.data,
    this.queryParameters,
    this.cancelToken,
    this.extra,
    this.headers,
    this.contentType,
    this.onSendProgress,
    this.connectTimeout,
    this.receiveTimeout,
  });

  final String method;
  final String path;
  final Object? data;
  final Map<String, dynamic>? queryParameters;
  final CancelToken? cancelToken;
  final Map<String, dynamic>? extra;
  final Map<String, String>? headers;
  final String? contentType;
  final ProgressCallback? onSendProgress;
  final Duration? connectTimeout;
  final Duration? receiveTimeout;
}

/// 单 host 的组合式 REST 门面。
///
/// 架构选择（为什么不在 Dio 拦截器里重试/刷新）：
/// - 401 单飞刷新 + 重放、退避次数、总预算计时、42901 冷却检查都放在
///   [HostApiClient] 的显式状态机循环里，避免 `onError` 内 `dio.fetch`
///   再次穿过整条拦截器链导致重放/重试计数叠加与递归状态混乱；
/// - Dio 层仅保留两个无状态拦截器：[AuthHeaderInterceptor]（注入 token）
///   与 [EnvelopeErrorInterceptor]（非 2xx / 业务 code != 0 解析为
///   [GatewayApiException]）；
/// - 幂等写重试前把 body 一次性冻结为固定字节（String / Uint8List），
///   循环内复用同一引用，绝不在重试时重新调用业务回调构造新 body，
///   也绝不自动生成 `Idempotency-Key` 或 `prompt_id`。
///
/// `extra` 约定：
/// - `idempotent_write`：`true` 表示写请求带强幂等键保护（固定 prompt_id /
///   Idempotency-Key / client_file_id），允许在瞬时错误下重发同一固定 body；
/// - `skip_auth`：`true` 时不注入 `Authorization`（登录/刷新接口）；
/// - `__auth_replayed` / `__auth_token_override`：内部保留键，调用方勿传。
class HostApiClient {
  HostApiClient({
    required String baseUrl,
    String? Function()? accessTokenProvider,
    TokenRefreshCoordinator? refreshCoordinator,
    TokenRefreshFn? refreshToken,
    AuthFailedCallback? onAuthFailed,
    HostBanGuard? banGuard,
    RetryConfig retryConfig = const RetryConfig(),
    RetryPolicy? retryPolicy,
    DelayScheduler? delayScheduler,
    math.Random? random,
    this.linkQualityProvider,
    HttpClientAdapter? httpClientAdapter,
    Map<String, String>? defaultHeaders,
    String? hostKey,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) : _baseUrl = baseUrl,
       _accessTokenProvider = accessTokenProvider,
       _banGuard = banGuard ?? HostBanGuard(),
       _retryPolicy =
           retryPolicy ?? RetryPolicy(config: retryConfig, random: random),
       _delayScheduler = delayScheduler ?? const TimerDelayScheduler(),
       _hostKey = hostKey ?? deriveHostKey(baseUrl) {
    _refreshCoordinator =
        refreshCoordinator ??
        ((refreshToken != null || onAuthFailed != null)
            ? TokenRefreshCoordinator(
                refresh:
                    refreshToken ??
                    () async =>
                        throw StateError('No refreshToken handler configured'),
                onAuthFailed: onAuthFailed,
              )
            : null);

    final initialProfile = _currentTimeoutProfile;
    final baseOptions = BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: connectTimeout ?? initialProfile.connectTimeout,
      receiveTimeout: receiveTimeout ?? initialProfile.receiveTimeout,
      sendTimeout: connectTimeout ?? initialProfile.sendTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      receiveDataWhenStatusError: true,
      headers: <String, dynamic>{...?defaultHeaders},
    );
    _dio = Dio(baseOptions);
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }
    _dio.interceptors.add(
      HostBanInterceptor(hostKey: _hostKey, banGuard: _banGuard),
    );
    _dio.interceptors.add(
      AuthHeaderInterceptor(accessTokenProvider: accessTokenProvider),
    );
    _dio.interceptors.add(const AcceptLanguageInterceptor());
    _dio.interceptors.add(const EnvelopeErrorInterceptor());
    _deduper = InFlightGetDeduper(hostKey: _hostKey, execute: _executeGet);
  }

  static const String extraIdempotentWrite = 'idempotent_write';
  static const String extraSkipAuth = 'skip_auth';
  static const String extraAuthReplayed = '__auth_replayed';
  static const String extraAuthTokenOverride = '__auth_token_override';

  static const String octetStreamContentType = 'application/octet-stream';

  static String deriveHostKey(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    return baseUrl;
  }

  final String _baseUrl;
  final String? Function()? _accessTokenProvider;
  final HostBanGuard _banGuard;
  final RetryPolicy _retryPolicy;
  final DelayScheduler _delayScheduler;
  final LinkQualityProvider? linkQualityProvider;
  final String _hostKey;
  late final TokenRefreshCoordinator? _refreshCoordinator;
  late final Dio _dio;
  late final InFlightGetDeduper _deduper;

  final CancelToken _closeToken = CancelToken();
  final Set<CancelToken> _activeRequestTokens = <CancelToken>{};
  bool _closed = false;

  String get baseUrl => _baseUrl;

  String get hostKey => _hostKey;

  Dio get rawDio => _dio;

  /// 当前 host 的 42901 冷却剩余毫秒数（0 表示未封禁）。
  int get banCooldownRemainingMs => _banGuard.remainingMs(_hostKey);

  /// 重置 401 刷新失败通知闩锁（重新配置/重新登录后调用，使后续 401 能再次
  /// 通知 `onAuthFailed`）。
  void resetAuthFailureLatch() {
    _refreshCoordinator?.reset();
  }

  bool get isBanned => banCooldownRemainingMs > 0;

  TimeoutProfile get _currentTimeoutProfile {
    final provider = linkQualityProvider;
    return timeoutProfileFor(provider?.currentQuality ?? LinkQuality.good);
  }

  /// 纯幂等读 GET：自动走相同请求合并（[InFlightGetDeduper]）与重试策略。
  Future<EnvelopeResponse> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, dynamic>? extra,
  }) {
    if (_closed) return Future<EnvelopeResponse>.error(_closedError());
    if (cancelToken?.isCancelled ?? false) {
      return Future<EnvelopeResponse>.error(
        GatewayApiException(
          ApiError.cancelled(msg: 'Request cancelled by caller'),
        ),
      );
    }
    return _deduper.get(
      path,
      queryParameters: queryParameters,
      callerCancelToken: cancelToken,
      extra: extra,
    );
  }

  Future<EnvelopeResponse> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, dynamic>? extra,
    Map<String, String>? headers,
    String? contentType,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) {
    return _sendSpec(
      _RequestSpec(
        method: 'POST',
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        extra: extra,
        headers: headers,
        contentType: contentType,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  Future<EnvelopeResponse> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, dynamic>? extra,
    Map<String, String>? headers,
    String? contentType,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) {
    return _sendSpec(
      _RequestSpec(
        method: 'PUT',
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        extra: extra,
        headers: headers,
        contentType: contentType,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  Future<EnvelopeResponse> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, dynamic>? extra,
    Map<String, String>? headers,
    String? contentType,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) {
    return _sendSpec(
      _RequestSpec(
        method: 'PATCH',
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        extra: extra,
        headers: headers,
        contentType: contentType,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  Future<EnvelopeResponse> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, dynamic>? extra,
    Map<String, String>? headers,
    String? contentType,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) {
    return _sendSpec(
      _RequestSpec(
        method: 'DELETE',
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        extra: extra,
        headers: headers,
        contentType: contentType,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  /// 文件上传：PUT 字节流，支持 `List<int>` 或 `Stream<List<int>>`、
  /// `onSendProgress` 进度回调与 `CancelToken` 取消。
  /// 仅 `List<int>` body 可在 `extra['idempotent_write'] == true` 时重发
  /// 完全相同的字节；Stream body 不可重放，不自动重试。
  Future<EnvelopeResponse> upload(
    String path, {
    required Object data,
    String? contentType,
    Map<String, dynamic>? extra,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? connectTimeout,
    Duration? receiveTimeout,
  }) {
    if (data is! List<int> && data is! Stream<List<int>>) {
      throw ArgumentError.value(
        data.runtimeType,
        'data',
        'upload data must be List<int> or Stream<List<int>>',
      );
    }
    return _sendSpec(
      _RequestSpec(
        method: 'PUT',
        path: path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        extra: extra,
        headers: headers,
        contentType: contentType ?? octetStreamContentType,
        onSendProgress: onSendProgress,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  /// 关闭客户端：取消所有 in-flight 内部请求与等待中的退避 Timer，
  /// 之后不再触发任何回调；后续请求本地立即失败（cancelled）。
  void close({bool force = true}) {
    if (_closed) return;
    _closed = true;
    if (!_closeToken.isCancelled) _closeToken.cancel('HostApiClient closed');
    for (final token in _activeRequestTokens.toList()) {
      if (!token.isCancelled) token.cancel('HostApiClient closed');
    }
    _activeRequestTokens.clear();
    _deduper.cancelAll('HostApiClient closed');
    _dio.close(force: force);
  }

  Future<EnvelopeResponse> _executeGet(
    String path,
    Map<String, dynamic>? queryParameters,
    CancelToken internalCancelToken,
    Map<String, dynamic>? extra,
  ) {
    return _sendSpec(
      _RequestSpec(
        method: 'GET',
        path: path,
        queryParameters: queryParameters,
        cancelToken: internalCancelToken,
        extra: extra,
      ),
    );
  }

  GatewayApiException _closedError() {
    return GatewayApiException(
      ApiError.cancelled(msg: 'HostApiClient is closed'),
    );
  }

  Future<EnvelopeResponse> _sendSpec(_RequestSpec spec) async {
    if (_closed) throw _closedError();
    _banGuard.checkAllowed(_hostKey);

    final effectiveToken = _linkCancelToken(spec.cancelToken);
    _activeRequestTokens.add(effectiveToken);
    try {
      _throwIfCancelled(effectiveToken);
      final contentType = _resolveContentType(spec.contentType, spec.headers);
      final frozenData = _freezeBody(spec.data, contentType: contentType);
      final replayableBody = frozenData is! Stream && frozenData is! FormData;
      final baseOptions = _buildRequestOptions(
        spec,
        contentType: contentType,
        data: frozenData,
        cancelToken: effectiveToken,
      );
      final sentWithToken = _requestCarriesToken(spec);

      _throwIfCancelled(effectiveToken);
      final response = await _sendWithAuthReplay(
        baseOptions,
        effectiveToken,
        sentWithToken: sentWithToken,
        replayableBody: replayableBody,
        path: spec.path,
      );
      return parseEnvelopeResponse(response);
    } finally {
      _activeRequestTokens.remove(effectiveToken);
    }
  }

  CancelToken _linkCancelToken(CancelToken? callerToken) {
    final token = CancelToken();
    if (callerToken != null) {
      if (callerToken.isCancelled) {
        token.cancel(callerToken.cancelError?.error ?? 'caller cancelled');
      } else {
        callerToken.whenCancel.then((error) {
          if (!token.isCancelled) token.cancel(error.error);
        });
      }
    }
    if (_closed || _closeToken.isCancelled) {
      if (!token.isCancelled) token.cancel('HostApiClient closed');
    } else {
      _closeToken.whenCancel.then((_) {
        if (!token.isCancelled) token.cancel('HostApiClient closed');
      });
    }
    return token;
  }

  void _throwIfCancelled(CancelToken token) {
    if (_closed) throw _closedError();
    if (token.isCancelled) {
      throw GatewayApiException(
        ApiError.cancelled(
          msg: token.cancelError?.error?.toString() ?? 'Request cancelled',
        ),
      );
    }
  }

  String _resolveContentType(String? explicit, Map<String, String>? headers) {
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (headers != null) {
      for (final entry in headers.entries) {
        if (entry.key.toLowerCase() == Headers.contentTypeHeader) {
          return entry.value;
        }
      }
    }
    return Headers.jsonContentType;
  }

  Object? _freezeBody(Object? data, {required String contentType}) {
    if (data == null) return null;
    if (data is String ||
        data is Uint8List ||
        data is Stream<List<int>> ||
        data is FormData) {
      return data;
    }
    if (data is List<int>) return Uint8List.fromList(data);
    if (Transformer.isJsonMimeType(contentType) &&
        (data is Map || data is List)) {
      // 一次性序列化冻结为固定字符串字节，重试时复用同一字符串。
      return jsonEncode(data);
    }
    return data;
  }

  RequestOptions _buildRequestOptions(
    _RequestSpec spec, {
    required String contentType,
    required Object? data,
    required CancelToken cancelToken,
  }) {
    final profile = _currentTimeoutProfile;
    final options = Options(
      method: spec.method,
      connectTimeout: spec.connectTimeout ?? profile.connectTimeout,
      receiveTimeout: spec.receiveTimeout ?? profile.receiveTimeout,
      sendTimeout: spec.connectTimeout ?? profile.sendTimeout,
      responseType: ResponseType.json,
      contentType: contentType,
      extra: <String, dynamic>{...?spec.extra},
      headers: spec.headers == null
          ? null
          : <String, dynamic>{...spec.headers!},
    );
    return options.compose(
      _dio.options,
      spec.path,
      data: data,
      queryParameters: spec.queryParameters,
      cancelToken: cancelToken,
      onSendProgress: spec.onSendProgress,
    );
  }

  bool _requestCarriesToken(_RequestSpec spec) {
    if (spec.extra?[extraSkipAuth] == true) return false;
    final provider = _accessTokenProvider;
    if (provider != null) {
      final token = provider();
      if (token != null && token.isNotEmpty) return true;
    }
    final headers = spec.headers;
    if (headers != null) {
      for (final entry in headers.entries) {
        if (entry.key.toLowerCase() == 'authorization' &&
            entry.value.trim().isNotEmpty) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isAuthEndpoint(String path) {
    final lower = path.toLowerCase();
    return lower.contains('/auth/login') || lower.contains('/auth/refresh');
  }

  Future<Response<dynamic>> _sendWithAuthReplay(
    RequestOptions baseOptions,
    CancelToken token, {
    required bool sentWithToken,
    required bool replayableBody,
    required String path,
  }) async {
    try {
      return await _attemptWithRetries(
        baseOptions,
        token,
        replayableBody: replayableBody,
      );
    } on GatewayApiException catch (error) {
      // 即使首请求因内存 token 尚未回填而未带 Authorization，401 也允许先静默刷新/恢复一次并重放。
      final couldRefresh =
          error.kind == ApiErrorKind.unauthorized &&
          error.httpStatus == 401 &&
          replayableBody &&
          !_isAuthEndpoint(path) &&
          baseOptions.extra[extraSkipAuth] != true &&
          baseOptions.extra[extraAuthReplayed] != true;
      final coordinator = _refreshCoordinator;
      if (!couldRefresh || coordinator == null) rethrow;

      final String newToken;
      try {
        newToken = await coordinator.refreshAccessToken();
      } catch (_) {
        // 刷新失败（仅硬 401 已由 coordinator 上报登出）：
        // 这里停止重放并保留原始 unauthorized 错误，绝不重试旧 token。
        throw error;
      }
      _throwIfCancelled(token);
      final replayOptions = baseOptions.copyWith(
        extra: <String, dynamic>{
          ...baseOptions.extra,
          extraAuthReplayed: true,
          extraAuthTokenOverride: newToken,
        },
        headers: Map<String, dynamic>.from(baseOptions.headers),
      );
      try {
        final replayed = await _attemptWithRetries(
          replayOptions,
          token,
          replayableBody: replayableBody,
        );
        coordinator.clearAuthFailureLatch();
        return replayed;
      } on GatewayApiException catch (replayError) {
        if (replayError.kind == ApiErrorKind.unauthorized &&
            replayError.httpStatus == 401) {
          // 新 token 重放仍 401：不再刷新也不重放，仅上报一次跳登录。
          coordinator.reportAuthFailure();
        }
        rethrow;
      }
    }
  }

  Future<Response<dynamic>> _attemptWithRetries(
    RequestOptions baseOptions,
    CancelToken token, {
    required bool replayableBody,
  }) async {
    final config = _retryPolicy.config;
    final maxAttempts = config.maxAttempts < 1 ? 1 : config.maxAttempts;
    var accumulatedMs = 0;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      _banGuard.checkAllowed(_hostKey);
      _throwIfCancelled(token);

      final attemptWatch = Stopwatch()..start();
      ApiError failure = ApiError.network(
        msg: 'Request failed without an error',
      );
      try {
        final attemptOptions = baseOptions.copyWith(
          cancelToken: token,
          extra: Map<String, dynamic>.from(baseOptions.extra),
          headers: Map<String, dynamic>.from(baseOptions.headers),
        );
        return await _dio.fetch<dynamic>(attemptOptions);
      } on GatewayApiException catch (error) {
        failure = error.error;
      } on DioException catch (error) {
        failure = mapDioExceptionToApiError(error);
      } finally {
        attemptWatch.stop();
      }

      accumulatedMs += attemptWatch.elapsedMilliseconds;
      // 仅上游真实 42901（无本地冷却剩余毫秒 details）才写冷却窗口；
      // 本地冷却拦截器拒绝的错误不再重复延长封禁。
      if ((failure.kind == ApiErrorKind.rateLimitedBan ||
              failure.code == codeAuthRateLimitBan) &&
          failure.remainingMs == null) {
        _banGuard.recordBan(_hostKey);
      }
      final failureException = GatewayApiException(failure);
      if (failure.kind == ApiErrorKind.cancelled) throw failureException;

      final canRetry =
          replayableBody &&
          RetryPolicy.isIdempotent(baseOptions) &&
          attempt < maxAttempts - 1 &&
          _retryPolicy.isRetryable(failure);
      if (!canRetry) throw failureException;

      final delay = _retryPolicy.computeDelay(failure, attempt);
      if (wouldExceedBudget(
        elapsedMs: accumulatedMs,
        delay: delay,
        totalBudget: config.totalBudget,
      )) {
        throw failureException;
      }
      accumulatedMs += delay.inMilliseconds;
      await _waitForRetry(delay, token);
      _throwIfCancelled(token);
    }

    throw GatewayApiException(ApiError.network(msg: 'Retry budget exhausted'));
  }

  Future<void> _waitForRetry(Duration delay, CancelToken token) async {
    if (token.isCancelled || delay <= Duration.zero) return;
    final completer = Completer<void>();
    token.whenCancel.then((_) {
      if (!completer.isCompleted) completer.complete();
    });
    Future<void>.sync(
      () => _delayScheduler.wait(delay, cancelToken: token),
    ).then(
      (_) {
        if (!completer.isCompleted) completer.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      },
    );
    await completer.future;
  }
}
