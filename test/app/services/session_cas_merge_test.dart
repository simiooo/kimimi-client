import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

GatewayApiException fieldConflict({
  required String field,
  required int currentRev,
  required Object? currentValue,
}) {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 42003,
      msg: 'field conflict',
      httpStatus: 409,
      details: <String, dynamic>{
        'reason': 'FIELD_CONFLICT',
        'field': field,
        'current_field_rev': currentRev,
        'current_value': currentValue,
      },
    ),
  );
}

class ScriptedConfigPort extends FakeCommandPort {
  final List<Object Function()> handlers = <Object Function()>[];
  final List<AgentConfigPatch> patches = <AgentConfigPatch>[];

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) async {
    patches.add(patch);
    if (handlers.isEmpty) return <String, dynamic>{'ok': true};
    final next = handlers.removeAt(0);
    final value = next();
    if (value is Exception) throw value;
    if (value is Map<String, dynamic>) return value;
    return <String, dynamic>{'ok': true};
  }
}

Future<SessionWorkspaceController> _controllerWith(
  ScriptedConfigPort port, {
  String initialPermission = 'manual',
}) async {
  final harness = await createTestHarness(onboardingCompleted: true);
  addTearDown(harness.dispose);
  final adapter = FakeHttpClientAdapter();
  adapter.fallback = (request) => FakeHttpClientAdapter.responseJson({
    'code': 0,
    'msg': 'ok',
    'data': <String, dynamic>{},
  });
  final c = SessionWorkspaceController(
    initialState: ConversationState(permissionMode: initialPermission),
    deps: SessionWorkspaceDeps(
      db: harness.db,
      hostId: 'h1',
      baseUrl: 'http://127.0.0.1:18800',
      mode: 'gateway',
      ownerUserKey: 'device',
      workspaceId: 'w1',
      commandPort: port,
      apiClient: HostApiClient(
        baseUrl: 'http://127.0.0.1:18800',
        httpClientAdapter: adapter,
      ),
      sessionId: 's1',
      initialAgentId: 'main',
      initialTitle: 'T',
      loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      enableRealtime: false,
      enableAttachments: false,
    ),
  );
  addTearDown(c.dispose);
  await c.initialize();
  return c;
}

void main() {
  test('CAS 冲突后按最新 current_field_rev 重基重试一次成功且不覆盖成错误状态', () async {
    final port = ScriptedConfigPort()
      ..handlers.addAll(<Object Function()>[
        () => fieldConflict(
          field: 'permission_mode',
          currentRev: 5,
          currentValue: 'manual',
        ),
        () => <String, dynamic>{'ok': true},
      ]);
    final c = await _controllerWith(port);

    await c.updatePermissionMode('auto');
    expect(port.patches.length, 2);
    expect(port.patches.first.expectedFieldRev, isNull);
    expect(port.patches.last.expectedFieldRev?['permission_mode'], 5);
    expect(c.state.permissionMode, 'auto');
  });

  test('冲突时服务端值已与目标一致视为幂等成功且不重试', () async {
    final port = ScriptedConfigPort()
      ..handlers.addAll(<Object Function()>[
        () => fieldConflict(
          field: 'permission_mode',
          currentRev: 4,
          currentValue: 'auto',
        ),
      ]);
    final c = await _controllerWith(port);

    await c.updatePermissionMode('auto');
    expect(port.patches.length, 1);
    expect(c.state.permissionMode, 'auto');
  });

  test('持续冲突时最多尝试 2 次即停止且不覆盖本地状态（无死循环）', () async {
    final port = ScriptedConfigPort()
      ..handlers.addAll(<Object Function()>[
        () => fieldConflict(
          field: 'model',
          currentRev: 3,
          currentValue: 'peer-model',
        ),
        () => fieldConflict(
          field: 'model',
          currentRev: 4,
          currentValue: 'peer-model-2',
        ),
      ]);
    final c = await _controllerWith(port);
    await expectLater(
      c.updateModelThinking(modelId: 'my-model', thinking: 'high'),
      throwsA(isA<GatewayApiException>()),
    );
    expect(port.patches.length, 2);
    expect(port.patches.last.expectedFieldRev?['model'], 4);
    expect(c.state.model, isNot('my-model'));
  });
}
