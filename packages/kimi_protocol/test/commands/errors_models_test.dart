import 'package:kimi_protocol/commands.dart';
import 'package:test/test.dart';

void main() {
  group('CommandException', () {
    test('exposes code/httpStatus/message/details and reason from details', () {
      const error = CommandException(
        code: 40001,
        httpStatus: 400,
        message: 'validation failed',
        details: <String, dynamic>{'reason': 'nothing_to_send'},
      );
      expect(error.code, 40001);
      expect(error.httpStatus, 400);
      expect(error.message, 'validation failed');
      expect(error.details, <String, dynamic>{'reason': 'nothing_to_send'});
      expect(error.reason, 'nothing_to_send');
      expect(error.toString(), contains('40001'));
    });

    test('convenience predicates depend only on integer code, not msg text',
        () {
      const promptGone = CommandException(
        code: 40402,
        message: 'totally unrelated human text',
      );
      expect(promptGone.isPromptGone, isTrue);
      expect(promptGone.isUndoBoundary, isFalse);

      const undoBoundary = CommandException(
        code: 40911,
        message: 'not an undo problem according to msg',
      );
      expect(undoBoundary.isUndoBoundary, isTrue);
      expect(undoBoundary.isPromptGone, isFalse);

      const turnNotFound = CommandException(code: 40421, message: 'x');
      expect(turnNotFound.isTurnNotFound, isTrue);

      const busy = CommandException(code: 40901, message: 'x');
      expect(busy.isSessionBusy, isTrue);

      const worktree = CommandException(code: 40943, message: 'x');
      expect(worktree.isWorktreeStateInvalid, isTrue);

      const idem = CommandException(code: 42002, message: 'x');
      expect(idem.isIdempotencyKeyReused, isTrue);

      const field = CommandException(code: 42003, message: 'x');
      expect(field.isFieldConflict, isTrue);

      const queue = CommandException(code: 42004, message: 'x');
      expect(queue.isQueueVersionConflict, isTrue);
    });

    test('reason is null when details missing or reason not a string', () {
      const a = CommandException(code: 1, message: 'm');
      expect(a.reason, isNull);
      const b = CommandException(
        code: 1,
        message: 'm',
        details: <String, dynamic>{'reason': 42},
      );
      expect(b.reason, isNull);
    });
  });

  group('unwrapEnvelope', () {
    test('returns data from code==0 envelope', () {
      final response = const TransportResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{'hello': 'world'},
        },
      );
      final data = asStringKeyedMap(unwrapEnvelope(response));
      expect(data?['hello'], 'world');
    });

    test('returns list data from code==0 envelope', () {
      final response = const TransportResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <Object?>[1, 2, 3],
        },
      );
      expect(unwrapEnvelope(response), <Object?>[1, 2, 3]);
    });

    test('returns null when envelope has data null', () {
      final response = const TransportResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': null,
        },
      );
      expect(unwrapEnvelope(response), isNull);
    });

    test('throws CommandException for non-zero code envelope', () {
      final response = const TransportResponse(
        statusCode: 404,
        body: <String, dynamic>{
          'code': 40402,
          'msg': 'some text',
          'data': null,
          'details': <String, dynamic>{'reason': 'prompt_started_or_gone'},
        },
      );
      expect(
        () => unwrapEnvelope(response),
        throwsA(
          isA<CommandException>()
              .having((e) => e.code, 'code', 40402)
              .having((e) => e.isPromptGone, 'isPromptGone', isTrue)
              .having((e) => e.httpStatus, 'httpStatus', 404)
              .having((e) => e.reason, 'reason', 'prompt_started_or_gone'),
        ),
      );
    });

    test('throws even when HTTP status is 200 but code is non-zero', () {
      final response = const TransportResponse(
        statusCode: 200,
        body: <String, dynamic>{'code': 40911, 'msg': 'x', 'data': null},
      );
      expect(() => unwrapEnvelope(response), throwsA(isA<CommandException>()));
    });

    test('throws when HTTP status >= 400 even if code==0', () {
      final response = const TransportResponse(
        statusCode: 400,
        body: <String, dynamic>{'code': 0, 'msg': 'bad', 'data': null},
      );
      expect(() => unwrapEnvelope(response), throwsA(isA<CommandException>()));
    });

    test('throws for HTTP error with plain map body lacking code', () {
      final response = const TransportResponse(
        statusCode: 500,
        body: <String, dynamic>{'msg': 'boom'},
      );
      expect(
        () => unwrapEnvelope(response),
        throwsA(
          isA<CommandException>()
              .having((e) => e.httpStatus, 'httpStatus', 500)
              .having((e) => e.code, 'code', kCommandInvalidResponseCode)
              .having((e) => e.message, 'message', 'boom'),
        ),
      );
    });

    test('throws for HTTP error with string body', () {
      final response =
          const TransportResponse(statusCode: 502, body: 'bad gateway');
      expect(
        () => unwrapEnvelope(response),
        throwsA(
          isA<CommandException>()
              .having((e) => e.httpStatus, 'httpStatus', 502),
        ),
      );
    });

    test('passes through plain data map on 2xx without envelope', () {
      final response = const TransportResponse(
        statusCode: 200,
        body: <String, dynamic>{'id': 'session-1', 'title': 'T'},
      );
      final data = asStringKeyedMap(unwrapEnvelope(response));
      expect(data?['id'], 'session-1');
    });

    test('uses integer code and details.reason instead of parsing msg', () {
      final response = const TransportResponse(
        statusCode: 409,
        body: <String, dynamic>{
          'code': 40911,
          'msg': 'no error words here',
          'data': null,
          'details': <String, dynamic>{'reason': 'compaction_boundary'},
        },
      );
      try {
        unwrapEnvelope(response);
        fail('expected CommandException');
      } on CommandException catch (error) {
        expect(error.isUndoBoundary, isTrue);
        expect(error.reason, 'compaction_boundary');
        expect(error.message, 'no error words here');
      }
    });
  });

  group('models and enums', () {
    test('enum wireValue mappings match upstream / Gateway contract', () {
      expect(RunningSendMode.queue.wireValue, 'queue');
      expect(RunningSendMode.steer.wireValue, 'steer');
      expect(PayloadSource.consumeRoom.wireValue, 'consume_room');
      expect(PayloadSource.fixedPayload.wireValue, 'fixed_payload');
      expect(StopScope.allPending.wireValue, 'all_pending');
      expect(StopScope.active.wireValue, 'active');
      expect(ForkMode.clone.wireValue, 'clone');
      expect(ForkMode.forkAfter.wireValue, 'fork_after');
      expect(ForkMode.forkToEdit.wireValue, 'fork_to_edit');
      expect(PromptDeliveryState.submitted.wireValue, 'submitted');
      expect(PromptDeliveryState.dispatching.wireValue, 'dispatching');
      expect(PromptDeliveryState.failed.wireValue, 'failed');
      expect(RunningSendMode.fromWire('steer'), RunningSendMode.steer);
      expect(
          PayloadSource.fromWire('fixed_payload'), PayloadSource.fixedPayload);
      expect(StopScope.fromWire('active'), StopScope.active);
      expect(ForkMode.fromWire('fork_to_edit'), ForkMode.forkToEdit);
      expect(
          PromptDeliveryState.fromWire('failed'), PromptDeliveryState.failed);
      expect(RunningSendMode.fromWire('bogus'), isNull);
    });

    test('SendPromptInput.toFixedBodyJson only contains upstream legal fields',
        () {
      const input = SendPromptInput(
        sessionId: 's1',
        promptId: 'p1',
        payloadSource: PayloadSource.fixedPayload,
        delivery: RunningSendMode.queue,
        content: <Map<String, dynamic>>[
          <String, dynamic>{'type': 'text', 'text': 'hi'},
        ],
        skills: <Map<String, dynamic>>[
          <String, dynamic>{'name': 'skill'},
        ],
        clientYjsUpdateBase64: 'BASE64',
        metadata: <String, dynamic>{'k': 'v'},
      );
      final body = input.toFixedBodyJson();
      expect(body, <String, dynamic>{
        'content': <Object>[
          <String, dynamic>{'type': 'text', 'text': 'hi'},
        ],
        'delivery': 'queue',
        'skills': <Object>[
          <String, dynamic>{'name': 'skill'},
        ],
        'metadata': <String, dynamic>{'k': 'v'},
      });
      expect(body.containsKey('agent_id'), isFalse);
      expect(body.containsKey('payload_source'), isFalse);
      expect(body.containsKey('prompt_id'), isFalse);
      expect(body.containsKey('client_yjs_update'), isFalse);
      expect(body.containsKey('mode'), isFalse);
      expect(body.containsKey('base_queue_rev'), isFalse);
    });

    test('toFixedBodyJson includes non-main agent_id and omits empty optionals',
        () {
      const input = SendPromptInput(
        sessionId: 's1',
        promptId: 'p1',
        agentId: 'btw_9',
        content: <Map<String, dynamic>>[
          <String, dynamic>{'type': 'text', 'text': 'side'},
        ],
        skills: <Map<String, dynamic>>[],
        metadata: <String, dynamic>{},
      );
      final body = input.toFixedBodyJson();
      expect(body['agent_id'], 'btw_9');
      expect(body.containsKey('delivery'), isFalse);
      expect(body.containsKey('skills'), isFalse);
      expect(body.containsKey('metadata'), isFalse);
      expect(body.containsKey('client_yjs_update'), isFalse);
    });

    test('SendPromptInput.copyWith handles nullable clearing', () {
      const input = SendPromptInput(
        sessionId: 's1',
        promptId: 'p1',
        agentId: 'main',
        delivery: RunningSendMode.steer,
        content: <Map<String, dynamic>>[],
        skills: <Map<String, dynamic>>[
          <String, dynamic>{'name': 'a'},
        ],
        clientYjsUpdateBase64: 'B64',
        metadata: <String, dynamic>{'a': 1},
      );
      final cleared = input.copyWith(
        delivery: null,
        skills: null,
        clientYjsUpdateBase64: null,
        metadata: null,
        promptId: 'p2',
      );
      expect(cleared.sessionId, 's1');
      expect(cleared.promptId, 'p2');
      expect(cleared.agentId, 'main');
      expect(cleared.delivery, isNull);
      expect(cleared.skills, isNull);
      expect(cleared.clientYjsUpdateBase64, isNull);
      expect(cleared.metadata, isNull);
      final unchanged = input.copyWith(agentId: 'btw_1');
      expect(unchanged.delivery, RunningSendMode.steer);
      expect(unchanged.skills, isNotNull);
    });

    test('AgentConfigPatch goal control and objective fields', () {
      const patch = AgentConfigPatch(goalControl: 'pause');
      expect(patch.toGatewayBody(), <String, dynamic>{
        'agent_config': <String, dynamic>{'goal_control': 'pause'},
      });
      expect(patch.toUpstreamProfileBody(), <String, dynamic>{
        'agent_config': <String, dynamic>{'goal_control': 'pause'},
      });
      const create = AgentConfigPatch(goalObjective: 'ship it');
      expect(create.toAgentConfigJson(), <String, dynamic>{
        'goal_objective': 'ship it',
      });
    });

    test('AgentConfigPatch gateway vs upstream bodies', () {
      const patch = AgentConfigPatch(
        model: 'model-x',
        thinking: 'high',
        permissionMode: 'auto',
        planMode: true,
        swarmMode: false,
        expectedFieldRev: <String, int>{'model': 7},
      );
      expect(patch.toGatewayBody(), <String, dynamic>{
        'agent_config': <String, dynamic>{
          'model': 'model-x',
          'thinking': 'high',
          'permission_mode': 'auto',
          'plan_mode': true,
          'swarm_mode': false,
        },
        'expected_field_rev': <String, int>{'model': 7},
      });
      final upstream = patch.toUpstreamProfileBody();
      expect(upstream, <String, dynamic>{
        'agent_config': <String, dynamic>{
          'model': 'model-x',
          'thinking': 'high',
          'permission_mode': 'auto',
          'plan_mode': true,
          'swarm_mode': false,
        },
      });
      expect(upstream.containsKey('expected_field_rev'), isFalse);
      expect(upstream.containsKey('agent_id'), isFalse);
    });

    test('AgentConfigPatch omits null fields and handles empty patch', () {
      const empty = AgentConfigPatch();
      expect(empty.toGatewayBody(), isEmpty);
      expect(empty.toUpstreamProfileBody(), isEmpty);

      const partial = AgentConfigPatch(
        model: 'm',
        expectedFieldRev: <String, int>{'model': 1},
      );
      expect(partial.toGatewayBody()['agent_config'], <String, dynamic>{
        'model': 'm',
      });
      expect(partial.toUpstreamProfileBody(), <String, dynamic>{
        'agent_config': <String, dynamic>{'model': 'm'},
      });
    });

    test('StopInput copyWith and ForkInput validation', () {
      const input = StopInput(
        sessionId: 's1',
        scope: StopScope.active,
      );
      final copied = input.copyWith(
        scope: StopScope.allPending,
        includeGatewayOutbox: true,
      );
      expect(copied.sessionId, 's1');
      expect(copied.scope, StopScope.allPending);
      expect(copied.includeBackground, isFalse);
      expect(copied.includeGatewayOutbox, isTrue);

      expect(
        () => ForkInput(sessionId: 's1', mode: ForkMode.forkAfter),
        throwsArgumentError,
      );
      expect(
        () => ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: null,
        ),
        throwsArgumentError,
      );
      final ok = ForkInput(
        sessionId: 's1',
        mode: ForkMode.forkAfter,
        turnId: 't1',
      );
      expect(ok.turnId, 't1');
      expect(ok.idempotencyKey, isNull);
    });

    test('QueueOrderInput defaults and validation', () {
      final relative = QueueOrderInput(
        sessionId: 's1',
        mode: 'relative',
        promptId: 'p1',
        baseQueueRev: 5,
      );
      expect(relative.agentId, 'main');
      expect(relative.beforePromptId, isNull);
      expect(relative.idempotencyKey, isNull);
      expect(
        () => QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          baseQueueRev: 5,
        ),
        throwsArgumentError,
      );
      expect(
        () => QueueOrderInput(
          sessionId: 's1',
          mode: 'reorder',
          baseQueueRev: 5,
        ),
        throwsArgumentError,
      );
      expect(
        () => QueueOrderInput(sessionId: 's1', mode: 'other', baseQueueRev: 1),
        throwsArgumentError,
      );
    });

    test('QueueMovePlan equality and toString', () {
      const a = QueueMovePlan(promptId: 'p1', beforePromptId: 'p2');
      const b = QueueMovePlan(promptId: 'p1', beforePromptId: 'p2');
      const c = QueueMovePlan(promptId: 'p1');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect(c.toString(), contains('promptId: p1'));
    });
  });
}
