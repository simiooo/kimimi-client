import 'dart:math' as math;

import '../../../l10n/l10n.dart';
import 'json_read.dart';

/// 上下文 8 类角色元数据（§7.3(D) 官方 `inspector.role` 精确命名）。
class ContextRoleDescriptor {
  const ContextRoleDescriptor({required this.roleKey, required this.colorTag});

  final String roleKey;

  /// 官方角色名称（按当前界面语言动态解析）。
  String get label => contextRoleLabel(roleKey);

  /// 色板 tag（对应 §7.3(D) 8 类颜色 token）。
  final String colorTag;
}

String contextRoleLabel(String roleKey) {
  final l10n = L10n.current;
  switch (roleKey) {
    case 'system':
      return l10n.chatContextRoleSystem;
    case 'definition':
      return l10n.chatContextRoleDefinition;
    case 'user':
      return l10n.chatContextRoleUser;
    case 'reminder':
      return l10n.chatContextRoleReminder;
    case 'skill':
      return l10n.chatContextRoleSkill;
    case 'assistant':
      return l10n.chatContextRoleAssistant;
    case 'tool':
      return l10n.chatContextRoleTool;
    case 'compaction':
      return l10n.chatContextRoleCompaction;
    default:
      return l10n.chatContextRoleOther;
  }
}

const Map<String, ContextRoleDescriptor> contextRoleDescriptors = {
  'system': ContextRoleDescriptor(roleKey: 'system', colorTag: 'system'),
  'definition': ContextRoleDescriptor(
    roleKey: 'definition',
    colorTag: 'definition',
  ),
  'user': ContextRoleDescriptor(roleKey: 'user', colorTag: 'user'),
  'reminder': ContextRoleDescriptor(roleKey: 'reminder', colorTag: 'reminder'),
  'skill': ContextRoleDescriptor(roleKey: 'skill', colorTag: 'skill'),
  'assistant': ContextRoleDescriptor(
    roleKey: 'assistant',
    colorTag: 'assistant',
  ),
  'tool': ContextRoleDescriptor(roleKey: 'tool', colorTag: 'tool'),
  'compaction': ContextRoleDescriptor(
    roleKey: 'compaction',
    colorTag: 'compaction',
  ),
};

ContextRoleDescriptor contextRoleDescriptorOf(String role) {
  final known = contextRoleDescriptors[role];
  if (known != null) return known;
  return ContextRoleDescriptor(
    roleKey: role.isEmpty ? 'other' : role,
    colorTag: 'unknown',
  );
}

/// 上下文角色构成段（`context/summary` 的 `groups[]` 一项）。
class ContextSegment {
  const ContextSegment({
    required this.roleKey,
    required this.label,
    required this.tokens,
    required this.colorTag,
    this.count,
  });

  final String roleKey;
  final String label;
  final int tokens;
  final String colorTag;
  final int? count;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'role': roleKey,
      'label': label,
      'tokens': tokens,
      'color_tag': colorTag,
      if (count != null) 'count': count,
    };
  }
}

/// 上下文占用模型（§7.3(D)）。
///
/// 数据来源：
/// - WS `context` 帧：`{context_tokens, max_context_tokens?}` → [ContextUsage.fromWsContext]；
/// - `GET /sessions/{sid}/context/summary` 响应（上游 `contextSummarySchema`）：
///   `{session_id, agent_id, captured_at, model?, tokens:{used, max?},
///   groups:[{role, count, tokens}]}` → [ContextUsage.fromSummaryJson]。
class ContextUsage {
  const ContextUsage({
    required this.usedTokens,
    required this.maxTokens,
    required this.percentage,
    required this.segments,
    required this.freeTokens,
    required this.autoCompactBufferTokens,
    required this.autoCompactThresholdTokens,
    this.remainingTokens = 0,
    this.model,
    this.capturedAtMs,
    this.rawSummary = const <String, dynamic>{},
  });

  final int usedTokens;

  /// 上下文窗口上限；`<= 0` 表示未知（仅显示已用 token，不算百分比）。
  final int maxTokens;

  /// `0..100`，按官方 `pct = min(100, max(0, ceil(used / max * 100)))`。
  final int percentage;
  final List<ContextSegment> segments;

  /// 自动压缩触发前可用空间 `max(0, autoCompactThreshold - used)`。
  final int freeTokens;

  /// 自动压缩缓冲区 `max(0, max - autoCompactThreshold)`。
  final int autoCompactBufferTokens;

  /// 自动压缩触发阈值 `min(ceil(max * triggerRatio), reservedThreshold)`。
  final int autoCompactThresholdTokens;

  /// 距窗口上限的剩余 `max(0, max - used)`。
  final int remainingTokens;
  final String? model;
  final int? capturedAtMs;
  final Map<String, dynamic> rawSummary;

  bool get hasMax => maxTokens > 0;

  factory ContextUsage.fromWsContext(
    Map<String, dynamic> frame, {
    Map<String, dynamic>? loopControl,
  }) {
    final raw = readMap(frame) ?? const <String, dynamic>{};
    final used = readInt(raw['context_tokens']) ?? readInt(raw['used']) ?? 0;
    final max =
        readInt(raw['max_context_tokens']) ??
        readInt(raw['max']) ??
        readInt(raw['maxTokens']) ??
        0;
    return _build(
      used: used,
      max: max,
      segments: const <ContextSegment>[],
      rawSummary: raw,
      model: readString(raw['model']),
      capturedAtMs: readTimestampMs(
        raw['captured_at'] ?? raw['event_created_at'],
      ),
      loopControl: loopControl,
    );
  }

  factory ContextUsage.fromSummaryJson(
    Map<String, dynamic> summary, {
    int? maxContextTokens,
    Map<String, dynamic>? loopControl,
  }) {
    final raw = readMap(summary) ?? const <String, dynamic>{};
    final tokens = readMap(raw['tokens']);
    final used =
        readInt(tokens?['used']) ??
        readInt(raw['used']) ??
        readInt(raw['context_tokens']) ??
        0;
    final max =
        readInt(tokens?['max']) ??
        maxContextTokens ??
        readInt(raw['max_context_tokens']) ??
        0;
    final segments = <ContextSegment>[];
    for (final entry in readList(raw['groups'])) {
      final group = readMap(entry);
      if (group == null) continue;
      final role = readString(group['role']) ?? '';
      final descriptor = contextRoleDescriptorOf(role);
      segments.add(
        ContextSegment(
          roleKey: descriptor.roleKey,
          label: descriptor.label,
          tokens: readInt(group['tokens']) ?? 0,
          count: readInt(group['count']),
          colorTag: descriptor.colorTag,
        ),
      );
    }
    return _build(
      used: used,
      max: max,
      segments: segments,
      rawSummary: raw,
      model: readString(raw['model']),
      capturedAtMs: readInt(raw['captured_at']),
      loopControl: loopControl,
    );
  }

  /// 逐条移植官方 `resolveContextWindowCapacity`（§7.3(D)(2)）。
  ///
  /// `loopControl` 兼容驼峰与蛇形键：
  /// - `compaction_trigger_ratio` / `compactionTriggerRatio`（合法区间 0.5–0.99，默认 0.85）
  /// - `reserved_context_size` / `reservedContextSize`（默认 50_000）
  static ContextUsage _build({
    required int used,
    required int max,
    required List<ContextSegment> segments,
    required Map<String, dynamic> rawSummary,
    String? model,
    int? capturedAtMs,
    Map<String, dynamic>? loopControl,
  }) {
    final safeUsed = used < 0 ? 0 : used;
    final safeMax = max < 0 ? 0 : max;
    var ratio =
        readDouble(
          loopControl?['compaction_trigger_ratio'] ??
              loopControl?['compactionTriggerRatio'],
        ) ??
        0.85;
    if (ratio < 0.5 || ratio > 0.99) ratio = 0.85;
    final reservedSize =
        readInt(
          loopControl?['reserved_context_size'] ??
              loopControl?['reservedContextSize'],
        ) ??
        50000;

    var threshold = 0;
    var buffer = 0;
    if (safeMax > 0) {
      final ratioThreshold = (safeMax * ratio).ceil();
      final reservedThreshold = (reservedSize > 0 && reservedSize < safeMax)
          ? safeMax - reservedSize
          : safeMax;
      threshold = math.min(ratioThreshold, reservedThreshold);
      buffer = math.max(0, safeMax - threshold);
    }
    final freeTokens = math.max(0, threshold - safeUsed);
    final remaining = math.max(0, safeMax - safeUsed);
    final pct = safeMax > 0
        ? ((safeUsed * 100 + safeMax - 1) ~/ safeMax).clamp(0, 100)
        : 0;
    return ContextUsage(
      usedTokens: safeUsed,
      maxTokens: safeMax,
      percentage: pct,
      segments: List<ContextSegment>.unmodifiable(segments),
      freeTokens: freeTokens,
      autoCompactBufferTokens: buffer,
      autoCompactThresholdTokens: threshold,
      remainingTokens: remaining,
      model: model,
      capturedAtMs: capturedAtMs,
      rawSummary: rawSummary,
    );
  }
}

/// `context/items` 分页单条模型（上游 `contextItemSummarySchema`）。
class ContextBucketItem {
  const ContextBucketItem({
    required this.id,
    required this.role,
    required this.preview,
    required this.tokens,
    required this.hasMedia,
    this.segment,
    this.name,
    this.sequence,
    this.raw = const <String, dynamic>{},
  });

  final String id;
  final String role;

  /// `thinking` | `reply` | `tool_call` | null。
  final String? segment;
  final String? name;
  final int? sequence;
  final String preview;
  final int tokens;
  final bool hasMedia;
  final Map<String, dynamic> raw;

  factory ContextBucketItem.fromJson(Map<String, dynamic> json) {
    final raw = readMap(json) ?? const <String, dynamic>{};
    return ContextBucketItem(
      id: readString(raw['id']) ?? readString(raw['item_id']) ?? '',
      role: readString(raw['role']) ?? 'unknown',
      segment: readString(raw['segment']),
      name: readString(raw['name']),
      sequence: readInt(raw['sequence']),
      preview: readString(raw['preview']) ?? '',
      tokens: readInt(raw['tokens']) ?? 0,
      hasMedia: readBool(raw['has_media'] ?? raw['hasMedia']) ?? false,
      raw: raw,
    );
  }

  /// 从 `GET /context/items` 响应解析列表（`items[]` 或 `tools[]`）。
  static List<ContextBucketItem> listFromItemsResponse(
    Map<String, dynamic> response, {
    bool tools = false,
  }) {
    final raw = readMap(response) ?? const <String, dynamic>{};
    final list = readList(raw[tools ? 'tools' : 'items']);
    final result = <ContextBucketItem>[];
    for (final entry in list) {
      final map = readMap(entry);
      if (map == null) continue;
      result.add(ContextBucketItem.fromJson(map));
    }
    return List<ContextBucketItem>.unmodifiable(result);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      ...raw,
      'id': id,
      'role': role,
      if (segment != null) 'segment': segment,
      if (name != null) 'name': name,
      if (sequence != null) 'sequence': sequence,
      'preview': preview,
      'tokens': tokens,
      'has_media': hasMedia,
    };
  }
}

/// 与官方 `formatTokens.ts` 一致的 1024 进制紧凑格式化（`1M`、`3.6k`、`100k`）。
String formatContextTokensCompact(int tokens) {
  if (tokens <= 0) return '0';
  const m = 1024 * 1024;
  if (tokens >= m) return '${_trimOneDecimal(tokens / m)}M';
  if (tokens >= 1024) {
    final k = tokens / 1024;
    return '${k >= 100 ? k.round().toString() : _trimOneDecimal(k)}k';
  }
  return '$tokens';
}

String _trimOneDecimal(num value) {
  final s = value.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// 官方 `formatTokenEstimate`：`~3.6k`，0 时返回 `'0'`。
String formatContextTokenEstimate(int tokens) {
  if (tokens <= 0) return '0';
  return '~${formatContextTokensCompact(tokens)}';
}

/// 官方 `formatTokenShare`：`0.1%` 以下且大于 0 显示 `<0.1%`，其余保留 1 位小数。
String formatContextTokenShare(int tokens, int maxTokens) {
  final pct = maxTokens > 0 ? (tokens / maxTokens) * 100 : 0.0;
  if (pct > 0 && pct < 0.1) return '<0.1%';
  return '${pct.toStringAsFixed(1)}%';
}

enum ContextBarPartKind { group, free, buffer }

/// 上下文构成条单段（已解析像素宽度，保证总宽不超过可用宽度）。
class ContextBarPart {
  const ContextBarPart({required this.kind, required this.width, this.segment});

  final ContextBarPartKind kind;
  final double width;
  final ContextSegment? segment;
}

/// 复刻官方 `ContextComposition.vue` 分段条布局：
/// - 各角色段宽 `tokens / scale`，最小 4px；
/// - 可用空间段填充剩余空间；
/// - 自动压缩缓冲段位于右端、斜纹填充，`barFreeTokens` 为 0 时吸收尾部余量。
List<ContextBarPart> resolveContextBarParts(
  ContextUsage usage, {
  required double maxWidth,
  double gap = 2,
  double minGroupWidth = 4,
  double minBufferWidth = 2,
}) {
  if (maxWidth <= 0) return const <ContextBarPart>[];
  final groups = usage.segments
      .where((s) => s.tokens > 0)
      .toList(growable: false);
  final sumGroupTokens = groups.fold<int>(0, (sum, s) => sum + s.tokens);

  if (!usage.hasMax) {
    final scale = sumGroupTokens > 0 ? sumGroupTokens : 1;
    final gapTotal = gap * (groups.isEmpty ? 0 : groups.length - 1);
    final avail = math.max(0.0, maxWidth - gapTotal);
    return <ContextBarPart>[
      for (final s in groups)
        ContextBarPart(
          kind: ContextBarPartKind.group,
          width: avail * (s.tokens / scale),
          segment: s,
        ),
    ];
  }

  final max = usage.maxTokens;
  final groupSum = math.max(sumGroupTokens, 0);
  final unallocated = math.max(0, max - math.max(usage.usedTokens, groupSum));
  final barBufferTokens = math.min(usage.autoCompactBufferTokens, unallocated);
  final barFreeTokens = math.max(0, unallocated - barBufferTokens);

  final parts =
      <
        ({
          ContextBarPartKind kind,
          ContextSegment? segment,
          double ideal,
          bool flexible,
        })
      >[];
  for (final s in groups) {
    parts.add((
      kind: ContextBarPartKind.group,
      segment: s,
      ideal: s.tokens / max * maxWidth,
      flexible: false,
    ));
  }
  if (barFreeTokens > 0) {
    parts.add((
      kind: ContextBarPartKind.free,
      segment: null,
      ideal: barFreeTokens / max * maxWidth,
      flexible: true,
    ));
  }
  if (barBufferTokens > 0) {
    parts.add((
      kind: ContextBarPartKind.buffer,
      segment: null,
      ideal: barBufferTokens / max * maxWidth,
      flexible: barFreeTokens <= 0,
    ));
  }
  if (parts.isEmpty) {
    return <ContextBarPart>[
      ContextBarPart(kind: ContextBarPartKind.free, width: maxWidth),
    ];
  }

  final gapTotal = gap * (parts.length - 1);
  final avail = math.max(0.0, maxWidth - gapTotal);
  final widths = List<double>.filled(parts.length, 0);
  var fixedSum = 0.0;
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].flexible) continue;
    final minW = parts[i].kind == ContextBarPartKind.buffer
        ? minBufferWidth
        : minGroupWidth;
    widths[i] = math.max(minW, parts[i].ideal).toDouble();
    fixedSum += widths[i];
  }
  if (fixedSum >= avail && fixedSum > 0) {
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].flexible) continue;
      widths[i] = widths[i] / fixedSum * avail;
    }
    fixedSum = avail;
  }
  final remainder = math.max(0.0, avail - fixedSum);
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].flexible) {
      widths[i] = remainder;
    }
  }
  return <ContextBarPart>[
    for (var i = 0; i < parts.length; i++)
      ContextBarPart(
        kind: parts[i].kind,
        width: widths[i].clamp(0.0, maxWidth),
        segment: parts[i].segment,
      ),
  ];
}
