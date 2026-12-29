import 'package:kimi_protocol/commands.dart';
import 'package:test/test.dart';

import 'fake_transport.dart';

void main() {
  group('DirectKapCommandAdapter.reconcilePrompt', () {
    test('finds prompt in active list and skips turns call', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'active': <String, dynamic>{
            'prompt_id': 'target-p',
            'status': 'running',
          },
          'queued': <Object>[],
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'target-p',
      );

      expect(result, isNotNull);
      expect(result?['prompt_id'], 'target-p');
      expect(result?['status'], 'running');
      expect(transport.requests, hasLength(1));
      expect(transport.requests.single.path, '/api/v1/sessions/s1/prompts');
    });

    test('finds prompt in queued list with id fallback', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'active': null,
          'queued': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'legacy-id', 'status': 'queued'},
            <String, dynamic>{'prompt_id': 'other', 'status': 'queued'},
          ],
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'legacy-id',
      );

      expect(result, isNotNull);
      expect(result?['id'], 'legacy-id');
      expect(result?['status'], 'queued');
      expect(transport.requests, hasLength(1));
    });

    test('finds prompt in recent turns via turn prompt_ids', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': <Object>[]});
        }
        return ok(<String, dynamic>{
          'turns': <Map<String, dynamic>>[
            makeTurn(
              turnId: 'turn-a',
              turnNumber: 11,
              ordinal: 3,
              promptIds: const <String>['target-p'],
            ),
          ],
          'has_more': false,
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'target-p',
      );

      expect(result, isNotNull);
      expect(result?['turn_id'], 'turn-a');
      expect(result?['turn_number'], 11);
      expect(result?['prompt_ids'], <String>['target-p']);
      expect(asStringKeyedMap(result?['turn'])?['turn_id'], 'turn-a');
      expect(transport.requests, hasLength(2));
      final turnsRequest = transport.requests[1];
      expect(turnsRequest.path, '/api/v1/sessions/s1/agents/main/turns');
      expect(turnsRequest.queryParameters, <String, String>{'page_size': '20'});
    });

    test('finds prompt in turns via user_message item prompt_ids', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': <Object>[]});
        }
        return ok(<String, dynamic>{
          'turns': <Map<String, dynamic>>[
            makeTurn(
              turnId: 'turn-b',
              turnNumber: 12,
              ordinal: 4,
              items: const <Map<String, dynamic>>[
                <String, dynamic>{
                  'type': 'user_message',
                  'text': 'hello',
                  'prompt_ids': <String>['item-prompt'],
                },
              ],
            ),
          ],
          'has_more': false,
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'item-prompt',
      );

      expect(result, isNotNull);
      expect(result?['turn_id'], 'turn-b');
    });

    test('returns null when prompt absent from queues and turns', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{
            'active': <String, dynamic>{'prompt_id': 'someone-else'},
            'queued': <Map<String, dynamic>>[
              <String, dynamic>{'prompt_id': 'another'},
            ],
          });
        }
        return ok(<String, dynamic>{
          'turns': <Map<String, dynamic>>[
            makeTurn(turnId: 'turn-x', promptIds: const <String>['nope']),
          ],
          'has_more': false,
        });
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'missing',
      );

      expect(result, isNull);
      expect(transport.requests, hasLength(2));
    });

    test('uses custom agentId in turns lookup query path', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': <Object>[]});
        }
        return ok(<String, dynamic>{'turns': <Object>[], 'has_more': false});
      });
      final adapter = DirectKapCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'missing',
        agentId: 'btw_1',
      );

      expect(result, isNull);
      expect(
        transport.requests[1].path,
        '/api/v1/sessions/s1/agents/btw_1/turns',
      );
    });
  });

  group('GatewayCommandAdapter.reconcilePrompt', () {
    test('reuses same reconciliation path logic for active result', () async {
      final transport = FakeTransport((request) {
        return ok(<String, dynamic>{
          'active': <String, dynamic>{'prompt_id': 'p-active'},
          'queued': <Object>[],
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'p-active',
      );

      expect(result?['prompt_id'], 'p-active');
      expect(
        transport.requests.single.path,
        '/api/v1/sessions/s1/prompts',
      );
    });

    test('returns turn summary when prompt found in turns', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': <Object>[]});
        }
        return ok(<String, dynamic>{
          'turns': <Map<String, dynamic>>[
            makeTurn(
              turnId: 'turn-g',
              turnNumber: 5,
              promptIds: const <String>['p-g'],
            ),
          ],
          'has_more': false,
        });
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'p-g',
      );

      expect(result?['turn_id'], 'turn-g');
      expect(
          transport.requests[1].path, '/api/v1/sessions/s1/agents/main/turns');
    });

    test('returns null when nothing matches', () async {
      final transport = FakeTransport((request) {
        if (request.method == 'GET' && request.path.endsWith('/prompts')) {
          return ok(<String, dynamic>{'active': null, 'queued': <Object>[]});
        }
        return ok(<String, dynamic>{'turns': <Object>[], 'has_more': false});
      });
      final adapter = GatewayCommandAdapter(transport.sender);

      final result = await adapter.reconcilePrompt(
        sessionId: 's1',
        promptId: 'nothing',
      );

      expect(result, isNull);
    });
  });
}
