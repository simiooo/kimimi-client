import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/composer/domain/composer_config_scope.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../assembly/support/assembly_support.dart';

Future<void> _waitUntil(bool Function() cond) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!cond()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitUntil timed out');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test('四级继承：对话覆盖优先，电脑/项目修改不覆盖已有对话自定义，清除后回落上级', () async {
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) => FakeHttpClientAdapter.responseJson({
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{},
    });
    final port = FakeCommandPort();
    final deps = SessionWorkspaceDeps(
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
      initialTitle: '测试会话',
      loadTurns: (_, _) async => const <Map<String, dynamic>>[],
      enableRealtime: false,
      enableAttachments: false,
    );
    final c1 = SessionWorkspaceController(deps: deps);
    await c1.initialize();
    c1.ensureScopedComposerConfigLoaded();
    await _waitUntil(() => c1.scopedConfigLoaded);

    await c1.setScopedModelThinking(
      scope: ComposerConfigScope.host,
      modelId: 'kimi-code/host-model',
      thinking: 'high',
    );
    expect(c1.state.model, 'kimi-code/host-model');
    expect(c1.scopedDefaultModel, 'kimi-code/host-model');

    await c1.setScopedModelThinking(
      scope: ComposerConfigScope.session,
      modelId: 'kimi-code/sess-model',
      thinking: 'max',
    );
    expect(c1.state.model, 'kimi-code/sess-model');

    // 对话级已自定义时，修改项目级不应改写当前对话模型。
    await c1.setScopedModelThinking(
      scope: ComposerConfigScope.project,
      modelId: 'kimi-code/proj-model',
      thinking: 'low',
    );
    expect(c1.scopedDefaultModel, 'kimi-code/sess-model');
    expect(c1.state.model, 'kimi-code/sess-model');

    // 清除对话覆盖后回落到项目级配置并应用到会话。
    await c1.clearScopedModelOverride(ComposerConfigScope.session);
    expect(c1.scopedDefaultModel, 'kimi-code/proj-model');
    expect(c1.state.model, 'kimi-code/proj-model');

    // 权限全局级：无更细级覆盖时立即应用到当前会话。
    await c1.setScopedPermissionMode(
      scope: ComposerConfigScope.global,
      mode: 'auto',
    );
    expect(c1.state.permissionMode, 'auto');
    expect(c1.scopedDefaultPermission, 'auto');
    expect(
      port.agentConfigPatches.any((p) => p.permissionMode == 'auto'),
      isTrue,
    );

    // 跨实例持久化验证：销毁后在同一 DB 上重建控制器重新加载作用域配置。
    c1.dispose();
    final c2 = SessionWorkspaceController(deps: deps);
    addTearDown(c2.dispose);
    await c2.initialize();
    c2.ensureScopedComposerConfigLoaded();
    await _waitUntil(
      () =>
          c2.scopedDefaultModel == 'kimi-code/proj-model' &&
          c2.scopedDefaultPermission == 'auto',
    );
    expect(c2.scopedDefaultModel, 'kimi-code/proj-model');
    expect(c2.scopedDefaultPermission, 'auto');
  });
}
