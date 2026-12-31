import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';
import 'package:kimi_client/core/api/ban_guard.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/api/retry_policy.dart';

import 'fake_http_client_adapter.dart';
import 'test_delay_scheduler.dart';

Map<String, dynamic> _ok([Object? data]) => <String, dynamic>{
  'code': 0,
  'msg': 'ok',
  'data': data,
  'request_id': 'req-ok',
};

Map<String, dynamic> _err(int code, {String msg = 'error'}) =>
    <String, dynamic>{
      'code': code,
      'msg': msg,
      'data': null,
      'request_id': 'req-err',
    };

Future<void> _flush({int rounds = 40}) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _flushUntil(
  bool Function() condition, {
  int maxRounds = 200,
}) async {
  for (var i = 0; i < maxRounds && !condition(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(condition(), isTrue, reason: 'condition not reached');
}

class _MutableQualityProvider implements LinkQualityProvider {
  LinkQuality _quality = LinkQuality.good;

  @override
  LinkQuality get currentQuality => _quality;

  set currentQuality(LinkQuality value) => _quality = value;
}

void main() {
  group('401 单飞刷新与单次重放', () {
    test('两个并发请求共享同一次 refresh，随后都带 new-token 各重放 1 次', () async {
      final adapter = FakeHttpClientAdapter();
      final gate = Completer<String>();
      var refreshCalls = 0;
      var currentToken = 'old-token';
      adapter.fallback = (request) {
        if (request.authorization == 'Bearer new-token') {
          return FakeHttpClientAdapter.responseJson(
            _ok(<String, dynamic>{'path': request.uri.path}),
          );
        }
        return FakeHttpClientAdapter.responseJson(
          _err(40101, msg: 'token expired'),
          statusCode: 401,
        );
      };

      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        accessTokenProvider: () => currentToken,
        refreshToken: () {
          refreshCalls++;
          return gate.future.then((token) {
            currentToken = token;
            return token;
          });
        },
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(1),
      );

      final f1 = client.get('/sessions', queryParameters: {'n': 1});
      final f2 = client.get('/sessions', queryParameters: {'n': 2});
      await _flushUntil(() => refreshCalls == 1 && adapter.requestCount == 2);
      expect(refreshCalls, 1);
      expect(refreshCalls, 1);
      expect(
        adapter.requests.take(2).map((r) => r.authorization).toSet(),
        <String?>{'Bearer old-token'},
      );

      gate.complete('new-token');
      final results = await Future.wait([f1, f2]);
      expect(results.every((r) => r.code == 0), isTrue);
      expect(refreshCalls, 1);
      expect(adapter.requestCount, 4);
      expect(
        adapter.requests.skip(2).map((r) => r.authorization).toSet(),
        <String?>{'Bearer new-token'},
      );
      client.close();
    });

    test('重放仍返回 401：不再刷新也不重放，抛 unauthorized 并触发一次 onAuthFailed', () async {
      final adapter = FakeHttpClientAdapter();
      var refreshCalls = 0;
      var authFailedCalls = 0;
      var currentToken = 'old-token';
      adapter.fallback = (request) {
        return FakeHttpClientAdapter.responseJson(
          _err(40101, msg: 'still unauthorized'),
          statusCode: 401,
        );
      };
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        accessTokenProvider: () => currentToken,
        refreshToken: () async {
          refreshCalls++;
          currentToken = 'new-token';
          return 'new-token';
        },
        onAuthFailed: () => authFailedCalls++,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(2),
      );

      await expectLater(
        client.get('/sessions'),
        throwsA(
          isA<GatewayApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.unauthorized)
              .having((e) => e.httpStatus, 'httpStatus', 401),
        ),
      );
      expect(refreshCalls, 1);
      expect(authFailedCalls, 1);
      expect(adapter.requestCount, 2);
      expect(adapter.requests[0].authorization, 'Bearer old-token');
      expect(adapter.requests[1].authorization, 'Bearer new-token');

      // 闩锁：未 reset 前再次 401 不再重复弹跳登录。
      await expectLater(
        client.get('/workspaces'),
        throwsA(isA<GatewayApiException>()),
      );
      expect(authFailedCalls, 1);
      client.close();
    });

    test('/auth/login 401 绝不触发 refresh 循环', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(_err(40101, msg: 'bad password'), statusCode: 401);
      var refreshCalls = 0;
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        accessTokenProvider: () => 'some-token',
        refreshToken: () async {
          refreshCalls++;
          return 'unexpected';
        },
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(3),
      );

      await expectLater(
        client.post('/api/v1/auth/login', data: {'username': 'alice'}),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.unauthorized,
          ),
        ),
      );
      expect(refreshCalls, 0);
      expect(adapter.requestCount, 1);
      client.close();
    });

    test('请求未携带 token 的 401 允许刷新一次恢复并带新 token 重放', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(_err(40101), statusCode: 401)
        ..enqueueJson(_ok(<String, dynamic>{'id': 'ok'}), statusCode: 200);
      var refreshCalls = 0;
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        refreshToken: () async {
          refreshCalls++;
          return 'recovered-token';
        },
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(4),
      );
      final response = await client.get('/sessions');
      expect(response.dataMap?['id'], 'ok');
      expect(refreshCalls, 1);
      expect(adapter.requestCount, 2);
      client.close();
    });

    test('skip_auth 接口的 401 不触发 refresh', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(_err(40101), statusCode: 401);
      var refreshCalls = 0;
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        refreshToken: () async {
          refreshCalls++;
          return 'x';
        },
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(44),
      );
      await expectLater(
        client.get('/auth/login', extra: <String, dynamic>{'skip_auth': true}),
        throwsA(isA<GatewayApiException>()),
      );
      expect(refreshCalls, 0);
      expect(adapter.requestCount, 1);
      client.close();
    });

    test('硬 401 refresh 失败：停止重放，保留 unauthorized，只触发一次 onAuthFailed', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(_err(40101), statusCode: 401);
      var refreshCalls = 0;
      var authFailedCalls = 0;
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        accessTokenProvider: () => 'old-token',
        refreshToken: () async {
          refreshCalls++;
          throw hardAuthRefreshError();
        },
        onAuthFailed: () => authFailedCalls++,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(5),
      );
      await expectLater(
        client.get('/sessions'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.unauthorized,
          ),
        ),
      );
      expect(refreshCalls, 1);
      expect(authFailedCalls, 1);
      expect(adapter.requestCount, 1);
      client.close();
    });

    test('弱网 refresh 失败：不回调 onAuthFailed，不冒用旧 token 重放', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(_err(40101), statusCode: 401);
      var refreshCalls = 0;
      var authFailedCalls = 0;
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        accessTokenProvider: () => 'old-token',
        refreshToken: () async {
          refreshCalls++;
          throw GatewayApiException(ApiError.network(msg: 'socket hang up'));
        },
        onAuthFailed: () => authFailedCalls++,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(6),
      );
      await expectLater(
        client.get('/sessions'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.unauthorized,
          ),
        ),
      );
      expect(refreshCalls, 1);
      expect(authFailedCalls, 0);
      expect(adapter.requestCount, 1);
      client.close();
    });
  });

  group('42901 冷却 65s 零发包', () {
    test('收到 42901 后本地快速失败，连续 10 个 GET 网络计数不增加，假时钟 66s 后恢复', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(42901, msg: 'banned'), statusCode: 429);
      adapter.fallback = (request) => FakeHttpClientAdapter.responseJson(
        _ok(<String, dynamic>{'ok': true}),
      );
      final clock = FakeClock(1000000);
      final guard = HostBanGuard(
        clock: clock.call,
        jitterMs: () => 0,
        banDurationMs: 65000,
      );
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        banGuard: guard,
        accessTokenProvider: () => 't',
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(6),
      );

      late GatewayApiException firstError;
      try {
        await client.get('/sessions');
        fail('should throw');
      } on GatewayApiException catch (e) {
        firstError = e;
      }
      expect(firstError.kind, ApiErrorKind.rateLimitedBan);
      expect(firstError.code, 42901);
      expect(adapter.requestCount, 1);
      expect(client.banCooldownRemainingMs, 65000);
      expect(client.isBanned, isTrue);

      for (var i = 0; i < 10; i++) {
        late GatewayApiException error;
        try {
          await client.get('/sessions', queryParameters: {'i': i});
          fail('should throw locally during ban');
        } on GatewayApiException catch (e) {
          error = e;
        }
        expect(error.kind, ApiErrorKind.rateLimitedBan);
        expect(error.code, 42901);
        expect(error.remainingMs, isNotNull);
        expect(error.remainingMs!, greaterThan(0));
      }
      expect(adapter.requestCount, 1);

      clock.advanceSeconds(66);
      expect(client.banCooldownRemainingMs, 0);
      final recovered = await client.get('/sessions');
      expect(recovered.code, 0);
      expect(adapter.requestCount, 2);
      client.close();
    });

    test('普通 429（code != 42901）不写 ban guard，按退避重试', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(42910, msg: 'slow down'), statusCode: 429);
      adapter.enqueueJson(_ok(<String, dynamic>{'ok': true}));
      final clock = FakeClock(2000000);
      final guard = HostBanGuard(clock: clock.call, jitterMs: () => 0);
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        banGuard: guard,
        delayScheduler: delays,
        random: math.Random(7),
      );

      final result = await client.get('/sessions');
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(client.banCooldownRemainingMs, 0);
      expect(guard.isBanned('host.test'), isFalse);
      expect(delays.waitCount, 1);
      expect(
        delays.waits.single,
        greaterThanOrEqualTo(const Duration(seconds: 5)),
      );
      client.close();
    });
  });

  group('重试分类矩阵与固定 body', () {
    test('GET 遇到 503 两次后 200：自动重试成功共 3 次请求', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueText('<html>503</html>', statusCode: 503);
      adapter.enqueueText('<html>503</html>', statusCode: 503);
      adapter.enqueueJson(_ok(<String, dynamic>{'value': 42}));
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(8),
      );

      final envelope = await client.get('/sessions');
      expect(envelope.code, 0);
      expect(envelope.dataMap?['value'], 42);
      expect(adapter.requestCount, 3);
      expect(delays.waitCount, 2);
      expect(delays.waits[0], lessThan(const Duration(milliseconds: 500)));
      expect(delays.waits[1], lessThan(const Duration(seconds: 1)));
      client.close();
    });

    test('GET 连接超时（DioExceptionType.connectionTimeout）自动重试', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (request) => throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 5),
          requestOptions: request.options,
        ),
      );
      adapter.enqueueJson(_ok(<String, dynamic>{'ok': true}));
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(9),
      );
      final result = await client.get('/sessions');
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      client.close();
    });

    test('PUT idempotent_write=true 遇 502 重试：body 字节逐字节完全一致', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(50200), statusCode: 502);
      adapter.enqueueJson(_ok(<String, dynamic>{'prompt_id': 'p1'}));
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(10),
      );

      final body = <String, dynamic>{
        'content': 'hello',
        'prompt_id': 'p1',
        'attachments': ['f1', 'f2'],
      };
      final result = await client.put(
        '/sessions/s1/prompts/p1',
        data: body,
        extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
      );
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(
        adapter.requests[0].bodyBytes,
        equals(adapter.requests[1].bodyBytes),
      );
      expect(utf8.decode(adapter.requests[0].bodyBytes), jsonEncode(body));
      expect(
        adapter.requests[0].headers['content-type'],
        contains('application/json'),
      );
      client.close();
    });

    test('PUT idempotent_write=true 固定字节 body 遇超时重试仍逐字节一致', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (request) => throw DioException.receiveTimeout(
          timeout: const Duration(seconds: 15),
          requestOptions: request.options,
        ),
      );
      adapter.enqueueJson(_ok(<String, dynamic>{'uploaded': true}));
      final bytes = Uint8List.fromList(<int>[0, 1, 2, 3, 255, 254, 10]);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(11),
      );

      final result = await client.put(
        '/files/client-file-1',
        data: bytes,
        extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
      );
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(adapter.requests[0].bodyBytes, equals(bytes));
      expect(adapter.requests[1].bodyBytes, equals(bytes));
      client.close();
    });

    test('普通 POST（未标 idempotent_write）遇 503 绝不自动重试', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueText('<html>503</html>', statusCode: 503);
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(12),
      );

      await expectLater(
        client.post('/sessions', data: <String, dynamic>{'workspace_id': 'w1'}),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.gatewayOrTimeout5xx,
          ),
        ),
      );
      expect(adapter.requestCount, 1);
      expect(delays.waitCount, 0);
      client.close();
    });

    test('POST 标记 idempotent_write=true 时才重试且固定 body 字节', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(50200), statusCode: 502);
      adapter.enqueueJson(_ok(<String, dynamic>{'id': 'w1'}));
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(13),
      );
      final result = await client.post(
        '/workspaces',
        data: <String, dynamic>{'name': 'proj', 'idempotency_key': 'k-1'},
        extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
      );
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(
        adapter.requests[0].bodyBytes,
        equals(adapter.requests[1].bodyBytes),
      );
      client.close();
    });

    test('黑名单业务码 40001/40927/42010/40401 遇到时绝不自动重试', () async {
      final cases = <(int code, int status)>[
        (40001, 400),
        (40927, 409),
        (42010, 403),
        (40401, 404),
      ];
      for (final (code, status) in cases) {
        final adapter = FakeHttpClientAdapter()
          ..enqueueJson(_err(code), statusCode: status);
        final delays = RecordingDelayScheduler();
        final client = HostApiClient(
          baseUrl: 'http://host.test',
          httpClientAdapter: adapter,
          delayScheduler: delays,
          random: math.Random(14),
        );
        await expectLater(
          client.get('/sessions'),
          throwsA(
            isA<GatewayApiException>().having((e) => e.code, 'code', code),
          ),
        );
        expect(adapter.requestCount, 1, reason: 'code=$code');
        expect(delays.waitCount, 0, reason: 'code=$code');
        client.close();
      }
    });

    test('文件过期码 40407/41003 客户端不盲目重发', () async {
      for (final (code, status) in <(int, int)>[(40407, 404), (41003, 410)]) {
        final adapter = FakeHttpClientAdapter()
          ..enqueueJson(_err(code), statusCode: status);
        final client = HostApiClient(
          baseUrl: 'http://host.test',
          httpClientAdapter: adapter,
          delayScheduler: RecordingDelayScheduler(),
          random: math.Random(15),
        );
        await expectLater(
          client.put(
            '/sessions/s1/prompts/p1',
            data: <String, dynamic>{'content': 'x'},
            extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
          ),
          throwsA(
            isA<GatewayApiException>().having((e) => e.code, 'code', code),
          ),
        );
        expect(adapter.requestCount, 1, reason: 'code=$code');
        client.close();
      }
    });

    test('尝试次数上限 3 次耗尽后返回最后错误', () async {
      final adapter = FakeHttpClientAdapter()
        ..fallback = ((request) => FakeHttpClientAdapter.responseText(
          '<html>503</html>',
          statusCode: 503,
        ));
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(16),
      );

      late GatewayApiException error;
      try {
        await client.get('/sessions');
        fail('should throw');
      } on GatewayApiException catch (e) {
        error = e;
      }
      expect(error.code, -503);
      expect(error.kind, ApiErrorKind.gatewayOrTimeout5xx);
      expect(adapter.requestCount, 3);
      expect(delays.waitCount, 2);
      client.close();
    });

    test('Retry-After 超过总预算时直接终止重试（不睡 20 秒）', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(
          _err(42910, msg: 'rate limited'),
          statusCode: 429,
          headers: <String, String>{'retry-after': '20'},
        );
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(17),
      );

      await expectLater(
        client.get('/sessions'),
        throwsA(
          isA<GatewayApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.rateLimited)
              .having(
                (e) => e.retryAfter,
                'retryAfter',
                const Duration(seconds: 20),
              ),
        ),
      );
      expect(adapter.requestCount, 1);
      expect(delays.waitCount, 0);
      client.close();
    });

    test('普通 429 的 Retry-After 被尊重（延迟秒数 >= 响应头值）', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _err(42910, msg: 'rate limited'),
        statusCode: 429,
        headers: <String, String>{'retry-after': '7'},
      );
      adapter.enqueueJson(_ok(<String, dynamic>{'ok': true}));
      final delays = RecordingDelayScheduler();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(18),
      );

      final result = await client.get('/sessions');
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(delays.waitCount, 1);
      expect(
        delays.waits.single,
        greaterThanOrEqualTo(const Duration(seconds: 7)),
      );
      expect(
        delays.waits.single,
        lessThanOrEqualTo(
          const Duration(seconds: 7) + const Duration(milliseconds: 250),
        ),
      );
      client.close();
    });

    test('40911 details.reason 与 request_id 透传给上层', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(<String, dynamic>{
          'code': 40911,
          'msg': 'undo unavailable',
          'data': null,
          'request_id': 'req-undo',
          'details': <String, dynamic>{'reason': 'empty'},
        }, statusCode: 409);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(19),
      );
      await expectLater(
        client.post('/sessions/s1:undo'),
        throwsA(
          isA<GatewayApiException>()
              .having((e) => e.reason, 'reason', 'empty')
              .having((e) => e.requestId, 'requestId', 'req-undo')
              .having((e) => e.code, 'code', 40911),
        ),
      );
      client.close();
    });
  });

  group('取消即时生效与无孤儿 Timer', () {
    test('退避期间取消：<100ms 内以 cancel 结束且不再发新请求', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueText('<html>503</html>', statusCode: 503)
        ..enqueueText('<html>503</html>', statusCode: 503);
      final delays = RecordingDelayScheduler(manual: true);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(20),
      );

      final token = CancelToken();
      final future = client.get('/sessions', cancelToken: token);
      await _flushUntil(() => delays.waitCount == 1);
      expect(adapter.requestCount, 1);
      expect(delays.pendingCount, 1);

      final watch = Stopwatch()..start();
      token.cancel('user cancelled');
      await expectLater(
        future,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(100));
      await _flush();
      expect(delays.tokens.single?.isCancelled, isTrue);

      // 推进假延时控制器也不触发重发。
      delays.completePending();
      await _flush();
      expect(adapter.requestCount, 1);
      expect(delays.waitCount, 1);
      client.close();
    });

    test('请求在途取消：通过 cancelFuture 中止 fake adapter 并立即结束', () async {
      final gate = Completer<ResponseBody>();
      final adapter = FakeHttpClientAdapter()..enqueue((_) => gate.future);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(21),
      );

      final token = CancelToken();
      final future = client.post(
        '/sessions',
        data: {'x': 1},
        cancelToken: token,
      );
      await _flushUntil(() => adapter.requestCount == 1);

      final watch = Stopwatch()..start();
      token.cancel('in-flight cancel');
      await expectLater(
        future,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(100));
      expect(adapter.requestCount, 1);

      gate.complete(FakeHttpClientAdapter.responseJson(_ok()));
      await _flush();
      expect(adapter.requestCount, 1);
      client.close();
    });
  });

  group('自适应超时与上传', () {
    test('LinkQualityProvider 切换档位调整 connect/receive 超时', () async {
      final adapter = FakeHttpClientAdapter()
        ..fallback = ((request) => FakeHttpClientAdapter.responseJson(_ok()));
      final provider = _MutableQualityProvider();
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        linkQualityProvider: provider,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(22),
      );

      await client.get('/a');
      expect(
        adapter.requests[0].options.connectTimeout,
        const Duration(seconds: 5),
      );
      expect(
        adapter.requests[0].options.receiveTimeout,
        const Duration(seconds: 15),
      );

      provider.currentQuality = LinkQuality.degraded;
      await client.get('/b');
      expect(
        adapter.requests[1].options.connectTimeout,
        const Duration(seconds: 8),
      );
      expect(
        adapter.requests[1].options.receiveTimeout,
        const Duration(seconds: 20),
      );

      provider.currentQuality = LinkQuality.poor;
      await client.get('/c');
      expect(
        adapter.requests[2].options.connectTimeout,
        const Duration(seconds: 12),
      );
      expect(
        adapter.requests[2].options.receiveTimeout,
        const Duration(seconds: 25),
      );
      client.close();
    });

    test('upload Stream<List<int>> 支持字节流；Stream 不可重放遇 502 不自动重试', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(50200), statusCode: 502);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(26),
      );
      final chunks = Stream<List<int>>.fromIterable(<List<int>>[
        <int>[1, 2, 3],
        <int>[4, 5],
      ]);
      await expectLater(
        client.upload(
          '/files/stream-1',
          data: chunks,
          extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
        ),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.gatewayOrTimeout5xx,
          ),
        ),
      );
      expect(adapter.requestCount, 1);
      expect(adapter.requests.single.bodyBytes, equals(<int>[1, 2, 3, 4, 5]));
      expect(
        adapter.requests.single.headers['content-type'],
        contains('application/octet-stream'),
      );
      client.close();
    });

    test('upload List<int> 走 PUT 字节流，onSendProgress 回调且可固定字节重试', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_err(50200), statusCode: 502);
      adapter.enqueueJson(_ok(<String, dynamic>{'file_id': 'f1'}));
      final progress = <(int, int)>[];
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(23),
      );

      final bytes = List<int>.generate(64, (i) => i);
      final result = await client.upload(
        '/files/client-id-1',
        data: bytes,
        extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
        onSendProgress: (sent, total) => progress.add((sent, total)),
      );
      expect(result.code, 0);
      expect(adapter.requestCount, 2);
      expect(adapter.requests[0].method, 'PUT');
      expect(adapter.requests[0].bodyBytes, equals(Uint8List.fromList(bytes)));
      expect(adapter.requests[1].bodyBytes, equals(Uint8List.fromList(bytes)));
      expect(
        adapter.requests[0].headers['content-type'],
        contains('application/octet-stream'),
      );
      expect(progress, isNotEmpty);
      client.close();
    });
  });

  group('关闭与严格模式句柄', () {
    test('close() 取消在途请求并关闭 adapter，之后请求本地失败', () async {
      final gate = Completer<ResponseBody>();
      final adapter = FakeHttpClientAdapter()..enqueue((_) => gate.future);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: RecordingDelayScheduler(),
        random: math.Random(24),
      );

      final future = client.post('/sessions', data: {'x': 1});
      await _flushUntil(() => adapter.requestCount == 1);
      client.close();
      await expectLater(
        future,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      expect(adapter.closed, isTrue);
      expect(adapter.lastCloseForce, isTrue);

      await expectLater(
        client.get('/sessions'),
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      expect(adapter.requestCount, 1);
      gate.complete(FakeHttpClientAdapter.responseJson(_ok()));
      await _flush();
      expect(adapter.requestCount, 1);
    });

    test('close() 取消退避 Timer，推进假延时也不触发重发', () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueText('<html>503</html>', statusCode: 503)
        ..enqueueJson(_ok());
      final delays = RecordingDelayScheduler(manual: true);
      final client = HostApiClient(
        baseUrl: 'http://host.test',
        httpClientAdapter: adapter,
        delayScheduler: delays,
        random: math.Random(25),
      );

      final future = client.get('/sessions');
      await _flushUntil(() => delays.waitCount == 1);
      client.close();
      await expectLater(
        future,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      expect(delays.tokens.single?.isCancelled, isTrue);

      delays.completePending();
      await _flush();
      expect(adapter.requestCount, 1);
    });
  });
}
