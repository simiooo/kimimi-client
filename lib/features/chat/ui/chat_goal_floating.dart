import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_read.dart';
import '../domain/timeline_projection.dart';
import 'chat_models.dart';

/// 悬浮目标（Goal）组件：无外描边、无阴影、单色图标与文字同色、左侧收缩胶囊。
/// 默认收缩态显示目标摘要、状态与暂停/恢复/取消快捷操作；
/// 点击目标文字展开详情模式查看完整目标、完成标准与用量统计并折叠。
class ChatGoalFloatingWidget extends StatefulWidget {
  const ChatGoalFloatingWidget({
    super.key,
    required this.goal,
    this.onGoalControl,
  });

  final Map<String, dynamic> goal;
  final ValueChanged<String>? onGoalControl;

  @override
  State<ChatGoalFloatingWidget> createState() => _ChatGoalFloatingWidgetState();
}

class _ChatGoalFloatingWidgetState extends State<ChatGoalFloatingWidget> {
  bool _expanded = false;

  String _statusLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'active':
      case 'running':
        return l10n.chatGoalStatusActive;
      case 'paused':
        return l10n.chatGoalStatusPaused;
      case 'completed':
      case 'done':
        return l10n.chatGoalStatusCompleted;
      case 'cancelled':
      case 'canceled':
        return l10n.chatGoalStatusCancelled;
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final objective =
        readString(widget.goal['objective']) ??
        readString(widget.goal['title']) ??
        l10n.chatGoalUntitled;
    final status = readString(widget.goal['status']) ?? 'active';
    final paused = status == 'paused';
    final finished =
        status == 'completed' ||
        status == 'done' ||
        status == 'cancelled' ||
        status == 'canceled';
    final statusText = _statusLabel(status, l10n);

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _expanded ? 290 : 296),
        child: Material(
          key: const ValueKey('chat-goal-floating'),
          color: tokens.bgElevated,
          elevation: 0,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(_expanded ? 20 : 999),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: _expanded ? 10 : 5,
            ),
            child: _expanded
                ? _buildDetail(
                    tokens,
                    l10n,
                    objective: objective,
                    statusText: statusText,
                    paused: paused,
                    finished: finished,
                  )
                : _buildCompact(
                    tokens,
                    objective: objective,
                    statusText: statusText,
                    paused: paused,
                    finished: finished,
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _controlButtons(
    KimiTokens tokens, {
    required bool paused,
    required bool finished,
  }) {
    if (finished) return const <Widget>[];
    return <Widget>[
      IconButton(
        key: ValueKey(
          paused ? 'goal-floating-resume-button' : 'goal-floating-pause-button',
        ),
        onPressed: widget.onGoalControl == null
            ? null
            : () => widget.onGoalControl!.call(paused ? 'resume' : 'pause'),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        iconSize: 16,
        icon: Icon(
          paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          color: tokens.textPrimary,
        ),
      ),
      IconButton(
        key: const ValueKey('goal-floating-cancel-button'),
        onPressed: widget.onGoalControl == null
            ? null
            : () => widget.onGoalControl!.call('cancel'),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        iconSize: 16,
        icon: Icon(Icons.close_rounded, color: tokens.textSecondary),
      ),
    ];
  }

  Widget _buildCompact(
    KimiTokens tokens, {
    required String objective,
    required String statusText,
    required bool paused,
    required bool finished,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Expanded(
          child: InkWell(
            key: const Key('goal-floating-expand-toggle'),
            onTap: () => setState(() => _expanded = true),
            borderRadius: BorderRadius.circular(999),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.flag_outlined, size: 15, color: tokens.textPrimary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    objective,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  statusText,
                  style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ),
        ..._controlButtons(tokens, paused: paused, finished: finished),
      ],
    );
  }

  Widget _buildDetail(
    KimiTokens tokens,
    AppLocalizations l10n, {
    required String objective,
    required String statusText,
    required bool paused,
    required bool finished,
  }) {
    final criterion = readString(widget.goal['completion_criterion']);
    final turnsUsed = readInt(widget.goal['turns_used']);
    final tokensUsed = readInt(widget.goal['tokens_used']);
    final wallClockMs = readInt(widget.goal['wall_clock_ms']);
    final stats = <String>[
      if (turnsUsed != null) l10n.chatGoalTurns(turnsUsed),
      if (tokensUsed != null) l10n.chatGoalTokens(formatTokenCount(tokensUsed)),
      if (wallClockMs != null)
        l10n.chatGoalTime(
          formatDurationLabel(wallClockMs) ?? '${wallClockMs}ms',
        ),
    ];

    return SizedBox(
      width: 268,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            key: const Key('goal-floating-collapse-toggle'),
            onTap: () => setState(() => _expanded = false),
            child: Row(
              children: <Widget>[
                Icon(Icons.flag_outlined, size: 15, color: tokens.textPrimary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.chatGoalTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Text(
                  statusText,
                  style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
                ),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 16,
                  color: tokens.textSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            objective,
            key: const Key('goal-floating-detail-objective'),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: tokens.textPrimary,
            ),
          ),
          if (criterion != null && criterion.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                criterion,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          if (stats.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                stats.join(' · '),
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
            ),
          if (!finished)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: _controlButtons(
                  tokens,
                  paused: paused,
                  finished: finished,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
