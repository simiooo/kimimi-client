import 'command_helpers.dart';
import 'command_port.dart';
import 'errors.dart';
import 'models.dart';
import 'queue_order_planner.dart';
import 'transport.dart';

/// 本地置顶写入回调（Direct 模式不调上游 `/ui-preferences`，由上层接入本地 drift）。
typedef LocalPinWriter = Future<void> Function(String sessionId, bool pinned);

Future<void> _noopLocalPinWriter(String sessionId, bool pinned) async {}

/// Direct 裸连模式命令适配器（直连上游 `kap-server` 原生 REST）。
///
/// 硬性约束（§22.15(B)）：发往上游的 HTTP path 与 JSON body 绝不包含 Gateway
/// 专有键（`mode`、`payload_source`、`base_queue_rev`、`client_yjs_update`、
/// `include_gateway_outbox`、`draft_ulid`、`expected_field_rev` 等）。上游 Zod
/// 非 strict 会静默剥离未知键，导致「指定轮分叉变成全量克隆」等错执行。
/// 因此每个方法都构造全新的上游合法 body，绝不复用 Gateway body。
class DirectKapCommandAdapter implements SessionCommandPort {
  DirectKapCommandAdapter(
    this._transport, {
    this.apiPrefix = '/api/v1',
    LocalPinWriter? localPinWriter,
  }) : _localPinWriter = localPinWriter ?? _noopLocalPinWriter;

  final TransportSender _transport;
  final String apiPrefix;
  final LocalPinWriter _localPinWriter;

  @override
  Future<SendPromptResult> sendPrompt(SendPromptInput input) async {
    // 不自动重试：网络异常/超时由调用方先 reconcilePrompt 核对后再决定。
    final response = await _transport(
      'PUT',
      '$apiPrefix/sessions/${input.sessionId}/prompts/${input.promptId}',
      body: input.toFixedBodyJson(),
    );
    final data = dataMapOf(response);
    final promptId = asNonEmptyString(data['prompt_id']) ?? input.promptId;
    final submitted = data['submitted'] == true;
    final aborted = data['aborted'] == true;
    final acceptedAs = asNonEmptyString(data['accepted_as']);
    final status = asNonEmptyString(data['status']);
    final jobId = asNonEmptyString(data['job_id']);

    if (response.statusCode == 202) {
      return SendPromptResult(
        promptId: promptId,
        state: PromptDeliveryState.dispatching,
        acceptedAs: acceptedAs,
        jobId: jobId,
        status: status ?? 'dispatching',
        submitted: false,
      );
    }
    return SendPromptResult(
      promptId: promptId,
      state: submitted && !aborted
          ? PromptDeliveryState.submitted
          : PromptDeliveryState.failed,
      acceptedAs: acceptedAs,
      jobId: jobId,
      status: status,
      submitted: submitted,
    );
  }

  @override
  Future<StopResult> stopSession(StopInput input) async {
    switch (input.scope) {
      case StopScope.active:
        // StopInput 固定针对 main agent，因此不传 agent_id（上游默认 main）。
        final response = await _transport(
          'POST',
          '$apiPrefix/sessions/${input.sessionId}:cancel',
          body: <String, dynamic>{
            'include_background': input.includeBackground,
          },
        );
        final data = dataMapOf(response);
        return StopResult(
          cancelled: data['cancelled'] == true,
          withdrawnCount: 0,
          gatewayOutboxPendingCount: 0,
        );
      case StopScope.allPending:
        // 本地串行编排：GET prompts → 逐批撤队列（≤6 并发）→ 全部完成后 :cancel。
        // includeGatewayOutbox 忽略（裸上游无 Gateway outbox）。
        final promptsResponse = await _transport(
          'GET',
          '$apiPrefix/sessions/${input.sessionId}/prompts',
        );
        final queuedIds = extractQueuedPromptIds(
          unwrapEnvelope(promptsResponse),
        );
        final results = await mapBounded<String, bool>(
          queuedIds,
          6,
          (promptId) async {
            try {
              final abortResponse = await _transport(
                'POST',
                '$apiPrefix/sessions/${input.sessionId}/prompts/$promptId:abort',
                body: const <String, dynamic>{},
              );
              unwrapEnvelope(abortResponse);
              return true;
            } on CommandException catch (error) {
              if (error.isPromptGone) return false;
              rethrow;
            }
          },
        );
        final withdrawnCount = results.where((withdrawn) => withdrawn).length;
        final cancelResponse = await _transport(
          'POST',
          '$apiPrefix/sessions/${input.sessionId}:cancel',
          body: <String, dynamic>{
            'include_background': input.includeBackground,
          },
        );
        final cancelData = dataMapOf(cancelResponse);
        return StopResult(
          cancelled: cancelData['cancelled'] == true,
          withdrawnCount: withdrawnCount,
          gatewayOutboxPendingCount: 0,
        );
    }
  }

  Future<Map<String, dynamic>> _fetchTurnsPage({
    required String sessionId,
    required int pageSize,
    int? beforeOrdinal,
    String agentId = 'main',
  }) async {
    final query = <String, String>{
      'page_size': '$pageSize',
      if (beforeOrdinal != null) 'before_ordinal': '$beforeOrdinal',
    };
    final response = await _transport(
      'GET',
      '$apiPrefix/sessions/$sessionId/agents/$agentId/turns',
      queryParameters: query,
    );
    return dataMapOf(response);
  }

  Future<Map<String, dynamic>> _findTurnById({
    required String sessionId,
    required String turnId,
  }) async {
    int? beforeOrdinal;
    const maxPages = 50;
    for (var page = 0; page < maxPages; page++) {
      final data = await _fetchTurnsPage(
        sessionId: sessionId,
        pageSize: 200,
        beforeOrdinal: beforeOrdinal,
      );
      final turns = asMapList(data['turns']);
      for (final turn in turns) {
        if (turn['turn_id'] == turnId) return turn;
      }
      if (data['has_more'] != true || turns.isEmpty) break;
      final oldest = asIntValue(turns.first['ordinal']);
      if (oldest == null) break;
      if (beforeOrdinal != null && oldest >= beforeOrdinal) break;
      beforeOrdinal = oldest;
    }
    throw CommandException(
      code: 40421,
      message: 'turn $turnId not found in session $sessionId',
      details: const <String, dynamic>{'reason': 'turn_not_found'},
    );
  }

  @override
  Future<ForkResult> forkSession(ForkInput input) async {
    int? turnNumber;
    String? draftSeedText;

    if (input.mode != ForkMode.clone) {
      final sourceTurn = await _findTurnById(
        sessionId: input.sessionId,
        turnId: input.turnId!,
      );
      turnNumber = _requireTurnNumber(sourceTurn, input.turnId!);
      if (input.mode == ForkMode.forkToEdit) {
        draftSeedText = extractFirstUserMessageText(sourceTurn);
      }
    }

    final forkBody = <String, dynamic>{
      if (input.title != null && input.title!.isNotEmpty) 'title': input.title,
      'metadata': <String, dynamic>{'source_session_id': input.sessionId},
      if (turnNumber != null) 'turn_index': turnNumber,
    };
    final forkResponse = await _transport(
      'POST',
      '$apiPrefix/sessions/${input.sessionId}:fork',
      body: forkBody,
      headers: idempotencyHeaders(input.idempotencyKey),
    );
    final forkData = dataMapOf(forkResponse);
    final newSessionId = extractSessionId(forkData);
    if (newSessionId == null || newSessionId.isEmpty) {
      throw CommandException(
        code: kCommandInvalidResponseCode,
        httpStatus: forkResponse.statusCode,
        message: 'fork response missing new session id',
      );
    }
    final jobId = asNonEmptyString(forkData['job_id']);

    if (input.mode != ForkMode.forkToEdit) {
      return ForkResult(
        sessionId: newSessionId,
        parentSessionId: input.sessionId,
        draftSeedText: null,
        trimmed: false,
        jobId: jobId,
      );
    }

    // fork_to_edit：取新会话最后一轮的字符串 turn_id 调原生 :undo。
    final newTurnsData = await _fetchTurnsPage(
      sessionId: newSessionId,
      pageSize: 10,
    );
    final newTurns = asMapList(newTurnsData['turns']);
    if (newTurns.isEmpty) {
      throw CommandException(
        code: 40001,
        message: 'forked session $newSessionId has no turns to undo',
        details: const <String, dynamic>{'reason': 'fork_turns_empty'},
      );
    }
    final lastTurn = newTurns.last;
    final lastTurnId = asNonEmptyString(lastTurn['turn_id']);
    if (lastTurnId == null) {
      throw CommandException(
        code: 40001,
        message: 'forked session $newSessionId last turn has no turn_id',
        details: const <String, dynamic>{'reason': 'fork_turn_id_missing'},
      );
    }

    var trimmed = false;
    try {
      final undoResponse = await _transport(
        'POST',
        '$apiPrefix/sessions/$newSessionId:undo',
        body: <String, dynamic>{'turn_id': lastTurnId},
      );
      unwrapEnvelope(undoResponse);
      trimmed = true;
    } on CommandException catch (error) {
      if (!error.isUndoBoundary) rethrow;
      // 40911 压缩边界/不可撤销：优雅降级 trimmed=false，原文草稿仍返回给上层。
      trimmed = false;
    }

    // Direct 模式下草稿写回本地由上层用 draftSeedText 写入本地 Y.Doc 草稿。
    return ForkResult(
      sessionId: newSessionId,
      parentSessionId: input.sessionId,
      draftSeedText: draftSeedText,
      trimmed: trimmed,
      jobId: jobId,
    );
  }

  int _requireTurnNumber(Map<String, dynamic> turn, String turnId) {
    final raw = turn['turn_number'];
    final number = asIntValue(raw);
    if (number == null || number < 0) {
      throw CommandException(
        code: 40001,
        message:
            'turn $turnId has no numeric turn_number; legacy turn cannot be '
            'forked at an exact boundary',
        details: const <String, dynamic>{'reason': 'turn_number_missing'},
      );
    }
    return number;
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
    // 40421 / 40911 不自动吞掉，交由上层按对账规则处理。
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

  Future<List<Map<String, dynamic>>> _fetchQueuedItems(String sessionId) async {
    final response = await _transport(
      'GET',
      '$apiPrefix/sessions/$sessionId/prompts',
    );
    return extractQueuedPromptItems(unwrapEnvelope(response));
  }

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) async {
    final initialItems = await _fetchQueuedItems(input.sessionId);
    final current = extractQueuedPromptIdsFromItems(initialItems);

    bool mergedWithConcurrent = false;
    final targetFull = <String>[];
    if (input.mode == 'relative') {
      final promptId = input.promptId!;
      if (!current.contains(promptId)) {
        return QueueOrderResult(
          applied: false,
          reason: 'prompt_started_or_gone',
          queue: initialItems,
          mergedWithConcurrent: false,
          movedCount: 0,
          skippedPromptIds: <String>[promptId],
        );
      }
      final before = input.beforePromptId;
      if (before != null && before.isNotEmpty && before != promptId) {
        if (!current.contains(before)) {
          return QueueOrderResult(
            applied: false,
            reason: 'anchor_not_found',
            queue: initialItems,
            mergedWithConcurrent: false,
            movedCount: 0,
            skippedPromptIds: <String>[before],
          );
        }
      }
      targetFull.addAll(current.where((id) => id != promptId));
      if (before == null || before.isEmpty || before == promptId) {
        targetFull.add(promptId);
      } else {
        final anchorIndex = targetFull.indexOf(before);
        targetFull.insert(
          anchorIndex < 0 ? targetFull.length : anchorIndex,
          promptId,
        );
      }
    } else {
      final ordered = input.orderedPromptIds ?? const <String>[];
      final listed = <String>{};
      for (final id in ordered) {
        if (current.contains(id) && listed.add(id)) {
          targetFull.add(id);
        }
      }
      for (final id in current) {
        if (listed.add(id)) targetFull.add(id);
      }
      mergedWithConcurrent = current.any(
        (id) => !(input.orderedPromptIds ?? const <String>[]).contains(id),
      );
    }

    final plans = planQueueMoves(current, targetFull);
    if (plans.isEmpty) {
      return QueueOrderResult(
        applied: true,
        queue: initialItems,
        mergedWithConcurrent: mergedWithConcurrent,
        movedCount: 0,
      );
    }

    var movedCount = 0;
    for (var index = 0; index < plans.length; index++) {
      final plan = plans[index];
      // 移到队尾必须发 {}（省略 before_prompt_id），绝不发 before_prompt_id: ""。
      final moveBody = plan.beforePromptId == null
          ? <String, dynamic>{}
          : <String, dynamic>{'before_prompt_id': plan.beforePromptId};
      try {
        final moveResponse = await _transport(
          'POST',
          '$apiPrefix/sessions/${input.sessionId}/agents/${input.agentId}'
              '/queue/${plan.promptId}:move',
          body: moveBody,
        );
        unwrapEnvelope(moveResponse);
        movedCount++;
      } on CommandException catch (error) {
        if (!error.isPromptGone) rethrow;
        // 40402（项被消费或锚点消失）：立即停止剩余盲目移动并重拉队列快照。
        final latestItems = await _fetchQueuedItems(input.sessionId);
        final skipped = <String>[plan.promptId];
        for (final rest in plans.skip(index + 1)) {
          if (!skipped.contains(rest.promptId)) skipped.add(rest.promptId);
        }
        return QueueOrderResult(
          applied: false,
          reason: 'prompt_started_or_gone',
          queue: latestItems,
          mergedWithConcurrent: false,
          movedCount: movedCount,
          skippedPromptIds: skipped,
        );
      }
    }

    final latestItems = await _fetchQueuedItems(input.sessionId);
    return QueueOrderResult(
      applied: true,
      queue: latestItems,
      mergedWithConcurrent: mergedWithConcurrent,
      movedCount: movedCount,
    );
  }

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) async {
    // 优先用 prompts/{pid}:abort（同时可撤 worktree hold 项与排队项）。
    try {
      final response = await _transport(
        'POST',
        '$apiPrefix/sessions/$sessionId/prompts/$promptId:abort',
        body: const <String, dynamic>{},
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
  }) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId/profile',
      body: <String, dynamic>{'title': title},
      headers: idempotencyHeaders(idempotencyKey),
    );
    return dataMapOf(response);
  }

  @override
  Future<void> archiveSession(String sessionId) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:archive',
      body: const <String, dynamic>{},
    );
    unwrapEnvelope(response);
  }

  @override
  Future<void> restoreSession(String sessionId) async {
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:restore',
      body: const <String, dynamic>{},
    );
    unwrapEnvelope(response);
  }

  @override
  Future<void> deleteSession(
    String sessionId, {
    bool removeWorktree = false,
  }) async {
    // 上游 deleteSessionRequestSchema 合法字段为 remove_worktree / delete_branch。
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId:delete',
      body: removeWorktree
          ? const <String, dynamic>{'remove_worktree': true}
          : const <String, dynamic>{},
    );
    unwrapEnvelope(response);
  }

  /// Direct 模式置顶：只写本地存储，绝不调用上游 `/ui-preferences`
  /// （避免共享 token 用户互相修改置顶）。默认回调为 no-op，由上层接入 drift。
  @override
  Future<void> setPin({required String sessionId, required bool pinned}) {
    return _localPinWriter(sessionId, pinned);
  }

  /// Direct 模式新建会话：上游 `sessionCreateSchema` 合法字段 `workspace_id`、
  /// `cwd`、`title`；不发送 Gateway 幂等字段 `draft_ulid`（[draftUlid] 仅 Gateway
  /// 使用，Direct 下由调用方生成并保留在本地）。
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
      'workspace_id': workspaceId,
      if (cwd != null && cwd.isNotEmpty) 'cwd': cwd,
      if (title != null && title.isNotEmpty) 'title': title,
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
        message: 'createSession response missing session id',
      );
    }
    return sessionId;
  }

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) async {
    // 上游 POST /sessions/{session_id}/profile 只接受 {title?, metadata?,
    // agent_config?}，无 expected_field_rev、无 agent_id。
    final response = await _transport(
      'POST',
      '$apiPrefix/sessions/$sessionId/profile',
      body: patch.toUpstreamProfileBody(),
    );
    return dataMapOf(response);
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
