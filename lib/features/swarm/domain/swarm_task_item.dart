/// Swarm 子 agent 任务模型（解析上游 `task` / `task.list` 帧的平铺 TaskState）。
library;

import '../../../l10n/l10n.dart';

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _readString(Object? value) {
  if (value is String) return value.isEmpty ? null : value;
  return null;
}

bool? _readBool(Object? value) {
  if (value is bool) return value;
  return null;
}

int? _readTimestampMs(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  final iso = _readString(value);
  if (iso == null) return null;
  return DateTime.tryParse(iso)?.millisecondsSinceEpoch;
}

Map<String, dynamic> _readMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (key, entry) => MapEntry<String, dynamic>(key.toString(), entry),
    );
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _readMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  final result = <Map<String, dynamic>>[];
  for (final entry in value) {
    if (entry is Map) result.add(_readMap(entry));
  }
  return result;
}

/// 单个子 agent / 后台任务的状态快照。
class SwarmTaskItem {
  const SwarmTaskItem({
    required this.taskId,
    this.kind = 'subagent',
    this.status = 'running',
    this.outcome,
    this.phase,
    this.detached = true,
    this.description,
    this.childAgentId,
    this.parentToolCallId,
    this.swarmIndex,
    this.command,
    this.startedAtMs,
    this.endedAtMs,
    this.resultSummary,
    this.error,
    this.stateReason,
    this.model,
    this.thinking,
    this.raw = const <String, dynamic>{},
  });

  final String taskId;

  /// 上游 `kind`：`'shell' | 'subagent' | 'other'`，默认 `subagent`。
  final String kind;

  /// 上游 `status`：`'running' | 'ended'`。
  final String status;

  /// `'completed' | 'failed' | 'timed_out' | 'killed' | 'lost'`（仅 ended 时有值）。
  final String? outcome;

  /// `'working' | 'suspended'`（仅 running 时有值）。
  final String? phase;
  final bool detached;
  final String? description;
  final String? childAgentId;
  final String? parentToolCallId;
  final int? swarmIndex;
  final String? command;
  final int? startedAtMs;
  final int? endedAtMs;
  final String? resultSummary;
  final String? error;
  final String? stateReason;
  final String? model;
  final String? thinking;

  /// 原始平铺字段，保留未建模字段供任务信息 Tab 展示。
  final Map<String, dynamic> raw;

  /// 终态严格只看 `status == 'ended'`（配合 outcome 只做展示）。
  bool get isEnded => status == 'ended';

  /// 是否仍在运行（非终态）。
  bool get isRunning => !isEnded;

  bool get isSuspended => !isEnded && phase == 'suspended';

  /// 是否属于 Swarm / 子 agent 任务。
  bool get isSubagentLike =>
      kind == 'subagent' || childAgentId != null || swarmIndex != null;

  /// 卡片标题：优先描述，其次命令 / 子 agent id / task id。
  String get displayTitle {
    final desc = description?.trim();
    if (desc != null && desc.isNotEmpty) return desc;
    final cmd = command?.trim();
    if (cmd != null && cmd.isNotEmpty) return cmd;
    final child = childAgentId?.trim();
    if (child != null && child.isNotEmpty) return child;
    return taskId;
  }

  /// 简短类型标签：`#index` 或 kind。
  String kindLabelFor(AppLocalizations l10n) {
    if (swarmIndex != null) return '#$swarmIndex';
    if (kind == 'subagent') return l10n.swarmKindSubagent;
    if (kind == 'shell') return 'Shell';
    return kind;
  }

  String get kindLabel => kindLabelFor(L10n.current);

  String outcomeLabelFor(AppLocalizations l10n) {
    switch (outcome) {
      case 'completed':
        return l10n.swarmOutcomeCompleted;
      case 'failed':
        return l10n.swarmOutcomeFailed;
      case 'timed_out':
        return l10n.swarmOutcomeTimedOut;
      case 'killed':
        return l10n.swarmOutcomeKilled;
      case 'lost':
        return l10n.swarmOutcomeLost;
      case null:
        return l10n.swarmOutcomeEnded;
      default:
        return outcome!;
    }
  }

  String get outcomeLabel => outcomeLabelFor(L10n.current);

  String phaseLabelFor(AppLocalizations l10n) {
    switch (phase) {
      case 'working':
        return l10n.swarmPhaseWorking;
      case 'suspended':
        return l10n.swarmPhaseSuspended;
      case null:
        return '';
      default:
        return phase!;
    }
  }

  String get phaseLabel => phaseLabelFor(L10n.current);

  /// 状态展示文案：运行中 / 挂起中 / 已完成 / 失败 / 已超时 / 已终止。
  String statusLabelFor(AppLocalizations l10n) {
    if (isEnded) return outcomeLabelFor(l10n);
    if (isSuspended) return l10n.swarmStatusSuspended;
    return l10n.swarmStatusRunning;
  }

  String get statusLabel => statusLabelFor(L10n.current);

  /// 是否处于可显示停止按钮的非终态。
  bool get canStop => !isEnded;

  factory SwarmTaskItem.fromJson(Map<String, dynamic> json) {
    final raw = _readMap(json);
    return SwarmTaskItem(
      taskId: _readString(raw['task_id']) ?? _readString(raw['taskId']) ?? '',
      kind: _readString(raw['kind']) ?? 'subagent',
      status: _readString(raw['status']) ?? 'running',
      outcome: _readString(raw['outcome']),
      phase: _readString(raw['phase']),
      detached: _readBool(raw['detached']) ?? true,
      description: _readString(raw['description']),
      childAgentId: _readString(raw['child_agent_id']),
      parentToolCallId: _readString(raw['parent_tool_call_id']),
      swarmIndex: _readInt(raw['swarm_index']),
      command: _readString(raw['command']),
      startedAtMs:
          _readTimestampMs(raw['started_at_ms']) ??
          _readTimestampMs(raw['started_at']),
      endedAtMs:
          _readTimestampMs(raw['ended_at_ms']) ??
          _readTimestampMs(raw['ended_at']),
      resultSummary: _readString(raw['result_summary']),
      error: _readString(raw['error']),
      stateReason: _readString(raw['state_reason']),
      model: _readString(raw['model']),
      thinking: _readString(raw['thinking']),
      raw: Map<String, dynamic>.unmodifiable(raw),
    );
  }

  /// 从 `task.list` 帧解析任务列表（兼容外层包 `tasks` 或直接 `data.tasks`）。
  static List<SwarmTaskItem> fromTaskListFrame(Map<String, dynamic> frame) {
    final raw = _readMap(frame);
    final entries = _readMapList(raw['tasks']);
    final items = <SwarmTaskItem>[];
    for (final entry in entries) {
      final item = SwarmTaskItem.fromJson(entry);
      if (item.taskId.isEmpty) continue;
      items.add(item);
    }
    return items;
  }

  SwarmTaskItem copyWith({
    String? taskId,
    String? kind,
    String? status,
    String? outcome,
    String? phase,
    bool? detached,
    String? description,
    String? childAgentId,
    String? parentToolCallId,
    int? swarmIndex,
    String? command,
    int? startedAtMs,
    int? endedAtMs,
    String? resultSummary,
    String? error,
    String? stateReason,
    String? model,
    String? thinking,
  }) {
    return SwarmTaskItem(
      taskId: taskId ?? this.taskId,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      outcome: outcome ?? this.outcome,
      phase: phase ?? this.phase,
      detached: detached ?? this.detached,
      description: description ?? this.description,
      childAgentId: childAgentId ?? this.childAgentId,
      parentToolCallId: parentToolCallId ?? this.parentToolCallId,
      swarmIndex: swarmIndex ?? this.swarmIndex,
      command: command ?? this.command,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs ?? this.endedAtMs,
      resultSummary: resultSummary ?? this.resultSummary,
      error: error ?? this.error,
      stateReason: stateReason ?? this.stateReason,
      model: model ?? this.model,
      thinking: thinking ?? this.thinking,
      raw: raw,
    );
  }
}
