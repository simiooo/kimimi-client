import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';

import 'kimi_lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../domain/session_models.dart';

const Color kSessionAmber = Color(0xFFD29922);
const Color kSessionDraftOrange = Color(0xFFBC4C00);
const Color kSessionUnreadBlue = Color(0xFF0A5AD0);

/// 草稿摘要截断到前 [maxLength] 个字符（超出追加省略号）。
String truncateDraftPreview(String text, {int maxLength = 40}) {
  final trimmed = text.trim();
  final runes = trimmed.runes.toList(growable: false);
  if (runes.length <= maxLength) return trimmed;
  return '${String.fromCharCodes(runes.sublist(0, maxLength))}…';
}

/// 会话列表时间格式化：当天 `HH:mm`，非当天 `MM-dd`。
String formatSessionTime(int updatedAtMs, {DateTime? now}) {
  if (updatedAtMs <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
  final current = now ?? DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');
  final sameDay =
      date.year == current.year &&
      date.month == current.month &&
      date.day == current.day;
  if (sameDay) return '${two(date.hour)}:${two(date.minute)}';
  return '${two(date.month)}-${two(date.day)}';
}

/// 会话行右侧/活动状态图标（严格按优先级）：
/// 待授权（琥珀盾牌 + 数量）> 待回答（蓝问号）> 运行中（细弧 Spinner）
/// > 失败（红色感叹号）> 空闲（会话气泡）。
class SessionActivityIcon extends StatelessWidget {
  const SessionActivityIcon({super.key, required this.session, this.size = 18});

  final SessionListItem session;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (session.hasPendingApproval) {
      final count = session.pendingApprovalCount > 0
          ? session.pendingApprovalCount
          : 1;
      return Container(
        key: const Key('badge-approval'),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: kSessionAmber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(KimiLucideIcons.shieldAlert, size: size, color: kSessionAmber),
            const SizedBox(width: 2),
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: kSessionAmber,
              ),
            ),
          ],
        ),
      );
    }
    if (session.hasPendingQuestion) {
      final count = session.pendingQuestionCount > 0
          ? session.pendingQuestionCount
          : 1;
      return Container(
        key: const Key('badge-question'),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              KimiLucideIcons.messageCircle,
              size: size,
              color: scheme.primary,
            ),
            const SizedBox(width: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      );
    }
    if (session.isRunning) {
      return SizedBox(
        key: const Key('badge-running'),
        width: size,
        height: size,
        child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
      );
    }
    if (session.hasError) {
      return Icon(
        KimiLucideIcons.alertCircle,
        key: const Key('badge-error'),
        size: size + 1,
        color: scheme.error,
      );
    }
    return Icon(
      KimiLucideIcons.messageCircle,
      key: const Key('badge-idle'),
      size: size + 1,
      color: scheme.onSurfaceVariant,
    );
  }
}

/// 会话列表行：标题/草稿前缀/他人正在输入/置顶/侧聊/活动图标/未读点/Options 入口，
/// 并支持左滑快捷归档/恢复与删除。
class SessionRow extends StatelessWidget {
  const SessionRow({
    super.key,
    required this.session,
    required this.onTap,
    this.onOptions,
    this.onToggleArchive,
    this.onDelete,
    this.feedCard = false,
  });

  final SessionListItem session;
  final VoidCallback onTap;
  final VoidCallback? onOptions;
  final VoidCallback? onToggleArchive;
  final VoidCallback? onDelete;

  /// 为 true 时渲染为 Muse 信息流独立白色超椭圆卡片。
  final bool feedCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasSwipeActions = onToggleArchive != null || onDelete != null;
    final l10n = L10n.of(context);
    final row = feedCard
        ? _buildFeedCard(context, scheme)
        : _buildPlainRow(theme, scheme, l10n);
    if (!hasSwipeActions) return row;
    return Slidable(
      key: ValueKey('session-slidable-${session.id}'),
      endActionPane: ActionPane(
        motion: const ScrollMotion(),
        extentRatio: 0.46,
        children: [
          if (onToggleArchive != null)
            SlidableAction(
              key: ValueKey('swipe-archive-${session.id}'),
              onPressed: (_) => onToggleArchive!.call(),
              backgroundColor: kSessionAmber,
              foregroundColor: Colors.white,
              icon: session.isArchived
                  ? KimiLucideIcons.archiveRestore
                  : KimiLucideIcons.archive,
              label: session.isArchived
                  ? L10n.of(context).sessRowRestore
                  : L10n.of(context).sessionOptionsArchive,
              borderRadius: BorderRadius.circular(20),
            ),
          if (onDelete != null)
            SlidableAction(
              key: ValueKey('swipe-delete-${session.id}'),
              onPressed: (_) => onDelete!.call(),
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              icon: KimiLucideIcons.trash2,
              label: L10n.of(context).commonDelete,
              borderRadius: BorderRadius.circular(20),
            ),
        ],
      ),
      child: row,
    );
  }

  Widget _buildPlainRow(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    return Material(
      color: scheme.surface,
      child: InkWell(
        key: ValueKey('session-row-${session.id}'),
        onTap: onTap,
        onLongPress: onOptions,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _buildTexts(theme, scheme, l10n)),
              const SizedBox(width: 6),
              SessionActivityIcon(session: session),
              if (session.unreadCount > 0) _buildUnread(scheme, theme),
              IconButton(
                key: ValueKey('session-options-${session.id}'),
                tooltip: l10n.sessRowOptionsTooltip,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  KimiLucideIcons.moreHorizontal,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: onOptions,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedCard(BuildContext context, ColorScheme scheme) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final titleStyle = TextStyle(
      fontSize: tokens.fontBase + 2,
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
      height: 1.25,
    );
    final preview = truncateDraftPreview(session.draftPreview);
    final typingName = session.otherTypingUserName?.trim() ?? '';
    final displayTypingName = typingName.isEmpty
        ? l10n.sessRowOtherMember
        : typingName;
    final timeLabel = formatSessionTime(session.updatedAtMs);
    final lastMessagePreview = session.lastMessagePreview.trim();
    return Material(
      color: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide.none,
      ),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('session-row-${session.id}'),
        onTap: onTap,
        onLongPress: onOptions,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        if (session.pinned)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              KimiLucideIcons.pin,
                              key: ValueKey('pinned-icon-${session.id}'),
                              size: 14,
                              color: tokens.textSecondary,
                            ),
                          ),
                        Flexible(
                          child: Text(
                            session.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                        if (session.isSideChat) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: ValueKey('side-chat-tag-${session.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.brand.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              l10n.sessSideChatTag,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: tokens.brand,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  SessionActivityIcon(session: session, size: 18),
                  if (session.unreadCount > 0)
                    _buildUnread(scheme, Theme.of(context)),
                  if (timeLabel.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 6, right: 2),
                      child: Text(
                        timeLabel,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          color: tokens.textTertiary,
                        ),
                      ),
                    ),
                  IconButton(
                    key: ValueKey('session-options-${session.id}'),
                    tooltip: l10n.sessRowOptionsTooltip,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: Icon(
                      KimiLucideIcons.moreHorizontal,
                      size: 20,
                      color: tokens.textTertiary,
                    ),
                    onPressed: onOptions,
                  ),
                ],
              ),
              if (session.hasDraft || session.draftPreview.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${l10n.sessRowDraftPrefix} ',
                          style: TextStyle(
                            color: kSessionDraftOrange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: preview,
                          style: TextStyle(color: tokens.textSecondary),
                        ),
                      ],
                    ),
                    key: ValueKey('draft-line-${session.id}'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: tokens.fontSm, height: 1.35),
                  ),
                ),
              if (session.isOtherTyping)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        KimiLucideIcons.pencil,
                        size: 12,
                        color: kSessionDraftOrange,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.sessRowTypingDrafting(displayTypingName),
                          key: ValueKey('typing-line-${session.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: kSessionDraftOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (lastMessagePreview.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Text(
                    lastMessagePreview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTexts(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
    );
    final preview = truncateDraftPreview(session.draftPreview);
    final subtitleText = session.lastMessagePreview.trim().isNotEmpty
        ? session.lastMessagePreview.trim()
        : formatSessionTime(session.updatedAtMs);
    final typingName = session.otherTypingUserName?.trim() ?? '';
    final displayTypingName = typingName.isEmpty
        ? l10n.sessRowOtherMember
        : typingName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (session.pinned)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  KimiLucideIcons.pin,
                  key: ValueKey('pinned-icon-${session.id}'),
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            Flexible(
              child: Text(
                session.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              ),
            ),
            if (session.isSideChat) ...[
              const SizedBox(width: 6),
              Container(
                key: ValueKey('side-chat-tag-${session.id}'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  l10n.sessSideChatTag,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (session.hasDraft || session.draftPreview.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${l10n.sessRowDraftPrefix} ',
                    style: TextStyle(
                      color: kSessionDraftOrange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: preview,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              key: ValueKey('draft-line-${session.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (session.isOtherTyping)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  KimiLucideIcons.pencil,
                  size: 12,
                  color: kSessionDraftOrange,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    l10n.sessRowTypingDrafting(displayTypingName),
                    key: ValueKey('typing-line-${session.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: kSessionDraftOrange,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (subtitleText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              subtitleText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildUnread(ColorScheme scheme, ThemeData theme) {
    if (session.unreadCount <= 1) {
      return Container(
        key: ValueKey('unread-dot-${session.id}'),
        width: 9,
        height: 9,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const BoxDecoration(
          color: kSessionUnreadBlue,
          shape: BoxShape.circle,
        ),
      );
    }
    return Container(
      key: ValueKey('unread-dot-${session.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: kSessionUnreadBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${session.unreadCount}',
        key: ValueKey('unread-count-${session.id}'),
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
