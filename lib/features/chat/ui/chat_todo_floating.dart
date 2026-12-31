import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_read.dart';

/// 悬浮任务清单：无外描边、按内容宽度收缩的左侧胶囊（不铺满整行）。
/// 收缩态只显示一行当前进行中步骤（无进行中显示下一待办，全部完成显示完成摘要）；
/// 点击展开详情模式，进行中/待开始/已完成用同色图标与状态标签区分，再次点击折叠。
class ChatTodoFloatingWidget extends StatefulWidget {
  const ChatTodoFloatingWidget({
    super.key,
    required this.todos,
    this.expanded,
    this.onExpandedChanged,
  });

  final List<Map<String, dynamic>> todos;
  final bool? expanded;
  final ValueChanged<bool>? onExpandedChanged;

  @override
  State<ChatTodoFloatingWidget> createState() => _ChatTodoFloatingWidgetState();
}

class _ChatTodoFloatingWidgetState extends State<ChatTodoFloatingWidget> {
  bool _expanded = false;

  bool get _isExpanded => widget.expanded ?? _expanded;

  void _toggleExpanded() {
    final next = !_isExpanded;
    if (widget.expanded == null) {
      setState(() => _expanded = next);
    }
    widget.onExpandedChanged?.call(next);
  }

  @override
  void didUpdateWidget(covariant ChatTodoFloatingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.todos.isEmpty && _isExpanded) {
      _expanded = false;
      widget.onExpandedChanged?.call(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final todos = widget.todos;
    if (todos.isEmpty) return const SizedBox.shrink();
    final expanded = _isExpanded;
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    var done = 0;
    String? activeTitle;
    String? firstPendingTitle;
    for (final todo in todos) {
      final status = readString(todo['status']) ?? 'pending';
      final title =
          readString(todo['title']) ??
          readString(todo['content']) ??
          readString(todo['text']) ??
          l10n.chatTodoUntitled;
      if (status == 'done' || status == 'completed') {
        done++;
      } else if (status == 'in_progress' || status == 'inProgress') {
        activeTitle ??= title;
      } else {
        firstPendingTitle ??= title;
      }
    }
    final allDone = done == todos.length;
    final lineTitle =
        activeTitle ??
        (allDone ? l10n.todoAllDoneCompact : firstPendingTitle) ??
        l10n.chatTodoTitle;

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: expanded ? 290 : 264),
        child: Material(
          key: const ValueKey('chat-todo-floating'),
          color: tokens.bgElevated,
          elevation: 0,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(expanded ? 20 : 999),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('chat-todo-floating-toggle'),
            onTap: _toggleExpanded,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: expanded ? 10 : 7,
              ),
              child: expanded
                  ? _buildDetail(context, tokens, l10n, done)
                  : _buildCompact(context, tokens, lineTitle, done),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompact(
    BuildContext context,
    KimiTokens tokens,
    String lineTitle,
    int done,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.checklist_rounded, size: 16, color: tokens.textPrimary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            lineTitle,
            key: const Key('chat-todo-floating-line'),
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
        const SizedBox(width: 8),
        Text(
          '$done/${widget.todos.length}',
          key: const Key('chat-todo-floating-progress'),
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
        const SizedBox(width: 2),
        Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 16,
          color: tokens.textSecondary,
        ),
      ],
    );
  }

  Widget _buildDetail(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    int done,
  ) {
    return SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.chatTodoTitle,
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
                '$done/${widget.todos.length}',
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: 16,
                color: tokens.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 208),
            child: ListView.separated(
              key: const Key('chat-todo-floating-list'),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: widget.todos.length,
              separatorBuilder: (_, _) => const SizedBox(height: 2),
              itemBuilder: (context, i) =>
                  _FloatingTodoRow(todo: widget.todos[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingTodoRow extends StatelessWidget {
  const _FloatingTodoRow({required this.todo});

  final Map<String, dynamic> todo;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final title =
        readString(todo['title']) ??
        readString(todo['content']) ??
        readString(todo['text']) ??
        l10n.chatTodoUntitled;
    final status = readString(todo['status']) ?? 'pending';
    final done = status == 'done' || status == 'completed';
    final inProgress = status == 'in_progress' || status == 'inProgress';

    final Color fg = done
        ? tokens.textTertiary
        : inProgress
        ? tokens.textPrimary
        : tokens.textSecondary;
    final IconData icon = done
        ? Icons.check_circle_rounded
        : inProgress
        ? Icons.timelapse_rounded
        : Icons.radio_button_unchecked_rounded;
    final String stateText = done
        ? l10n.todoStatusDone
        : inProgress
        ? l10n.todoStatusActive
        : l10n.todoStatusPending;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: fg),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                fontWeight: inProgress ? FontWeight.w600 : FontWeight.w400,
                color: fg,
                decoration: done ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              stateText,
              key: ValueKey<String>('todo-state-label-$stateText-$title'),
              style: TextStyle(fontSize: 11, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
