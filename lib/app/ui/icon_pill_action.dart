import 'package:material_ui/material_ui.dart';

import '../theme/kimi_theme.dart';
import 'pressable_scale.dart';

/// 图标化行动胶囊：支持纯图标紧凑布局、数字/红点角标与选中态，无内部控制器。
class IconPillAction extends StatelessWidget {
  const IconPillAction({
    super.key,
    required this.icon,
    this.label,
    this.onTap,
    this.selected = false,
    this.color,
    this.badgeCount = 0,
    this.showDot = false,
    this.tooltip,
  });

  final IconData icon;
  final String? label;
  final VoidCallback? onTap;
  final bool selected;
  final Color? color;
  final int badgeCount;
  final bool showDot;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    final foreground = selected
        ? scheme.primary
        : (color ?? tokens.textSecondary);
    final background = selected ? tokens.brandSoft : tokens.bgSurface;
    final trimmedLabel = label?.trim();
    final hasLabel = trimmedLabel != null && trimmedLabel.isNotEmpty;
    final showBadge = badgeCount > 0;
    final badgeText = badgeCount > 99 ? '99+' : '$badgeCount';

    Widget pill = PressableScale(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Material(
        color: background,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? accent.withValues(alpha: 0.35)
                : tokens.borderSubtle,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: hasLabel ? 14 : 10,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 19, color: foreground),
                if (hasLabel) ...[
                  const SizedBox(width: 6),
                  Text(
                    trimmedLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                      fontFamilyFallback: kimiFontFallback,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (showBadge || showDot) {
      pill = Stack(
        clipBehavior: Clip.none,
        children: [
          pill,
          Positioned(
            top: -3,
            right: -3,
            child: IgnorePointer(
              child: showBadge
                  ? Container(
                      key: const ValueKey('icon_pill_badge'),
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.error,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: tokens.bgCanvas, width: 1.5),
                      ),
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : Container(
                      key: const ValueKey('icon_pill_dot'),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: scheme.error,
                        shape: BoxShape.circle,
                        border: Border.all(color: tokens.bgCanvas, width: 1.5),
                      ),
                    ),
            ),
          ),
        ],
      );
    }

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: pill);
    }
    return pill;
  }
}
