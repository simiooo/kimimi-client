import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_read.dart';

/// 悬浮任务清单：默认只显示一行摘要，点击展开为详情模式（内部滚动限高列表），
/// 再次点击标题栏折叠回一行模式。
class ChatTodoFloatingWidget extends StatefulWidget {
  const ChatTodoFloatingWidget({super.key, required this.todos});

  final List<Map<String, dynamic>> todos;

  @override
  State<ChatTodoFloatingWidget> createState() => _ChatTodoFloatingWidgetState();
}

class _ChatTodoFloatingWidgetState extends State<ChatTodoFloatingWidget> {
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant ChatTodoFloatingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.todos.isEmpty && _expanded) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final todos = widget.todos;
    if (todos.isEmpty) return const SizedBox.shrink();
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
    final lineTitle = activeTitle ?? firstPendingTitle ?? l10n.chatTodoTitle;

    return Material(
      key: const ValueKey('chat-todo-floating'),
      color: tokens.bgElevated,
      elevation: 0,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.brand.withValues(alpha: 0.14), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('chat-todo-floating-toggle'),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: _expanded ? 10 : 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (!_expanded)
                Row(
                  children: <Widget>[
                    Icon(Icons.checklist_rtl, size: 16, color: tokens.brand),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lineTitle,
                        key: const Key('chat-todo-floating-line'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$done/${todos.length}',
                      key: const Key('chat-todo-floating-progress'),
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: tokens.textTertiary,
                    ),
                  ],
                )
              else ...[
                Row(
                  children: <Widget>[
                    Icon(Icons.checklist_rtl, size: 16, color: tokens.brand),
                    const SizedBox(width: 6),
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
                      '$done/${todos.length}',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 18,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 216),
                  child: ListView.separated(
                    key: const Key('chat-todo-floating-list'),
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: todos.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, i) =>
                        _FloatingTodoRow(todo: todos[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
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
    final icon = done
        ? Icons.check_circle
        : inProgress
        ? Icons.timelapse
        : Icons.radio_button_unchecked;
    final color = done
        ? tokens.success
        : inProgress
        ? tokens.brand
        : tokens.textTertiary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: done ? tokens.textTertiary : tokens.textPrimary,
                decoration: done ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
