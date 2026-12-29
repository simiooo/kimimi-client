import 'dart:io';

import 'package:test/test.dart';

File _locateContract() {
  const candidates = <String>[
    '../../contracts/openapi.yaml',
    'contracts/openapi.yaml',
    '../contracts/openapi.yaml',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file;
  }
  fail(
    'contracts/openapi.yaml not found; tried: ${candidates.join(', ')} '
    '(cwd=${Directory.current.path})',
  );
}

void main() {
  late String contract;

  setUpAll(() {
    contract = _locateContract().readAsStringSync();
  });

  group('Gateway contract path consistency', () {
    test('prompts:commit path exists in openapi snapshot', () {
      expect(contract, contains("'/api/v1/sessions/{sid}/prompts:commit':"));
      expect(contract, contains('operationId: commitPrompt'));
    });

    test(':stop path exists in openapi snapshot', () {
      expect(contract, contains("'/api/v1/sessions/{sid}:stop':"));
      expect(contract, contains('operationId: stopSession'));
    });

    test(':fork path exists in openapi snapshot', () {
      expect(contract, contains("'/api/v1/sessions/{sid}:fork':"));
      expect(contract, contains('operationId: forkSession'));
    });

    test('queue:order path exists in openapi snapshot', () {
      expect(
        contract,
        contains("'/api/v1/sessions/{sid}/agents/{aid}/queue:order':"),
      );
      expect(contract, contains('operationId: queueOrder'));
    });

    test('action and profile paths used by adapter exist in snapshot', () {
      expect(contract, contains("'/api/v1/sessions/{sid}:compact':"));
      expect(contract, contains("'/api/v1/sessions/{sid}:undo':"));
      expect(contract, contains("'/api/v1/sessions/{sid}:archive':"));
      expect(contract, contains("'/api/v1/sessions/{sid}:restore':"));
      expect(contract, contains("'/api/v1/sessions/{sid}:delete':"));
      expect(contract, contains("'/api/v1/sessions/{session_id}/profile':"));
      expect(
        contract,
        contains(
            "'/api/v1/sessions/{sid}/agents/{aid}/queue/{prompt_id}:abort':"),
      );
      expect(contract, contains("'/api/v1/sessions':"));
    });
  });

  group('Gateway contract schema field consistency', () {
    test('PromptCommitRequest fields exist in openapi snapshot', () {
      expect(contract, contains('PromptCommitRequest:'));
      for (final field in <String>[
        'prompt_id:',
        'payload_source:',
        'client_yjs_update:',
        'agent_id:',
        'consume_room',
        'fixed_payload',
        'content:',
        'delivery:',
        'skills:',
      ]) {
        expect(contract, contains(field), reason: 'missing field $field');
      }
    });

    test('PromptCommit success and accepted data shapes exist', () {
      expect(contract, contains('PromptCommitSuccessData:'));
      expect(contract, contains('PromptCommitAcceptedData:'));
      expect(contract, contains('accepted_as:'));
      expect(contract, contains('delivery_state:'));
      expect(contract, contains('updated_doc_state:'));
      expect(contract, contains('job_id:'));
    });

    test('StopSessionRequest fields exist in openapi snapshot', () {
      expect(contract, contains('StopSessionRequest:'));
      for (final field in <String>[
        'scope:',
        'include_background:',
        'include_gateway_outbox:',
        'withdrawn_count:',
        'gateway_outbox_pending_count:',
      ]) {
        expect(contract, contains(field), reason: 'missing field $field');
      }
    });

    test('ForkSessionRequest fields and modes exist in openapi snapshot', () {
      expect(contract, contains('ForkSessionRequest:'));
      expect(contract, contains('mode:'));
      expect(contract, contains('turn_id:'));
      expect(contract, contains('new_session_id:'));
      expect(contract, contains('fork_after'));
      expect(contract, contains('fork_to_edit'));
      expect(contract, contains('clone'));
      expect(contract, contains('trimmed:'));
    });

    test('Compact/Undo/QueueOrder/Profile/Create request fields exist', () {
      expect(contract, contains('CompactRequest:'));
      expect(contract, contains('accepted_as:'));
      expect(contract, contains('UndoRequest:'));
      expect(contract, contains('removed_turn_ids:'));
      expect(contract, contains('QueueOrderRequest:'));
      expect(contract, contains('base_queue_rev:'));
      expect(contract, contains('ordered_prompt_ids:'));
      expect(contract, contains('before_prompt_id:'));
      expect(contract, contains('QueueMoveRequest:'));
      expect(contract, contains('ProfileUpdateRequest:'));
      expect(contract, contains('expected_field_rev:'));
      expect(contract, contains('agent_config:'));
      expect(contract, contains('permission_mode:'));
      expect(contract, contains('plan_mode:'));
      expect(contract, contains('swarm_mode:'));
      expect(contract, contains('CreateSessionRequest:'));
      expect(contract, contains('draft_ulid:'));
      expect(contract, contains('workspace_id:'));
      expect(contract, contains('workspace_root:'));
    });
  });
}
