import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// 全局设计令牌：色板对齐 Kimi 官方 `labels.*` / `fills.*` / `background.*` 与 KMBlue，
/// 圆角为大尺寸连续曲率超椭圆，布局节奏参考 Instagram / Threads 的灰白分层。
///
/// 所有页面统一通过 [KimiTokens.of] 读取，避免散落硬编码颜色。
@immutable
class KimiTokens extends ThemeExtension<KimiTokens> {
  const KimiTokens({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgElevated,
    required this.bgMuted,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.borderSubtle,
    required this.borderStrong,
    required this.brand,
    required this.brandSoft,
    required this.success,
    required this.warning,
    required this.danger,
    required this.thinking,
    required this.toolCardBg,
    required this.codeBg,
    required this.mentionFileBg,
    required this.mentionSkillBg,
    required this.collaboratorColors,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusXl,
    required this.radiusPill,
    required this.space1,
    required this.space2,
    required this.space3,
    required this.space4,
    required this.space5,
    required this.space6,
    required this.space7,
    required this.space8,
    required this.fontXs,
    required this.fontSm,
    required this.fontBase,
    required this.fontLg,
    required this.fontXl,
  });

  /// 浅色主题令牌（`ui/style.css` `:root` 语义色板）。
  factory KimiTokens.light() => const KimiTokens(
    bgCanvas: Color(0xFFF5F5F5),
    bgSurface: Color(0xFFF5F5F5),
    bgElevated: Color(0xFFFFFFFF),
    bgMuted: Color(0xFFF5F5F5),
    textPrimary: Color(0xE6000000),
    textSecondary: Color(0x99000000),
    textTertiary: Color(0x73000000),
    borderSubtle: Color(0x0D000000),
    borderStrong: Color(0x33000000),
    brand: Color(0xFF1783FF),
    brandSoft: Color(0xFFE8F3FF),
    success: Color(0xFF0E7A38),
    warning: Color(0xFF96590A),
    danger: Color(0xFFC0392B),
    thinking: Color(0xFF8250DF),
    toolCardBg: Color(0xFFF5F5F5),
    codeBg: Color(0x08000000),
    mentionFileBg: Color(0xFFE8F3FF),
    mentionSkillBg: Color(0xFFF3E8FF),
    collaboratorColors: <Color>[
      Color(0xFF1783FF),
      Color(0xFF0E9F6E),
      Color(0xFFD97706),
      Color(0xFFE11D48),
      Color(0xFF7C3AED),
      Color(0xFF0891B2),
      Color(0xFFEA580C),
      Color(0xFF4F46E5),
    ],
    radiusSm: 16,
    radiusMd: 20,
    radiusLg: 28,
    radiusXl: 32,
    radiusPill: 999,
    space1: 4,
    space2: 8,
    space3: 12,
    space4: 16,
    space5: 20,
    space6: 24,
    space7: 28,
    space8: 32,
    fontXs: 12,
    fontSm: 13,
    fontBase: 14,
    fontLg: 16,
    fontXl: 18,
  );

  /// 深色主题令牌（`ui/style.css` `html[data-color-scheme="dark"]`）。
  factory KimiTokens.dark() => const KimiTokens(
    bgCanvas: Color(0xFF121212),
    bgSurface: Color(0xFF1F1F1F),
    bgElevated: Color(0xFF1F1F1F),
    bgMuted: Color(0xFF121212),
    textPrimary: Color(0xD6FFFFFF),
    textSecondary: Color(0x8FFFFFFF),
    textTertiary: Color(0x6BFFFFFF),
    borderSubtle: Color(0x0DFFFFFF),
    borderStrong: Color(0x42FFFFFF),
    brand: Color(0xFF1A88FF),
    brandSoft: Color(0x1A1A88FF),
    success: Color(0xFF3FB950),
    warning: Color(0xFFD29922),
    danger: Color(0xFFF85149),
    thinking: Color(0xFFA371F7),
    toolCardBg: Color(0xFF1F1F1F),
    codeBg: Color(0x1AFFFFFF),
    mentionFileBg: Color(0x1A1A88FF),
    mentionSkillBg: Color(0x24A371F7),
    collaboratorColors: <Color>[
      Color(0xFF58A6FF),
      Color(0xFF3FB950),
      Color(0xFFD29922),
      Color(0xFFF778BA),
      Color(0xFFA371F7),
      Color(0xFF39C5CF),
      Color(0xFFF0883E),
      Color(0xFF818CF8),
    ],
    radiusSm: 16,
    radiusMd: 20,
    radiusLg: 28,
    radiusXl: 32,
    radiusPill: 999,
    space1: 4,
    space2: 8,
    space3: 12,
    space4: 16,
    space5: 20,
    space6: 24,
    space7: 28,
    space8: 32,
    fontXs: 12,
    fontSm: 13,
    fontBase: 14,
    fontLg: 16,
    fontXl: 18,
  );

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgElevated;
  final Color bgMuted;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color borderSubtle;
  final Color borderStrong;
  final Color brand;
  final Color brandSoft;
  final Color success;
  final Color warning;
  final Color danger;
  final Color thinking;
  final Color toolCardBg;
  final Color codeBg;
  final Color mentionFileBg;
  final Color mentionSkillBg;
  final List<Color> collaboratorColors;

  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusXl;
  final double radiusPill;

  final double space1;
  final double space2;
  final double space3;
  final double space4;
  final double space5;
  final double space6;
  final double space7;
  final double space8;

  final double fontXs;
  final double fontSm;
  final double fontBase;
  final double fontLg;
  final double fontXl;

  static final KimiTokens _fallbackLight = KimiTokens.light();

  /// 从 [Theme] 扩展读取令牌；未注册扩展时回退浅色令牌，绝不抛异常。
  static KimiTokens of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<KimiTokens>() ?? _fallbackLight;
  }

  /// 按亮度选取默认令牌。
  static KimiTokens forBrightness(Brightness brightness) {
    return brightness == Brightness.dark
        ? KimiTokens.dark()
        : KimiTokens.light();
  }

  @override
  KimiTokens copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgElevated,
    Color? bgMuted,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? borderSubtle,
    Color? borderStrong,
    Color? brand,
    Color? brandSoft,
    Color? success,
    Color? warning,
    Color? danger,
    Color? thinking,
    Color? toolCardBg,
    Color? codeBg,
    Color? mentionFileBg,
    Color? mentionSkillBg,
    List<Color>? collaboratorColors,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusXl,
    double? radiusPill,
    double? space1,
    double? space2,
    double? space3,
    double? space4,
    double? space5,
    double? space6,
    double? space7,
    double? space8,
    double? fontXs,
    double? fontSm,
    double? fontBase,
    double? fontLg,
    double? fontXl,
  }) {
    return KimiTokens(
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgElevated: bgElevated ?? this.bgElevated,
      bgMuted: bgMuted ?? this.bgMuted,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      brand: brand ?? this.brand,
      brandSoft: brandSoft ?? this.brandSoft,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      thinking: thinking ?? this.thinking,
      toolCardBg: toolCardBg ?? this.toolCardBg,
      codeBg: codeBg ?? this.codeBg,
      mentionFileBg: mentionFileBg ?? this.mentionFileBg,
      mentionSkillBg: mentionSkillBg ?? this.mentionSkillBg,
      collaboratorColors: collaboratorColors ?? this.collaboratorColors,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
      radiusXl: radiusXl ?? this.radiusXl,
      radiusPill: radiusPill ?? this.radiusPill,
      space1: space1 ?? this.space1,
      space2: space2 ?? this.space2,
      space3: space3 ?? this.space3,
      space4: space4 ?? this.space4,
      space5: space5 ?? this.space5,
      space6: space6 ?? this.space6,
      space7: space7 ?? this.space7,
      space8: space8 ?? this.space8,
      fontXs: fontXs ?? this.fontXs,
      fontSm: fontSm ?? this.fontSm,
      fontBase: fontBase ?? this.fontBase,
      fontLg: fontLg ?? this.fontLg,
      fontXl: fontXl ?? this.fontXl,
    );
  }

  @override
  KimiTokens lerp(covariant KimiTokens? other, double t) {
    if (other == null) return this;
    return KimiTokens(
      bgCanvas: _lerpColor(bgCanvas, other.bgCanvas, t),
      bgSurface: _lerpColor(bgSurface, other.bgSurface, t),
      bgElevated: _lerpColor(bgElevated, other.bgElevated, t),
      bgMuted: _lerpColor(bgMuted, other.bgMuted, t),
      textPrimary: _lerpColor(textPrimary, other.textPrimary, t),
      textSecondary: _lerpColor(textSecondary, other.textSecondary, t),
      textTertiary: _lerpColor(textTertiary, other.textTertiary, t),
      borderSubtle: _lerpColor(borderSubtle, other.borderSubtle, t),
      borderStrong: _lerpColor(borderStrong, other.borderStrong, t),
      brand: _lerpColor(brand, other.brand, t),
      brandSoft: _lerpColor(brandSoft, other.brandSoft, t),
      success: _lerpColor(success, other.success, t),
      warning: _lerpColor(warning, other.warning, t),
      danger: _lerpColor(danger, other.danger, t),
      thinking: _lerpColor(thinking, other.thinking, t),
      toolCardBg: _lerpColor(toolCardBg, other.toolCardBg, t),
      codeBg: _lerpColor(codeBg, other.codeBg, t),
      mentionFileBg: _lerpColor(mentionFileBg, other.mentionFileBg, t),
      mentionSkillBg: _lerpColor(mentionSkillBg, other.mentionSkillBg, t),
      collaboratorColors: _lerpColorList(
        collaboratorColors,
        other.collaboratorColors,
        t,
      ),
      radiusSm: _lerpDouble(radiusSm, other.radiusSm, t),
      radiusMd: _lerpDouble(radiusMd, other.radiusMd, t),
      radiusLg: _lerpDouble(radiusLg, other.radiusLg, t),
      radiusXl: _lerpDouble(radiusXl, other.radiusXl, t),
      radiusPill: _lerpDouble(radiusPill, other.radiusPill, t),
      space1: _lerpDouble(space1, other.space1, t),
      space2: _lerpDouble(space2, other.space2, t),
      space3: _lerpDouble(space3, other.space3, t),
      space4: _lerpDouble(space4, other.space4, t),
      space5: _lerpDouble(space5, other.space5, t),
      space6: _lerpDouble(space6, other.space6, t),
      space7: _lerpDouble(space7, other.space7, t),
      space8: _lerpDouble(space8, other.space8, t),
      fontXs: _lerpDouble(fontXs, other.fontXs, t),
      fontSm: _lerpDouble(fontSm, other.fontSm, t),
      fontBase: _lerpDouble(fontBase, other.fontBase, t),
      fontLg: _lerpDouble(fontLg, other.fontLg, t),
      fontXl: _lerpDouble(fontXl, other.fontXl, t),
    );
  }

  static Color _lerpColor(Color a, Color b, double t) {
    return Color.lerp(a, b, t) ?? (t < 0.5 ? a : b);
  }

  static double _lerpDouble(double a, double b, double t) {
    return lerpDouble(a, b, t) ?? (t < 0.5 ? a : b);
  }

  static List<Color> _lerpColorList(List<Color> a, List<Color> b, double t) {
    if (a.length != b.length) return t < 0.5 ? a : b;
    return List<Color>.unmodifiable(<Color>[
      for (var i = 0; i < a.length; i++) _lerpColor(a[i], b[i], t),
    ]);
  }
}
