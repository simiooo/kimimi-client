import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../domain/side_chat_tab_item.dart';

/// 侧聊关闭回调：可返回 `Future<bool>` 或同步 `void`（若返回 `false` 视为未关闭）。
typedef SideChatCloseCallback = FutureOr<Object?> Function(String agentId);

/// 侧聊标签切换栏：主对话固定首标签 + 多个侧聊标签（含忙碌小点与关闭确认）。
class SideChatTabs extends StatelessWidget {
  const SideChatTabs({
    super.key,
    required this.sideChats,
    required this.activeAgentId,
    required this.onSelectAgent,
    this.onCloseAgent,
    this.onNewSideChat,
    this.mainTitle,
    this.mainAgentId = 'main',
  });

  final List<SideChatTabItem> sideChats;
  final String activeAgentId;
  final ValueChanged<String> onSelectAgent;
  final SideChatCloseCallback? onCloseAgent;
  final VoidCallback? onNewSideChat;
  final String? mainTitle;
  final String mainAgentId;

  Future<void> _confirmClose(BuildContext context, SideChatTabItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = L10n.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.swarmCloseSideChatTitle),
          content: Text(
            l10n.swarmCloseSideChatBody,
            key: const Key('side-chat-close-message'),
          ),
          actions: [
            TextButton(
              key: const Key('side-chat-close-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('side-chat-close-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.commonClose),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    final callback = onCloseAgent;
    if (callback == null) return;
    await Future<void>.sync(() => callback(item.agentId));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final mainActive = activeAgentId == mainAgentId;
    return SizedBox(
      height: 44,
      child: ListView(
        key: const Key('side-chat-tabs'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        children: [
          _ChatTab(
            key: const Key('side-chat-tab-main'),
            title: mainTitle ?? l10n.swarmMainChat,
            active: mainActive,
            onTap: () => onSelectAgent(mainAgentId),
          ),
          for (final chat in sideChats)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _SideChatTab(
                key: Key('side-chat-tab-${chat.agentId}'),
                item: chat,
                active: chat.isActive || activeAgentId == chat.agentId,
                onSelect: () => onSelectAgent(chat.agentId),
                onClose: onCloseAgent == null
                    ? null
                    : () => _confirmClose(context, chat),
              ),
            ),
          if (onNewSideChat != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Material(
                color: tokens.bgMuted,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  key: const Key('side-chat-new'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: onNewSideChat,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 14, color: tokens.textSecondary),
                        const SizedBox(width: 2),
                        Text(
                          l10n.swarmSideChat,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 侧聊标签条别名（需求命名）。
typedef SideChatBar = SideChatTabs;

class _ChatTab extends StatelessWidget {
  const _ChatTab({
    super.key,
    required this.title,
    required this.active,
    required this.onTap,
    this.busy = false,
    this.onClose,
    this.closeKey,
    this.busyKey,
  });

  final String title;
  final bool active;
  final VoidCallback? onTap;
  final bool busy;
  final VoidCallback? onClose;
  final Key? closeKey;
  final Key? busyKey;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Material(
      color: active ? tokens.brandSoft : tokens.bgMuted,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: onClose == null ? 12 : 10,
            vertical: 4,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: active ? tokens.brand : tokens.textSecondary,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (busy) ...[
                const SizedBox(width: 5),
                Container(
                  key: busyKey,
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: tokens.warning,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              if (onClose != null) ...[
                const SizedBox(width: 2),
                InkWell(
                  key: closeKey,
                  borderRadius: BorderRadius.circular(999),
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close,
                      size: 13,
                      color: active ? tokens.brand : tokens.textTertiary,
                    ),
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

class _SideChatTab extends StatelessWidget {
  const _SideChatTab({
    super.key,
    required this.item,
    required this.active,
    required this.onSelect,
    required this.onClose,
  });

  final SideChatTabItem item;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200),
      child: _ChatTab(
        title: item.title.isEmpty ? l10n.swarmSideChat : item.title,
        active: active,
        onTap: onSelect,
        busy: item.busy,
        busyKey: Key('side-chat-busy-${item.agentId}'),
        onClose: onClose,
        closeKey: Key('side-chat-close-${item.agentId}'),
      ),
    );
  }
}
