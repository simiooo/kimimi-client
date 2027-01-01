import 'conversation_state.dart';
import 'item_model.dart';
import 'json_read.dart';
import 'optimistic_model.dart';
import 'queue_model.dart';
import 'turn_model.dart';

/// 纯函数对话 reducer：零副作用、不读写文件/网络/数据库、绝不修改输入对象。
///
/// 帧分派约定（对齐上游 `apps/desktop/src/renderer/core/conversation/reducer.ts`
/// 与 `packages/agent-core-v2/src/kap/protocol/{conversation,ws-agent,interaction}.ts`）：
/// - [applyUpstreamFrame] 的 `type` 是上游帧的 `type` 字段字符串（例如
///   `'turns'`、`'turn.started'`、`'item.delta'`、`'queue'`、`'agent'`）；
/// - `payload` 是上游 WS 帧本体的 JSON Map（即 `{type:'turn.updated',
///   turn_id:'...', step:{...}, retry:{...}}` 这一层；Gateway `ev` 帧请调用方
///   先解包 `ev.payload.payload`）。
class ConversationReducer {
  const ConversationReducer._();

  /// 统一帧入口。
  ///
  /// `agentId` 非空时做子 agent 通道过滤：若帧带有不同的 `agent_id` 则忽略。
  /// 未知帧类型一律忽略并原样返回 [state]（客户端契约：未知 type 必须忽略）。
  static ConversationState applyUpstreamFrame(
    ConversationState state,
    String type,
    Map<String, dynamic> payload, {
    String? agentId,
  }) {
    final frame = readMap(payload) ?? const <String, dynamic>{};
    if (agentId != null) {
      final frameAgent = readString(frame['agent_id']);
      if (frameAgent != null &&
          frameAgent.isNotEmpty &&
          frameAgent != agentId) {
        return state;
      }
    }
    switch (type) {
      case 'turns':
        return _applyTurnsPage(state, frame);
      case 'turn':
      case 'turn.started':
      case 'turn.ended':
        return _applyTurnHeader(state, frame, type);
      case 'turn.updated':
        return _applyTurnUpdated(state, frame);
      case 'item':
      case 'item.started':
      case 'item.ended':
        return _applyItemUpsert(state, frame);
      case 'item.updated':
        return _applyItemUpdated(state, frame);
      case 'item.delta':
        return _applyItemDelta(state, frame);
      case 'item.removed':
        return _applyItemRemoved(state, frame);
      case 'turns.removed':
        return _applyTurnsRemoved(state, frame);
      case 'turns.failed':
        return _applyTurnsFailed(state, frame);
      case 'model_context.snapshot':
        return state.copyWith(modelContextSnapshot: frame);
      case 'queue':
        return _applyQueue(state, frame);
      case 'agent':
        return _applyAgent(state, frame);
      case 'context':
        return _applyContext(state, frame);
      case 'interaction':
        return _applyInteraction(state, frame);
      case 'goal':
        return _applyGoal(state, frame);
      case 'todo':
        return state.copyWith(todos: readMapList(frame['items']));
      case 'notice':
        return _applyNotice(state, frame);
      default:
        return state;
    }
  }

  /// 显式上翻历史页（`GET .../turns?before_ordinal=` 的旧页）。
  ///
  /// 按 `turn_id` 去重（重叠三条不会重复），合并后按 `ordinal` 稳定排序。
  static ConversationState prependOlderPage(
    ConversationState state,
    List<ChatTurn> olderTurns,
    bool hasMore,
  ) {
    final existingIds = state.turns.map((turn) => turn.turnId).toSet();
    final seen = <String>{};
    final fresh = <ChatTurn>[];
    for (final turn in olderTurns) {
      if (existingIds.contains(turn.turnId)) continue;
      if (!seen.add(turn.turnId)) continue;
      fresh.add(turn);
    }
    final combined = _sortTurns(<ChatTurn>[...fresh, ...state.turns]);
    final next = state.copyWith(
      turns: combined,
      hasMoreHistory: hasMore,
      isLoadingOlder: false,
    );
    return _absorbSettledPrompts(next);
  }

  static ConversationState setLoadingOlder(
    ConversationState state,
    bool loading,
  ) {
    if (state.isLoadingOlder == loading) return state;
    return state.copyWith(isLoadingOlder: loading);
  }

  static ConversationState setHistoryError(
    ConversationState state,
    String? message,
  ) {
    return state.copyWith(
      historyError: message,
      historyErrorCode: null,
      isLoadingOlder: false,
    );
  }

  // ---------------------------------------------------------------------------
  // turns / turn / item frames
  // ---------------------------------------------------------------------------

  static ConversationState _applyTurnsPage(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final pageTurns = <ChatTurn>[];
    final indexById = <String, int>{};
    for (final entry in readList(frame['turns'])) {
      final turnMap = readMap(entry);
      if (turnMap == null) continue;
      final turn = ChatTurn.fromJson(turnMap);
      final existingIndex = indexById[turn.turnId];
      if (existingIndex != null) {
        pageTurns[existingIndex] = turn;
      } else {
        indexById[turn.turnId] = pageTurns.length;
        pageTurns.add(turn);
      }
    }
    final sortedPage = _sortTurns(pageTurns);
    final pageIds = sortedPage.map((turn) => turn.turnId).toSet();

    // 对齐上游 mergeLatestPage：以页首 turn_id 为锚点，保留锚点之前的本地历史
    // （上翻 prepend 的旧页），用最新页替换锚点及其之后；找不到锚点时按
    // turn_id 幂等并集合并（绝不重复 addAll 制造重复气泡，§22.17(H)）。
    final anchor = sortedPage.isEmpty
        ? -1
        : state.turns.indexWhere(
            (turn) => turn.turnId == sortedPage.first.turnId,
          );
    List<ChatTurn> merged;
    if (anchor >= 0) {
      final prefix = state.turns
          .sublist(0, anchor)
          .where((turn) => !pageIds.contains(turn.turnId))
          .toList(growable: false);
      merged = _sortTurns(<ChatTurn>[...prefix, ...sortedPage]);
    } else {
      final byId = <String, ChatTurn>{};
      final order = <String>[];
      for (final turn in state.turns) {
        byId[turn.turnId] = turn;
        order.add(turn.turnId);
      }
      for (final turn in sortedPage) {
        if (!byId.containsKey(turn.turnId)) order.add(turn.turnId);
        byId[turn.turnId] = turn;
      }
      merged = _sortTurns(order.map((id) => byId[id]!).toList(growable: false));
    }

    final hasMore = readBool(frame['has_more']) ?? state.hasMoreHistory;
    final next = state.copyWith(
      turns: merged,
      hasMoreHistory: hasMore,
      historyError: null,
      historyErrorCode: null,
    );
    return _absorbSettledPrompts(next);
  }

  static ConversationState _applyTurnHeader(
    ConversationState state,
    Map<String, dynamic> frame,
    String type,
  ) {
    final rawTurn = readMap(frame['turn']) ?? frame;
    var header = ChatTurn.fromJson(rawTurn);
    if (readString(rawTurn['status']) == null) {
      header = header.copyWith(
        status: type == 'turn.started' ? 'running' : 'ended',
      );
    }
    final turns = List<ChatTurn>.from(state.turns);
    final index = _lastTurnIndexById(turns, header.turnId);
    if (index >= 0) {
      final existing = turns[index];
      final preserveItems = header.items.isEmpty
          ? existing.items
          : header.items;
      turns[index] = existing.withHeader(header, preserveItems: preserveItems);
    } else {
      // 新 turn 按 ordinal 找插入位置（不允许盲目 append 破坏顺序）。
      final insertAt = _insertIndexForOrdinal(turns, header.ordinal);
      turns.insert(insertAt, header);
    }
    RetryInfo? retryInfo;
    if (type == 'turn.started') {
      retryInfo = header.retry;
    } else if (type == 'turn.ended') {
      retryInfo = null;
    } else if (header.status == 'ended') {
      retryInfo = null;
    } else {
      retryInfo = header.retry ?? state.retryInfo;
    }
    final next = state.copyWith(turns: _sortTurns(turns), retryInfo: retryInfo);
    return _absorbSettledPrompts(next);
  }

  static ConversationState _applyTurnUpdated(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final turnId = readString(frame['turn_id']);
    if (turnId == null) return state;
    final turns = List<ChatTurn>.from(state.turns);
    final index = _lastTurnIndexById(turns, turnId);
    if (index < 0) return state;
    final current = turns[index];
    final step = readMap(frame['step']);
    var steps = current.steps;
    if (step != null) {
      steps = _upsertStep(steps, step);
    }
    final retryRaw = readMap(frame['retry']);
    final eventCreatedAt = readString(frame['event_created_at']);
    final retry = retryRaw == null
        ? null
        : RetryInfo.fromJson(retryRaw, eventCreatedAt: eventCreatedAt);
    turns[index] = current.copyWith(steps: steps, retry: retry);
    return state.copyWith(turns: _sortTurns(turns), retryInfo: retry);
  }

  static List<Map<String, dynamic>> _upsertStep(
    List<Map<String, dynamic>> steps,
    Map<String, dynamic> step,
  ) {
    final next = List<Map<String, dynamic>>.from(steps);
    final index = readInt(step['index']);
    if (index == null) {
      next.add(step);
      return List<Map<String, dynamic>>.unmodifiable(next);
    }
    final existingIndex = next.indexWhere(
      (candidate) => readInt(candidate['index']) == index,
    );
    if (existingIndex >= 0) {
      next[existingIndex] = step;
    } else {
      final insertAt = next.indexWhere(
        (candidate) => (readInt(candidate['index']) ?? 0) > index,
      );
      if (insertAt < 0) {
        next.add(step);
      } else {
        next.insert(insertAt, step);
      }
    }
    return List<Map<String, dynamic>>.unmodifiable(next);
  }

  static ConversationState _applyItemUpsert(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final turnId = readString(frame['turn_id']);
    final itemMap = readMap(frame['item']);
    if (turnId == null || itemMap == null) return state;
    final item = ChatItem.fromJson(itemMap);
    final turns = List<ChatTurn>.from(state.turns);
    final index = _lastTurnIndexById(turns, turnId);
    // 上游 reducer 的 updateTurn：目标 turn 不存在时忽略该帧（turns 页帧先到）。
    if (index < 0) return state;
    final turn = turns[index];
    final items = List<ChatItem>.from(turn.items);
    final itemIndex = items.indexWhere(
      (candidate) => candidate.itemId == item.itemId,
    );
    if (itemIndex >= 0) {
      items[itemIndex] = item;
    } else {
      items.add(item);
    }
    turns[index] = turn.copyWith(items: items);
    final next = state.copyWith(turns: _sortTurns(turns));
    return _absorbSettledPrompts(next);
  }

  static ConversationState _applyItemUpdated(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final turnId = readString(frame['turn_id']);
    final itemId = readString(frame['item_id']);
    final set = readMap(frame['set']) ?? const <String, dynamic>{};
    if (turnId == null || itemId == null) return state;
    return _updateItem(state, turnId, itemId, (item) => item.mergeSet(set));
  }

  static ConversationState _applyItemDelta(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final turnId = readString(frame['turn_id']);
    final itemId = readString(frame['item_id']);
    final field = readString(frame['field']);
    final delta = readString(frame['delta']);
    if (turnId == null || itemId == null || field == null || delta == null) {
      return state;
    }
    // 上游 `itemDeltaFieldSchema` 只允许这三个 field；其他值忽略不抛异常。
    if (field != 'text' && field != 'input_text' && field != 'output') {
      return state;
    }
    // 上游 reducer.ts 的 updateItem 策略：未知 item_id 找不到骨架时忽略该 delta
    // （不凭空创建占位 item，避免幽灵半截卡片）。
    return _updateItem(
      state,
      turnId,
      itemId,
      (item) => item.appendDelta(field, delta),
    );
  }

  static ConversationState _applyItemRemoved(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final turnId = readString(frame['turn_id']);
    final itemId = readString(frame['item_id']);
    if (turnId == null || itemId == null) return state;
    final turns = List<ChatTurn>.from(state.turns);
    final index = _lastTurnIndexById(turns, turnId);
    if (index < 0) return state;
    final turn = turns[index];
    final items = turn.items
        .where((item) => item.itemId != itemId)
        .toList(growable: false);
    if (items.length == turn.items.length) return state;
    turns[index] = turn.copyWith(items: items);
    return state.copyWith(turns: _sortTurns(turns));
  }

  static ConversationState _applyTurnsRemoved(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final removedIds = readStringList(frame['turn_ids']).toSet();
    if (removedIds.isEmpty) return state;
    final turns = state.turns
        .where((turn) => !removedIds.contains(turn.turnId))
        .toList(growable: false);
    if (turns.length == state.turns.length) return state;
    final hasRunning = turns.any((turn) => turn.isRunning);
    return state.copyWith(
      turns: turns,
      retryInfo: hasRunning ? state.retryInfo : null,
    );
  }

  static ConversationState _applyTurnsFailed(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    return state.copyWith(
      historyError: readString(frame['msg']) ?? 'failed to load turns',
      historyErrorCode: readInt(frame['code']),
    );
  }

  static ConversationState _updateItem(
    ConversationState state,
    String turnId,
    String itemId,
    ChatItem Function(ChatItem item) transform,
  ) {
    final turns = List<ChatTurn>.from(state.turns);
    final index = _lastTurnIndexById(turns, turnId);
    if (index < 0) return state;
    final turn = turns[index];
    final itemIndex = turn.items.indexWhere((item) => item.itemId == itemId);
    if (itemIndex < 0) return state;
    final current = turn.items[itemIndex];
    final next = transform(current);
    if (identical(next, current)) return state;
    final items = List<ChatItem>.from(turn.items);
    items[itemIndex] = next;
    turns[index] = turn.copyWith(items: items);
    return state.copyWith(turns: _sortTurns(turns));
  }

  // ---------------------------------------------------------------------------
  // Gateway 协同状态帧
  // ---------------------------------------------------------------------------

  static ConversationState _applyQueue(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final parsed = QueueSnapshot.fromJson(frame);
    final claimed = <String>{
      ...state.formalPromptIds,
      ...state.settledPromptIds,
    };
    final visibleQueued = claimed.isEmpty
        ? parsed.queued
        : parsed.queued
              .where((item) => !claimed.contains(item.promptId))
              .toList(growable: false);
    final queue = visibleQueued.length == parsed.queued.length
        ? parsed
        : QueueSnapshot(
            activePrompt: parsed.activePrompt,
            queued: List<QueuedPromptItem>.unmodifiable(visibleQueued),
            canceledPromptIds: parsed.canceledPromptIds,
            raw: parsed.raw,
          );
    final optimistic = <OptimisticMessage>[];
    var changed = false;
    for (final message in state.optimistic) {
      var next = message;
      final position = queue.positionOf(message.promptId);
      if (position != null) {
        if (next.queuePosition != position) {
          next = next.copyWith(queuePosition: position);
        }
      } else if (next.queuePosition != null) {
        next = next.copyWith(queuePosition: null);
      }
      // canceled_prompt_ids：自上一帧以来被撤回的 prompt。若尚无正式气泡
      // （未进 settledPromptIds）则把乐观气泡收敛为 withdrawn；绝不误删正式
      // 气泡（正式气泡只由 turns/user_message 到达替换）。
      if (queue.canceledPromptIds.contains(message.promptId) &&
          !state.settledPromptIds.contains(message.promptId) &&
          next.deliveryState != OptimisticDeliveryState.withdrawn &&
          next.deliveryState != OptimisticDeliveryState.failed &&
          next.deliveryState != OptimisticDeliveryState.expiredToDraft) {
        next = next.copyWith(
          deliveryState: OptimisticDeliveryState.withdrawn,
          queuePosition: null,
          errorMessage: next.errorMessage ?? 'withdrawn from queue',
        );
      }
      if (!identical(next, message)) changed = true;
      optimistic.add(next);
    }
    return state.copyWith(
      queue: queue,
      optimistic: changed ? optimistic : state.optimistic,
    );
  }

  static ConversationState _applyAgent(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final status = readString(frame['status']) ?? state.agentStatus;
    final model = readString(frame['model']);
    final thinking = readString(frame['thinking']);
    final permissionMode = readString(frame['permission_mode']);
    return state.copyWith(
      agentStatus: status,
      compacting: readBool(frame['compacting']) ?? state.compacting,
      pendingCompaction: readMap(frame['pending_compaction']),
      // agent 句柄未就绪时上游会省略 model/thinking/permission_mode：保留已知配置，
      // 避免重连瞬间把输入框模型冲成「选择模型」。pending_compaction 省略则表示已清空，不保留。
      model: (model != null && model.trim().isNotEmpty) ? model : state.model,
      thinking: (thinking != null && thinking.trim().isNotEmpty)
          ? thinking
          : state.thinking,
      permissionMode:
          (permissionMode != null && permissionMode.trim().isNotEmpty)
          ? permissionMode
          : state.permissionMode,
      planMode: readBool(frame['plan_mode']) ?? state.planMode,
      swarmMode: readBool(frame['swarm_mode']) ?? state.swarmMode,
      towerMode: readBool(frame['tower_mode']) ?? state.towerMode,
      profileRevision: readInt(frame['profile_revision']),
      retryInfo: status == 'running' ? state.retryInfo : null,
    );
  }

  static ConversationState _applyContext(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final hasTokens = frame.containsKey('context_tokens');
    final hasMax = frame.containsKey('max_context_tokens');
    return state.copyWith(
      contextTokens: hasTokens
          ? readInt(frame['context_tokens'])
          : state.contextTokens,
      maxContextTokens: hasMax
          ? readInt(frame['max_context_tokens'])
          : state.maxContextTokens,
    );
  }

  static ConversationState _applyInteraction(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final id = readString(frame['interaction_id']) ?? readString(frame['id']);
    if (id == null || id.isEmpty) return state;
    final status = readString(frame['status']) ?? 'pending';
    final next = Map<String, Map<String, dynamic>>.from(state.interactions);
    if (status == 'ended') {
      if (!next.containsKey(id)) return state;
      next.remove(id);
    } else {
      next[id] = frame;
    }
    return state.copyWith(interactions: next);
  }

  static ConversationState _applyGoal(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final Map<String, dynamic>? goal;
    if (frame.containsKey('goal')) {
      goal = readMap(frame['goal']);
    } else if (frame.containsKey('objective')) {
      goal = readMap(frame);
    } else {
      goal = null;
    }
    return state.copyWith(goal: goal);
  }

  static ConversationState _applyNotice(
    ConversationState state,
    Map<String, dynamic> frame,
  ) {
    final eventCreatedAt = readString(frame['event_created_at']);
    RetryInfo? retry;
    final retryMap = readMap(frame['retry']);
    if (retryMap != null) {
      retry = RetryInfo.fromJson(retryMap, eventCreatedAt: eventCreatedAt);
    } else {
      final code = readString(frame['code']) ?? '';
      final noticeType =
          readString(frame['notice_type'] ?? frame['noticeType']) ?? '';
      final hasRetryAt =
          frame.containsKey('retry_at_ms') || frame.containsKey('retry_at');
      if (hasRetryAt ||
          code == 'retry' ||
          code == 'turn.retry' ||
          code == 'model.retry' ||
          noticeType == 'retry') {
        retry = RetryInfo.fromJson(frame, eventCreatedAt: eventCreatedAt);
      }
    }
    return state.copyWith(
      lastNotice: frame,
      retryInfo: retry ?? state.retryInfo,
    );
  }

  /// 清理过期 notice（`expires_at_ms` / `expire_at_ms` / `expires_at`）。
  static ConversationState tickExpiry(ConversationState state, int nowMs) {
    final notice = state.lastNotice;
    if (notice == null) return state;
    final expiresAtMs =
        readInt(
          notice['expires_at_ms'] ??
              notice['expire_at_ms'] ??
              notice['expiresAtMs'],
        ) ??
        readTimestampMs(notice['expires_at'] ?? notice['expiresAt']);
    if (expiresAtMs == null || nowMs < expiresAtMs) return state;
    return state.copyWith(lastNotice: null);
  }

  // ---------------------------------------------------------------------------
  // 乐观消息（§20.3(D) 状态机）
  // ---------------------------------------------------------------------------

  /// 添加/替换乐观气泡（同 `promptId` 去重）。
  ///
  /// 若该 `promptId` 已被正式 turn/user_message 确认（`settledPromptIds`），
  /// 直接忽略，防止迟到的本地创建复活已替换的乐观气泡。
  static ConversationState addOptimistic(
    ConversationState state,
    OptimisticMessage message,
  ) {
    if (message.promptId.isEmpty) return state;
    if (state.settledPromptIds.contains(message.promptId)) return state;
    final list = List<OptimisticMessage>.from(state.optimistic);
    final index = list.indexWhere((item) => item.promptId == message.promptId);
    if (index >= 0) {
      list[index] = message;
    } else {
      list.add(message);
    }
    return state.copyWith(optimistic: list);
  }

  /// 应用 HTTP/Gateway commit ack，严格按上游 `promptSubmitResult` 语义迁移：
  ///
  /// - `submitted == false || aborted == true` → 立即 `withdrawn`（绝不当作成功）；
  /// - `acceptedAs == 'queue'` 或 `status == 'queued'` → 排队卡片态
  ///   （`deliveryState: submitted` + `acceptedAs: 'queue'` + `queuePosition`）；
  /// - `acceptedAs == 'turn'` / `'steer'` → 跟踪态 / 已发送引导徽标；
  /// - `status == 'dispatching'`（202）→ 保持投递中转圈；
  /// - `settledPromptIds` 已包含该 `promptId` 时直接忽略（乱序保护）。
  static ConversationState applyCommitResult(
    ConversationState state,
    String promptId,
    PromptCommitAck ack, {
    int? nowMs,
  }) {
    if (promptId.isEmpty) return state;
    if (state.settledPromptIds.contains(promptId)) return state;
    final index = state.optimistic.indexWhere(
      (item) => item.promptId == promptId,
    );
    if (index < 0) return state;
    final current = state.optimistic[index];
    final acceptedAs = ack.acceptedAs ?? current.acceptedAs;
    final override = ack.deliveryState;
    final updatedAtMs = nowMs ?? current.updatedAtMs;
    final jobId = ack.jobId ?? current.gatewayJobId;

    OptimisticMessage next;
    if (ack.submitted == false || ack.aborted == true) {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.withdrawn,
        acceptedAs: acceptedAs,
        queuePosition: null,
        errorCode: ack.errorCode ?? current.errorCode,
        errorMessage: ack.errorMessage ?? 'submission aborted',
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (override == OptimisticDeliveryState.failed ||
        ack.status == 'failed') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.failed,
        acceptedAs: acceptedAs,
        errorCode: ack.errorCode ?? current.errorCode,
        errorMessage: ack.errorMessage ?? 'send failed',
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (override == OptimisticDeliveryState.withdrawn ||
        ack.status == 'withdrawn') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.withdrawn,
        acceptedAs: acceptedAs,
        queuePosition: null,
        errorCode: ack.errorCode ?? current.errorCode,
        errorMessage: ack.errorMessage ?? current.errorMessage,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (override == OptimisticDeliveryState.expiredToDraft ||
        ack.status == 'expired_to_draft') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.expiredToDraft,
        acceptedAs: acceptedAs,
        queuePosition: null,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (override == OptimisticDeliveryState.dispatching ||
        ack.status == 'dispatching') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.dispatching,
        acceptedAs: acceptedAs,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (acceptedAs == 'queue' || ack.status == 'queued') {
      next = current.copyWith(
        deliveryState: override ?? OptimisticDeliveryState.submitted,
        acceptedAs: 'queue',
        queuePosition:
            state.queue.positionOf(promptId) ?? current.queuePosition,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (acceptedAs == 'steer') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.submitted,
        acceptedAs: 'steer',
        queuePosition: null,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (acceptedAs == 'turn') {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.submitted,
        acceptedAs: 'turn',
        queuePosition: null,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else if (override == OptimisticDeliveryState.submitted) {
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.submitted,
        acceptedAs: acceptedAs,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    } else {
      // 未给出 accepted_as 且未明确失败：保守保持投递中转圈。
      next = current.copyWith(
        deliveryState: OptimisticDeliveryState.dispatching,
        acceptedAs: acceptedAs,
        gatewayJobId: jobId,
        updatedAtMs: updatedAtMs,
      );
    }
    final optimistic = List<OptimisticMessage>.from(state.optimistic);
    optimistic[index] = next;
    return state.copyWith(optimistic: optimistic);
  }

  /// 本地开始发送（`queued_local` → `sending_to_gateway`）。
  static ConversationState markOptimisticSending(
    ConversationState state,
    String promptId,
  ) {
    return _updateOptimistic(state, promptId, (message) {
      if (message.isTerminal) return message;
      if (message.deliveryState != OptimisticDeliveryState.queuedLocal) {
        return message;
      }
      return message.copyWith(
        deliveryState: OptimisticDeliveryState.sendingToGateway,
      );
    });
  }

  /// 迟到送达（取消前已送达）：恢复正式展示并打上 `lateDelivered` 标记。
  static ConversationState markOptimisticLateDelivered(
    ConversationState state,
    String promptId,
  ) {
    return _updateOptimistic(state, promptId, (message) {
      if (message.lateDelivered &&
          message.deliveryState == OptimisticDeliveryState.submitted) {
        return message;
      }
      return message.copyWith(
        deliveryState: OptimisticDeliveryState.submitted,
        acceptedAs: message.acceptedAs ?? 'turn',
        queuePosition: null,
        lateDelivered: true,
        errorCode: null,
        errorMessage: null,
        stopped: false,
      );
    });
  }

  static ConversationState markOptimisticFailed(
    ConversationState state,
    String promptId, {
    String? errorMessage,
    int? errorCode,
  }) {
    return _updateOptimistic(state, promptId, (message) {
      return message.copyWith(
        deliveryState: OptimisticDeliveryState.failed,
        errorMessage: errorMessage ?? message.errorMessage ?? 'send failed',
        errorCode: errorCode ?? message.errorCode,
        queuePosition: null,
      );
    });
  }

  static ConversationState markOptimisticWithdrawn(
    ConversationState state,
    String promptId, {
    String? reason,
    bool stopped = false,
  }) {
    return _updateOptimistic(state, promptId, (message) {
      return message.copyWith(
        deliveryState: OptimisticDeliveryState.withdrawn,
        errorMessage: reason ?? message.errorMessage,
        queuePosition: null,
        stopped: stopped,
      );
    });
  }

  static ConversationState markOptimisticExpiredToDraft(
    ConversationState state,
    String promptId,
  ) {
    return _updateOptimistic(state, promptId, (message) {
      return message.copyWith(
        deliveryState: OptimisticDeliveryState.expiredToDraft,
        queuePosition: null,
      );
    });
  }

  static ConversationState removeOptimistic(
    ConversationState state,
    String promptId,
  ) {
    final index = state.optimistic.indexWhere(
      (item) => item.promptId == promptId,
    );
    if (index < 0) return state;
    final optimistic = List<OptimisticMessage>.from(state.optimistic)
      ..removeAt(index);
    return state.copyWith(optimistic: optimistic);
  }

  /// 标记已对某条乐观消息触发过对账查询（递增 `reconcileAttempts` 并记录时间）。
  static ConversationState markOptimisticReconcileRequested(
    ConversationState state,
    String promptId, {
    required int nowMs,
  }) {
    return _updateOptimistic(state, promptId, (message) {
      return message.copyWith(
        reconcileAttempts: message.reconcileAttempts + 1,
        lastReconcileAtMs: nowMs,
      );
    });
  }

  /// 找出超过 **60 秒** 未收到任何状态变化、且尚未触发对账的非终态乐观消息。
  static List<OptimisticMessage> shouldReconcilePrompts(
    ConversationState state,
    int nowMs,
  ) {
    const timeoutMs = 60000;
    final result = <OptimisticMessage>[];
    for (final message in state.optimistic) {
      if (message.isTerminal) continue;
      if (state.settledPromptIds.contains(message.promptId)) continue;
      // 已记录过对账尝试但没有时间戳（恢复自持久化缓存）时视为已标记。
      if (message.reconcileAttempts > 0 && message.lastReconcileAtMs == null) {
        continue;
      }
      final baseline =
          message.lastReconcileAtMs ??
          message.updatedAtMs ??
          message.createdAtMs;
      if (nowMs - baseline < timeoutMs) continue;
      result.add(message);
    }
    return List<OptimisticMessage>.unmodifiable(result);
  }

  static ConversationState _updateOptimistic(
    ConversationState state,
    String promptId,
    OptimisticMessage Function(OptimisticMessage message) transform,
  ) {
    final index = state.optimistic.indexWhere(
      (item) => item.promptId == promptId,
    );
    if (index < 0) return state;
    final current = state.optimistic[index];
    final next = transform(current);
    if (identical(next, current)) return state;
    final optimistic = List<OptimisticMessage>.from(state.optimistic);
    optimistic[index] = next;
    return state.copyWith(optimistic: optimistic);
  }

  // ---------------------------------------------------------------------------
  // Layer 3 纯 UI 偏好
  // ---------------------------------------------------------------------------

  static ConversationState toggleExpanded(ConversationState state, String key) {
    final next = Set<String>.from(state.ui.expandedIds);
    if (!next.add(key)) next.remove(key);
    return state.copyWith(ui: state.ui.copyWith(expandedIds: next));
  }

  /// 回到「全部不展开模式」（清空所有展开 key）。
  static ConversationState collapseAll(ConversationState state) {
    if (state.ui.expandedIds.isEmpty) return state;
    return state.copyWith(ui: state.ui.copyWith(expandedIds: const <String>{}));
  }

  /// §20.5「只看模型可见上下文」纯 UI 过滤开关。
  static ConversationState toggleModelContextOnly(ConversationState state) {
    return state.copyWith(
      ui: state.ui.copyWith(
        showModelContextOnly: !state.ui.showModelContextOnly,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 内部工具
  // ---------------------------------------------------------------------------

  /// 收集正式 turn 承载的 prompt id，吸收对应乐观气泡并写入 `settledPromptIds`。
  static ConversationState _absorbSettledPrompts(ConversationState state) {
    final formal = state.formalPromptIds;
    if (formal.isEmpty) return state;
    final settled = Set<String>.from(state.settledPromptIds)..addAll(formal);
    final optimistic = state.optimistic
        .where((message) => !settled.contains(message.promptId))
        .toList(growable: false);
    final settledChanged = settled.length != state.settledPromptIds.length;
    final optimisticChanged = optimistic.length != state.optimistic.length;
    if (!settledChanged && !optimisticChanged) return state;
    return state.copyWith(settledPromptIds: settled, optimistic: optimistic);
  }

  static int _lastTurnIndexById(List<ChatTurn> turns, String turnId) {
    for (var i = turns.length - 1; i >= 0; i--) {
      if (turns[i].turnId == turnId) return i;
    }
    return -1;
  }

  static int _insertIndexForOrdinal(List<ChatTurn> turns, int ordinal) {
    for (var i = 0; i < turns.length; i++) {
      if (turns[i].ordinal > ordinal) return i;
    }
    return turns.length;
  }

  static List<ChatTurn> _sortTurns(List<ChatTurn> turns) {
    final indexed = List<MapEntry<int, ChatTurn>>.generate(
      turns.length,
      (index) => MapEntry(index, turns[index]),
    );
    indexed.sort((a, b) {
      final byOrdinal = a.value.ordinal.compareTo(b.value.ordinal);
      return byOrdinal != 0 ? byOrdinal : a.key.compareTo(b.key);
    });
    return List<ChatTurn>.unmodifiable(indexed.map((entry) => entry.value));
  }
}
