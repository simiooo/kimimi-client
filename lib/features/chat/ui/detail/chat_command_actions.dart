import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../sessions/domain/session_ids.dart';
import '../../domain/conversation_domain.dart';

/// 压缩命令的幂等键持有器。
///
/// `prompt_id` 与 `Idempotency-Key` 在用户首次确认压缩时生成一次，失败后的
/// 重试复用同一对键（严禁在重试回调里新建键）；成功后清空，下一次压缩重新生成。
class ChatCompactIdempotency {
  String? _promptId;
  String? _idempotencyKey;

  Future<CompactAck> compact({
    required SessionCommandPort commandPort,
    required String sessionId,
    required String? instruction,
  }) async {
    final promptId = _promptId ??= generateCommandIdempotencyKey();
    final idempotencyKey = _idempotencyKey ??= generateCommandIdempotencyKey();
    final ack = await commandPort.compact(
      sessionId: sessionId,
      instruction: instruction,
      promptId: promptId,
      idempotencyKey: idempotencyKey,
    );
    _promptId = null;
    _idempotencyKey = null;
    return ack;
  }
}

/// Swarm 模式切换：优先外部回调，否则回退命令端口并同步本地状态。
Future<void> applySwarmModeCommand({
  required bool enabled,
  required ValueChanged<bool>? onSwarmModeChanged,
  required SessionCommandPort? commandPort,
  required String sessionId,
  required ConversationState Function() readState,
  required ValueChanged<ConversationState> applyState,
}) async {
  final callback = onSwarmModeChanged;
  if (callback != null) {
    callback(enabled);
    return;
  }
  if (commandPort != null && sessionId != 'new') {
    await commandPort.setAgentConfig(
      sessionId: sessionId,
      patch: AgentConfigPatch(swarmMode: enabled),
    );
  }
  applyState(readState().copyWith(swarmMode: enabled));
}

/// Tower 模式切换：优先外部回调，否则回退命令端口并同步本地状态。
Future<void> applyTowerModeCommand({
  required bool enabled,
  required ValueChanged<bool>? onTowerModeChanged,
  required SessionCommandPort? commandPort,
  required String sessionId,
  required ConversationState Function() readState,
  required ValueChanged<ConversationState> applyState,
}) async {
  final callback = onTowerModeChanged;
  if (callback != null) {
    callback(enabled);
    return;
  }
  if (commandPort != null && sessionId != 'new') {
    await commandPort.setAgentConfig(
      sessionId: sessionId,
      patch: AgentConfigPatch(towerMode: enabled),
    );
  }
  applyState(readState().copyWith(towerMode: enabled));
}

/// 权限模式回退命令端口（无外部回调时使用）。
Future<void> applyPermissionModeCommand({
  required SessionCommandPort commandPort,
  required String sessionId,
  required String mode,
}) {
  return commandPort.setAgentConfig(
    sessionId: sessionId,
    patch: AgentConfigPatch(permissionMode: mode),
  );
}

/// 模型与思考档位回退命令端口（无外部回调时使用）。
Future<void> applyModelThinkingCommand({
  required SessionCommandPort commandPort,
  required String sessionId,
  required String modelId,
  required String thinking,
}) {
  return commandPort.setAgentConfig(
    sessionId: sessionId,
    patch: AgentConfigPatch(model: modelId, thinking: thinking),
  );
}

/// 停止会话：优先 [onStop] 回调，否则回退命令端口，均缺失时视为已取消。
Future<StopResult?> executeStopCommand({
  required Future<StopResult?> Function(
    StopScope scope,
    bool includeBackground,
  )?
  onStop,
  required SessionCommandPort? commandPort,
  required String sessionId,
  required StopScope scope,
  required bool includeBackground,
}) async {
  final callback = onStop;
  if (callback != null) {
    return callback(scope, includeBackground);
  }
  if (commandPort == null) {
    return const StopResult(cancelled: true);
  }
  return commandPort.stopSession(
    StopInput(
      sessionId: sessionId,
      scope: scope,
      includeBackground: includeBackground,
      includeGatewayOutbox: scope == StopScope.allPending,
    ),
  );
}

/// 撤回全部未投递 outbox 消息：优先外部回调，否则回退命令端口停止。
Future<void> executeWithdrawAllOutboxCommand({
  required VoidCallback? onWithdrawAllOutbox,
  required SessionCommandPort? commandPort,
  required String sessionId,
}) async {
  final callback = onWithdrawAllOutbox;
  if (callback != null) {
    callback();
    return;
  }
  if (commandPort == null) return;
  await commandPort.stopSession(
    StopInput(
      sessionId: sessionId,
      scope: StopScope.allPending,
      includeGatewayOutbox: true,
    ),
  );
}
