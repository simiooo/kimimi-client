import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/gentle_sheet.dart';
import '../../../../app/ui/scope_picker_bar.dart';
import '../../../../l10n/l10n.dart';
import '../../../composer/domain/composer_config_scope.dart';
import '../chat_models.dart';

/// 回到底部胶囊（保持 `chat-jump-to-bottom` key）。
class ChatJumpToBottomPill extends StatelessWidget {
  const ChatJumpToBottomPill({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: const StadiumBorder(),
        shadows: kFloatingSoftShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        elevation: 0,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('chat-jump-to-bottom'),
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_downward,
                  size: 14,
                  color: tokens.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.chatBackToBottom,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 在线成员面板（保持 `presence-sheet` 及成员子 key）。
class PresenceSheet extends StatelessWidget {
  const PresenceSheet({super.key, required this.members});

  final List<PresenceMember> members;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: const Key('presence-sheet'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: ShapeDecoration(
        color: tokens.bgCanvas,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: members.length,
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final member = members[index];
            final trimmed = member.name.trim();
            final initial = trimmed.isEmpty
                ? '?'
                : trimmed.substring(0, 1).toUpperCase();
            return Padding(
              key: ValueKey('presence-member-${member.userId}'),
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tokens.bgElevated,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          initial,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          key: ValueKey('presence-online-dot-${member.userId}'),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: tokens.success,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: tokens.bgElevated,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          member.name,
                          key: ValueKey('presence-name-${member.userId}'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        if (member.isTyping)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.chatMemberTyping(member.name),
                              key: ValueKey('presence-typing-${member.userId}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        if (member.cursorLabel != null &&
                            member.cursorLabel!.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.chatMemberCursor(member.cursorLabel!.trim()),
                              key: ValueKey('presence-cursor-${member.userId}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.textTertiary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 弹出在线成员面板。
Future<void> showChatPresenceSheet(
  BuildContext context,
  List<PresenceMember> members,
) async {
  final l10n = L10n.of(context);
  final tokens = KimiTokens.of(context);
  await showGentleSheet<void>(
    context,
    titleRow: Row(
      children: [
        Flexible(
          child: Text(
            l10n.chatPresenceSheetTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          l10n.chatOnlineCount(members.length),
          style: TextStyle(fontSize: 12, color: tokens.textSecondary),
        ),
      ],
    ),
    child: PresenceSheet(members: members),
  );
}

/// 权限模式选择弹层（三档 + 可选作用域）。
class PermissionSheet extends StatefulWidget {
  const PermissionSheet({
    super.key,
    required this.currentMode,
    this.scopeValues,
    this.onClearScope,
  });

  final String currentMode;
  final Map<ComposerConfigScope, String?>? scopeValues;
  final Future<void> Function(String scope)? onClearScope;

  @override
  State<PermissionSheet> createState() => _PermissionSheetState();
}

class _PermissionSheetState extends State<PermissionSheet> {
  ComposerConfigScope _scope = ComposerConfigScope.session;

  List<({String mode, String title, String description, IconData icon})>
  _options(AppLocalizations l10n) => [
    (
      mode: 'manual',
      title: l10n.chatPermissionManualTitle,
      description: l10n.chatPermissionManualDesc,
      icon: Icons.back_hand_outlined,
    ),
    (
      mode: 'yolo',
      title: l10n.chatPermissionYoloTitle,
      description: l10n.chatPermissionYoloDesc,
      icon: Icons.shield_outlined,
    ),
    (
      mode: 'auto',
      title: l10n.chatPermissionAutoTitle,
      description: l10n.chatPermissionAutoDesc,
      icon: Icons.error_outline,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final options = _options(l10n);
    final values = widget.scopeValues ?? const <ComposerConfigScope, String?>{};
    final rawValue = values[_scope]?.trim() ?? '';
    final hasOverride = rawValue.isNotEmpty;
    final resolved = resolveScopedValueFor(_scope, values);
    final highlightMode = resolved.value ?? widget.currentMode;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        child: Column(
          key: const Key('permission-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                l10n.chatPermissionSheetTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (widget.scopeValues != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ScopePickerBar(
                  key: const Key('permission-scope-picker'),
                  selected: _scope,
                  hasOverride: hasOverride,
                  inheritedSource: resolved.source == _scope
                      ? null
                      : resolved.source,
                  onChanged: (scope) => setState(() => _scope = scope),
                  onClear: widget.onClearScope == null
                      ? null
                      : () => widget.onClearScope!(_scope.name),
                ),
              ),
              const SizedBox(height: 6),
            ],
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: ValueKey('permission-option-${option.mode}'),
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                  onTap: () =>
                      Navigator.of(context)
                          .pop((mode: option.mode, scope: _scope.name)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: option.mode == highlightMode
                          ? tokens.brandSoft
                          : tokens.bgSurface,
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          option.icon,
                          size: 20,
                          color: option.mode == 'auto'
                              ? tokens.danger
                              : option.mode == 'yolo'
                              ? tokens.warning
                              : tokens.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.title,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                option.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (option.mode == highlightMode)
                          Icon(
                            Icons.check,
                            key: const Key('permission-selected-check'),
                            size: 18,
                            color: tokens.brand,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 停止范围选择弹层（保持 `stop-scope-sheet` 与选项 key）。
class StopScopeSheet extends StatelessWidget {
  const StopScopeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: Column(
          key: const Key('stop-scope-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Text(
                l10n.chatStopSheetTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ListTile(
              key: const Key('stop-option-active'),
              leading: Icon(Icons.stop_circle_outlined, color: tokens.danger),
              title: Text(l10n.chatStopActiveTitle),
              subtitle: Text(l10n.chatStopActiveSubtitle),
              onTap: () => Navigator.of(context).pop(StopScope.active),
            ),
            ListTile(
              key: const Key('stop-option-all-pending'),
              leading: Icon(Icons.delete_sweep_outlined, color: tokens.danger),
              title: Text(l10n.chatStopAllPendingTitle),
              subtitle: Text(l10n.chatStopAllPendingSubtitle),
              onTap: () => Navigator.of(context).pop(StopScope.allPending),
            ),
          ],
        ),
      ),
    );
  }
}
