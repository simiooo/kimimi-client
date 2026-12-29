import 'dart:async';

class FakeTaskSender {
  final List<({String type, Map<String, dynamic> payload})> calls =
      <({String type, Map<String, dynamic> payload})>[];
  Future<Map<String, dynamic>> Function(
    String type,
    Map<String, dynamic> payload,
  )?
  handler;

  Future<Map<String, dynamic>> call(String type, Map<String, dynamic> payload) {
    calls.add((type: type, payload: Map<String, dynamic>.of(payload)));
    final h = handler;
    if (h != null) return h(type, payload);
    return Future<Map<String, dynamic>>.value(<String, dynamic>{});
  }

  int countOf(String type) => calls.where((call) => call.type == type).length;

  List<Map<String, dynamic>> payloadsOf(String type) => <Map<String, dynamic>>[
    for (final call in calls)
      if (call.type == type) call.payload,
  ];
}

Map<String, dynamic> taskFrame(
  String taskId, {
  String status = 'running',
  String? outcome,
  String? phase,
  String? description,
  String? childAgentId,
  int? swarmIndex,
  String kind = 'subagent',
  String? resultSummary,
  String? stateReason,
  String? command,
  String? model,
}) {
  return <String, dynamic>{
    'type': 'task',
    'session_id': 's1',
    'agent_id': 'main',
    'task_id': taskId,
    'kind': kind,
    'status': status,
    'outcome': outcome,
    'phase': phase,
    'description': description,
    'child_agent_id': childAgentId,
    'swarm_index': swarmIndex,
    'result_summary': resultSummary,
    'state_reason': stateReason,
    'command': command,
    'model': model,
  };
}
