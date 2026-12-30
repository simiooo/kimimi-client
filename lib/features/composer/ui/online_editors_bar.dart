import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/composer_models.dart';

/// 输入框上方在线成员叠放头像条。
class OnlineEditorsBar extends StatelessWidget {
  const OnlineEditorsBar({
    super.key,
    required this.presences,
    this.onTap,
    this.maxAvatars = 3,
  });

  final List<EditorPresence> presences;
  final VoidCallback? onTap;
  final int maxAvatars;

  @override
  Widget build(BuildContext context) {
    if (presences.isEmpty) return const SizedBox.shrink();
    final tokens = KimiTokens.of(context);
    final visible = presences.take(maxAvatars).toList(growable: false);
    final overflow = presences.length - visible.length;
    final l10n = L10n.of(context);
    final separator = l10n.localeName.startsWith('zh') ? '、' : ', ';
    final names = presences.map((p) => p.name).toList(growable: false);
    final summary = names.length <= 2
        ? l10n.compOnlineSummarySimple(names.join(separator))
        : l10n.compOnlineSummaryMany(
            names.length,
            names.take(2).join(separator),
          );
    return InkWell(
      key: const Key('composer-online-editors'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        child: Row(
          children: <Widget>[
            SizedBox(
              height: 24,
              width: (visible.length * 16.0) + 12,
              child: Stack(
                children: <Widget>[
                  for (var i = 0; i < visible.length; i++)
                    Positioned(
                      left: i * 16.0,
                      child: _AvatarDot(
                        key: Key('composer-online-avatar-$i'),
                        presence: visible[i],
                        tokens: tokens,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (overflow > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  '+$overflow',
                  key: const Key('composer-online-more'),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textSecondary,
                ),
              ),
            ),
            Icon(Icons.people_outline, size: 16, color: tokens.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _AvatarDot extends StatelessWidget {
  const _AvatarDot({super.key, required this.presence, required this.tokens});

  final EditorPresence presence;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final initial = presence.name.trim().isEmpty
        ? '?'
        : presence.name.trim().substring(0, 1).toUpperCase();
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Color(presence.colorValue),
        shape: BoxShape.circle,
        border: Border.all(color: tokens.bgCanvas, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 弹出在线成员面板：名字、在线绿点、正在编辑状态。
Future<void> showOnlineEditorsSheet(
  BuildContext context, {
  required List<EditorPresence> presences,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: _OnlineEditorsSheet(presences: presences),
      );
    },
  );
}

class _OnlineEditorsSheet extends StatelessWidget {
  const _OnlineEditorsSheet({required this.presences});

  final List<EditorPresence> presences;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.compOnlineSheetTitle(presences.length),
            key: const Key('online-editors-title'),
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (presences.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.compOnlineSheetEmpty,
                style: TextStyle(color: tokens.textTertiary),
              ),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final presence in presences)
                    ListTile(
                      key: Key('online-editor-${presence.userId}'),
                      dense: true,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: Color(presence.colorValue),
                        child: Text(
                          presence.name.trim().isEmpty
                              ? '?'
                              : presence.name.trim().substring(0, 1),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      title: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              presence.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: presence.isOnline
                                  ? tokens.success
                                  : tokens.textTertiary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        presence.isTyping
                            ? l10n.compEditingStatus
                            : l10n.compIdleStatus,
                        style: TextStyle(
                          color: presence.isTyping
                              ? tokens.brand
                              : tokens.textTertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
