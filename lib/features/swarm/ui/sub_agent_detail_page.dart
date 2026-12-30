import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../app/ui/spring_segmented.dart';
import '../../../l10n/l10n.dart';
import '../application/swarm_controller.dart';
import '../domain/swarm_output_utils.dart';
import '../domain/swarm_task_item.dart';
import '../domain/swarm_turn_parser.dart';
import 'swarm_card.dart';
import 'swarm_dialogs.dart';

/// 子 agent 详情页（独立路由全屏）。
class SubAgentDetailPage extends StatelessWidget {
  const SubAgentDetailPage({
    super.key,
    required this.controller,
    required this.taskId,
    this.onClose,
    this.initialTab = 0,
  });

  final SwarmController controller;
  final String taskId;
  final VoidCallback? onClose;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: onClose == null
            ? null
            : IconButton(
                key: const Key('sub-agent-detail-close'),
                tooltip: l10n.commonClose,
                icon: const Icon(Icons.arrow_back),
                onPressed: onClose,
              ),
        title: Text(l10n.swarmDetailTitle),
      ),
      body: _SubAgentDetailBody(
        controller: controller,
        taskId: taskId,
        initialTab: initialTab,
      ),
    );
  }
}

/// 子 agent 详情 BottomSheet 形态。
class SubAgentDetailSheet extends StatelessWidget {
  const SubAgentDetailSheet({
    super.key,
    required this.controller,
    required this.taskId,
    this.onClose,
    this.initialTab = 0,
  });

  final SwarmController controller;
  final String taskId;
  final VoidCallback? onClose;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final height = (MediaQuery.of(context).size.height * 0.88).clamp(
      320.0,
      900.0,
    );
    return SafeArea(
      top: false,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: tokens.bgCanvas,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.swarmDetailTitle,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    key: const Key('sub-agent-detail-sheet-close'),
                    tooltip: l10n.commonClose,
                    icon: const Icon(Icons.close, size: 20),
                    onPressed:
                        onClose ?? () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _SubAgentDetailBody(
                controller: controller,
                taskId: taskId,
                initialTab: initialTab,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 弹出子 agent 详情 BottomSheet。
Future<void> showSubAgentDetailSheet(
  BuildContext context, {
  required SwarmController controller,
  required String taskId,
  VoidCallback? onClose,
  int initialTab = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SubAgentDetailSheet(
      controller: controller,
      taskId: taskId,
      initialTab: initialTab,
      onClose: () {
        Navigator.of(sheetContext).maybePop();
        onClose?.call();
      },
    ),
  );
}

class _SubAgentDetailBody extends StatefulWidget {
  const _SubAgentDetailBody({
    required this.controller,
    required this.taskId,
    required this.initialTab,
  });

  final SwarmController controller;
  final String taskId;
  final int initialTab;

  @override
  State<_SubAgentDetailBody> createState() => _SubAgentDetailBodyState();
}

class _SubAgentDetailBodyState extends State<_SubAgentDetailBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _tabIndex = 0;
  bool _turnsRequested = false;
  bool _turnsLoading = false;
  bool _turnsFailed = false;
  List<SwarmTurnPreview>? _turns;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab < 0
          ? 0
          : (widget.initialTab > 2 ? 2 : widget.initialTab),
    );
    _tabIndex = _tabController.index;
    _tabController.addListener(_onTabChanged);
    widget.controller.addListener(_onControllerChanged);
    scheduleMicrotask(() {
      if (!mounted) return;
      unawaited(widget.controller.watchTask(widget.taskId));
    });
    if (_tabController.index == 1) {
      scheduleMicrotask(_maybeLoadTurns);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    final controller = widget.controller;
    final taskId = widget.taskId;
    scheduleMicrotask(() {
      unawaited(controller.unwatchTask(taskId));
    });
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted) return;
    final next = _tabController.index;
    if (next != _tabIndex) {
      setState(() => _tabIndex = next);
    }
    if (next == 1) _maybeLoadTurns();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_tabController.index == 1) _maybeLoadTurns();
  }

  void _maybeLoadTurns() {
    if (!mounted || _turnsRequested || _turnsLoading) return;
    final loader = widget.controller.childTurnsLoader;
    final task = widget.controller.taskOf(widget.taskId);
    final childId = task?.childAgentId;
    if (loader == null || childId == null || childId.isEmpty) return;
    _turnsRequested = true;
    _turnsLoading = true;
    _turnsFailed = false;
    setState(() {});
    unawaited(() async {
      try {
        final raw = await loader(childId);
        if (!mounted) return;
        setState(() {
          _turns = parseSwarmTurns(raw);
          _turnsLoading = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _turnsLoading = false;
          _turnsFailed = true;
        });
      }
    }());
  }

  void _retryTurns() {
    _turnsRequested = false;
    _turnsFailed = false;
    _turns = null;
    setState(() {});
    _maybeLoadTurns();
  }

  Future<void> _handleStop(SwarmTaskItem task) async {
    final confirmed = await showSwarmStopConfirmDialog(
      context,
      taskTitle: task.displayTitle,
    );
    if (!confirmed || !mounted) return;
    await widget.controller.stopTask(task.taskId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final task = controller.taskOf(widget.taskId);
        final tokens = KimiTokens.of(context);
        final l10n = L10n.of(context);
        if (task == null) {
          return Center(
            child: Text(
              l10n.swarmTaskMissing,
              key: const Key('swarm-detail-missing'),
              style: TextStyle(color: tokens.textSecondary),
            ),
          );
        }
        final isStopping = controller.isStopping(widget.taskId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(
                child: _DetailHeader(
                  task: task,
                  controller: controller,
                  isStopping: isStopping,
                  onStop: () => _handleStop(task),
                ),
              ),
            ),
            if (controller.errorMessage != null)
              _DetailBanner(
                key: const Key('swarm-detail-error'),
                color: tokens.danger,
                text: controller.errorMessage!,
              ),
            if (controller.noticeMessage != null)
              _DetailBanner(
                key: const Key('swarm-detail-notice'),
                color: tokens.warning,
                text: controller.noticeMessage!,
              ),
            if (controller.watchError != null)
              _DetailBanner(
                key: const Key('swarm-detail-watch-error'),
                color: tokens.textTertiary,
                text: controller.watchError!,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SpringSegmented<int>(
                key: const Key('swarm-detail-tab-bar'),
                height: 42,
                options: <SegmentOption<int>>[
                  SegmentOption<int>(value: 0, label: l10n.swarmTabOutput),
                  SegmentOption<int>(value: 1, label: l10n.swarmTabTurns),
                  SegmentOption<int>(value: 2, label: l10n.swarmTabInfo),
                ],
                selected: _tabIndex,
                onChanged: (index) {
                  if (_tabController.index != index) {
                    _tabController.animateTo(index);
                  }
                },
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _OutputTab(controller: controller, taskId: widget.taskId),
                  _TurnsTab(
                    task: task,
                    hasLoader: controller.childTurnsLoader != null,
                    turns: _turns,
                    loading: _turnsLoading,
                    failed: _turnsFailed,
                    onRetry: _retryTurns,
                  ),
                  _TaskInfoTab(task: task),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.task,
    required this.controller,
    required this.isStopping,
    required this.onStop,
  });

  final SwarmTaskItem task;
  final SwarmController controller;
  final bool isStopping;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final duration = formatSwarmDuration(
      task.startedAtMs,
      task.endedAtMs,
      controller.clock(),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task.displayTitle,
                  key: const Key('swarm-detail-title'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SwarmStatusBadge(
                key: const Key('swarm-detail-status'),
                task: task,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _InfoChip(label: task.kindLabelFor(l10n), color: tokens.brand),
              if (task.model != null)
                _InfoChip(
                  key: const Key('swarm-detail-model'),
                  label: task.thinking != null
                      ? '${task.model} · ${task.thinking}'
                      : task.model!,
                  color: tokens.textSecondary,
                ),
              if (task.phaseLabelFor(l10n).isNotEmpty && !task.isEnded)
                _InfoChip(
                  label: l10n.swarmPhaseChip(task.phaseLabelFor(l10n)),
                  color: task.isSuspended
                      ? tokens.warning
                      : tokens.textSecondary,
                ),
              if (duration.isNotEmpty)
                _InfoChip(
                  key: const Key('swarm-detail-duration'),
                  label: l10n.swarmDurationChip(duration),
                  color: tokens.textSecondary,
                ),
              _InfoChip(
                label: l10n.swarmStartedChip(
                  formatSwarmClock(task.startedAtMs),
                ),
                color: tokens.textSecondary,
              ),
              if (task.endedAtMs != null)
                _InfoChip(
                  label: l10n.swarmEndedChip(formatSwarmClock(task.endedAtMs)),
                  color: tokens.textSecondary,
                ),
              if (task.swarmIndex != null)
                _InfoChip(
                  label: 'Swarm #${task.swarmIndex}',
                  color: tokens.textSecondary,
                ),
              if (task.childAgentId != null)
                _InfoChip(
                  label: l10n.swarmSubagentIdChip(task.childAgentId!),
                  color: tokens.textSecondary,
                ),
            ],
          ),
          if (task.error != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: tokens.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                task.error!,
                key: const Key('swarm-detail-error-text'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.danger,
                ),
              ),
            ),
          ],
          if (task.isEnded &&
              (task.resultSummary?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.bgMuted,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.swarmResultSummaryTitle(task.outcomeLabelFor(l10n)),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    task.resultSummary!,
                    key: const Key('swarm-detail-result-summary'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (!task.isEnded)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  key: const Key('swarm-detail-stop-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.danger,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(
                    isStopping ? l10n.swarmStopping : l10n.swarmStopSubagent,
                  ),
                  onPressed: isStopping ? null : onStop,
                ),
                OutlinedButton.icon(
                  key: const Key('swarm-background-button'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(l10n.swarmRunInBackground),
                  onPressed: () => controller.backgroundTask(task.taskId),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DetailBanner extends StatelessWidget {
  const _DetailBanner({super.key, required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}

class _OutputTab extends StatefulWidget {
  const _OutputTab({required this.controller, required this.taskId});

  final SwarmController controller;
  final String taskId;

  @override
  State<_OutputTab> createState() => _OutputTabState();
}

class _OutputTabState extends State<_OutputTab> {
  final ScrollController _scrollController = ScrollController();
  int _lastLength = -1;
  bool _stickToBottom = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.controller.addListener(_onControllerUpdate);
    _lastLength = widget.controller.outputOf(widget.taskId).length;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdate);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _stickToBottom = position.pixels >= position.maxScrollExtent - 24;
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    final length = widget.controller.outputOf(widget.taskId).length;
    if (length != _lastLength) {
      _lastLength = length;
      _scheduleScroll();
    }
  }

  void _scheduleScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients || !_stickToBottom) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final output = widget.controller.outputOf(widget.taskId);
        final offset = widget.controller.outputOffsetOf(widget.taskId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: output.isEmpty
                  ? Center(
                      child: Text(
                        l10n.swarmNoOutput,
                        key: const Key('swarm-output-empty'),
                        style: TextStyle(color: tokens.textTertiary),
                      ),
                    )
                  : Container(
                      margin: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens.codeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: SingleChildScrollView(
                        key: const Key('swarm-output-scroll'),
                        controller: _scrollController,
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: double.infinity,
                          child: SelectableText(
                            output,
                            key: const Key('swarm-output-text'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                              height: 1.4,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                l10n.swarmReadOffset(offset),
                key: const Key('swarm-output-offset'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TurnsTab extends StatelessWidget {
  const _TurnsTab({
    required this.task,
    required this.hasLoader,
    required this.turns,
    required this.loading,
    required this.failed,
    required this.onRetry,
  });

  final SwarmTaskItem task;
  final bool hasLoader;
  final List<SwarmTurnPreview>? turns;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    if (loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.swarmTurnsLoading,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    if (failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.swarmTurnsEmpty,
              key: const Key('swarm-turns-empty'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('swarm-turns-retry'),
              onPressed: onRetry,
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }
    final childId = task.childAgentId;
    final list = turns ?? const <SwarmTurnPreview>[];
    if (!hasLoader || childId == null || childId.isEmpty || list.isEmpty) {
      return Center(
        child: Text(
          l10n.swarmTurnsEmpty,
          key: const Key('swarm-turns-empty'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: tokens.textSecondary,
          ),
        ),
      );
    }
    return ListView.separated(
      key: const Key('swarm-turns-list'),
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final turn = list[index];
        return Container(
          key: Key('swarm-turn-${turn.turnId}'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tokens.bgElevated,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.swarmTurnHeader(
                  turn.status != null ? ' · ${turn.status}' : '',
                  (turn.ordinal ?? index) + 1,
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
              if (turn.userText.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.swarmRoleUser,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(turn.userText, style: theme.textTheme.bodySmall),
              ],
              if (turn.assistantText.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.swarmRoleAssistant,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(turn.assistantText, style: theme.textTheme.bodySmall),
              ],
              if (turn.isEmpty)
                Text(
                  l10n.swarmTurnEmpty,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textTertiary,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TaskInfoTab extends StatelessWidget {
  const _TaskInfoTab({required this.task});

  final SwarmTaskItem task;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final raw = task.raw;
    final rows = <(String, String)>[
      ('task_id', task.taskId),
      ('kind', task.kind),
      ('status', task.status),
      ('outcome', task.outcome ?? '--'),
      ('phase', task.phase ?? '--'),
      ('child_agent_id', task.childAgentId ?? '--'),
      ('parent_tool_call_id', task.parentToolCallId ?? '--'),
      ('swarm_index', task.swarmIndex?.toString() ?? '--'),
      ('detached', task.detached.toString()),
      ('model', task.model ?? '--'),
      ('thinking', task.thinking ?? '--'),
      ('state_reason', task.stateReason ?? '--'),
      ('error', task.error ?? '--'),
      (
        'started_at',
        raw['started_at']?.toString() ?? (task.startedAtMs?.toString() ?? '--'),
      ),
      (
        'ended_at',
        raw['ended_at']?.toString() ?? (task.endedAtMs?.toString() ?? '--'),
      ),
      ('result_summary', task.resultSummary ?? '--'),
      ('command', task.command ?? '--'),
      ('description', task.description ?? '--'),
    ];
    return ListView.separated(
      key: const Key('swarm-info-list'),
      padding: const EdgeInsets.all(12),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final row = rows[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.bgMuted,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 130,
                child: Text(
                  row.$1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textTertiary,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText(
                  row.$2,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textPrimary,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
