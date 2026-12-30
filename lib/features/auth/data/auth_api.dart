import 'dart:async';

import 'package:dio/dio.dart';
import 'package:kimi_protocol/commands.dart';
import 'package:ulid/ulid.dart';

import '../../../core/api/envelope.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/host_api_client.dart';
import '../../../core/api/models.dart';
import '../domain/auth_models.dart';
import '../../../l10n/l10n.dart';

/// 认证接口抽象（测试注入 fake）。
abstract interface class AuthApi {
  Future<AuthSessionData> login({
    required String username,
    required String password,
    String? deviceName,
  });

  Future<AuthSessionData> bootstrap({
    required String token,
    required String username,
    required String password,
    String? deviceName,
  });

  Future<AuthSessionData> registerWithInvite({
    required String inviteCode,
    required String username,
    required String password,
    String? deviceName,
  });

  Future<AuthUser> me(String accessToken);

  Future<AuthSessionData> refresh({
    required String refreshToken,
    String? deviceName,
  });

  Future<void> logout({String? accessToken, String? refreshToken});
}

/// 生产实现：基于注入的 [TransportSender] 调用 Gateway 认证端点。
///
/// 所有非 2xx / 包络 code != 0 响应统一转成 [GatewayApiException]，保留
/// `retryAfter` / `remainingMs` 供 UI 限流倒计时。
class HttpAuthApi implements AuthApi {
  HttpAuthApi({
    required this.sender,
    String apiPrefix = '/api/v1',
    this.deviceName = 'kimi-client',
    String Function()? idGenerator,
  }) : apiPrefix = apiPrefix.endsWith('/')
           ? apiPrefix.substring(0, apiPrefix.length - 1)
           : apiPrefix,
       idGenerator = idGenerator ?? (() => Ulid().toString());

  final TransportSender sender;
  final String apiPrefix;
  final String deviceName;
  final String Function() idGenerator;

  @override
  Future<AuthSessionData> login({
    required String username,
    required String password,
    String? deviceName,
  }) async {
    final response = await _send(
      'POST',
      '$apiPrefix/auth/login',
      body: <String, dynamic>{
        'username': username.trim(),
        'password': password,
        'device_name': deviceName ?? this.deviceName,
      },
      headers: <String, String>{'Idempotency-Key': idGenerator()},
    );
    return _parseSession(_successData(response));
  }

  @override
  Future<AuthSessionData> bootstrap({
    required String token,
    required String username,
    required String password,
    String? deviceName,
  }) async {
    final response = await _send(
      'POST',
      '$apiPrefix/auth/bootstrap',
      body: <String, dynamic>{
        'token': token.trim(),
        'username': username.trim(),
        'password': password,
        'device_name': deviceName ?? this.deviceName,
      },
    );
    return _parseSession(_successData(response));
  }

  @override
  Future<AuthSessionData> registerWithInvite({
    required String inviteCode,
    required String username,
    required String password,
    String? deviceName,
  }) async {
    final response = await _send(
      'POST',
      '$apiPrefix/auth/register',
      body: <String, dynamic>{
        'invite_code': inviteCode.trim(),
        'username': username.trim(),
        'password': password,
        'device_name': deviceName ?? this.deviceName,
      },
      headers: <String, String>{'Idempotency-Key': idGenerator()},
    );
    return _parseSession(_successData(response));
  }

  @override
  Future<AuthUser> me(String accessToken) async {
    final response = await _send(
      'GET',
      '$apiPrefix/auth/me',
      headers: _bearerHeaders(accessToken),
    );
    final map = _asMap(_successData(response));
    if (map == null) {
      throw _formatError(L10n.current.authApiMeFormatError);
    }
    return _parseUser(map);
  }

  @override
  Future<AuthSessionData> refresh({
    required String refreshToken,
    String? deviceName,
  }) async {
    final response = await _send(
      'POST',
      '$apiPrefix/auth/refresh',
      body: <String, dynamic>{
        'refresh_token': refreshToken,
        'device_name': deviceName ?? this.deviceName,
      },
    );
    return _parseSession(_successData(response));
  }

  @override
  Future<void> logout({String? accessToken, String? refreshToken}) async {
    final body = <String, dynamic>{
      if (refreshToken != null && refreshToken.isNotEmpty)
        'refresh_token': refreshToken,
      'all_devices': false,
    };
    await _send(
      'POST',
      '$apiPrefix/auth/logout',
      body: body,
      headers: accessToken == null || accessToken.isEmpty
          ? null
          : _bearerHeaders(accessToken),
    );
  }

  Map<String, String> _bearerHeaders(String token) => <String, String>{
    'Authorization': 'Bearer $token',
  };

  Future<TransportResponse> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) async {
    final TransportResponse response;
    try {
      response = await sender(
        method,
        path,
        body: body,
        headers: headers,
        timeout: const Duration(seconds: 15),
      );
    } on GatewayApiException {
      rethrow;
    } on DioException catch (error) {
      throw GatewayApiException(mapDioExceptionToApiError(error));
    } on TimeoutException catch (error) {
      throw GatewayApiException(ApiError.timeout(msg: error.toString()));
    } on CommandException catch (error) {
      throw GatewayApiException(
        ApiError.fromEnvelope(
          code: error.code,
          msg: error.message,
          details: error.details,
          httpStatus: error.httpStatus,
        ),
      );
    } catch (error) {
      throw GatewayApiException(ApiError.network(msg: error.toString()));
    }

    final envelope = _asMap(response.body);
    final code = _envelopeCode(envelope);
    if (response.statusCode >= 400 || (code != null && code != 0)) {
      throw _errorFromResponse(response, envelope, code);
    }
    return response;
  }

  Object? _successData(TransportResponse response) {
    final envelope = _asMap(response.body);
    if (envelope != null && envelope.containsKey('code')) {
      return envelope['data'];
    }
    return response.body;
  }

  GatewayApiException _errorFromResponse(
    TransportResponse response,
    Map<String, dynamic>? envelope,
    int? envelopeCode,
  ) {
    final status = response.statusCode;
    final code = envelopeCode ?? (status >= 400 ? -status : -1);
    final msg =
        _nonEmpty(envelope?['msg']) ??
        _nonEmpty(envelope?['message']) ??
        (status >= 400 ? 'HTTP $status' : L10n.current.authApiRequestFailed);
    final details = _asMap(envelope?['details']);
    final requestId = _nonEmpty(envelope?['request_id']);
    final retryAfter = _parseRetryAfterHeader(response.headers);
    return GatewayApiException(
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

  AuthSessionData _parseSession(Object? data) {
    final map = _asMap(data);
    if (map == null) {
      throw _formatError(L10n.current.authApiLoginFormatError);
    }
    final userMap = _asMap(map['user']);
    final accessToken = _nonEmpty(map['access_token']);
    final refreshToken = _nonEmpty(map['refresh_token']);
    if (accessToken == null || refreshToken == null || userMap == null) {
      throw _formatError(L10n.current.authApiLoginMissingFields);
    }
    final user = _parseUser(userMap);
    int? expiresIn;
    final rawExpiresIn = map['expires_in'];
    if (rawExpiresIn is num) {
      expiresIn = rawExpiresIn.toInt();
    } else {
      final expMs = map['access_token_expires_at_ms'];
      if (expMs is num) {
        final diff = expMs.toInt() - DateTime.now().millisecondsSinceEpoch;
        expiresIn = diff > 0 ? (diff / 1000).ceil() : 0;
      }
    }
    return AuthSessionData(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: user.userId,
      username: user.username,
      systemRole: user.systemRole,
      expiresIn: expiresIn,
    );
  }

  AuthUser _parseUser(Map<String, dynamic> map) {
    final userId = _nonEmpty(map['user_id']);
    final username = _nonEmpty(map['username']);
    final role = _nonEmpty(map['system_role']) ?? 'member';
    if (userId == null || username == null) {
      throw _formatError(L10n.current.authApiUserMissingFields);
    }
    return AuthUser(userId: userId, username: username, systemRole: role);
  }

  static GatewayApiException _formatError(String message) {
    return GatewayApiException(
      ApiError(
        code: -2,
        msg: message,
        kind: ApiErrorKind.business,
        httpStatus: 200,
      ),
    );
  }

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return null;
  }

  static int? _envelopeCode(Map<String, dynamic>? envelope) {
    final raw = envelope?['code'];
    if (raw is int) return raw;
    if (raw is num && raw == raw.truncateToDouble()) return raw.toInt();
    return null;
  }

  static String? _nonEmpty(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static Duration? _parseRetryAfterHeader(Map<String, dynamic> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != 'retry-after') continue;
      final value = entry.value;
      final raw = value is List && value.isNotEmpty
          ? value.first?.toString()
          : value?.toString();
      if (raw == null) continue;
      final seconds = int.tryParse(raw.trim());
      if (seconds != null) {
        return Duration(seconds: seconds < 0 ? 0 : seconds);
      }
      try {
        final date = DateTime.parse(raw);
        final delta = date.difference(DateTime.now().toUtc());
        return delta.isNegative ? Duration.zero : delta;
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

/// 用 [HostApiClient] 构造 [TransportSender] 的适配器，方便 CTO 直接接入
/// 认证接口（显式 `Authorization` 头会经 `extra` 覆盖注入）。
TransportSender hostApiTransportSender(
  HostApiClient client, {
  String apiPrefix = '',
}) {
  return (
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    final fullPath = path.startsWith(apiPrefix) || apiPrefix.isEmpty
        ? path
        : '$apiPrefix$path';
    final extra = <String, dynamic>{};
    String? bearer;
    final cleanedHeaders = <String, String>{};
    headers?.forEach((key, value) {
      if (key.toLowerCase() == 'authorization') {
        final trimmed = value.trim();
        if (trimmed.toLowerCase().startsWith('bearer ')) {
          bearer = trimmed.substring(7).trim();
        } else if (trimmed.isNotEmpty) {
          bearer = trimmed;
        }
      } else {
        cleanedHeaders[key] = value;
      }
    });
    if (bearer != null && bearer!.isNotEmpty) {
      extra[HostApiClient.extraAuthTokenOverride] = bearer;
    } else if (fullPath.contains('/auth/login') ||
        fullPath.contains('/auth/register') ||
        fullPath.contains('/auth/bootstrap') ||
        fullPath.contains('/auth/refresh')) {
      extra[HostApiClient.extraSkipAuth] = true;
    }

    final EnvelopeResponse response;
    final upper = method.toUpperCase();
    if (upper == 'POST') {
      response = await client.post(
        fullPath,
        data: body,
        queryParameters: queryParameters,
        headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
        extra: extra,
        connectTimeout: timeout,
        receiveTimeout: timeout,
      );
    } else if (upper == 'PUT') {
      response = await client.put(
        fullPath,
        data: body,
        queryParameters: queryParameters,
        headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
        extra: extra,
        connectTimeout: timeout,
        receiveTimeout: timeout,
      );
    } else if (upper == 'PATCH') {
      response = await client.patch(
        fullPath,
        data: body,
        queryParameters: queryParameters,
        headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
        extra: extra,
        connectTimeout: timeout,
        receiveTimeout: timeout,
      );
    } else if (upper == 'DELETE') {
      response = await client.delete(
        fullPath,
        data: body,
        queryParameters: queryParameters,
        headers: cleanedHeaders.isEmpty ? null : cleanedHeaders,
        extra: extra,
        connectTimeout: timeout,
        receiveTimeout: timeout,
      );
    } else {
      response = await client.get(
        fullPath,
        queryParameters: queryParameters,
        extra: extra,
      );
    }
    return TransportResponse(
      statusCode: response.httpStatus ?? 200,
      headers: const <String, dynamic>{},
      body: <String, dynamic>{
        'code': response.code,
        'msg': response.msg,
        if (response.data != null) 'data': response.data,
        if (response.requestId != null) 'request_id': response.requestId,
        if (response.details != null) 'details': response.details,
      },
    );
  };
}

/// 查询连接地址是否仍处于「尚未初始化管理员」状态：
/// `GET /api/v1/auth/bootstrap-status`（公开接口，无需鉴权）。
///
/// 任何异常 / 超时 / 非 `needs_bootstrap: true` 响应都返回 false（走登录）。
Future<bool> fetchNeedsBootstrapStatus(
  HostApiClient client, {
  Duration timeout = const Duration(seconds: 4),
}) async {
  try {
    final response = await client
        .get(
          '/api/v1/auth/bootstrap-status',
          extra: const <String, dynamic>{HostApiClient.extraSkipAuth: true},
        )
        .timeout(timeout);
    final map = response.dataMap;
    return map?['needs_bootstrap'] == true;
  } catch (_) {
    return false;
  }
}
