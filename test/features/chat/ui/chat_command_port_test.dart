import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

class _FakeCommandPort implements SessionCommandPort {
  final List<StopInput> stopInputs = <StopInput>[];
  final List<AgentConfigPatch> patches = <AgentConfigPatch>[];
  final List<(String?, String?)> compactCalls = <(String?, String?)>[];

  @override
  Future<StopResult> stopSession(StopInput input) async {
    stopInputs.add(input);
    return const StopResult(cancelled: true);
  }

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) async {
    patches.add(patch);
    return const <String, dynamic>{};
  }

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) async {
    compactCalls.add((promptId, idempotencyKey));
    return CompactAck(acceptedAs: 'compact', promptId: promptId ?? 'p');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  testWidgets('未注入回调时权限/停止/压缩/模型选择回退 SessionCommandPort', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final port = _FakeCommandPort();
    final runningState = ConversationState(
      agentStatus: 'running',
      model: 'kimi-k2',
      thinking: 'low',
      contextTokens: 1000,
      maxContextTokens: 10000,
      turns: <ChatTurn>[
        makeTurn(
          status: 'running',
          outcome: null,
          items: <ChatItem>[reasoningItem(status: 'running')],
        ),
      ],
    );
    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          title: 'T',
          permissionMode: 'manual',
          state: runningState,
          modelOptions: const <ModelOption>[
            ModelOption(
              id: 'kimi-k2',
              label: 'Kimi K2',
              supportEfforts: <String>['off', 'low', 'high'],
              defaultEffort: 'low',
            ),
            ModelOption(
              id: 'faux/test-model',
              label: 'Test Model',
              supportEfforts: <String>['off', 'on'],
              defaultEffort: 'on',
            ),
          ],
          commandPort: port,
        ),
      ),
    );
    await pumpFrames(tester);

    // 权限模式回退 setAgentConfig。
    await tester.tap(find.byKey(const Key('chat-permission-button')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    await tester.tap(find.byKey(const ValueKey('permission-option-auto')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    expect(port.patches.last.permissionMode, 'auto');

    // 停止回退 stopSession。
    await tester.tap(find.byKey(const Key('chat-stop-button')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    await tester.tap(find.byKey(const Key('stop-option-active')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    expect(port.stopInputs.length, 1);
    expect(port.stopInputs.last.sessionId, 's1');
    expect(port.stopInputs.last.scope, StopScope.active);
    expect(port.stopInputs.last.includeGatewayOutbox, isFalse);

    // 压缩回退 compact 并生成固定 promptId/idempotencyKey。
    await tester.tap(find.byKey(const Key('context-usage-ring')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    await tester.tap(find.byKey(const Key('compact-button')));
    await pumpFrames(
      tester,
      frames: 12,
      step: const Duration(milliseconds: 20),
    );
    await tester.tap(find.byKey(const Key('compact-confirm-button')));
    await pumpFrames(
      tester,
      frames: 12,
      step: const Duration(milliseconds: 20),
    );
    expect(port.compactCalls.length, 1);
    expect(port.compactCalls.last.$1, isNotNull);
    expect(port.compactCalls.last.$2, isNotNull);
    expect(find.text('已开始压缩'), findsOneWidget);
    await tester.tap(find.byKey(const Key('context-usage-close')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );

    // 模型选择回退 setAgentConfig。
    await tester.tap(find.byKey(const Key('chat-model-pill')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    await tester.tap(
      find.byKey(const ValueKey('model-option-faux/test-model')),
    );
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('model-picker-confirm')));
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 20),
    );
    expect(port.patches.last.model, 'faux/test-model');
    expect(port.patches.last.thinking, 'on');
  });
}
