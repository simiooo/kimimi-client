import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../theme/kimi_theme.dart';

/// Muse 风悬浮顶栏几何：按钮高 48、距安全区顶部 8、与正文间距 8。
const double kMuseHeaderButtonExtent = 48;
const double kMuseHeaderTopOffset = 8;
const double kMuseHeaderBottomGap = 8;

/// Muse 风容器标准大圆角（连续曲率 squircle，苹果式自然圆角，无描边）。
const double kMuseCardRadius = 32;

/// Meta / Kimi 4px 网格语义间距（组内紧凑、组间拉开，避免父子 padding 叠加）。
const double kMusePagePaddingH = 16;
const double kMuseSectionGap = 24;
const double kMuseGroupGap = 12;
const double kMuseItemGap = 8;
const double kMuseRowPaddingV = 14;
const double kMuseRowPaddingH = 20;
const double kMuseCardPadding = 20;

/// 生成连续曲率超椭圆边框（默认透明描边，即无边框）。
ShapeBorder museSquircle(double radius) {
  return RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide.none,
  );
}

/// Muse 悬浮顶栏正文顶部留白（安全区 + 顶栏占位），正文首行不会被悬浮按钮遮住。
double museFloatingHeaderInset(BuildContext context, {double gap = 8}) {
  return MediaQuery.paddingOf(context).top +
      kMuseHeaderTopOffset +
      kMuseHeaderButtonExtent +
      gap;
}

/// 白底圆形悬浮按钮（无描边、elevation 0，参考 Muse 左上角圆钮）。
class MuseCircleButton extends StatelessWidget {
  const MuseCircleButton({
    super.key,
    required this.onPressed,
    this.icon,
    this.tooltip,
    this.iconColor,
    this.backgroundColor,
    this.child,
    this.size = kMuseHeaderButtonExtent,
  }) : assert(icon != null || child != null);

  final IconData? icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final Color? backgroundColor;
  final Widget? child;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final fg = iconColor ?? tokens.textPrimary;
    Widget inner = child ?? Icon(icon, size: 23, color: fg);
    if (child != null) {
      inner = InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: inner,
      );
    } else {
      inner = IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        icon: inner,
      );
    }
    Widget result = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: kFloatingSoftShadow,
      ),
      child: Material(
        color: backgroundColor ?? tokens.bgElevated,
        shape: const CircleBorder(),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Center(child: inner),
      ),
    );
    if (tooltip != null && child != null) {
      result = Tooltip(message: tooltip!, child: result);
    }
    return result;
  }
}

/// Muse 风白圆返回按钮（内部使用原生 `BackButton`，兼容既有 `find.byType(BackButton)`）。
class MuseBackButton extends StatelessWidget {
  const MuseBackButton({
    super.key,
    this.onPressed,
    this.tooltip,
    this.iconColor,
  });

  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      width: kMuseHeaderButtonExtent,
      height: kMuseHeaderButtonExtent,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: kFloatingSoftShadow,
      ),
      child: Material(
        color: tokens.bgElevated,
        shape: const CircleBorder(),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: Tooltip(
          message: tooltip ?? L10n.of(context).commonBack,
          child: BackButton(
            color: iconColor ?? tokens.textPrimary,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}

/// 完全无边框、无背景色的纯图标按钮（用于主页面顶栏的草稿/新建等轻量入口）。
class MusePlainIconButton extends StatelessWidget {
  const MusePlainIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconColor,
    this.size = 24,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: size, color: iconColor ?? tokens.textPrimary),
      style: IconButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: iconColor ?? tokens.textPrimary,
        disabledBackgroundColor: Colors.transparent,
      ),
    );
  }
}

/// Muse 风顶栏右侧白色胶囊组（内含多个透明底图标按钮，无描边、大圆角）。
class MuseActionCapsule extends StatelessWidget {
  const MuseActionCapsule({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 6),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: tokens.bgElevated,
      shape: const StadiumBorder(),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// 悬浮顶栏行（不占布局高度，由 `MuseScaffold` 叠在内容上方）。
///
/// - 当 [leading] 为空且 [showBackWhenCanPop] 为 true、当前路由可 pop 时，自动放白圆返回钮；
/// - [groupActionsInCapsule] 为 true 时把所有 actions 放进一个白色胶囊，否则横排平铺；
/// - 行本身无背景色，中间空白区域不拦截手势。
class MuseFloatingHeader extends StatelessWidget {
  const MuseFloatingHeader({
    super.key,
    this.leading,
    this.actions = const <Widget>[],
    this.showBackWhenCanPop = true,
    this.groupActionsInCapsule = false,
  });

  final Widget? leading;
  final List<Widget> actions;
  final bool showBackWhenCanPop;
  final bool groupActionsInCapsule;

  @override
  Widget build(BuildContext context) {
    Widget? effectiveLeading = leading;
    if (effectiveLeading == null && showBackWhenCanPop) {
      final route = ModalRoute.of(context);
      if (route != null && route.canPop) {
        effectiveLeading = const MuseBackButton();
      }
    }
    final children = <Widget>[
      ?effectiveLeading,
      const Spacer(),
      if (actions.isNotEmpty)
        if (groupActionsInCapsule)
          MuseActionCapsule(children: actions)
        else
          Row(mainAxisSize: MainAxisSize.min, children: actions),
    ];
    return Row(children: children);
  }
}

/// Muse 风页面骨架：灰底（`tokens.bgCanvas`）、无 AppBar 标题、顶栏按钮悬浮在内容上方。
class MuseScaffold extends StatelessWidget {
  const MuseScaffold({
    super.key,
    this.leading,
    this.headerActions = const <Widget>[],
    this.showBackWhenCanPop = true,
    this.groupHeaderActionsInCapsule = false,
    required this.child,
    this.bodyTopInset = true,
    this.topContentGap = 4,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
  });

  final Widget? leading;
  final List<Widget> headerActions;
  final bool showBackWhenCanPop;
  final bool groupHeaderActionsInCapsule;
  final Widget child;
  final bool bodyTopInset;
  final double topContentGap;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    var hasLeading = leading != null;
    if (!hasLeading && showBackWhenCanPop) {
      final route = ModalRoute.of(context);
      if (route != null && route.canPop) hasLeading = true;
    }
    final hasHeader = hasLeading || headerActions.isNotEmpty;
    final bodyTopPadding = !bodyTopInset
        ? 0.0
        : hasHeader
        ? topInset +
              kMuseHeaderTopOffset +
              kMuseHeaderButtonExtent +
              topContentGap
        : topInset + 8;
    return Scaffold(
      backgroundColor: backgroundColor ?? tokens.bgCanvas,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      body: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(top: bodyTopPadding),
              child: child,
            ),
          ),
          if (hasHeader)
            Positioned(
              top: topInset + kMuseHeaderTopOffset,
              left: 16,
              right: 16,
              child: MuseFloatingHeader(
                leading: leading,
                actions: headerActions,
                showBackWhenCanPop: showBackWhenCanPop,
                groupActionsInCapsule: groupHeaderActionsInCapsule,
              ),
            ),
        ],
      ),
    );
  }
}

/// Muse 风白色大圆角分组容器（无边框、连续曲率超椭圆圆角）。
class MuseGroupCard extends StatelessWidget {
  const MuseGroupCard({
    super.key,
    required this.child,
    this.padding,
    this.radius = kMuseCardRadius,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: color ?? tokens.bgElevated,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide.none,
      ),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
  }
}

/// 分组容器内部的浅灰细分隔线（左缩进对齐文字，不外凸成容器边框）。
class MuseRowDivider extends StatelessWidget {
  const MuseRowDivider({super.key, this.indent = 58});

  final double indent;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
    );
  }
}

/// Muse 风设置/菜单行：左图标 + 标题（+ 副标题）+ 右灰色箭头或自定义尾部。
class MuseMenuRow extends StatelessWidget {
  const MuseMenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.textColor,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? textColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kMuseRowPaddingH,
            vertical: kMuseRowPaddingV,
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: iconColor ?? tokens.textPrimary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w500,
                        color: textColor ?? tokens.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: trailing!,
                )
              else if (trailingText != null || (showChevron && onTap != null))
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (trailingText != null)
                        Flexible(
                          child: Text(
                            trailingText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: tokens.fontBase,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      if (trailingText != null && showChevron && onTap != null)
                        const SizedBox(width: 4),
                      if (showChevron && onTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: tokens.textTertiary,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 相对最近修改时间的自然语言间隔文案：
/// <1 分钟「刚刚」；<60 分钟「N 分钟前」；<24 小时「N 小时前」；
/// 1 天「昨天」；2–6 天「N 天前」；更早显示日期。
String formatRelativeElapsed(
  int updatedAtMs,
  AppLocalizations l10n, {
  DateTime? now,
}) {
  if (updatedAtMs <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
  final current = now ?? DateTime.now();
  final diff = current.difference(date);
  final minutes = diff.inMinutes;
  if (minutes < 1) return l10n.museTimeJustNow;
  if (minutes < 60) return l10n.museTimeMinutesAgo(minutes);
  final hours = diff.inHours;
  if (hours < 24) return l10n.museTimeHoursAgo(hours);
  final days = diff.inDays;
  if (days < 2) return l10n.museTimeYesterday;
  if (days < 7) return l10n.museTimeDaysAgo(days);
  if (l10n.localeName.toLowerCase().startsWith('en')) {
    return DateFormat.MMMd('en').format(date);
  }
  return l10n.museTimeMonthDay(date.day, date.month);
}
