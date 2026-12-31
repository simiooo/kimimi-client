import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../app/ui/status_breath_dot.dart';
import '../../../l10n/l10n.dart';
import '../../swarm/application/swarm_controller.dart';
import '../../swarm/domain/swarm_task_item.dart';
import '../../swarm/ui/sub_agent_detail_page.dart';
import '../../swarm/ui/swarm_panel.dart';
import '../domain/conversation_domain.dart';
import '../domain/json_read.dart';

/// 运行中的后台 Bash 任务摘要（只承载真实可推导字段，不编造任务名）。
class BackgroundBashTaskInfo {
  const BackgroundBashTaskInfo({
    required this.id,
    required this.summary,
    this.description,
    this.status = 'running',
    this.startedAtMs,
  });

  /// 上游 `task_id`；时间线派生时回退为工具调用 item_id。
  final String id;

  /// 命令首行或描述（展示主文案）。
  final String summary;

  /// 上游任务描述（与命令不同时才展示）。
  final String? description;

  /// `running` | `ended`（仅运行中任务会进入悬浮胶囊）。
  final String status;

  final int? startedAtMs;

  bool get isRunning => status.isEmpty || status == 'running';
}

int _compareByStartedAt(BackgroundBashTaskInfo a, BackgroundBashTaskInfo b) {
  final aMs = a.startedAtMs;
  final bMs = b.startedAtMs;
  if (aMs == null && bMs == null) return 0;
  if (aMs == null) return 1;
  if (bMs == null) return -1;
  return aMs.compareTo(bMs);
}

const Set<String> _bashToolNames = <String>{
  'bash',
  'shell',
  'exec',
  'terminal',
  'runcommand',
};

String _normalizeToolName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[_\-\s]'), '');

String _firstLine(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return '';
  final index = trimmed.indexOf('\n');
  final line = index < 0 ? trimmed : trimmed.substring(0, index);
  return line.trim();
}

int? _parseTimestampMs(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  return DateTime.tryParse(trimmed)?.millisecondsSinceEpoch;
}

/// 从上游 `task.list` / `task` 帧维护的 [SwarmTaskItem] 列表派生运行中的
/// 后台 Bash 任务（`kind == 'shell'` 且未进入终态）。
List<BackgroundBashTaskInfo> backgroundBashTasksFromTaskStates(
  Iterable<SwarmTaskItem> tasks,
) {
  final result = <BackgroundBashTaskInfo>[];
  final seen = <String>{};
  for (final task in tasks) {
    if (task.kind != 'shell' && task.kind != 'bash') continue;
    if (!task.isRunning) continue;
    if (!seen.add(task.taskId)) continue;
    final command = _firstLine(task.command ?? '');
    final description = task.description?.trim() ?? '';
    final summary = command.isNotEmpty
        ? command
        : description.isNotEmpty
        ? description
        : task.taskId;
    result.add(
      BackgroundBashTaskInfo(
        id: task.taskId,
        summary: summary,
        description: description.isNotEmpty && description != summary
            ? description
            : null,
        status: task.status,
        startedAtMs: task.startedAtMs,
      ),
    );
  }
  result.sort(_compareByStartedAt);
  return List<BackgroundBashTaskInfo>.unmodifiable(result);
}

/// 从会话时间线派生仍在运行的后台 Bash 任务。
///
/// 识别规则：工具为 Bash/Shell 类、输入参数 `run_in_background == true`、
/// 未处于待审批阶段、工具调用本身未失败/中断，且未出现匹配的完成通知。
List<BackgroundBashTaskInfo> backgroundBashTasksFromTimeline(
  ConversationState state,
) {
  final completedTaskIds = <String>{};
  final started = <BackgroundBashTaskInfo>[];
  final indexById = <String, int>{};
  for (final turn in state.turns) {
    for (final item in turn.items) {
      if (item is NotificationItem) {
        final id = _notificationTaskId(item);
        if (id != null) completedTaskIds.add(id);
        continue;
      }
      if (item is! ToolCallItem) continue;
      if (!_bashToolNames.contains(_normalizeToolName(item.name))) continue;
      if (item.stage == 'awaiting_approval') continue;
      if (item.isError) continue;
      if (item.outcome == 'failed' || item.outcome == 'interrupted') continue;
      final input = _toolInputMap(item);
      if (!_isRunInBackground(input, item.fields)) continue;
      final taskId = _toolTaskId(item);
      final id = taskId != null && taskId.isNotEmpty
          ? taskId
          : 'tool:${item.itemId}';
      final command = _firstLine(
        readString(input?['command']) ??
            readString(item.fields?['command']) ??
            '',
      );
      final description =
          readString(input?['description']) ??
          readString(item.fields?['description']) ??
          '';
      final summary = command.isNotEmpty
          ? command
          : description.isNotEmpty
          ? description
          : id;
      final info = BackgroundBashTaskInfo(
        id: id,
        summary: summary,
        description: description.isNotEmpty && description != summary
            ? description
            : null,
        status: 'running',
        startedAtMs: _parseTimestampMs(item.startedAt),
      );
      final existing = indexById[id];
      if (existing != null) {
        started[existing] = info;
      } else {
        indexById[id] = started.length;
        started.add(info);
      }
    }
  }
  final running = <BackgroundBashTaskInfo>[
    for (final task in started)
      if (!completedTaskIds.contains(task.id)) task,
  ];
  running.sort(_compareByStartedAt);
  return List<BackgroundBashTaskInfo>.unmodifiable(running);
}

/// 组合派生：有上游 task 事件（`taskStates` 非空）时以任务状态为准，
/// 否则回退到会话时间线推导。
List<BackgroundBashTaskInfo> deriveBackgroundBashTasks({
  ConversationState? state,
  Iterable<SwarmTaskItem> taskStates = const <SwarmTaskItem>[],
}) {
  final fromTasks = backgroundBashTasksFromTaskStates(taskStates);
  if (fromTasks.isNotEmpty) return fromTasks;
  final hasTaskEvents = taskStates.isNotEmpty;
  if (hasTaskEvents || state == null) {
    return const <BackgroundBashTaskInfo>[];
  }
  return backgroundBashTasksFromTimeline(state);
}

String? _notificationTaskId(NotificationItem item) {
  final direct = item.taskId?.trim() ?? '';
  if (direct.isNotEmpty) return direct;
  final source = item.source;
  final sourceId = readString(source['id'])?.trim() ?? '';
  final sourceKind = readString(source['kind']);
  if (sourceKind == 'background_task' && sourceId.isNotEmpty) return sourceId;
  if (item.notificationType.startsWith('task') && sourceId.isNotEmpty) {
    return sourceId;
  }
  return null;
}

Map<String, dynamic>? _toolInputMap(ToolCallItem item) {
  final parsed = _asStringKeyMap(item.input);
  if (parsed != null) return parsed;
  final text = item.inputText.trim();
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    final map = _asStringKeyMap(decoded);
    if (map != null) return map;
  } catch (_) {}
  final match = RegExp(
    r'"command"\s*:\s*"((?:\\.|[^"\\])*)"',
    dotAll: true,
  ).firstMatch(text);
  if (match != null) {
    try {
      final command = jsonDecode('"${match.group(1)}"');
      if (command is String) {
        return <String, dynamic>{'command': command};
      }
    } catch (_) {}
  }
  return null;
}

Map<String, dynamic>? _asStringKeyMap(Object? value) {
  if (value is! Map) return null;
  return value.map((key, entry) => MapEntry<String, dynamic>('$key', entry));
}

bool _isRunInBackground(
  Map<String, dynamic>? input,
  Map<String, dynamic>? fields,
) {
  final direct =
      _readBoolFlag(input?['run_in_background']) ??
      _readBoolFlag(input?['runInBackground']) ??
      _readBoolFlag(fields?['run_in_background']) ??
      _readBoolFlag(fields?['runInBackground']);
  if (direct != null) return direct;
  final nested = _asStringKeyMap(fields?['input']);
  return _readBoolFlag(nested?['run_in_background']) ??
      _readBoolFlag(nested?['runInBackground']) ??
      false;
}

bool? _readBoolFlag(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
  return null;
}

String? _toolTaskId(ToolCallItem item) {
  final explicit = item.effectiveTaskId?.trim() ?? '';
  if (explicit.isNotEmpty) return explicit;
  final match = RegExp(r'task_id\s*[:=]\s*([A-Za-z0-9_\-]+)')
      .firstMatch(item.output);
  final id = match?.group(1)?.trim() ?? '';
  return id.isEmpty ? null : id;
}

/// 底部后台任务 / 子代理呼吸灯胶囊组。
class ChatWorkActivityPills extends StatelessWidget {
  const ChatWorkActivityPills({
    super.key,
    this.backgroundTaskCount = 0,
    this.backgroundTasks = const <BackgroundBashTaskInfo>[],
    this.onStopBackgroundTask,
    this.swarmActiveCount = 0,
    this.onOpenSwarm,
    this.swarmController,
    this.clock,
  });

  /// 后台任务总数（可能大于 [backgroundTasks] 明细数，例如仅有计数）。
  final int backgroundTaskCount;

  /// 可展示的后台 Bash 任务明细。
  final List<BackgroundBashTaskInfo> backgroundTasks;

  /// 单任务停止回调；为空时仅信息查看。
  final Future<void> Function(String taskId)? onStopBackgroundTask;

  /// 活跃子代理数量。
  final int swarmActiveCount;

  /// 打开子代理面板回调；为空时内嵌 SwarmPanel 弹层。
  final VoidCallback? onOpenSwarm;

  /// 内嵌 SwarmPanel 时使用。
  final SwarmController? swarmController;

  final DateTime Function()? clock;

  int get _backgroundCount => backgroundTaskCount > backgroundTasks.length
      ? backgroundTaskCount
      : backgroundTasks.length;

  @override
  Widget build(BuildContext context) {
    final hasBackground = _backgroundCount > 0;
    final hasSwarm = swarmActiveCount > 0;
    if (!hasBackground && !hasSwarm) return const SizedBox.shrink();
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        if (hasBackground)
          _WorkActivityPill(
            key: const ValueKey('chat-bg-tasks-pill'),
            dotColor: tokens.brand,
            label: l10n.chatBgTasksPill(_backgroundCount),
            onTap: () => unawaited(_openBackgroundTasksSheet(context)),
          ),
        if (hasSwarm)
          _WorkActivityPill(
            key: const ValueKey('chat-swarm-pill'),
            dotColor: tokens.brand,
            label: l10n.chatSwarmPill(swarmActiveCount),
            onTap: () {
              final callback = onOpenSwarm;
              if (callback != null) {
                callback();
              } else {
                unawaited(_openSwarmSheet(context));
              }
            },
          ),
      ],
    );
  }

  Future<void> _openBackgroundTasksSheet(BuildContext context) async {
    final l10n = L10n.of(context);
    final nowMs = (clock?.call() ?? DateTime.now()).millisecondsSinceEpoch;
    await showGentleSheet<void>(
      context,
      titleRow: Text(l10n.chatBgTasksSheetTitle),
      child: _BackgroundBashTasksSheet(
        tasks: backgroundTasks,
        totalCount: _backgroundCount,
        nowMs: nowMs,
        onStopTask: onStopBackgroundTask,
      ),
    );
  }

  Future<void> _openSwarmSheet(BuildContext context) async {
    final swarm = swarmController;
    await showGentleSheet<void>(
      context,
      titleRow: Text(L10n.of(context).routeToolSubtasks),
      child: SizedBox(
        height: 380,
        child: swarm == null
            ? const SwarmPanel()
            : SwarmPanel(
                controller: swarm,
                onOpenTaskDetail: (task) {
                  Navigator.of(context).maybePop();
                  Navigator.of(context, rootNavigator: true).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => SubAgentDetailPage(
                        controller: swarm,
                        taskId: task.taskId,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _WorkActivityPill extends StatelessWidget {
  const _WorkActivityPill({
    super.key,
    required this.dotColor,
    required this.label,
    required this.onTap,
  });

  final Color dotColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tokens.bgElevated,
          shape: const StadiumBorder(),
          shadows: kFloatingSoftShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  StatusBreathDot(size: 6, color: dotColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 14,
                    color: tokens.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackgroundBashTasksSheet extends StatefulWidget {
  const _BackgroundBashTasksSheet({
    required this.tasks,
    required this.totalCount,
    required this.nowMs,
    this.onStopTask,
  });

  final List<BackgroundBashTaskInfo> tasks;
  final int totalCount;
  final int nowMs;
  final Future<void> Function(String taskId)? onStopTask;

  @override
  State<_BackgroundBashTasksSheet> createState() =>
      _BackgroundBashTasksSheetState();
}

class _BackgroundBashTasksSheetState extends State<_BackgroundBashTasksSheet> {
  final Set<String> _stopping = <String>{};

  Future<void> _stop(String taskId) async {
    final callback = widget.onStopTask;
    if (callback == null || _stopping.contains(taskId)) return;
    setState(() => _stopping.add(taskId));
    try {
      await callback(taskId);
    } catch (_) {
      if (mounted) setState(() => _stopping.remove(taskId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final tasks = widget.tasks;
    final extraCount = widget.totalCount > tasks.length
        ? widget.totalCount - tasks.length
        : 0;
    if (tasks.isEmpty && widget.totalCount <= 0) {
      return Padding(
        key: const ValueKey('chat-bg-tasks-sheet'),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          l10n.chatBgTasksEmpty,
          style: theme.textTheme.bodySmall?.copyWith(
            color: tokens.textTertiary,
          ),
        ),
      );
    }
    return Column(
      key: const ValueKey('chat-bg-tasks-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final task in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              key: ValueKey('chat-bg-task-${task.id}'),
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusLg),
              ),
              child: Row(
                children: <Widget>[
                  StatusBreathDot(size: 6, color: tokens.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          task.summary,
                          key: ValueKey('chat-bg-task-summary-${task.id}'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (task.description != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              task.description!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: tokens.textTertiary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitle(task, l10n),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: tokens.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onStopTask != null)
                    TextButton(
                      key: ValueKey('chat-bg-task-stop-${task.id}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _stopping.contains(task.id)
                          ? null
                          : () => unawaited(_stop(task.id)),
                      child: Text(
                        _stopping.contains(task.id)
                            ? l10n.chatBgTaskStopping
                            : l10n.chatBgTaskStop,
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (extraCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              l10n.chatBgTaskCountOnly(extraCount),
              style: theme.textTheme.labelSmall?.copyWith(
                color: tokens.textTertiary,
              ),
            ),
          ),
      ],
    );
  }

  String _subtitle(BackgroundBashTaskInfo task, AppLocalizations l10n) {
    final status = task.isRunning
        ? l10n.chatBgTaskRunning
        : l10n.swarmOutcomeEnded; // 非运行任务不会进入胶囊，仅防御性兜底。
    final startedAt = task.startedAtMs;
    if (startedAt == null) return status;
    final elapsed = widget.nowMs - startedAt;
    if (elapsed < 0) return status;
    final label = formatDurationLabel(elapsed);
    if (label == null) return status;
    return '$status · ${l10n.chatBgTaskDuration(label)}';
  }
}
