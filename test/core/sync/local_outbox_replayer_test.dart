import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show ResponseBody;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/core/sync/local_outbox_replayer.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

import '../api/fake_http_client_adapter.dart';
import 'support/fake_sync_transport.dart';

String? headerValue(Map<String, dynamic> headers, String name) {
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) {
      return entry.value?.toString();
    }
  }
  return null;
}

void main() {
  late AppDatabase db;
  late LocalOutboxRepository outbox;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = LocalOutboxRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedRow({
    required String promptId,
    required String scopeKey,
    required Map<String, dynamic> frozen,
    required int nowMs,
    String state = OutboxDeliveryStates.queuedLocal,
  }) async {
    final inserted = await outbox.enqueue(
      hostId: 'h1',
      promptId: promptId,
      ownerUserKey: 'u1',
      scopeKey: scopeKey,
      firstPayloadSource: OutboxPayloadSources.consumeRoom,
      frozenPayloadJson: jsonEncode(frozen),
      nowMs: nowMs,
      delivery: frozen['delivery'] as String?,
      deliveryState: state,
    );
    expect(inserted, isTrue);
  }

  test('恢复 3 条 pending：成功 / 网络错后退避重试成功 / 40001 置 failed 终态', () async {
    final content = [
      {'type': 'text', 'text': 'hello'},
    ];
    await seedRow(
      promptId: 'p-ok',
      scopeKey: 's:sess1:a:main',
      frozen: {
        'content': content,
        'delivery': 'queue',
        'agent_id': 'main',
        'dirty_private': 'should-not-send',
      },
      nowMs: 100,
    );
    await seedRow(
      promptId: 'p-retry',
      scopeKey: 's:sess2:a:main',
      frozen: {'content': content, 'delivery': 'steer', 'agent_id': 'main'},
      nowMs: 200,
    );
    await seedRow(
      promptId: 'p-fail',
      scopeKey: 's:sess3:a:main',
      frozen: {'content': content, 'agent_id': 'main'},
      nowMs: 300,
    );

    final adapter = FakeHttpClientAdapter();
    final bodies = <String, Map<String, dynamic>>{};
    final paths = <String, String>{};
    final requestHeaders = <String, Map<String, dynamic>>{};
    final counts = <String, int>{};
    adapter.fallback = (record) async {
      final body = jsonDecode(record.bodyText) as Map<String, dynamic>;
      final promptId = body['prompt_id'] as String;
      bodies[promptId] = body;
      paths[promptId] = record.uri.path;
      requestHeaders[promptId] = record.headers;
      counts[promptId] = (counts[promptId] ?? 0) + 1;
      if (promptId == 'p-ok') {
        return FakeHttpClientAdapter.responseJson({
          'code': 0,
          'msg': 'ok',
          'data': {'state': 'submitted', 'prompt_id': promptId},
        });
      }
      if (promptId == 'p-retry') {
        if (counts[promptId] == 1) {
          throw const SocketException('network offline');
        }
        return FakeHttpClientAdapter.responseJson({
          'code': 0,
          'msg': 'ok',
          'data': {'state': 'submitted', 'prompt_id': promptId},
        });
      }
      if (promptId == 'p-fail') {
        return FakeHttpClientAdapter.responseJson({
          'code': 40001,
          'msg': 'empty draft',
        });
      }
      throw StateError('unexpected prompt $promptId');
    };

    final client = HostApiClient(
      baseUrl: 'https://gw.test',
      httpClientAdapter: adapter,
    );
    final replayer = LocalOutboxReplayer(
      hostId: 'h1',
      outboxRepository: outbox,
      apiClient: client,
      retryBase: const Duration(milliseconds: 10),
      retryCap: const Duration(milliseconds: 30),
      maxRetryAttempts: 3,
      random: FixedRandom(doubleValue: 0.5),
    );

    await replayer.replayPending();
    await waitForAsync(() async {
      final ok = await outbox.getByPromptId(hostId: 'h1', promptId: 'p-ok');
      final retry = await outbox.getByPromptId(
        hostId: 'h1',
        promptId: 'p-retry',
      );
      final fail = await outbox.getByPromptId(hostId: 'h1', promptId: 'p-fail');
      return ok?.deliveryState == OutboxDeliveryStates.submitted &&
          retry?.deliveryState == OutboxDeliveryStates.submitted &&
          fail?.deliveryState == OutboxDeliveryStates.failed;
    });

    final okRow = await outbox.getByPromptId(hostId: 'h1', promptId: 'p-ok');
    final retryRow = await outbox.getByPromptId(
      hostId: 'h1',
      promptId: 'p-retry',
    );
    final failRow = await outbox.getByPromptId(
      hostId: 'h1',
      promptId: 'p-fail',
    );
    expect(okRow!.deliveryState, OutboxDeliveryStates.submitted);
    expect(retryRow!.deliveryState, OutboxDeliveryStates.submitted);
    expect(failRow!.deliveryState, OutboxDeliveryStates.failed);
    expect(failRow.lastErrorCode, 40001);

    expect(counts['p-ok'], 1);
    expect(counts['p-retry'], 2);
    expect(counts['p-fail'], 1);

    expect(paths['p-ok'], '/api/v1/sessions/sess1/prompts:commit');
    expect(paths['p-retry'], '/api/v1/sessions/sess2/prompts:commit');
    expect(paths['p-fail'], '/api/v1/sessions/sess3/prompts:commit');

    for (final entry in bodies.entries) {
      final promptId = entry.key;
      final body = entry.value;
      expect(body['prompt_id'], promptId);
      expect(body['payload_source'], OutboxPayloadSources.fixedPayload);
      expect(body['agent_id'], 'main');
      expect(body['content'], isA<List<dynamic>>());
      expect(body.containsKey('dirty_private'), isFalse);
      expect(
        headerValue(requestHeaders[promptId]!, 'Idempotency-Key'),
        promptId,
      );
    }
    expect(bodies['p-ok']!['delivery'], 'queue');
    expect(bodies['p-retry']!['delivery'], 'steer');

    replayer.dispose();
    client.close();

    // 重启后重复恢复：已 submitted/failed 行不再发送
    final restartedAdapter = FakeHttpClientAdapter();
    restartedAdapter.fallback = (_) => throw StateError('should not resend');
    final restartedClient = HostApiClient(
      baseUrl: 'https://gw.test',
      httpClientAdapter: restartedAdapter,
    );
    final restarted = LocalOutboxReplayer(
      hostId: 'h1',
      outboxRepository: outbox,
      apiClient: restartedClient,
    );
    await restarted.replayPending();
    expect(restartedAdapter.requestCount, 0);
    restarted.dispose();
    restartedClient.close();
  });

  test('同 promptId 并发触发两次恢复只发一次在飞请求', () async {
    await seedRow(
      promptId: 'p-once',
      scopeKey: 's:sess1:a:main',
      frozen: {
        'content': [
          {'type': 'text', 'text': 'once'},
        ],
      },
      nowMs: 1,
    );
    final gate = Completer<ResponseBody>();
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (record) => gate.future;
    final client = HostApiClient(
      baseUrl: 'https://gw.test',
      httpClientAdapter: adapter,
    );
    final replayer = LocalOutboxReplayer(
      hostId: 'h1',
      outboxRepository: outbox,
      apiClient: client,
    );
    final f1 = replayer.replayPending();
    final f2 = replayer.replayPending();
    await waitUntil(() => adapter.requestCount == 1);
    gate.complete(
      FakeHttpClientAdapter.responseJson({
        'code': 0,
        'msg': 'ok',
        'data': {'state': 'submitted', 'prompt_id': 'p-once'},
      }),
    );
    await Future.wait([f1, f2]);
    await waitForAsync(() async {
      final row = await outbox.getByPromptId(hostId: 'h1', promptId: 'p-once');
      return row?.deliveryState == OutboxDeliveryStates.submitted;
    });
    expect(adapter.requestCount, 1);
    replayer.dispose();
    client.close();
  });

  test('在线首次发送默认 consume_room；直连模式走注入回调', () async {
    final captured = <OutboxRecoveryRequest>[];
    final replayer = LocalOutboxReplayer(
      hostId: 'h1',
      outboxRepository: outbox,
      directSender: (request) async {
        captured.add(request);
        return OutboxSendOutcome.submitted();
      },
    );
    final outcome = await replayer.sendFirstTime(
      hostId: 'h1',
      sessionId: 'sessX',
      promptId: 'p-first',
      payload: {
        'content': [
          {'type': 'text', 'text': 'hi'},
        ],
        'delivery': 'queue',
        'private_extra': 'drop-me',
      },
    );
    expect(outcome.isSuccess, isTrue);
    expect(captured, hasLength(1));
    final request = captured.single;
    expect(request.promptId, 'p-first');
    expect(request.idempotencyKey, 'p-first');
    expect(request.payloadSource, OutboxPayloadSources.consumeRoom);
    expect(request.agentId, 'main');
    expect(request.body['prompt_id'], 'p-first');
    expect(request.body['payload_source'], OutboxPayloadSources.consumeRoom);
    expect(request.body['agent_id'], 'main');
    expect(request.body['delivery'], 'queue');
    expect(request.body.containsKey('private_extra'), isFalse);

    // 已有恢复态 outbox 行时沿用行内 first_payload_source 与 frozen 快照
    await seedRow(
      promptId: 'p-row',
      scopeKey: 's:sessY:a:main',
      frozen: {
        'content': [
          {'type': 'text', 'text': 'from-row'},
        ],
      },
      nowMs: 2,
    );
    final rowOutcome = await replayer.sendFirstTime(
      hostId: 'h1',
      sessionId: 'sessY',
      promptId: 'p-row',
    );
    expect(rowOutcome.isSuccess, isTrue);
    expect(captured, hasLength(2));
    expect(captured.last.payloadSource, OutboxPayloadSources.consumeRoom);
    expect(captured.last.sessionId, 'sessY');
    final row = await outbox.getByPromptId(hostId: 'h1', promptId: 'p-row');
    expect(row!.deliveryState, OutboxDeliveryStates.submitted);
    replayer.dispose();
  });

  test(
    'prompt_delivery 事件推进 accepted_by_gateway → submitted / failed',
    () async {
      await seedRow(
        promptId: 'p-accepted',
        scopeKey: 's:sess1:a:main',
        frozen: {'content': []},
        nowMs: 1,
        state: OutboxDeliveryStates.acceptedByGateway,
      );
      await seedRow(
        promptId: 'p-accepted-fail',
        scopeKey: 's:sess1:a:main',
        frozen: {'content': []},
        nowMs: 2,
        state: OutboxDeliveryStates.acceptedByGateway,
      );
      final replayer = LocalOutboxReplayer(
        hostId: 'h1',
        outboxRepository: outbox,
      );
      await replayer.applyPromptDelivery(
        const PromptDeliveryEvent(promptId: 'p-accepted', state: 'submitted'),
      );
      await replayer.applyPromptDelivery(
        const PromptDeliveryEvent(
          promptId: 'p-accepted-fail',
          state: 'failed',
          errorCode: 42012,
        ),
      );
      final ok = await outbox.getByPromptId(
        hostId: 'h1',
        promptId: 'p-accepted',
      );
      final failed = await outbox.getByPromptId(
        hostId: 'h1',
        promptId: 'p-accepted-fail',
      );
      expect(ok!.deliveryState, OutboxDeliveryStates.submitted);
      expect(failed!.deliveryState, OutboxDeliveryStates.failed);
      expect(failed.lastErrorCode, 42012);
      replayer.dispose();
    },
  );
}
