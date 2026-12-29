import 'dart:async';

import 'package:kimi_protocol/commands.dart';
import 'package:test/test.dart';

import 'fake_transport.dart';

Future<void> pumpUntil(bool Function() condition, {int maxTicks = 1000}) async {
  for (var i = 0; i < maxTicks; i++) {
    if (condition()) return;
    await Future<void>.delayed(Duration.zero);
  }
  if (condition()) return;
  throw StateError('condition not met after $maxTicks event-loop ticks');
}

String _promptIdFromPath(String path) {
  final last = path.split('/').last;
  return last.split(':').first;
}

TransportResponse _scenarioHandler(RecordedRequest request) {
  final path = request.path;
  if (request.method == 'GET' && path.endsWith('/prompts')) {
    return ok(<String, dynamic>{
      'active': null,
      'queued': <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'q1'},
        <String, dynamic>{'prompt_id': 'q2'},
      ],
    });
  }
  if (request.method == 'GET' && path.contains('/turns')) {
    if (path.contains('/sessions/new-session/')) {
      return ok(<String, dynamic>{
        'turns': <Map<String, dynamic>>[
          makeTurn(
            turnId: 'new-turn-1',
            turnNumber: 43,
            ordinal: 1,
            promptIds: const <String>['p-fork'],
            userText: 'new turn',
          ),
        ],
        'has_more': false,
      });
    }
    return ok(<String, dynamic>{
      'turns': <Map<String, dynamic>>[
        makeTurn(
          turnId: 't-src',
          turnNumber: 42,
          ordinal: 5,
          promptIds: const <String>['p-src'],
          userText: 'source text',
        ),
      ],
      'has_more': false,
    });
  }
  if (request.method == 'PUT' && path.contains('/prompts/')) {
    final pid = _promptIdFromPath(path);
    return ok(<String, dynamic>{
      'prompt_id': pid,
      'user_message_id': 'u-$pid',
      'status': 'queued',
      'content': request.bodyMap['content'],
      'created_at': '2026-01-01T00:00:00Z',
      'accepted_as': 'queue',
      'submitted': true,
    });
  }
  if (request.method == 'POST') {
    if (path.endsWith('/prompts::steer')) {
      return ok(<String, dynamic>{
        'steered': true,
        'prompt_ids': request.bodyMap['prompt_ids'] ?? const <String>[],
      });
    }
    if (path.contains('/prompts/') && path.endsWith(':abort')) {
      return ok(<String, dynamic>{'aborted': true});
    }
    if (path.endsWith(':cancel')) {
      return ok(<String, dynamic>{'cancelled': true});
    }
    if (path.endsWith(':move')) {
      return ok(<String, dynamic>{});
    }
    if (path.endsWith(':fork')) {
      return ok(<String, dynamic>{
        'id': 'new-session',
        'title': 'forked',
        'workspace_id': 'wd_x_123456789012',
        'cwd': '/repo',
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-01-01T00:00:00Z',
        'activity': 'idle',
      });
    }
    if (path.endsWith(':undo')) {
      return ok(<String, dynamic>{
        'removed_turn_ids': <String>['new-turn-1'],
      });
    }
    if (path.endsWith(':compact')) {
      return ok(<String, dynamic>{
        'accepted_as': 'compact',
        'prompt_id': request.bodyMap['prompt_id'] ?? 'p-compact',
      });
    }
    if (path.endsWith(':archive')) {
      return ok(<String, dynamic>{'archived': true});
    }
    if (path.endsWith(':restore')) {
      return ok(<String, dynamic>{'id': 's1', 'title': 'restored'});
    }
    if (path.endsWith(':delete')) {
      return ok(<String, dynamic>{'deleted': true});
    }
    if (path.endsWith('/profile')) {
      return ok(<String, dynamic>{
        'session': <String, dynamic>{'id': 's1'},
        'agent': <String, dynamic>{'agent_id': 'main'},
      });
    }
    if (path.endsWith('/sessions')) {
      return ok(<String, dynamic>{
        'id': 'created-session',
        'workspace_id': 'wd_x_123456789012',
        'cwd': '/repo',
        'title': 'created',
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-01-01T00:00:00Z',
        'activity': 'idle',
      });
    }
  }
  return ok(const <String, dynamic>{});
}

void main() {
  group('DirectKapCommandAdapter.sendPrompt', () {
    test('PUTs upstream-only body and maps submitted/queue ack', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-1',
          delivery: RunningSendMode.queue,
          content: <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'hello'},
          ],
          skills: <Map<String, dynamic>>[
            <String, dynamic>{'name': 'skill-a'},
          ],
          metadata: <String, dynamic>{'client': 'app'},
        ),
      );

      expect(result.promptId, 'p-1');
      expect(result.state, PromptDeliveryState.submitted);
      expect(result.acceptedAs, 'queue');
      expect(result.status, 'queued');
      expect(result.submitted, isTrue);

      final request = transport.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/sessions/s1/prompts/p-1');
      expect(request.bodyMap, <String, dynamic>{
        'content': <Object>[
          <String, dynamic>{'type': 'text', 'text': 'hello'},
        ],
        'delivery': 'queue',
        'skills': <Object>[
          <String, dynamic>{'name': 'skill-a'},
        ],
        'metadata': <String, dynamic>{'client': 'app'},
      });
      expect(request.bodyMap.containsKey('payload_source'), isFalse);
      expect(request.bodyMap.containsKey('client_yjs_update'), isFalse);
      expect(request.bodyMap.containsKey('agent_id'), isFalse);
    });

    test('sends agent_id for side chat and omits agent_id for main', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-2',
          agentId: 'btw_1',
          content: <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'side'},
          ],
        ),
      );

      final body = transport.requests.single.bodyMap;
      expect(body['agent_id'], 'btw_1');
      expect(body.containsKey('delivery'), isFalse);
    });

    test('maps submitted:false aborted:true to failed state', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'prompt_id': 'p-aborted',
          'user_message_id': 'p-aborted',
          'content': <Object>[],
          'created_at': '2026-01-01T00:00:00Z',
          'submitted': false,
          'aborted': true,
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(sessionId: 's1', promptId: 'p-aborted'),
      );

      expect(result.state, PromptDeliveryState.failed);
      expect(result.submitted, isFalse);
      expect(result.acceptedAs, isNull);
    });

    test('maps HTTP 202 to dispatching', () async {
      final transport = FakeTransport((request) {
        return accepted202(<String, dynamic>{
          'prompt_id': 'p-202',
          'job_id': 'job-202',
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.sendPrompt(
        const SendPromptInput(sessionId: 's1', promptId: 'p-202'),
      );

      expect(result.state, PromptDeliveryState.dispatching);
      expect(result.jobId, 'job-202');
      expect(result.submitted, isFalse);
    });

    test('does not automatically retry on failure', () async {
      final transport = FakeTransport((request) {
        return failure(50001, statusCode: 503, msg: 'overloaded');
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await expectLater(
        adapter.sendPrompt(
          const SendPromptInput(sessionId: 's1', promptId: 'p-retry'),
        ),
        throwsA(isA<CommandException>()),
      );
      expect(transport.requests, hasLength(1));
    });
  });

  group('DirectKapCommandAdapter.stopSession', () {
    test('active scope calls only :cancel with include_background', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'cancelled': true});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(
          sessionId: 's1',
          scope: StopScope.active,
          includeBackground: true,
          includeGatewayOutbox: true,
        ),
      );

      expect(result.cancelled, isTrue);
      expect(result.withdrawnCount, 0);
      expect(result.gatewayOutboxPendingCount, 0);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1:cancel');
      expect(request.bodyMap, <String, dynamic>{'include_background': true});
      expect(request.bodyMap.containsKey('include_gateway_outbox'), isFalse);
    });

    test('active scope defaults include_background to false', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'cancelled': false});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.active),
      );

      expect(result.cancelled, isFalse);
      expect(
        transport.requests.single.bodyMap,
        <String, dynamic>{'include_background': false},
      );
    });

    test('all_pending waits all aborts before :cancel and counts withdrawn',
        () async {
      final p2Entered = Completer<void>();
      final p2Release = Completer<void>();
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'p1'},
              <String, dynamic>{'prompt_id': 'p2'},
              <String, dynamic>{'prompt_id': 'p3'},
            ],
          });
        }
        if (request.path.endsWith('/prompts/p2:abort')) {
          if (!p2Entered.isCompleted) p2Entered.complete();
          return p2Release.future
              .then((_) => ok(<String, dynamic>{'aborted': true}));
        }
        if (request.path.contains(':abort')) {
          return ok(<String, dynamic>{'aborted': true});
        }
        if (request.path.endsWith(':cancel')) {
          return ok(<String, dynamic>{'cancelled': true});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final stopFuture = adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.allPending),
      );
      await p2Entered.future;
      await pumpUntil(
        () =>
            transport.requests.any((r) => r.path.endsWith(':abort')) &&
            transport.requests.where((r) => r.path.endsWith(':abort')).length >=
                3,
      );

      // p2 的 abort 尚未完成时，:cancel 绝不能被调用。
      expect(
        transport.requests.any((r) => r.path.endsWith(':cancel')),
        isFalse,
      );

      p2Release.complete();
      final result = await stopFuture;

      expect(result.cancelled, isTrue);
      expect(result.withdrawnCount, 3);
      expect(result.gatewayOutboxPendingCount, 0);
      final paths = transport.requests.map((r) => r.path).toList();
      expect(paths.first, '/api/v1/sessions/s1/prompts');
      expect(paths.last, '/api/v1/sessions/s1:cancel');
      final cancelIndex = paths.indexOf('/api/v1/sessions/s1:cancel');
      final abortIndexes = <int>[];
      for (var i = 0; i < paths.length; i++) {
        if (paths[i].endsWith(':abort')) abortIndexes.add(i);
      }
      expect(abortIndexes, hasLength(3));
      for (final index in abortIndexes) {
        expect(index, lessThan(cancelIndex));
      }
    });

    test('all_pending ignores 40402 abort and still cancels', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'p1'},
              <String, dynamic>{'prompt_id': 'p2-gone'},
            ],
          });
        }
        if (request.path.endsWith('/prompts/p2-gone:abort')) {
          return failure(40402, statusCode: 404);
        }
        if (request.path.endsWith(':abort')) {
          return ok(<String, dynamic>{'aborted': true});
        }
        if (request.path.endsWith(':cancel')) {
          return ok(<String, dynamic>{'cancelled': true});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.allPending),
      );

      expect(result.cancelled, isTrue);
      expect(result.withdrawnCount, 1);
      expect(
        transport.requests.last.path,
        '/api/v1/sessions/s1:cancel',
      );
    });

    test('all_pending aborts in batches of at most 6 concurrent', () async {
      final started = <String>[];
      final completers = <String, Completer<void>>{};
      final sixStarted = Completer<void>();
      final seventhStarted = Completer<void>();
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              for (var i = 1; i <= 7; i++)
                <String, dynamic>{'prompt_id': 'q$i'},
            ],
          });
        }
        if (request.path.contains('/prompts/') &&
            request.path.endsWith(':abort')) {
          final pid = _promptIdFromPath(request.path);
          started.add(pid);
          final gate = Completer<void>();
          completers[pid] = gate;
          if (started.length == 6 && !sixStarted.isCompleted) {
            sixStarted.complete();
          }
          if (started.length == 7 && !seventhStarted.isCompleted) {
            seventhStarted.complete();
          }
          return gate.future
              .then((_) => ok(<String, dynamic>{'aborted': true}));
        }
        if (request.path.endsWith(':cancel')) {
          return ok(<String, dynamic>{'cancelled': true});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final stopFuture = adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.allPending),
      );
      await sixStarted.future;
      await pumpUntil(() => started.length == 6);
      expect(started, hasLength(6));
      expect(
        transport.requests.any((r) => r.path.endsWith(':cancel')),
        isFalse,
      );

      for (final pid in started.toList()) {
        completers[pid]!.complete();
      }
      await seventhStarted.future;
      expect(started, hasLength(7));
      completers['q7']!.complete();

      final result = await stopFuture;
      expect(result.withdrawnCount, 7);
      expect(result.cancelled, isTrue);
    });

    test('extracts queued ids from id fallback field', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'id-fallback'},
            ],
          });
        }
        if (request.path.contains(':abort')) {
          return ok(<String, dynamic>{'aborted': true});
        }
        if (request.path.endsWith(':cancel')) {
          return ok(<String, dynamic>{'cancelled': true});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.allPending),
      );

      expect(result.withdrawnCount, 1);
      expect(
        transport.requests
            .any((r) => r.path.endsWith('/prompts/id-fallback:abort')),
        isTrue,
      );
    });
  });

  group('DirectKapCommandAdapter.forkSession', () {
    test('clone omits turn_index and sends source metadata', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'id': 'new-clone'});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.clone,
          title: 'Clone me',
          idempotencyKey: 'idem-clone',
        ),
      );

      expect(result.sessionId, 'new-clone');
      expect(result.parentSessionId, 's1');
      expect(result.trimmed, isFalse);
      expect(result.draftSeedText, isNull);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1:fork');
      expect(
          request.headers, <String, String>{'Idempotency-Key': 'idem-clone'});
      expect(request.bodyMap, <String, dynamic>{
        'title': 'Clone me',
        'metadata': <String, dynamic>{'source_session_id': 's1'},
      });
      expect(request.bodyMap.containsKey('turn_index'), isFalse);
      expect(request.bodyMap.containsKey('mode'), isFalse);
      expect(request.bodyMap.containsKey('turn_id'), isFalse);
    });

    test('fork_after translates turn_id to numeric turn_number as turn_index',
        () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.contains('/turns')) {
          return ok(<String, dynamic>{
            'turns': <Map<String, dynamic>>[
              makeTurn(turnId: 'turn-0', turnNumber: 10, ordinal: 0),
              makeTurn(
                turnId: 'turn-target',
                turnNumber: 42,
                ordinal: 1,
                userText: 'target text',
              ),
            ],
            'has_more': false,
          });
        }
        return ok(<String, dynamic>{'id': 'new-after'});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 'turn-target',
          title: 'After',
          idempotencyKey: '',
        ),
      );

      expect(result.sessionId, 'new-after');
      expect(result.trimmed, isFalse);
      expect(result.draftSeedText, isNull);
      expect(transport.requests, hasLength(2));
      final turnsRequest = transport.requests[0];
      expect(turnsRequest.method, 'GET');
      expect(turnsRequest.path, '/api/v1/sessions/s1/agents/main/turns');
      expect(
        turnsRequest.queryParameters,
        <String, String>{'page_size': '200'},
      );
      final forkRequest = transport.requests[1];
      expect(forkRequest.path, '/api/v1/sessions/s1:fork');
      expect(forkRequest.headers, isNull);
      expect(forkRequest.bodyMap['turn_index'], 42);
      expect(forkRequest.bodyMap['title'], 'After');
      expect(forkRequest.bodyMap.containsKey('mode'), isFalse);
      expect(forkRequest.bodyMap.containsKey('turn_id'), isFalse);
      expect(forkRequest.bodyMap['turn_index'], isNot(1));
    });

    test(
        'fork_after paginates with before_ordinal when target not on first page',
        () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.contains('/turns')) {
          final before = request.queryParameters?['before_ordinal'];
          if (before == null) {
            return ok(<String, dynamic>{
              'turns': <Map<String, dynamic>>[
                makeTurn(turnId: 'recent-turn', turnNumber: 20, ordinal: 12),
              ],
              'has_more': true,
            });
          }
          if (before == '12') {
            return ok(<String, dynamic>{
              'turns': <Map<String, dynamic>>[
                makeTurn(turnId: 'older-target', turnNumber: 7, ordinal: 5),
              ],
              'has_more': true,
            });
          }
          return ok(<String, dynamic>{'turns': <Object>[], 'has_more': false});
        }
        return ok(<String, dynamic>{'id': 'new-paginated'});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 'older-target',
        ),
      );

      expect(result.sessionId, 'new-paginated');
      expect(transport.requests, hasLength(3));
      expect(
        transport.requests[1].queryParameters,
        <String, String>{'page_size': '200', 'before_ordinal': '12'},
      );
      expect(transport.requests[2].bodyMap['turn_index'], 7);
    });

    test('fork_to_edit runs fork -> new turns -> undo and returns seed text',
        () async {
      final transport = FakeTransport((request) {
        final path = request.path;
        if (request.method == 'GET' && path.contains('/turns')) {
          if (path.contains('/sessions/new-edit/')) {
            return ok(<String, dynamic>{
              'turns': <Map<String, dynamic>>[
                makeTurn(
                  turnId: 'new-turn-last',
                  turnNumber: 8,
                  ordinal: 2,
                  userText: 'forked copy',
                ),
              ],
              'has_more': false,
            });
          }
          return ok(<String, dynamic>{
            'turns': <Map<String, dynamic>>[
              makeTurn(
                turnId: 'source-turn',
                turnNumber: 5,
                ordinal: 0,
                promptIds: const <String>['p-src'],
                items: const <Map<String, dynamic>>[
                  <String, dynamic>{
                    'type': 'assistant_message',
                    'text': 'ignored'
                  },
                  <String, dynamic>{'type': 'tool_call', 'name': 'Bash'},
                  <String, dynamic>{
                    'type': 'user_message',
                    'text': 'edit this question',
                    'prompt_ids': <String>['p-src'],
                  },
                ],
              ),
            ],
            'has_more': false,
          });
        }
        if (path.endsWith(':fork')) {
          return ok(<String, dynamic>{'id': 'new-edit'});
        }
        if (path.endsWith(':undo')) {
          return ok(<String, dynamic>{
            'removed_turn_ids': <String>['new-turn-last'],
          });
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 'source-turn',
          title: 'Edit fork',
        ),
      );

      expect(result.sessionId, 'new-edit');
      expect(result.parentSessionId, 's1');
      expect(result.draftSeedText, 'edit this question');
      expect(result.trimmed, isTrue);
      expect(transport.requests, hasLength(4));
      final paths =
          transport.requests.map((r) => '${r.method} ${r.path}').toList();
      expect(paths[0], 'GET /api/v1/sessions/s1/agents/main/turns');
      expect(paths[1], 'POST /api/v1/sessions/s1:fork');
      expect(paths[2], 'GET /api/v1/sessions/new-edit/agents/main/turns');
      expect(paths[3], 'POST /api/v1/sessions/new-edit:undo');
      expect(transport.requests[1].bodyMap['turn_index'], 5);
      expect(transport.requests[1].bodyMap.containsKey('mode'), isFalse);
      expect(transport.requests[1].bodyMap.containsKey('turn_id'), isFalse);
      expect(
        transport.requests[2].queryParameters,
        <String, String>{'page_size': '10'},
      );
      expect(
        transport.requests[3].bodyMap,
        <String, dynamic>{'turn_id': 'new-turn-last'},
      );
    });

    test('fork_to_edit degrades trimmed=false on 40911 without throwing',
        () async {
      final transport = FakeTransport((request) {
        final path = request.path;
        if (request.method == 'GET' && path.contains('/turns')) {
          if (path.contains('/sessions/new-degraded/')) {
            return ok(<String, dynamic>{
              'turns': <Map<String, dynamic>>[
                makeTurn(
                  turnId: 'new-turn-x',
                  turnNumber: 3,
                  ordinal: 1,
                ),
              ],
              'has_more': false,
            });
          }
          return ok(<String, dynamic>{
            'turns': <Map<String, dynamic>>[
              makeTurn(
                turnId: 'src-turn',
                turnNumber: 2,
                ordinal: 0,
                userText: 'keep this seed',
              ),
            ],
            'has_more': false,
          });
        }
        if (path.endsWith(':fork')) {
          return ok(<String, dynamic>{'id': 'new-degraded'});
        }
        if (path.endsWith(':undo')) {
          return failure(
            40911,
            statusCode: 409,
            details: const <String, dynamic>{'reason': 'compaction_boundary'},
          );
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 'src-turn',
        ),
      );

      expect(result.sessionId, 'new-degraded');
      expect(result.trimmed, isFalse);
      expect(result.draftSeedText, 'keep this seed');
      expect(
        transport.requests.where((r) => r.path.endsWith(':undo')),
        hasLength(1),
      );
    });

    test('fork_to_edit throws explicit error when turn_number is missing',
        () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.contains('/turns')) {
          return ok(<String, dynamic>{
            'turns': <Map<String, dynamic>>[
              makeTurn(turnId: 'legacy-turn', ordinal: 0, userText: 'old'),
            ],
            'has_more': false,
          });
        }
        return ok(<String, dynamic>{'id': 'should-not-be-called'});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await expectLater(
        adapter.forkSession(
          ForkInput(
            sessionId: 's1',
            mode: ForkMode.forkToEdit,
            turnId: 'legacy-turn',
          ),
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.code, 'code', 40001)
              .having(
                  (e) => e.details?['reason'], 'reason', 'turn_number_missing')
              .having(
                (e) => e.message,
                'message',
                contains('turn_number'),
              ),
        ),
      );
      expect(
          transport.requests.where((r) => r.path.endsWith(':fork')), isEmpty);
      expect(transport.requests, hasLength(1));
    });

    test('fork_after throws turn-not-found when turn_id absent', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'turns': <Map<String, dynamic>>[
            makeTurn(turnId: 'other', turnNumber: 1, ordinal: 0),
          ],
          'has_more': false,
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await expectLater(
        adapter.forkSession(
          ForkInput(
            sessionId: 's1',
            mode: ForkMode.forkAfter,
            turnId: 'missing-turn',
          ),
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.isTurnNotFound, '40421', isTrue),
        ),
      );
      expect(
          transport.requests.where((r) => r.path.endsWith(':fork')), isEmpty);
    });
  });

  group('DirectKapCommandAdapter.undo/compact', () {
    test('undo returns removed_turn_ids and sends only turn_id for main',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'removed_turn_ids': <String>['t1', 't2'],
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final removed = await adapter.undo(
        sessionId: 's1',
        turnId: 't1',
        idempotencyKey: 'idem-u',
      );

      expect(removed, <String>['t1', 't2']);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1:undo');
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-u'});
      expect(request.bodyMap, <String, dynamic>{'turn_id': 't1'});
    });

    test('undo includes agent_id only for non-main and omits empty header',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'removed_turn_ids': <String>['t1']
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.undo(
        sessionId: 's1',
        turnId: 't1',
        agentId: 'btw_2',
        idempotencyKey: '',
      );

      final request = transport.requests.single;
      expect(request.headers, isNull);
      expect(request.bodyMap, <String, dynamic>{
        'turn_id': 't1',
        'agent_id': 'btw_2',
      });
    });

    test('undo propagates 40911 and 40421 without swallowing', () async {
      final transport = FakeTransport((request) {
        return failure(
          40911,
          statusCode: 409,
          details: const <String, dynamic>{'reason': 'compaction_boundary'},
        );
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await expectLater(
        adapter.undo(sessionId: 's1', turnId: 't1'),
        throwsA(
          isA<CommandException>()
              .having((e) => e.isUndoBoundary, '40911', isTrue),
        ),
      );

      transport.handler = (request) => failure(40421, statusCode: 404);
      await expectLater(
        adapter.undo(sessionId: 's1', turnId: 'missing'),
        throwsA(
          isA<CommandException>()
              .having((e) => e.isTurnNotFound, '40421', isTrue),
        ),
      );
    });

    test('compact sends upstream instruction/prompt_id and maps ack', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'accepted_as': 'compact',
          'prompt_id': 'p-compact',
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final ack = await adapter.compact(
        sessionId: 's1',
        instruction: 'focus',
        promptId: 'p-compact',
        idempotencyKey: 'idem-c',
      );

      expect(ack.acceptedAs, 'compact');
      expect(ack.promptId, 'p-compact');
      final request = transport.requests.single;
      expect(request.path, '/api/v1/sessions/s1:compact');
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-c'});
      expect(request.bodyMap, <String, dynamic>{
        'prompt_id': 'p-compact',
        'instruction': 'focus',
      });
    });

    test('compact maps queue ack and omits empty optionals', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'accepted_as': 'queue',
          'prompt_id': 'server-prompt',
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final ack = await adapter.compact(sessionId: 's1');

      expect(ack.acceptedAs, 'queue');
      expect(ack.promptId, 'server-prompt');
      expect(transport.requests.single.bodyMap, isEmpty);
      expect(transport.requests.single.headers, isNull);
    });
  });

  group('DirectKapCommandAdapter.abort/steer queued prompts', () {
    test('abortQueuedPrompt uses prompts/{pid}:abort and returns true',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'aborted': true});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final aborted = await adapter.abortQueuedPrompt(
        sessionId: 's1',
        promptId: 'p1',
        agentId: 'ignored_agent',
      );

      expect(aborted, isTrue);
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1/prompts/p1:abort');
      expect(request.bodyMap, isEmpty);
    });

    test('abortQueuedPrompt 40402 returns false, other errors rethrow',
        () async {
      final transport = FakeTransport((request) {
        return failure(40402, statusCode: 404);
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      expect(
        await adapter.abortQueuedPrompt(sessionId: 's1', promptId: 'gone'),
        isFalse,
      );

      transport.handler = (request) => failure(50001, statusCode: 503);
      await expectLater(
        adapter.abortQueuedPrompt(sessionId: 's1', promptId: 'p1'),
        throwsA(isA<CommandException>()),
      );
    });

    test('steerQueuedPrompt posts prompt_ids to prompts::steer', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'steered': true,
          'prompt_ids': <String>['p1', 'p2'],
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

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

    test('steerQueuedPrompt returns false when upstream steered is false',
        () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'steered': false});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      expect(
        await adapter.steerQueuedPrompt(
          sessionId: 's1',
          promptIds: const <String>['p1'],
        ),
        isFalse,
      );
    });
  });

  group('DirectKapCommandAdapter.orderQueue', () {
    test('relative move sends before_prompt_id to anchors and refetches queue',
        () async {
      var getCount = 0;
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          getCount++;
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'a'},
              <String, dynamic>{'prompt_id': 'b'},
              <String, dynamic>{'prompt_id': 'c'},
            ],
          });
        }
        if (request.path.endsWith(':move')) {
          return ok(<String, dynamic>{});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'c',
          beforePromptId: 'a',
          baseQueueRev: 3,
        ),
      );

      expect(result.applied, isTrue);
      expect(result.movedCount, 1);
      expect(result.queue, hasLength(3));
      expect(getCount, 2);
      final moveRequests =
          transport.requests.where((r) => r.path.endsWith(':move')).toList();
      expect(moveRequests, hasLength(1));
      expect(
        moveRequests.single.path,
        '/api/v1/sessions/s1/agents/main/queue/c:move',
      );
      expect(
        moveRequests.single.bodyMap,
        <String, dynamic>{'before_prompt_id': 'a'},
      );
      expect(transport.requests.last.method, 'GET');
    });

    test('relative tail move sends empty body {} not empty string', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'a'},
              <String, dynamic>{'prompt_id': 'b'},
              <String, dynamic>{'prompt_id': 'c'},
            ],
          });
        }
        if (request.path.endsWith(':move')) {
          return ok(<String, dynamic>{});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'a',
          beforePromptId: null,
          baseQueueRev: 1,
        ),
      );

      expect(result.applied, isTrue);
      expect(result.movedCount, 1);
      final move =
          transport.requests.singleWhere((r) => r.path.endsWith(':move'));
      expect(move.path, '/api/v1/sessions/s1/agents/main/queue/a:move');
      expect(move.body, isA<Map<String, dynamic>>());
      expect(move.bodyMap, isEmpty);
      expect(move.bodyMap.containsKey('before_prompt_id'), isFalse);
      expect(move.bodyMap, isNot(<String, dynamic>{'before_prompt_id': ''}));
    });

    test('reorder filters to current, appends unlisted at tail, and simulates',
        () async {
      final current = <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'a'},
        <String, dynamic>{'prompt_id': 'b'},
        <String, dynamic>{'prompt_id': 'c'},
        <String, dynamic>{'prompt_id': 'd'},
      ];
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': current});
        }
        if (request.path.endsWith(':move')) {
          return ok(<String, dynamic>{});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);
      final currentIds = <String>['a', 'b', 'c', 'd'];
      final target = planQueueMoves(
        currentIds,
        <String>['c', 'a', 'b', 'd'],
      );

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'reorder',
          orderedPromptIds: const <String>['c', 'a', 'ghost'],
          baseQueueRev: 9,
        ),
      );

      expect(result.applied, isTrue);
      expect(result.movedCount, target.length);
      expect(result.mergedWithConcurrent, isTrue);
      expect(result.movedCount,
          4 - _testLcsLength(currentIds, <String>['c', 'a', 'b', 'd']));

      final moveRequests =
          transport.requests.where((r) => r.path.endsWith(':move')).toList();
      expect(moveRequests, hasLength(target.length));
      final sim = List<String>.from(currentIds);
      for (var i = 0; i < moveRequests.length; i++) {
        final request = moveRequests[i];
        expect(request.method, 'POST');
        final movePlan = target[i];
        expect(
          request.path,
          '/api/v1/sessions/s1/agents/main/queue/${movePlan.promptId}:move',
        );
        _applyMove(sim, movePlan.promptId, movePlan.beforePromptId);
        if (movePlan.beforePromptId == null) {
          expect(request.bodyMap, isEmpty);
        } else {
          expect(
            request.bodyMap,
            <String, dynamic>{'before_prompt_id': movePlan.beforePromptId},
          );
        }
      }
      expect(sim, <String>['c', 'a', 'b', 'd']);
      expect(
        transport.requests.where((r) => r.method == 'GET').length,
        2,
      );
    });

    test('stops remaining moves on 40402 and refetches latest queue', () async {
      var promptsCalls = 0;
      var moveCalls = 0;
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          promptsCalls++;
          if (promptsCalls == 1) {
            return ok(<String, dynamic>{
              'active': null,
              'queued': <Map<String, dynamic>>[
                <String, dynamic>{'prompt_id': 'a'},
                <String, dynamic>{'prompt_id': 'b'},
                <String, dynamic>{'prompt_id': 'c'},
                <String, dynamic>{'prompt_id': 'd'},
              ],
            });
          }
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'b'},
              <String, dynamic>{'prompt_id': 'c'},
              <String, dynamic>{'prompt_id': 'd'},
            ],
          });
        }
        if (request.path.endsWith(':move')) {
          moveCalls++;
          if (moveCalls == 2) {
            return failure(40402, statusCode: 404);
          }
          return ok(<String, dynamic>{});
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'reorder',
          orderedPromptIds: const <String>['d', 'c', 'b', 'a'],
          baseQueueRev: 4,
        ),
      );

      expect(result.applied, isFalse);
      expect(result.reason, 'prompt_started_or_gone');
      expect(result.movedCount, 1);
      expect(result.skippedPromptIds, isNotEmpty);
      expect(result.skippedPromptIds.length, greaterThanOrEqualTo(2));
      expect(result.queue, <Map<String, dynamic>>[
        <String, dynamic>{'prompt_id': 'b'},
        <String, dynamic>{'prompt_id': 'c'},
        <String, dynamic>{'prompt_id': 'd'},
      ]);
      expect(moveCalls, 2);
      expect(promptsCalls, 2);
      expect(transport.requests.last.method, 'GET');
      expect(
        transport.requests.where((r) => r.path.endsWith(':move')).length,
        2,
      );
    });

    test('relative returns applied false when prompt or anchor is gone',
        () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'a'},
            ],
          });
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final missingPrompt = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'gone',
          beforePromptId: 'a',
          baseQueueRev: 1,
        ),
      );
      expect(missingPrompt.applied, isFalse);
      expect(missingPrompt.reason, 'prompt_started_or_gone');
      expect(missingPrompt.skippedPromptIds, <String>['gone']);

      final missingAnchor = await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'a',
          beforePromptId: 'gone-anchor',
          baseQueueRev: 1,
        ),
      );
      expect(missingAnchor.applied, isFalse);
      expect(missingAnchor.reason, 'anchor_not_found');
      expect(
        transport.requests.where((r) => r.path.endsWith(':move')),
        isEmpty,
      );
    });
  });

  group('DirectKapCommandAdapter session management', () {
    test('renameSession posts profile title and returns response map',
        () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      final data = await adapter.renameSession(
        sessionId: 's1',
        title: 'New title',
        idempotencyKey: 'idem-r',
      );

      expect(asStringKeyedMap(data['session'])?['id'], 's1');
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1/profile');
      expect(request.bodyMap, <String, dynamic>{'title': 'New title'});
      expect(request.headers, <String, String>{'Idempotency-Key': 'idem-r'});
    });

    test('archive/restore/delete use native action suffixes', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.archiveSession('s1');
      await adapter.restoreSession('s1');
      await adapter.deleteSession('s1');
      await adapter.deleteSession('s1', removeWorktree: true);

      expect(transport.requests[0].path, '/api/v1/sessions/s1:archive');
      expect(transport.requests[1].path, '/api/v1/sessions/s1:restore');
      expect(transport.requests[2].path, '/api/v1/sessions/s1:delete');
      expect(transport.requests[2].bodyMap, isEmpty);
      expect(transport.requests[3].path, '/api/v1/sessions/s1:delete');
      expect(
        transport.requests[3].bodyMap,
        <String, dynamic>{'remove_worktree': true},
      );
      expect(
        transport.requests.any((r) => r.bodyMap.containsKey('delete_branch')),
        isFalse,
      );
    });

    test('setPin calls local writer and never touches ui-preferences HTTP',
        () async {
      final calls = <String>[];
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(
        transport.sender,
        localPinWriter: (sessionId, pinned) async {
          calls.add('$sessionId:$pinned');
        },
      );

      await adapter.setPin(sessionId: 's1', pinned: true);
      await adapter.setPin(sessionId: 's2', pinned: false);

      expect(calls, <String>['s1:true', 's2:false']);
      expect(transport.requests, isEmpty);
    });

    test('setPin default local writer is a no-op', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.setPin(sessionId: 's1', pinned: true);

      expect(transport.requests, isEmpty);
    });

    test('createSession posts smell-free upstream body without draft_ulid',
        () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      final id = await adapter.createSession(
        workspaceId: 'wd_x_123456789012',
        draftUlid: 'draft-ignored-by-direct',
        title: 'New session',
        cwd: '/repo',
        additionalDirs: const <String>['/other'],
        agentId: 'main',
        idempotencyKey: 'idem-create',
      );

      expect(id, 'created-session');
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions');
      expect(request.headers, <String, String>{
        'Idempotency-Key': 'idem-create',
      });
      expect(request.bodyMap, <String, dynamic>{
        'workspace_id': 'wd_x_123456789012',
        'cwd': '/repo',
        'title': 'New session',
      });
      expect(request.bodyMap.containsKey('draft_ulid'), isFalse);
      expect(request.bodyMap.containsKey('additional_dirs'), isFalse);
      expect(request.bodyMap.containsKey('agent_id'), isFalse);
    });

    test('createSession throws when response has no session id', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{'workspace_id': 'wd_x_123456789012'});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await expectLater(
        adapter.createSession(
          workspaceId: 'wd_x_123456789012',
          draftUlid: 'draft-1',
        ),
        throwsA(
          isA<CommandException>()
              .having((e) => e.code, 'code', kCommandInvalidResponseCode),
        ),
      );
    });

    test('setAgentConfig posts only upstream profile agent_config fields',
        () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      final data = await adapter.setAgentConfig(
        sessionId: 's1',
        patch: const AgentConfigPatch(
          model: 'kimi-k2',
          thinking: 'high',
          permissionMode: 'manual',
          planMode: false,
          swarmMode: true,
          expectedFieldRev: <String, int>{'model': 9},
        ),
        agentId: 'btw_1',
      );

      expect(asStringKeyedMap(data['session'])?['id'], 's1');
      final request = transport.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/sessions/s1/profile');
      expect(request.bodyMap, <String, dynamic>{
        'agent_config': <String, dynamic>{
          'model': 'kimi-k2',
          'thinking': 'high',
          'permission_mode': 'manual',
          'plan_mode': false,
          'swarm_mode': true,
        },
      });
      expect(request.bodyMap.containsKey('expected_field_rev'), isFalse);
      expect(request.bodyMap.containsKey('agent_id'), isFalse);
    });

    test('uses configurable apiPrefix for direct calls', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(
        transport.sender,
        apiPrefix: '/alt/v1',
      );

      await adapter.abortQueuedPrompt(sessionId: 's1', promptId: 'p1');

      expect(
        transport.requests.single.path,
        '/alt/v1/sessions/s1/prompts/p1:abort',
      );
    });
  });

  group('DirectKapCommandAdapter private-key penetration', () {
    const forbiddenKeys = <String>{
      'mode',
      'payload_source',
      'base_queue_rev',
      'client_yjs_update',
      'include_gateway_outbox',
      'draft_ulid',
      'expected_field_rev',
    };

    test('no Gateway-private keys appear in any Direct request body', () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-fixed',
          payloadSource: PayloadSource.fixedPayload,
          delivery: RunningSendMode.steer,
          content: <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'text',
              'text': 'hello',
              'nested': <String, dynamic>{'inner_key': 'v'},
            },
          ],
          skills: <Map<String, dynamic>>[
            <String, dynamic>{'name': 'skill', 'args': 'x'},
          ],
          clientYjsUpdateBase64: 'BASE64',
          metadata: <String, dynamic>{'k': 'v'},
        ),
      );
      await adapter.sendPrompt(
        const SendPromptInput(
          sessionId: 's1',
          promptId: 'p-room',
          agentId: 'btw_1',
        ),
      );
      await adapter.stopSession(
        const StopInput(sessionId: 's1', scope: StopScope.allPending),
      );
      await adapter.stopSession(
        const StopInput(
          sessionId: 's1',
          scope: StopScope.active,
          includeBackground: true,
          includeGatewayOutbox: true,
        ),
      );
      await adapter.forkSession(
        ForkInput(sessionId: 's1', mode: ForkMode.clone, title: 'clone'),
      );
      await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 't-src',
        ),
      );
      await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 't-src',
        ),
      );
      await adapter.undo(
        sessionId: 's1',
        turnId: 't-src',
        agentId: 'btw_1',
        idempotencyKey: 'idem',
      );
      await adapter.compact(
        sessionId: 's1',
        instruction: 'keep',
        promptId: 'p-compact',
        idempotencyKey: 'idem',
      );
      await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'q1',
          beforePromptId: 'q2',
          baseQueueRev: 2,
        ),
      );
      await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'relative',
          promptId: 'q1',
          beforePromptId: null,
          baseQueueRev: 2,
        ),
      );
      await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'reorder',
          orderedPromptIds: const <String>['q2', 'q1'],
          baseQueueRev: 2,
          idempotencyKey: 'idem-order',
        ),
      );
      await adapter.abortQueuedPrompt(sessionId: 's1', promptId: 'q1');
      await adapter.steerQueuedPrompt(
        sessionId: 's1',
        promptIds: const <String>['q1', 'q2'],
      );
      await adapter.renameSession(
        sessionId: 's1',
        title: 'renamed',
        idempotencyKey: 'idem-r',
      );
      await adapter.archiveSession('s1');
      await adapter.restoreSession('s1');
      await adapter.deleteSession('s1');
      await adapter.deleteSession('s1', removeWorktree: true);
      await adapter.setPin(sessionId: 's1', pinned: true);
      await adapter.createSession(
        workspaceId: 'wd_x_123456789012',
        draftUlid: 'draft-1',
        title: 'new',
        cwd: '/repo',
        additionalDirs: const <String>['/more'],
        agentId: 'btw_1',
        idempotencyKey: 'idem-c',
      );
      await adapter.setAgentConfig(
        sessionId: 's1',
        patch: const AgentConfigPatch(
          model: 'm',
          thinking: 'low',
          permissionMode: 'yolo',
          planMode: true,
          swarmMode: true,
          expectedFieldRev: <String, int>{'model': 3},
        ),
      );
      await adapter.reconcilePrompt(sessionId: 's1', promptId: 'q1');

      expect(transport.requests, isNotEmpty);
      for (final request in transport.requests) {
        final keys = collectAllJsonKeys(request.body);
        for (final forbidden in forbiddenKeys) {
          expect(
            keys,
            isNot(contains(forbidden)),
            reason: '${request.method} ${request.path} leaked Gateway key '
                '"$forbidden" in body ${request.body}',
          );
        }
        expect(request.path, isNot(contains(':stop')));
        expect(request.path, isNot(contains('queue:order')));
        expect(request.path, isNot(contains('prompts:commit')));
        expect(request.path, isNot(contains('ui-preferences')));
        expect(request.path, isNot(contains('prompts::commit')));
        expect(request.path, isNot(contains('queue:order')));
      }
    });

    test('fork bodies never contain mode or turn_id (all three modes)',
        () async {
      final transport = FakeTransport(_scenarioHandler);
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.forkSession(
        ForkInput(sessionId: 's1', mode: ForkMode.clone),
      );
      await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkAfter,
          turnId: 't-src',
        ),
      );
      await adapter.forkSession(
        ForkInput(
          sessionId: 's1',
          mode: ForkMode.forkToEdit,
          turnId: 't-src',
        ),
      );

      final forkRequests =
          transport.requests.where((r) => r.path.endsWith(':fork')).toList();
      expect(forkRequests, hasLength(3));
      expect(forkRequests[0].bodyMap.containsKey('turn_index'), isFalse);
      expect(forkRequests[1].bodyMap['turn_index'], 42);
      expect(forkRequests[2].bodyMap['turn_index'], 42);
      for (final request in forkRequests) {
        expect(request.bodyMap.containsKey('mode'), isFalse);
        expect(request.bodyMap.containsKey('turn_id'), isFalse);
      }
    });

    test('move tail body is {} and never empty-string before_prompt_id',
        () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': null,
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'a'},
              <String, dynamic>{'prompt_id': 'b'},
              <String, dynamic>{'prompt_id': 'c'},
            ],
          });
        }
        return ok(const <String, dynamic>{});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      await adapter.orderQueue(
        QueueOrderInput(
          sessionId: 's1',
          mode: 'reorder',
          orderedPromptIds: const <String>['b', 'c', 'a'],
          baseQueueRev: 1,
        ),
      );

      final moves =
          transport.requests.where((r) => r.path.endsWith(':move')).toList();
      expect(moves, isNotEmpty);
      for (final move in moves) {
        final body = move.bodyMap;
        if (body.containsKey('before_prompt_id')) {
          expect(body['before_prompt_id'], isA<String>());
          expect(body['before_prompt_id'], isNotEmpty);
          expect(body['before_prompt_id'], isNot(''));
        } else {
          expect(body, isEmpty);
        }
        expect(collectAllJsonKeys(move.body), isNot(contains('mode')));
      }
      final tailMoves = moves.where((m) => m.bodyMap.isEmpty).toList();
      expect(tailMoves, isNotEmpty);
      for (final tailMove in tailMoves) {
        expect(tailMove.bodyMap.containsKey('before_prompt_id'), isFalse);
        expect(
          tailMove.bodyMap,
          isNot(<String, dynamic>{'before_prompt_id': ''}),
        );
      }
    });
  });
}

int _testLcsLength(List<String> a, List<String> b) {
  final dp = List<List<int>>.generate(
    a.length + 1,
    (_) => List<int>.filled(b.length + 1, 0),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      if (a[i - 1] == b[j - 1]) {
        dp[i][j] = dp[i - 1][j - 1] + 1;
      } else {
        dp[i][j] = dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1];
      }
    }
  }
  return dp[a.length][b.length];
}

void _applyMove(List<String> sim, String promptId, String? beforePromptId) {
  sim.remove(promptId);
  if (beforePromptId == null) {
    sim.add(promptId);
  } else {
    final index = sim.indexOf(beforePromptId);
    sim.insert(index < 0 ? sim.length : index, promptId);
  }
}
