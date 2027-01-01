import 'json_read.dart';

/// 上游队列中尚未进入 turn 的 prompt（对齐 `queuedInputSchema`）。
class QueuedPromptItem {
  const QueuedPromptItem({
    required this.promptId,
    this.textPreview = '',
    this.skills = const <Map<String, dynamic>>[],
    this.createdAt,
    this.createdAtMs,
    this.steer,
    this.userMessageId,
    this.clientMetadata,
    this.raw = const <String, dynamic>{},
  });

  /// 上游字段 `prompt_id`。
  final String promptId;

  /// 由 `content` 中 `{type:'text', text}` 片段拼接的预览文本。
  final String textPreview;
  final List<Map<String, dynamic>> skills;
  final String? createdAt;
  final int? createdAtMs;

  /// `checking`（插队评估中）| `refused`（被拒回退排队）| null。
  final String? steer;
  final String? userMessageId;
  final Map<String, dynamic>? clientMetadata;
  final Map<String, dynamic> raw;

  factory QueuedPromptItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final preview = _textPreviewOf(raw);
    final createdIso = readString(raw['created_at']);
    return QueuedPromptItem(
      promptId: readString(raw['prompt_id']) ?? readString(raw['id']) ?? '',
      textPreview: preview,
      skills: readMapList(raw['skills']),
      createdAt: createdIso,
      createdAtMs: readInt(raw['created_at_ms']) ?? readTimestampMs(createdIso),
      steer: _validSteer(readString(raw['steer'])),
      userMessageId: readString(raw['user_message_id']),
      clientMetadata: readMap(raw['client_metadata']),
      raw: raw,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      'prompt_id': promptId,
      if (textPreview.isNotEmpty) 'text_preview': textPreview,
      if (skills.isNotEmpty) 'skills': skills,
      if (createdAt != null) 'created_at': createdAt,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (steer != null) 'steer': steer,
      if (userMessageId != null) 'user_message_id': userMessageId,
      if (clientMetadata != null) 'client_metadata': clientMetadata,
    };
  }
}

String? _validSteer(String? value) {
  if (value == 'checking' || value == 'refused') return value;
  return null;
}

String _textPreviewOf(Map<String, dynamic> raw) {
  final explicit =
      readString(raw['text_preview']) ??
      readString(raw['textPreview']) ??
      readString(raw['text']);
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final content = readList(raw['content']);
  final parts = <String>[];
  for (final entry in content) {
    final block = readMap(entry);
    if (block == null) continue;
    final type = readString(block['type']);
    if (type == null || type == 'text') {
      final text = readString(block['text']);
      if (text != null && text.isNotEmpty) parts.add(text);
    }
  }
  return parts.join('\n');
}

/// Gateway 队列快照：由上游 WS `queue` 帧驱动。
///
/// 主键约定：队列项读 `inputs`（上游 `queueEventMessageSchema` 真实字段，
/// 桌面端与 kap-server 都叫 `inputs`）；同时兼容 REST `GET .../prompts` 形状的
/// `queued` 键作为兜底（单测锁定主键为 `inputs`）。
class QueueSnapshot {
  const QueueSnapshot({
    this.activePrompt,
    this.queued = const <QueuedPromptItem>[],
    this.canceledPromptIds = const <String>{},
    this.raw = const <String, dynamic>{},
  });

  static const QueueSnapshot empty = QueueSnapshot();

  /// 活跃轮对应的 prompt（若上游/网关在帧里附带 `active_prompt`/`active`）。
  final Map<String, dynamic>? activePrompt;
  final List<QueuedPromptItem> queued;

  /// 自上一帧以来被撤回的 prompt id（`canceled_prompt_ids`）。
  final Set<String> canceledPromptIds;

  /// 原始 `queue` 帧，保留未建模字段。
  final Map<String, dynamic> raw;

  factory QueueSnapshot.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    final mainKey = raw.containsKey('inputs') ? 'inputs' : 'queued';
    final active = readMap(raw['active_prompt']) ?? readMap(raw['active']);
    final activeId = readString(active?['prompt_id']);
    final queued = <QueuedPromptItem>[];
    final seen = <String>{};
    for (final entry in readList(raw[mainKey])) {
      final map = readMap(entry);
      if (map == null) continue;
      // HTTP GET /prompts 的 queued 由上游 snapshot.queue 拼接（含 inFlight/pendingTurns），
      // 会带上 status=running 的已启动 prompt；这类项不属于排队队列。
      final status = readString(map['status']);
      if (status == 'running' || status == 'steered') continue;
      final item = QueuedPromptItem.fromJson(map);
      if (item.promptId.isEmpty || seen.contains(item.promptId)) continue;
      if (activeId != null && item.promptId == activeId) continue;
      seen.add(item.promptId);
      queued.add(item);
    }
    return QueueSnapshot(
      activePrompt: active,
      queued: List<QueuedPromptItem>.unmodifiable(queued),
      canceledPromptIds: Set<String>.unmodifiable(
        readStringList(raw['canceled_prompt_ids']),
      ),
      raw: raw,
    );
  }

  /// 队列中的 1-based 位置；不在队列返回 null。
  int? positionOf(String promptId) {
    final index = queued.indexWhere((item) => item.promptId == promptId);
    if (index < 0) return null;
    return index + 1;
  }

  QueuedPromptItem? itemOf(String promptId) {
    for (final item in queued) {
      if (item.promptId == promptId) return item;
    }
    return null;
  }
}
