import 'models.dart';

/// 会话命令统一抽象（§22.15(B) 双模式命令适配矩阵）。
///
/// UI 层只依赖本接口，由工厂按 `HostProfile.mode` 注入：
/// * `GatewayCommandAdapter`：调用 Gateway 私有/增强 REST 端点（`prompts:commit`、
///   `:stop`、`:fork` 三模式、`queue:order` 等），利用 Gateway 的幂等 outbox、
///   原子队列重排、ACL 过滤与草稿 CRDT 消费；
/// * `DirectKapCommandAdapter`：直连上游 `kap-server` 原生 REST，把 Gateway 自定义
///   语义在 Dart 层翻译为上游原生字段（绝不把 `mode`/`payload_source`/`base_queue_rev`/
///   如 `client_yjs_update` 等 Gateway 专有键发给上游，上游 Zod 非 strict 会静默剥离）。
///
/// 所有幂等键均由调用方传入：两个实现都绝不内部生成 ULID。传入 null / 空字符串时
/// 不发送 `Idempotency-Key` Header。
abstract class SessionCommandPort {
  /// 发送消息。
  ///
  /// * Gateway：`POST /sessions/{sid}/prompts:commit`，显式 `payload_source`
  ///   （`consume_room` 合并 `client_yjs_update` 后消费草稿；`fixed_payload` 直接投递
  ///   固定 `content`/`skills`），响应兼容 200 内联 ack 与 202 `{job_id}`；缺省
  ///   `agent_id` 为 `'main'`，侧聊传 `btwAgentId`。
  /// * Direct：`PUT /sessions/{sid}/prompts/{promptId}`，body 仅为上游合法字段
  ///   `{content, delivery?, skills?, metadata?, agent_id?}`；不自动重试，超时/网络
  ///   异常先调 [reconcilePrompt] 核对 `GET /prompts` 与最新 turns 再决定。
  Future<SendPromptResult> sendPrompt(SendPromptInput input);

  /// 停止会话（§20.3）。
  ///
  /// * Gateway：`POST /sessions/{sid}:stop`，Gateway 在锁内串行执行「先撤队列再
  ///   cancel」，`include_gateway_outbox=true` 时同时撤回未投递 outbox。
  /// * Direct：[StopScope.active] 直接 `:cancel {include_background}`；
  ///   [StopScope.allPending] 由客户端本地编排：`GET /prompts` 取 `queued` →
  ///   最多 6 并发逐个 `POST /prompts/{pid}:abort`（忽略 40402）→ 全部完成后再
  ///   `:cancel`。`includeGatewayOutbox` 被忽略（裸上游无 Gateway outbox）。
  Future<StopResult> stopSession(StopInput input);

  /// 分叉会话（§20.4 三模式）。
  ///
  /// * Gateway：`POST /sessions/{sid}:fork {mode, turn_id?, title?}`，由 Gateway 解析
  ///   `turn_id` 的 `turn_number` 并处理 `fork_to_edit` 的 fork→undo→草稿种子；支持
  ///   200/202（202 可能仅返回 `job_id` 与新会话 id）。
  /// * Direct：`clone` 发原生 `:fork {title?, metadata?}`；`fork_after`/`fork_to_edit`
  ///   先拉 turns 取 `turn_id` 对应轮的 **`turn_number`**，发
  ///   `:fork {title?, metadata?, turn_index: turn_number}`（绝不发 `mode`/`turn_id`）；
  ///   `fork_to_edit` 再拉新会话最新轮 `turn_id` 调 `:undo`，捕获 40911 降级
  ///   `trimmed:false`，并从源轮首个 `user_message.text` 提取 [ForkResult.draftSeedText]
  ///   交由上层写入本地 `Y.Doc` 草稿。
  Future<ForkResult> forkSession(ForkInput input);

  /// 撤销历史（删除 [turnId] 及其之后所有轮次）。
  ///
  /// * Gateway：`POST /sessions/{sid}:undo {turn_id, agent_id?}` + 可选幂等 Header；
  ///   返回 `removed_turn_ids`。40911 原样抛 [CommandException]（`isUndoBoundary`）。
  /// * Direct：`POST /sessions/{sid}:undo {turn_id, agent_id?}`；40911 与 40421 均原样
  ///   抛出，不自动吞掉也不改传其他 `turn_id`（由上层按 turns 对账收敛）。
  Future<List<String>> undo({
    required String sessionId,
    required String turnId,
    String agentId = 'main',
    String? idempotencyKey,
  });

  /// 手动压缩上下文。
  ///
  /// * Gateway：`POST /sessions/{sid}:compact {instruction?, prompt_id?}` + 可选幂等 Header。
  /// * Direct：`POST /sessions/{sid}:compact {instruction?, prompt_id?}`（上游原生支持
  ///   `prompt_id`，重试必须复用调用方传入的同一个固定 `promptId`）。
  /// 返回 `{accepted_as: 'compact' | 'queue', prompt_id}`。
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  });

  /// 队列排序（§21.1）。
  ///
  /// * Gateway：`POST /sessions/{sid}/agents/{aid}/queue:order`，body 为判别联合
  ///   `{mode:'relative', prompt_id, before_prompt_id?, base_queue_rev}` 或
  ///   `{mode:'reorder', ordered_prompt_ids, base_queue_rev}`；由 Gateway 计算最少
  ///   move、合并中间 `queue` 帧并带 `base_queue_rev` 乐观锁 rebase。
  /// * Direct：客户端拉 `GET /prompts` 得当前队列，在本地构造 `targetFull`，用
  ///   [planQueueMoves]（LCS 最少 move 算法）生成移动序列，逐个调用
  ///   `POST /sessions/{sid}/agents/{aid}/queue/{pid}:move`，body 仅
  ///   `before_prompt_id`（移到队尾时发 `{}`，绝不发空字符串）；遇 40402 立即停止
  ///   剩余移动并重拉队列返回最新快照。
  Future<QueueOrderResult> orderQueue(QueueOrderInput input);

  /// 撤回单个排队项 / 中止未入队 intake。
  ///
  /// * Gateway：`POST /sessions/{sid}/agents/{aid}/queue/{pid}:abort`。
  /// * Direct：`POST /sessions/{sid}/prompts/{pid}:abort`（更通用，可撤 worktree hold 项）。
  /// 上游 40402 表示该项已被消费/已不在队列，返回 `false` 而非抛错；成功返回 `true`。
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  });

  /// 将指定已排队项插队到当前活跃轮。
  ///
  /// 两条路径均按上游 `POST /sessions/{sid}/prompts::steer` body
  /// `{prompt_ids: [...]}` 组装；返回上游受理结果（`steered`）。
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  });

  /// 重命名会话（`POST /sessions/{sid}/profile {title}`），返回更新后的响应数据。
  Future<Map<String, dynamic>> renameSession({
    required String sessionId,
    required String title,
    String? idempotencyKey,
  });

  /// 归档会话。
  Future<void> archiveSession(String sessionId);

  /// 恢复已归档会话。
  Future<void> restoreSession(String sessionId);

  /// 删除会话（不可逆）。[removeWorktree] 对应上游 `remove_worktree` 字段。
  Future<void> deleteSession(String sessionId, {bool removeWorktree = false});

  /// 置顶/取消置顶。
  ///
  /// * Gateway：`PATCH /ui-preferences`（ACL 过滤代理）ops
  ///   `{op: add|remove, key: 'sidebar.pinned_sessions', value: sessionId}`。
  /// * Direct：绝不调用上游 `/ui-preferences`（共享 token 用户会互相改置顶），
  ///   只调用构造时注入的本地置顶写入回调（默认 no-op，由上层接入 drift）。
  Future<void> setPin({required String sessionId, required bool pinned});

  /// 新建会话，返回新 `session_id`。
  ///
  /// * Gateway：`POST /sessions` body `{draft_ulid, workspace_id, workspace_root?, title?}`
  ///   + 可选 `Idempotency-Key`（Gateway 以 `draft_ulid`/Header 幂等占位）。
  /// * Direct：`POST /sessions` 上游 body `{workspace_id, cwd?, title?}`（不发送
  ///   `draft_ulid`，上游无幂等键）。`additionalDirs`/`agentId` 当前不写进创建 body。
  Future<String> createSession({
    required String workspaceId,
    required String draftUlid,
    String? title,
    String? cwd,
    List<String>? additionalDirs,
    String? agentId,
    String? idempotencyKey,
  });

  /// 更新会话 agent 配置（模型 / thinking / 权限模式 / Plan / Swarm）。
  ///
  /// * Gateway：`POST /sessions/{sid}/profile {agent_config?, expected_field_rev?}`。
  /// * Direct：`POST /sessions/{sid}/profile {agent_config?}`（不含 `expected_field_rev`，
  ///   上游 schema 无此字段）。
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  });

  /// 对账：查询指定 `promptId` 当前是否已在 `active` / `queued`，或在最近 turns 中。
  ///
  /// 返回找到的 prompt 快照（active/queued 项）或 turn 摘要（含 `turn_id` / `turn`）；
  /// 都不存在返回 null。供 Direct 模式重试/重发前核对结果未知的请求。
  Future<Map<String, dynamic>?> reconcilePrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  });
}
