import 'package:kimi_protocol/commands.dart';
import 'package:test/test.dart';

import 'fake_transport.dart';

void main() {
  group('GatewayCommandAdapter.sendPrompt', () {
    test(
        'maps 200 submitted ack with accepted_as queue and sends contract body',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'submitted',
          'prompt_id': 'p-1',
          'accepted_as': 'queue',
          'delivery_state': 'submitted',
          'body_rev': 1,
          'job_id': 'job-9',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-1',
          delivery: RunningSendMode.queue,
          content: <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'hi'},
          ],
          skills: <Map<String, dynamic>>[
            <String, dynamic>{'name': 'skill-a'},
          ],
          clientYjsUpdateBase64: 'BASE64',
          metadata: <String, dynamic>{'source': 'test'},
        ),
      );

      expect(result.promptId, 'p-1');
      expect(result.state, PromptDeliveryState.submitted);
      expect(result.acceptedAs, 'queue');
      expect(result.jobId, 'job-9');
      expect(result.status, 'submitted');
      expect(result.submitted, isTrue);

      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1/prompts:commit');
      expect(request.headers, isNull);
      final body = request.bodyMap;
      expect(body['prompt_id'], 'p-1');
      expect(body['payload_source'], 'consume_room');
      expect(body['agent_id'], 'main');
      expect(body['client_yjs_update'], 'BASE64');
      expect(body['delivery'], 'queue');
      expect(body['content'], <Object>[
        <String, dynamic>{'type': 'text', 'text': 'hi'},
      ]);
      expect(body['skills'], <Object>[
        <String, dynamic>{'name': 'skill-a'},
      ]);
      expect(body['metadata'], <String, dynamic>{'source': 'test'});
    });

    test('maps 202 accepted response to dispatching with jobId', () async {
      final transport = FakeTransport((request) {
        return accepted202(<String, dynamic>{
          'state': 'dispatching',
          'prompt_id': 'p-2',
          'job_id': 'job-2',
          'delivery_state': 'dispatching',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(sessionId: 's1', promptId: 'p-2'),
      );

      expect(result.promptId, 'p-2');
      expect(result.state, PromptDeliveryState.dispatching);
      expect(result.jobId, 'job-2');
      expect(result.acceptedAs, isNull);
      expect(result.submitted, isFalse);
      expect(result.status, 'dispatching');
      final body = transport.requests.single.bodyMap;
      expect(body['payload_source'], 'consume_room');
      expect(body.containsKey('delivery'), isFalse);
      expect(body.containsKey('skills'), isFalse);
      expect(body.containsKey('client_yjs_update'), isFalse);
      expect(body.containsKey('metadata'), isFalse);
    });

    test('sends fixed_payload content and side-chat agent_id', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'submitted',
          'prompt_id': 'p-3',
          'accepted_as': 'steer',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-3',
          agentId: 'btw_agent',
          payloadSource: PayloadSource.fixedPayload,
          delivery: RunningSendMode.steer,
          content: <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'offline'},
          ],
        ),
      );

      expect(result.state, PromptDeliveryState.submitted);
      expect(result.acceptedAs, 'steer');
      expect(result.submitted, isTrue);
      final body = transport.requests.single.bodyMap;
      expect(body['payload_source'], 'fixed_payload');
      expect(body['agent_id'], 'btw_agent');
      expect(body['delivery'], 'steer');
      expect(body['content'], isA<List<Object?>>());
      expect(body['client_yjs_update'], isNull);
      expect(body.containsKey('client_yjs_update'), isFalse);
    });

    test('uses configurable apiPrefix and supports missing accepted_as',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'submitted',
          'prompt_id': 'p-4',
        });
      });
      final adapter = GatewayCommandAdapter(
        transport.sender,
        apiPrefix: '/custom/v2',
      );

      final result = await adapter.sendPrompt(
        const SendPromptInput(sessionId: 's9', promptId: 'p-4'),
      );

      expect(result.acceptedAs, isNull);
      expect(result.submitted, isTrue);
      expect(
        transport.requests.single.path,
        '/custom/v2/sessions/s9/prompts:commit',
      );
    });

    test('propagates business errors as CommandException', () async {
      final transport = FakeTransport((request) {
        return failure(
          40001,
          statusCode: 400,
          details: const <String, dynamic>{'reason': 'nothing_to_send'},
        );
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await expectLater(
        adapter.sendPrompt(
          const SendPromptInput(sessionId: 's1', promptId: 'p-5'),
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.code, 'code', 40001)
              .having((e) => e.reason, 'reason', 'nothing_to_send'),
        ),
      );
    });
  });

  group('GatewayCommandAdapter.stopSession', () {
    test('sends scope and flags and maps stop result', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'session_id': 's1',
          'scope': 'all_pending',
          'cancelled': true,
          'withdrawn_count': 3,
          'gateway_outbox_pending_count': 2,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(
          sessionId: 's1',
          scope: StopScope.allPending,
          includeBackground: true,
          includeGatewayOutbox: true,
        ),
      );

      expect(result.cancelled, isTrue);
      expect(result.withdrawnCount, 3);
      expect(result.gatewayOutboxPendingCount, 2);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1:stop');
      expect(request.headers, isNull);
      expect(request.bodyMap, <String, dynamic>{
        'scope': 'all_pending',
        'include_background': true,
        'include_gateway_outbox': true,
      });
    });

    test('active scope defaults flags to false', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'session_id': 's1',
          'scope': 'active',
          'cancelled': false,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.active),
      );

      expect(result.cancelled, isFalse);
      expect(result.withdrawnCount, 0);
      expect(result.gatewayOutboxPendingCount, 0);
      expect(
        transport.requests.single.bodyMap,
        <String, dynamic>{
          'scope': 'active',
          'include_background': false,
          'include_gateway_outbox': false,
        },
      );
    });
  });

  group('GatewayCommandAdapter.forkSession', () {
    test('ForkInput requires turnId for fork_after and fork_to_edit', () {
      expect(
        () => ForkInput(sessionId: 's1', mode: ForkMode.forkAfter),
        throwsArgumentError,
      );
      expect(
        () => ForkInput(sessionId: 's1', mode: ForkMode.forkToEdit, turnId: ''),
        throwsArgumentError,
      );
      expect(
        () => ForkInput(sessionId: 's1', mode: ForkMode.clone),
        returnsNormally,
      );
    });

    test('clone sends only mode and omits turn_id', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'completed',
          'mode': 'clone',
          'new_session_id': 'new-1',
          'trimmed': false,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.clone,
          turnId: 'ignored',
          title: 'Clone title',
        ),
      );

      expect(result.sessionId, 'new-1');
      expect(result.parentSessionId, 's1');
      expect(result.trimmed, isFalse);
      expect(result.draftSeedText, isNull);
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1:fork');
      expect(request.headers, isNull);
      expect(request.bodyMap, <String, dynamic>{
        'mode': 'clone',
        'title': 'Clone title',
      });
      expect(request.bodyMap.containsKey('turn_id'), isFalse);
    });

    test('fork_after passes turn_id and Idempotency-Key when provided',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'completed',
          'mode': 'fork_after',
          'new_session_id': 'new-2',
          'session': <String, dynamic>{'id': 'new-2'},
          'trimmed': false,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 'turn-1',
          idempotencyKey: 'idem-1',
        ),
      );

      expect(result.sessionId, 'new-2');
      final request = transport.requests.single;
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-1'});
      expect(request.bodyMap, <String, dynamic>{
        'mode': 'fork_after',
        'turn_id': 'turn-1',
      });
    });

    test('empty idempotencyKey sends no Idempotency-Key header', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'completed',
          'new_session_id': 'new-3',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 'turn-2',
          idempotencyKey: '',
        ),
      );

      final request = transport.requests.single;
      expect(request.headers, isNull);
      expect(request.bodyMap['mode'], 'fork_to_edit');
      expect(request.bodyMap['turn_id'], 'turn-2');
    });

    test('202 accepted fork returns jobId and possibly empty sessionId',
        () async {
      final transport = FakeTransport((request) {
        return accepted202(<String, dynamic>{
          'state': 'dispatching',
          'mode': 'fork_after',
          'job_id': 'fork-job-1',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 'turn-1',
        ),
      );

      expect(result.sessionId, '');
      expect(result.jobId, 'fork-job-1');
      expect(result.parentSessionId, 's1');
      expect(result.trimmed, isFalse);
    });

    test('202 accepted fork with session id returns it', () async {
      final transport = FakeTransport((request) {
        return accepted202(<String, dynamic>{
          'state': 'preparing_fork',
          'job_id': 'fork-job-2',
          'new_session_id': 'new-async',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 'turn-1',
        ),
      );

      expect(result.sessionId, 'new-async');
      expect(result.jobId, 'fork-job-2');
      expect(result.draftSeedText, isNull);
    });

    test('200 fork_to_edit maps trimmed flag from Gateway', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'completed',
          'new_session_id': 'new-4',
          'trimmed': true,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 'turn-1',
        ),
      );

      expect(result.sessionId, 'new-4');
      expect(result.trimmed, isTrue);
    });

    test('200 fork response missing new session id throws', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'state': 'completed'});
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await expectLater(
        adapter.forkSession(
          ForkInput(sessionId: 's1', mode: ForkMode.clone),
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.code, 'code', kCommandInvalidResponseCode),
        ),
      );
    });
  });

  group('GatewayCommandAdapter.undo/compact', () {
    test('undo sends turn_id and Idempotency-Key and returns removed ids',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'removed_turn_ids': <String>['t1', 't2'],
          'trimmed': true,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final removed = await adapter.undo(
        sessionId: 's1',
        turnId: 't1',
        idempotencyKey: 'idem-undo',
      );

      expect(removed, <String>['t1', 't2']);
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1:undo');
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-undo'});
      expect(request.bodyMap, <String, dynamic>{'turn_id': 't1'});
    });

    test('undo without idempotencyKey omits header and includes non-main agent',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'removed_turn_ids': <String>['t1']
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.undo(sessionId: 's1', turnId: 't1', agentId: 'btw_1');

      final request = transport.requests.single;
      expect(request.headers, isNull);
      expect(request.bodyMap, <String, dynamic>{
        'turn_id': 't1',
        'agent_id': 'btw_1',
      });
    });

    test('undo 40911 throws CommandException with isUndoBoundary and reason',
        () async {
      final transport = FakeTransport((request) {
        return failure(
          40911,
          statusCode: 409,
          details: const <String, dynamic>{'reason': 'compaction_boundary'},
        );
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await expectLater(
        adapter.undo(sessionId: 's1', turnId: 't1'),
        throwsA(
          isA<CommandException>()
              .having((e) => e.isUndoBoundary, 'isUndoBoundary', isTrue)
              .having((e) => e.reason, 'reason', 'compaction_boundary')
              .having((e) => e.httpStatus, 'httpStatus', 409),
        ),
      );
    });

    test('compact sends instruction/prompt_id and header, maps ack', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'accepted_as': 'compact',
          'prompt_id': 'p-compact',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final ack = await adapter.compact(
        sessionId: 's1',
        instruction: 'keep plan',
        promptId: 'p-compact',
        idempotencyKey: 'idem-compact',
      );

      expect(ack.acceptedAs, 'compact');
      expect(ack.promptId, 'p-compact');
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1:compact');
      expect(request.headers, <String, String>{
        'Idempotency-Key': 'idem-compact',
      });
      expect(request.bodyMap, <String, dynamic>{
        'prompt_id': 'p-compact',
        'instruction': 'keep plan',
      });
    });

    test('compact omits optional fields and header', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'accepted_as': 'queue',
          'prompt_id': 'server-p',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final ack = await adapter.compact(sessionId: 's1');

      expect(ack.acceptedAs, 'queue');
      expect(ack.promptId, 'server-p');
      final request = transport.requests.single;
      expect(request.bodyMap, isEmpty);
      expect(request.headers, isNull);
    });
  });

  group('GatewayCommandAdapter.queue order and steer/abort', () {
    test('orderQueue relative includes anchor and maps snapshot queue',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'applied': true,
          'moved_count': 2,
          'skipped_prompt_ids': <String>['x'],
          'merged_with_concurrent': true,
          'queue': <String, dynamic>{
            'agent_id': 'main',
            'queue_rev': 13,
            'inputs': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'b'},
              <String, dynamic>{'prompt_id': 'a'},
            ],
          },
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'a',
          beforePromptId: 'b',
          baseQueueRev: 12,
          idempotencyKey: 'idem-q',
        ),
      );

      expect(result.applied, isTrue);
      expect(result.movedCount, 2);
      expect(result.skippedPromptIds, <String>['x']);
      expect(result.mergedWithConcurrent, isTrue);
      expect(result.queue, <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'b'},
        <String, dynamic>{'prompt_id': 'a'},
      ]);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1/agents/main/queue:order');
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-q'});
      expect(request.bodyMap, <String, dynamic>{
        'mode': 'relative',
        'prompt_id': 'a',
        'before_prompt_id': 'b',
        'base_queue_rev': 12,
      });
    });

    test('orderQueue relative omits before_prompt_id for tail move', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'applied': true,
          'queue': <String, dynamic>{'inputs': <Object>[]},
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'a',
          beforePromptId: '',
          baseQueueRev: 7,
        ),
      );

      final body = transport.requests.single.bodyMap;
      expect(body.containsKey('before_prompt_id'), isFalse);
      expect(body['mode'], 'relative');
      expect(body['prompt_id'], 'a');
      expect(body['base_queue_rev'], 7);
      expect(transport.requests.single.headers, isNull);
    });

    test('orderQueue reorder sends ordered ids and accepts list queue snapshot',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'applied': false,
          'reason': 'prompt_started_or_gone',
          'queue': <Object>[
            <String, dynamic>{'prompt_id': 'p1'},
          ],
          'moves': <Object>[
            <String, dynamic>{'prompt_id': 'p2', 'before_prompt_id': 'p1'},
          ],
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          agentId: 'main',
          mode: 'reorder',
          orderedPromptIds: const <String>['p3', 'p1'],
          baseQueueRev: 4,
        ),
      );

      expect(result.applied, isFalse);
      expect(result.reason, 'prompt_started_or_gone');
      expect(result.movedCount, 1);
      expect(result.queue, <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'p1'},
      ]);
      final body = transport.requests.single.bodyMap;
      expect(body, <String, dynamic>{
        'mode': 'reorder',
        'ordered_prompt_ids': <String>['p3', 'p1'],
        'base_queue_rev': 4,
      });
      expect(body.containsKey('prompt_id'), isFalse);
    });

    test('QueueOrderInput validates mode required fields', () {
      expect(
        () => QueueOrderInput(sessionId: 's1', mode: 'bad', baseQueueRev: 1),
        throwsArgumentError,
      );
      expect(
        () =>
            QueueOrderInput(sessionId: 's1', mode: 'relative', baseQueueRev: 1),
        throwsArgumentError,
      );
      expect(
        () =>
            QueueOrderInput(sessionId: 's1', mode: 'reorder', baseQueueRev: 1),
        throwsArgumentError,
      );
    });

    test('abortQueuedPrompt success path and agent id', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'prompt_id': 'p1', 'aborted': true});
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final aborted = await adapter.abortQueuedPrompt(
        sessionId: 's1',
        promptId: 'p1',
        agentId: 'btw_1',
      );

      expect(aborted, isTrue);
      expect(
        transport.requests.single.path,
        '/api/v1/sessions/s1/agents/btw_1/queue/p1:abort',
      );
    });

    test('abortQueuedPrompt 40402 returns false without throwing', () async {
      final transport = FakeTransport((request) {
        return failure(40402, statusCode: 404);
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final aborted = await adapter.abortQueuedPrompt(
        sessionId: 's1',
        promptId: 'gone',
      );

      expect(aborted, isFalse);
    });

    test('abortQueuedPrompt non-40402 error rethrows', () async {
      final transport = FakeTransport((request) {
        return failure(40901, statusCode: 409);
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await expectLater(
        adapter.abortQueuedPrompt(sessionId: 's1', promptId: 'p1'),
        throwsA(
          isA<CommandException>()
              .having((e) => e.isSessionBusy, 'busy', isTrue),
        ),
      );
    });

    test('steerQueuedPrompt posts prompt_ids to prompts::steer', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'steered': true,
          'prompt_ids': <String>['p1', 'p2'],
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final steered = await adapter.steerQueuedPrompt(
        sessionId: 's1',
        promptIds: const <String>['p1', 'p2'],
      );

      expect(steered, isTrue);
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1/prompts::steer');
      expect(request.bodyMap, <String, dynamic>{
        'prompt_ids': <String>['p1', 'p2'],
      });
    });
  });

  group('GatewayCommandAdapter session management', () {
    test('renameSession posts title to profile with header', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'session': <String, dynamic>{'id': 's1', 'title': 'Renamed'},
          'agent': <String, dynamic>{'agent_id': 'main'},
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final data = await adapter.renameSession(
        sessionId: 's1',
        title: 'Renamed',
        idempotencyKey: 'idem-ren',
      );

      expect(
        asStringKeyedMap(data['session'])?['title'],
        'Renamed',
      );
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1/profile');
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-ren'});
      expect(request.bodyMap, <String, dynamic>{'title': 'Renamed'});
    });

    test('archive and restore call action endpoints', () async {
      final transport = FakeTransport((request) {
        if (request.path.endsWith(':archive')) {
          return ok(<String, dynamic>{'session_id': 's1', 'action': 'archive'});
        }
        return ok(<String, dynamic>{
          'session_id': 's1',
          'action': 'restore',
          'session': <String, dynamic>{'id': 's1'},
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.archiveSession('s1');
      await adapter.restoreSession('s1');

      expect(transport.requests[0].path, '/api/v1/sessions/s1:archive');
      expect(transport.requests[1].path, '/api/v1/sessions/s1:restore');
    });

    test('deleteSession sends remove_worktree only when requested', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'session_id': 's1', 'action': 'delete'});
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.deleteSession('s1');
      await adapter.deleteSession('s1', removeWorktree: true);

      expect(transport.requests[0].path, '/api/v1/sessions/s1:delete');
      expect(transport.requests[0].body, isNull);
      expect(
        transport.requests[1].bodyMap,
        <String, dynamic>{'remove_worktree': true},
      );
    });

    test('setPin patches ui-preferences add/remove ops', () async {
      final transport = FakeTransport((request) {
        return ok(
            <String, dynamic>{'revision': 2, 'changed': <String, dynamic>{}});
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      await adapter.setPin(sessionId: 's1', pinned: true);
      await adapter.setPin(sessionId: 's1', pinned: false);

      expect(transport.requests[0].method, 'PATCH');
      expect(transport.requests[0].path, '/api/v1/ui-preferences');
      expect(
        transport.requests[0].bodyMap,
        <String, dynamic>{
          'ops': <Map<String, dynamic>>[
            <String, dynamic>{
              'op': 'add',
              'key': 'sidebar.pinned_sessions',
              'value': 's1',
            },
          ],
        },
      );
      expect(
        (transport.requests[1].bodyMap['ops'] as List).first,
        <String, dynamic>{
          'op': 'remove',
          'key': 'sidebar.pinned_sessions',
          'value': 's1',
        },
      );
    });

    test('createSession sends draft_ulid and contract fields', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'created',
          'draft_ulid': 'draft-1',
          'session_id': 'new-session',
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final sessionId = await adapter.createSession(
        workspaceId: 'wd_x_123456789012',
        draftUlid: 'draft-1',
        title: 'New chat',
        cwd: '/repo',
        additionalDirs: const <String>['/other'],
        agentId: 'main',
        idempotencyKey: 'idem-create',
      );

      expect(sessionId, 'new-session');
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions');
      expect(request.headers, <String, String>{
        'Idempotency-Key': 'idem-create',
      });
      expect(request.bodyMap, <String, dynamic>{
        'draft_ulid': 'draft-1',
        'workspace_id': 'wd_x_123456789012',
        'title': 'New chat',
        'workspace_root': '/repo',
      });
    });

    test('createSession reads nested session id and throws when missing',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'state': 'created',
          'draft_ulid': 'draft-1',
          'session': <String, dynamic>{'id': 'nested-session'},
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      expect(
        await adapter.createSession(
          workspaceId: 'wd_x_123456789012',
          draftUlid: 'draft-1',
        ),
        'nested-session',
      );

      transport.handler = (request) => accepted202(<String, dynamic>{
            'state': 'dispatching',
            'draft_ulid': 'draft-2',
            'job_id': 'create-job',
          });
      await expectLater(
        adapter.createSession(
          workspaceId: 'wd_x_123456789012',
          draftUlid: 'draft-2',
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.httpStatus, 'httpStatus', 202)
              .having((e) => e.details?['job_id'], 'job_id', 'create-job'),
        ),
      );
    });

    test('setAgentConfig sends snake_case agent_config and expected_field_rev',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'session': <String, dynamic>{'id': 's1'},
          'agent': <String, dynamic>{'agent_id': 'main'},
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final data = await adapter.setAgentConfig(
        sessionId: 's1',
        patch: const AgentConfigPatch(
          model: 'kimi-k2',
          thinking: 'high',
          permissionMode: 'auto',
          planMode: true,
          swarmMode: false,
          expectedFieldRev: <String, int>{'model': 7},
        ),
      );

      expect(asStringKeyedMap(data['agent'])?['agent_id'], 'main');
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1/profile');
      expect(request.bodyMap, <String, dynamic>{
        'agent_config': <String, dynamic>{
          'model': 'kimi-k2',
          'thinking': 'high',
          'permission_mode': 'auto',
          'plan_mode': true,
          'swarm_mode': false,
        },
        'expected_field_rev': <String, int>{'model': 7},
      });
      expect(request.bodyMap.containsKey('agent_id'), isFalse);
    });
  });
}
