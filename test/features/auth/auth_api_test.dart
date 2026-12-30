import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/auth_api.dart';
import 'package:kimi_client/features/auth/domain/auth_error_messages.dart';
import 'package:kimi_protocol/commands.dart';

import 'auth_test_support.dart';

class _Recorded {
  _Recorded(
    this.method,
    this.path,
    this.body,
    this.headers,
    this.queryParameters,
  );

  final String method;
  final String path;
  final Object? body;
  final Map<String, String>? headers;
  final Map<String, String>? queryParameters;
}

TransportResponse _ok(Map<String, dynamic> data) {
  return TransportResponse(
    statusCode: 200,
    body: <String, dynamic>{'code': 0, 'msg': 'ok', 'data': data},
  );
}

TransportResponse _err(
  int code,
  String msg, {
  int status = 400,
  Map<String, dynamic>? details,
  Map<String, dynamic> headers = const <String, dynamic>{},
}) {
  return TransportResponse(
    statusCode: status,
    headers: headers,
    body: <String, dynamic>{
      'code': code,
      'msg': msg,
      'request_id': 'req-1',
      'details': ?details,
    },
  );
}

Map<String, dynamic> _sessionJson({
  String role = 'admin',
  String access = 'access-1',
  String refresh = 'refresh-1',
  int? expiresIn = 3600,
}) {
  return <String, dynamic>{
    'user': <String, dynamic>{
      'user_id': 'u_1',
      'username': 'alice',
      'system_role': role,
    },
    'access_token': access,
    'refresh_token': refresh,
    'token_type': 'Bearer',
    'expires_in': ?expiresIn,
  };
}

void main() {
  group('HttpAuthApi', () {
    late List<_Recorded> requests;
    late Future<TransportResponse> Function(
      String method,
      String path, {
      Object? body,
      Map<String, String>? headers,
      Map<String, String>? queryParameters,
      Duration? timeout,
    })
    handler;
    late HttpAuthApi api;

    setUp(() {
      requests = <_Recorded>[];
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async {
            return _ok(_sessionJson());
          };
      api = HttpAuthApi(
        sender: (method, path, {body, headers, queryParameters, timeout}) {
          requests.add(_Recorded(method, path, body, headers, queryParameters));
          return handler(
            method,
            path,
            body: body,
            headers: headers,
            queryParameters: queryParameters,
            timeout: timeout,
          );
        },
        idGenerator: () => 'IDEM-1',
      );
    });

    test('login posts credentials and parses session fields', () async {
      final session = await api.login(username: ' alice ', password: 'pw');
      expect(requests.single.method, 'POST');
      expect(requests.single.path, '/api/v1/auth/login');
      final body = requests.single.body as Map<String, dynamic>;
      expect(body['username'], 'alice');
      expect(body['password'], 'pw');
      expect(body['device_name'], 'kimi-client');
      expect(requests.single.headers?['Idempotency-Key'], 'IDEM-1');
      expect(session.accessToken, 'access-1');
      expect(session.refreshToken, 'refresh-1');
      expect(session.userId, 'u_1');
      expect(session.username, 'alice');
      expect(session.systemRole, 'admin');
      expect(session.expiresIn, 3600);
      expect(session.toString().contains('access-1'), isFalse);
      expect(session.toString().contains('refresh-1'), isFalse);
    });

    test('envelope 401 maps to GatewayApiException unauthorized', () async {
      handler = (
        method,
        path, {
        body,
        headers,
        queryParameters,
        timeout,
      }) async => _err(401, '用户名或密码错误', status: 401);
      await expectLater(
        api.login(username: 'alice', password: 'bad'),
        throwsA(
          isA<GatewayApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.unauthorized)
              .having((e) => e.httpStatus, 'httpStatus', 401)
              .having((e) => e.msg, 'msg', '用户名或密码错误'),
        ),
      );
    });

    test('429 Retry-After header is exposed as retryAfter', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async =>
              _err(
                429,
                'too many',
                status: 429,
                headers: <String, dynamic>{'Retry-After': '7'},
              );
      try {
        await api.login(username: 'alice', password: 'pw');
        fail('should throw');
      } on GatewayApiException catch (error) {
        expect(error.kind, ApiErrorKind.rateLimited);
        expect(error.retryAfter, const Duration(seconds: 7));
        expect(authRetryAfterSeconds(error), 7);
        expect(friendlyAuthError(error), contains('尝试过于频繁'));
        expect(friendlyAuthError(error), contains('7 秒'));
      }
    });

    test('429 remaining_ms details are exposed for countdown', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async =>
              _err(
                429,
                'rate limited',
                status: 429,
                details: <String, dynamic>{'remaining_ms': 3200},
              );
      try {
        await api.login(username: 'alice', password: 'pw');
        fail('should throw');
      } on GatewayApiException catch (error) {
        expect(error.remainingMs, 3200);
        expect(authRetryAfterSeconds(error), 4);
        expect(friendlyAuthError(error), '尝试过于频繁，请 4 秒后重试');
      }
    });

    test('bootstrap posts token, username, password', () async {
      await api.bootstrap(
        token: 'bt-1',
        username: 'admin',
        password: 'password1',
      );
      expect(requests.single.path, '/api/v1/auth/bootstrap');
      final body = requests.single.body as Map<String, dynamic>;
      expect(body['token'], 'bt-1');
      expect(body['username'], 'admin');
      expect(body['password'], 'password1');
    });

    test('registerWithInvite posts invite_code and Idempotency-Key', () async {
      handler = (
        method,
        path, {
        body,
        headers,
        queryParameters,
        timeout,
      }) async => _ok(_sessionJson(role: 'member'));
      final session = await api.registerWithInvite(
        inviteCode: ' INV-1 ',
        username: 'bob',
        password: 'password1',
      );
      expect(requests.single.path, '/api/v1/auth/register');
      final body = requests.single.body as Map<String, dynamic>;
      expect(body['invite_code'], 'INV-1');
      expect(body['username'], 'bob');
      expect(body['password'], 'password1');
      expect(body['device_name'], 'kimi-client');
      expect(requests.single.headers?['Idempotency-Key'], 'IDEM-1');
      expect(session.systemRole, 'member');
    });

    test('me sends GET with bearer token and parses user', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async =>
              _ok(<String, dynamic>{
                'user_id': 'u_9',
                'username': 'carol',
                'system_role': 'member',
              });
      final user = await api.me('tok-9');
      expect(requests.single.method, 'GET');
      expect(requests.single.path, '/api/v1/auth/me');
      expect(requests.single.headers?['Authorization'], 'Bearer tok-9');
      expect(user.userId, 'u_9');
      expect(user.username, 'carol');
      expect(user.systemRole, 'member');
    });

    test('refresh posts refresh_token and parses rotated session', () async {
      handler = (
        method,
        path, {
        body,
        headers,
        queryParameters,
        timeout,
      }) async => _ok(_sessionJson(access: 'access-2', refresh: 'refresh-2'));
      final session = await api.refresh(refreshToken: 'refresh-1');
      expect(requests.single.path, '/api/v1/auth/refresh');
      final body = requests.single.body as Map<String, dynamic>;
      expect(body['refresh_token'], 'refresh-1');
      expect(session.accessToken, 'access-2');
      expect(session.refreshToken, 'refresh-2');
    });

    test('logout posts refresh_token and authorization header', () async {
      handler = (
        method,
        path, {
        body,
        headers,
        queryParameters,
        timeout,
      }) async => _ok(<String, dynamic>{'ok': true});
      await api.logout(accessToken: 'access-1', refreshToken: 'refresh-1');
      expect(requests.single.path, '/api/v1/auth/logout');
      expect(requests.single.headers?['Authorization'], 'Bearer access-1');
      final body = requests.single.body as Map<String, dynamic>;
      expect(body['refresh_token'], 'refresh-1');
    });

    test('malformed session response throws business format error', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async =>
              _ok(<String, dynamic>{
                'user': <String, dynamic>{'user_id': 'u1'},
              });
      await expectLater(
        api.login(username: 'alice', password: 'pw'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.business,
          ),
        ),
      );
    });

    test('transport exception maps to network GatewayApiException', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async {
            throw Exception('connection refused');
          };
      await expectLater(
        api.login(username: 'alice', password: 'pw'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.network,
          ),
        ),
      );
    });

    test('sender 抛 DioException 401 仍保留 httpStatus 与 unauthorized', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async {
            final options = RequestOptions(path: path);
            throw DioException.badResponse(
              statusCode: 401,
              requestOptions: options,
              response: Response<dynamic>(
                requestOptions: options,
                statusCode: 401,
              ),
            );
          };
      await expectLater(
        api.refresh(refreshToken: 'refresh-1'),
        throwsA(
          isA<GatewayApiException>()
              .having((e) => e.httpStatus, 'httpStatus', 401)
              .having((e) => e.kind, 'kind', ApiErrorKind.unauthorized),
        ),
      );
    });

    test('sender 抛 TimeoutException 映射为 timeout 而非 unauthorized', () async {
      handler =
          (method, path, {body, headers, queryParameters, timeout}) async {
            throw TimeoutException('receive timeout');
          };
      await expectLater(
        api.refresh(refreshToken: 'refresh-1'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.timeout,
          ),
        ),
      );
    });
  });

  group('friendlyAuthError', () {
    test('maps 401 to username/password message', () {
      final error = GatewayApiException(
        ApiError.fromEnvelope(code: 401, msg: 'bad', httpStatus: 401),
      );
      expect(friendlyAuthError(error), '用户名或密码错误');
      expect(
        friendlyAuthError(error, unauthorizedMessage: 'bootstrap token 无效或已失效'),
        'bootstrap token 无效或已失效',
      );
    });

    test('maps rate limit kinds to cooldown message with seconds', () {
      final error = rateLimitException(retryAfter: const Duration(seconds: 12));
      expect(isRateLimitedError(error), isTrue);
      expect(authRetryAfterSeconds(error), 12);
      expect(friendlyAuthError(error), '尝试过于频繁，请 12 秒后重试');
    });

    test('maps network and timeout to connection hint', () {
      final error = networkException();
      expect(friendlyAuthError(error), '无法连接服务器，请检查连接地址与网络');
      final timeout = GatewayApiException(ApiError.timeout(msg: 'timed out'));
      expect(friendlyAuthError(timeout), '无法连接服务器，请检查连接地址与网络');
    });

    test('maps validation error to server message', () {
      final error = GatewayApiException(
        ApiError.fromEnvelope(code: 40001, msg: '邀请码无效', httpStatus: 400),
      );
      expect(friendlyAuthError(error), '邀请码无效');
    });

    test('handles FormatException and CommandException', () {
      expect(friendlyAuthError(const FormatException('格式错误')), '格式错误');
      const cmd = CommandException(code: 40101, message: 'x', httpStatus: 401);
      expect(friendlyAuthError(cmd), '用户名或密码错误');
      expect(authRetryAfterSeconds(cmd), isNull);
      expect(
        authRetryAfterSeconds(
          const CommandException(
            code: 429,
            message: 'rate',
            httpStatus: 429,
            details: <String, dynamic>{'remaining_ms': 4200},
          ),
        ),
        5,
      );
    });
  });
}
