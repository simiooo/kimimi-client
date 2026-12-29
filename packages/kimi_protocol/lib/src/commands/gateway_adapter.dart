import 'command_helpers.dart';
import 'command_port.dart';
import 'errors.dart';
import 'models.dart';
import 'transport.dart';

/// Gateway 模式命令适配器（调用冻结契约 `contracts/openapi.yaml` 中的 Gateway 端点）。
///
/// [apiPrefix] 默认 `/api/v1`，测试可配置其它前缀。所有幂等 Header 仅由调用方传入，
/// 适配器绝不内部生成 ULID。
class GatewayCommandAdapter implements SessionCommandPort {
  GatewayCommandAdapter(this._transport, {this.apiPrefix = '/api/v1'});

  final TransportSender _transport;
  final String apiPrefix;

  Future<Map<String, dynamic>> _postProfile({
    required String sessionId,
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId/profile',
      body: body,
      headers: headers,
    );
    return dataMapOf(response);
  }

  @override
  Future<SendPromptResult> sendPrompt(SendPromptInput input) async {
    final body = <String, dynamic>{
      'prompt_id': input.promptId,
      'payload_source': input.payloadSource.wireValue,
      'agent_id': input.agentId,
      'content': input.content
          .map((block) => Map<String, dynamic>.from(block))
          .toList(growable: false),
      if (input.delivery != null) 'delivery': input.delivery!.wireValue,
      if (input.skills != null && input.skills!.isNotEmpty)
        'skills': input.skills!
            .map((skill) => Map<String, dynamic>.from(skill))
            .toList(growable: false),
      if (input.clientYjsUpdateBase64 != null &&
          input.clientYjsUpdateBase64!.isNotEmpty)
        'client_yjs_update': input.clientYjsUpdateBase64,
      if (input.metadata != null && input.metadata!.isNotEmpty)
        'metadata': Map<String, dynamic>.from(input.metadata!),
    };

    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/${input.sessionId}/prompts:commit',
      body: body,
    );
    final data = dataMapOf(response);
    final promptId = asNonEmptyString(data['prompt_id']) ?? input.promptId;
    final stateText = asNonEmptyString(data['state']);
    final deliveryState = asNonEmptyString(data['delivery_state']);
    final jobId = asNonEmptyString(data['job_id']);
    final acceptedAs = asNonEmptyString(data['accepted_as']);

    final isDispatching = response.statusCode == 202 ||
        stateText == 'dispatching' ||
        stateText == 'in_progress';
    if (isDispatching) {
      return SendPromptResult(
        promptId: promptId,
        state: PromptDeliveryState.dispatching,
        acceptedAs: acceptedAs,
        jobId: jobId,
        status: deliveryState ?? stateText ?? 'dispatching',
        submitted: data['submitted'] == true,
      );
    }

    final submitted = data['submitted'] is bool
        ? data['submitted'] as bool
        : stateText != 'failed';
    return SendPromptResult(
      promptId: promptId,
      state: submitted
          ? PromptDeliveryState.submitted
          : PromptDeliveryState.failed,
      acceptedAs: acceptedAs,
      jobId: jobId,
      status: deliveryState ?? stateText,
      submitted: submitted,
    );
  }

  @override
  Future<StopResult> stopSession(StopInput input) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/${input.sessionId}:stop',
      body: <String, dynamic>{
        'scope': input.scope.wireValue,
        'include_background': input.includeBackground,
        'include_gateway_outbox': input.includeGatewayOutbox,
      },
    );
    final data = dataMapOf(response);
    return StopResult(
      cancelled: data['cancelled'] == true,
      withdrawnCount: asIntValue(data['withdrawn_count']) ?? 0,
      gatewayOutboxPendingCount:
          asIntValue(data['gateway_outbox_pending_count']) ?? 0,
    );
  }

  @override
  Future<ForkResult> forkSession(ForkInput input) async {
    final body = <String, dynamic>{
      'mode': input.mode.wireValue,
      if (input.mode != ForkMode.clone && input.turnId != null)
        'turn_id': input.turnId,
      if (input.title != null && input.title!.isNotEmpty) 'title': input.title,
    };
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/${input.sessionId}:fork',
      body: body,
      headers: idempotencyHeaders(input.idempotencyKey),
    );
    final data = dataMapOf(response);
    final newSessionId = asNonEmptyString(data['new_session_id']) ??
        asNonEmptyString(asStringKeyedMap(data['session'])?['id']) ??
        '';
    final jobId = asNonEmptyString(data['job_id']);

    if (response.statusCode != 202 && newSessionId.isEmpty && jobId == null) {
      throw CommandException(
        code: kCommandInvalidResponseCode,
        httpStatus: response.statusCode,
        message: 'fork response missing new_session_id',
      );
    }

    return ForkResult(
      sessionId: newSessionId,
      parentSessionId: input.sessionId,
      draftSeedText: null,
      trimmed: data['trimmed'] == true,
      jobId: jobId,
    );
  }

  @override
  Future<List<String>> undo({
    required String sessionId,
    required String turnId,
    String agentId = 'main',
    String? idempotencyKey,
  }) async {
    if (turnId.isEmpty) {
      throw ArgumentError.value(turnId, 'turnId', 'must not be empty');
    }
    final body = <String, dynamic>{
      'turn_id': turnId,
      if (agentId.isNotEmpty && agentId != 'main') 'agent_id': agentId,
    };
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:undo',
      body: body,
      headers: idempotencyHeaders(idempotencyKey),
    );
    return extractRemovedTurnIds(unwrapEnvelope(response));
  }

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      if (promptId != null && promptId.isNotEmpty) 'prompt_id': promptId,
      if (instruction != null && instruction.isNotEmpty)
        'instruction': instruction,
    };
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:compact',
      body: body,
      headers: idempotencyHeaders(idempotencyKey),
    );
    final data = dataMapOf(response);
    return CompactAck(
      acceptedAs: asNonEmptyString(data['accepted_as']) ?? '',
      promptId: asNonEmptyString(data['prompt_id']) ?? (promptId ?? ''),
    );
  }

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) async {
    final body = <String, dynamic>{
      'mode': input.mode,
      if (input.mode == 'relative') 'prompt_id': input.promptId,
      if (input.mode == 'relative' &&
          input.beforePromptId != null &&
          input.beforePromptId!.isNotEmpty)
        'before_prompt_id': input.beforePromptId,
      if (input.mode == 'reorder')
        'ordered_prompt_ids': List<String>.from(
          input.orderedPromptIds ?? const <String>[],
        ),
      'base_queue_rev': input.baseQueueRev,
    };
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/${input.sessionId}/agents/${input.agentId}/queue:order',
      body: body,
      headers: idempotencyHeaders(input.idempotencyKey),
    );
    final data = dataMapOf(response);
    final moves = data['moves'];
    final movedCount =
        asIntValue(data['moved_count']) ?? (moves is List ? moves.length : 0);
    final skippedRaw = data['skipped_prompt_ids'];
    final skipped = skippedRaw is List
        ? skippedRaw.whereType<String>().toList(growable: false)
        : const <String>[];
    return QueueOrderResult(
      applied: data['applied'] == true,
      reason: asNonEmptyString(data['reason']),
      queue: extractQueueSnapshotItems(data['queue']),
      mergedWithConcurrent: data['merged_with_concurrent'] == true,
      movedCount: movedCount,
      skippedPromptIds: skipped,
    );
  }

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) async {
    try {
      final response = await _transport(
        'POST',
        '$apiPrefix/sessions/$sessionId/agents/$agentId/queue/$promptId:abort',
      );
      final data = dataMapOf(response);
      return data['aborted'] == true;
    } on CommandException catch (error) {
      if (error.isPromptGone) return false;
      rethrow;
    }
  }

  @override
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  }) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId/prompts::steer',
      body: <String, dynamic>{'prompt_ids': List<String>.from(promptIds)},
    );
    final data = dataMapOf(response);
    return data['steered'] == true;
  }

  @override
  Future<Map<String, dynamic>> renameSession({
    required String sessionId,
    required String title,
    String? idempotencyKey,
  }) {
    return _postProfile(
      sessionId: sessionId,
      body: <String, dynamic>{'title': title},
      headers: idempotencyHeaders(idempotencyKey),
    );
  }

  @override
  Future<void> archiveSession(String sessionId) async {
    final response =
        await _transport('POST', '$apiPrefix/sessions/$sessionId:archive');
    unwrapEnvelope(response);
  }

  @override
  Future<void> restoreSession(String sessionId) async {
    final response =
        await _transport('POST', '$apiPrefix/sessions/$sessionId:restore');
    unwrapEnvelope(response);
  }

  @override
  Future<void> deleteSession(String sessionId,
      {bool removeWorktree = false}) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:delete',
      body: removeWorktree
          ? const <String, dynamic>{'remove_worktree': true}
          : null,
    );
    unwrapEnvelope(response);
  }

  /// Gateway 模式置顶：走 Gateway 的 ACL 过滤代理 `PATCH /ui-preferences`。
  ///
  /// 注：冻结契约快照 `contracts/openapi.yaml` 未单列 `/ui-preferences` 路由，
  /// 但 PLAN §22.2/§22.4/§7.3 规定必须经 Gateway ACL 过滤路径，body 按上游
  /// `/ui-preferences` PATCH 契约组装 `sidebar.pinned_sessions` 的 `add`/`remove`。
  @override
  Future<void> setPin({required String sessionId, required bool pinned}) async {
    final response = await _transport(
      'PATCH',
      '$apiPrefix/ui-preferences',
      body: <String, dynamic>{
        'ops': <Map<String, dynamic>>[
          <String, dynamic>{
            'op': pinned ? 'add' : 'remove',
            'key': 'sidebar.pinned_sessions',
            'value': sessionId,
          },
        ],
      },
    );
    unwrapEnvelope(response);
  }

  @override
  Future<String> createSession({
    required String workspaceId,
    required String draftUlid,
    String? title,
    String? cwd,
    List<String>? additionalDirs,
    String? agentId,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      'draft_ulid': draftUlid,
      'workspace_id': workspaceId,
      if (title != null && title.isNotEmpty) 'title': title,
      if (cwd != null && cwd.isNotEmpty) 'workspace_root': cwd,
    };
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions',
      body: body,
      headers: idempotencyHeaders(idempotencyKey),
    );
    final data = dataMapOf(response);
    final sessionId = extractSessionId(data);
    if (sessionId == null || sessionId.isEmpty) {
      throw CommandException(
        code: kCommandInvalidResponseCode,
        httpStatus: response.statusCode,
        message: 'createSession response missing session_id',
        details: <String, dynamic>{
          if (data['job_id'] != null) 'job_id': data['job_id'],
          if (data['state'] != null) 'state': data['state'],
        },
      );
    }
    return sessionId;
  }

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) {
    // Gateway ProfileUpdateRequest 无 agent_id 字段；agentId 仅保留统一接口形状。
    return _postProfile(
      sessionId: sessionId,
      body: patch.toGatewayBody(),
    );
  }

  @override
  Future<Map<String, dynamic>?> reconcilePrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) {
    return reconcilePromptFromRest(
      transport: _transport,
      apiPrefix: apiPrefix,
      sessionId: sessionId,
      promptId: promptId,
      agentId: agentId,
    );
  }
}
