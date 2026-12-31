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
  test('手动修改策略：写会话与项目，向上补未配置父级（遇已设置即停）并持久化', () async {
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

    // 1. 初始父级均未配置：改对话档 -> 写会话+项目，递归补电脑与全局，收敛终止。
    await c1.setScopedModelThinking(
      scope: ComposerConfigScope.session,
      modelId: 'kimi-code/first',
      thinking: 'high',
    );
    expect(c1.scopedModelMap[ComposerConfigScope.session], 'kimi-code/first');
    expect(c1.scopedModelMap[ComposerConfigScope.project], 'kimi-code/first');
    expect(c1.scopedModelMap[ComposerConfigScope.host], 'kimi-code/first');
    expect(c1.scopedModelMap[ComposerConfigScope.global], 'kimi-code/first');
    expect(c1.state.model, 'kimi-code/first');

    // 2. 电脑档已存在默认后，改对话档只更新对话+项目，不覆盖已设置的电脑与全局。
    await c1.setScopedModelThinking(
      scope: ComposerConfigScope.session,
      modelId: 'kimi-code/second',
      thinking: 'max',
    );
    expect(c1.scopedModelMap[ComposerConfigScope.session], 'kimi-code/second');
    expect(c1.scopedModelMap[ComposerConfigScope.project], 'kimi-code/second');
    expect(c1.scopedModelMap[ComposerConfigScope.host], 'kimi-code/first');
    expect(c1.scopedModelMap[ComposerConfigScope.global], 'kimi-code/first');
    expect(c1.state.model, 'kimi-code/second');

    // 3. 权限级联同样生效且应用到当前会话配置。
    await c1.setScopedPermissionMode(
      scope: ComposerConfigScope.session,
      mode: 'auto',
    );
    expect(c1.state.permissionMode, 'auto');
    expect(
      port.agentConfigPatches.where((p) => p.permissionMode == 'auto').length,
      1,
      reason: '每次手动修改只向 CLI 下发一次配置，不级联重复推送',
    );
    expect(c1.scopedPermissionMap[ComposerConfigScope.project], 'auto');
    expect(c1.scopedPermissionMap[ComposerConfigScope.host], 'auto');

    // 4. 跨实例持久化恢复验证。
    c1.dispose();
    final c2 = SessionWorkspaceController(deps: deps);
    addTearDown(c2.dispose);
    await c2.initialize();
    c2.ensureScopedComposerConfigLoaded();
    await _waitUntil(
      () =>
          c2.scopedModelMap[ComposerConfigScope.session] ==
              'kimi-code/second' &&
          c2.scopedPermissionMap[ComposerConfigScope.session] == 'auto',
    );
    expect(c2.scopedModelMap[ComposerConfigScope.project], 'kimi-code/second');
    expect(c2.scopedModelMap[ComposerConfigScope.host], 'kimi-code/first');
  });
}
