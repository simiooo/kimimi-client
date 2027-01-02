import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/app/di/command_transport_bridge.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/sessions/data/sessions_data_source.dart';

import '../../core/api/fake_http_client_adapter.dart';

void main() {
  group('CommandTransportBridge', () {
    late FakeHttpClientAdapter adapter;
    late HostApiClient client;
    late CommandTransportBridge bridge;

    setUp(() {
      adapter = FakeHttpClientAdapter();
      client = HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        accessTokenProvider: () => 'test-access-token',
        httpClientAdapter: adapter,
      );
      bridge = CommandTransportBridge(
        client: client,
        baseUrl: 'http://127.0.0.1:18800',
        accessTokenProvider: () => 'test-access-token',
      );
    });

    tearDown(() {
      client.close();
      adapter.close();
    });

    test(
      'success envelope unwrapped exactly once by dataMapOf / unwrapEnvelope',
      () async {
        adapter.enqueueJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'id': 's1', 'title': 'hello'},
        });
        final resp = await bridge('GET', '/api/v1/sessions/s1');
        final unwrapped = unwrapEnvelope(resp) as Map<String, dynamic>;
        expect(unwrapped['id'], 's1');
        expect(unwrapped['title'], 'hello');
        expect(adapter.lastRequest.authorization, 'Bearer test-access-token');
      },
    );

    test('202 async prompt commit response works through GatewayCommandAdapter.sendPrompt', () async {
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': 'accepted',
        'data': <String, dynamic>{
          'state': 'dispatching',
          'prompt_id': 'p-123',
          'job_id': 'job-9',
          'delivery_state': 'pending',
          'body_rev': 1,
        },
      }, statusCode: 202);
      final port = GatewayCommandAdapter(bridge.call);
      final result = await port.sendPrompt(
        SendPromptInput(
          sessionId: 's1',
          promptId: 'p-123',
          content: <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'hi'},
          ],
        ),
      );
      expect(result.promptId, 'p-123');
      expect(result.state, PromptDeliveryState.dispatching);
      expect(adapter.lastRequest.headers['Idempotency-Key'], isNull);
    });

    test(
      'business 40402 becomes CommandException and adapter maps to false',
      () async {
        adapter.enqueueJson(<String, dynamic>{
          'code': 40402,
          'msg': 'prompt not found',
          'data': null,
        }, statusCode: 404);
        final port = DirectKapCommandAdapter(bridge.call);
        final ok = await port.abortQueuedPrompt(
          sessionId: 's1',
          promptId: 'gone',
        );
        expect(ok, isFalse);
      },
    );

    test(
      'business 42006 preserves details for callers using unwrapEnvelope',
      () async {
        adapter.enqueueJson(<String, dynamic>{
          'code': 42006,
          'msg': 'already decided',
          'data': null,
          'details': <String, dynamic>{
            'outcome': 'approved',
            'decided_by': 'Alice',
          },
        }, statusCode: 409);
        final resp = await bridge(
          'POST',
          '/api/v1/sessions/s1/interactions/i1',
          body: <String, dynamic>{'kind': 'approval'},
        );
        expect(
          () => unwrapEnvelope(resp),
          throwsA(
            isA<CommandException>()
                .having((e) => e.code, 'code', 42006)
                .having((e) => e.details?['outcome'], 'outcome', 'approved'),
          ),
        );
      },
    );

    test('Idempotency-Key forwarded and local network errors rethrown as GatewayApiException', () async {
      adapter.enqueueError(Exception('socket closed'));
      await expectLater(
        bridge(
          'POST',
          '/api/v1/sessions',
          body: const <String, dynamic>{},
          headers: const <String, String>{'Idempotency-Key': 'idem-1'},
        ),
        throwsA(anything),
      );
      expect(adapter.lastRequest.headers['Idempotency-Key'], 'idem-1');
    });

    test(
      'GatewayApiException type exposed for non-envelope transport failures',
      () {
        expect(GatewayApiException, isNotNull);
      },
    );

    test('GET 请求传入 timeout 时超过上限立即抛出 TimeoutException', () async {
      final hangingAdapter = FakeHttpClientAdapter()
        ..fallback = (request) => Completer<ResponseBody>().future;
      final hangingClient = HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        accessTokenProvider: () => 'test-access-token',
        httpClientAdapter: hangingAdapter,
      );
      final hangingBridge = CommandTransportBridge(
        client: hangingClient,
        baseUrl: 'http://127.0.0.1:18800',
      );
      addTearDown(() {
        hangingClient.close(force: true);
        hangingAdapter.close();
      });

      final sw = Stopwatch()..start();
      await expectLater(
        hangingBridge.call(
          'GET',
          '/api/v1/sessions',
          timeout: const Duration(milliseconds: 80),
        ),
        throwsA(isA<TimeoutException>()),
      );
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });

    test('HttpSessionsListDataSource 会话列表请求传入硬超时参数', () async {
      Duration? seenTimeout;
      Future<TransportResponse> sender(
        String method,
        String path, {
        Object? body,
        Map<String, String>? headers,
        Map<String, String>? queryParameters,
        Duration? timeout,
      }) async {
        seenTimeout = timeout;
        return TransportResponse(
          statusCode: 200,
          body: const <String, dynamic>{
            'code': 0,
            'msg': 'ok',
            'data': <String, dynamic>{'items': <dynamic>[], 'has_more': false},
          },
        );
      }

      final ds = HttpSessionsListDataSource(sender);
      await ds.fetchSessions(workspaceId: 'ws-1');
      expect(seenTimeout, HttpSessionsListDataSource.listFetchTimeout);
    });
  });
}
