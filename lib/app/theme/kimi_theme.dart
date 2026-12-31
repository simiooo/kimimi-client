import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'kimi_tokens.dart';

export 'kimi_tokens.dart';

/// 与画布/卡片亮度匹配的系统状态栏与导航栏样式（保证浅色主题下时钟与电量为深色可见图标）。
SystemUiOverlayStyle kimiSystemOverlayStyle(Brightness brightness) {
  final isLightTheme = brightness == Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isLightTheme ? Brightness.dark : Brightness.light,
    statusBarBrightness: isLightTheme ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: isLightTheme
        ? Brightness.dark
        : Brightness.light,
  );
}

/// 中文友好的系统字体回退栈（不引入外网字体下载）。
const List<String> kimiFontFallback = <String>[
  'PingFang SC',
  'Hiragino Sans GB',
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'WenQuanYi Micro Hei',
];

/// 等宽字体回退栈（代码 / 指纹展示）。
const List<String> kimiMonoFontFallback = <String>[
  'SF Mono',
  'Menlo',
  'Cascadia Mono',
  'Consolas',
  'monospace',
];

/// 官方风格 Material 3 主题构建器。
abstract final class KimiTheme {
  static ThemeData light() => _build(KimiTokens.light(), Brightness.light);

  static ThemeData dark() => _build(KimiTokens.dark(), Brightness.dark);

  static ThemeData of(Brightness brightness) =>
      brightness == Brightness.dark ? dark() : light();

  static ThemeData _build(KimiTokens t, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme =
        (isDark ? const ColorScheme.dark() : const ColorScheme.light())
            .copyWith(
              primary: t.brand,
              onPrimary: Colors.white,
              secondary: t.brand,
              onSecondary: Colors.white,
              primaryContainer: t.brandSoft,
              onPrimaryContainer: t.brand,
              secondaryContainer: t.brandSoft,
              onSecondaryContainer: t.brand,
              surfaceTint: Colors.transparent,
              surface: t.bgElevated,
              onSurface: t.textPrimary,
              onSurfaceVariant: t.textSecondary,
              surfaceContainer: t.bgElevated,
              surfaceContainerHigh: t.bgSurface,
              surfaceContainerLow: t.bgElevated,
              error: t.danger,
              onError: Colors.white,
              outline: Colors.transparent,
              outlineVariant: Colors.transparent,
            );

    final baseTextTheme =
        TextTheme(
          displaySmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
          headlineSmall: TextStyle(
            fontSize: t.fontXl + 2,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
          titleLarge: TextStyle(
            fontSize: t.fontXl,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
          titleMedium: TextStyle(
            fontSize: t.fontLg,
            fontWeight: FontWeight.w500,
            color: t.textPrimary,
            height: 1.35,
          ),
          titleSmall: TextStyle(
            fontSize: t.fontBase,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
            height: 1.35,
          ),
          bodyLarge: TextStyle(
            fontSize: t.fontLg,
            color: t.textPrimary,
            height: 1.45,
          ),
          bodyMedium: TextStyle(
            fontSize: t.fontBase,
            color: t.textPrimary,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            fontSize: t.fontSm,
            color: t.textSecondary,
            height: 1.4,
          ),
          labelLarge: TextStyle(
            fontSize: t.fontBase,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
          labelMedium: TextStyle(
            fontSize: t.fontSm,
            fontWeight: FontWeight.w500,
            color: t.textSecondary,
          ),
          labelSmall: TextStyle(fontSize: t.fontXs, color: t.textTertiary),
        ).apply(
          fontFamilyFallback: kimiFontFallback,
          bodyColor: t.textPrimary,
          displayColor: t.textPrimary,
        );

    final pillShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(26),
    );
    const buttonMinSize = Size(64, 44);
    final buttonPadding = EdgeInsets.symmetric(
      horizontal: t.space5,
      vertical: t.space3,
    );
    final buttonTextStyle = WidgetStatePropertyAll<TextStyle>(
      TextStyle(
        fontSize: t.fontBase,
        fontWeight: FontWeight.w600,
        fontFamilyFallback: kimiFontFallback,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: t.bgCanvas,
      canvasColor: t.bgCanvas,
      dividerColor: t.borderSubtle,
      splashFactory: InkSparkle.splashFactory,
      fontFamilyFallback: kimiFontFallback,
      textTheme: baseTextTheme,
      extensions: <ThemeExtension<dynamic>>[t],
      appBarTheme: AppBarThemeData(
        systemOverlayStyle: kimiSystemOverlayStyle(brightness),
        backgroundColor: t.bgCanvas,
        foregroundColor: t.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: t.fontLg,
          fontWeight: FontWeight.w600,
          color: t.textPrimary,
          fontFamilyFallback: kimiFontFallback,
        ),
        shape: const Border(),
      ),
      cardTheme: CardThemeData(
        color: t.bgElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusLg),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: t.bgElevated,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: t.space5,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: t.textTertiary, fontSize: t.fontBase),
        labelStyle: TextStyle(color: t.textSecondary, fontSize: t.fontBase),
        errorStyle: TextStyle(color: t.danger, fontSize: t.fontSm),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: t.brand.withValues(alpha: 0.35),
          disabledForegroundColor: t.textTertiary,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pillShape,
          textStyle: buttonTextStyle.value,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.bgElevated,
          foregroundColor: t.textPrimary,
          disabledBackgroundColor: t.bgSurface,
          disabledForegroundColor: t.textTertiary,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pillShape,
          elevation: 0,
          side: BorderSide.none,
          textStyle: buttonTextStyle.value,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: t.bgElevated,
          foregroundColor: t.textPrimary,
          disabledForegroundColor: t.textTertiary,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pillShape,
          side: BorderSide.none,
          textStyle: buttonTextStyle.value,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.brand,
          disabledForegroundColor: t.textTertiary,
          minimumSize: const Size(48, 40),
          padding: EdgeInsets.symmetric(
            horizontal: t.space3,
            vertical: t.space2,
          ),
          shape: pillShape,
          textStyle: buttonTextStyle.value,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: t.textPrimary,
          minimumSize: const Size(44, 44),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.bgElevated,
        modalBackgroundColor: t.bgElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: false,
        dragHandleColor: t.borderStrong,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.bgElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: baseTextTheme.titleMedium,
        contentTextStyle: baseTextTheme.bodyMedium,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusXl),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.bgElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: t.bgElevated,
        selectedColor: t.brandSoft,
        disabledColor: t.bgSurface,
        side: BorderSide.none,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        showCheckmark: true,
        checkmarkColor: t.brand,
      ),
      dividerTheme: DividerThemeData(
        color: t.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? t.bgElevated : const Color(0xFF2B2B2B),
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontSize: t.fontBase,
          fontFamilyFallback: kimiFontFallback,
        ),
        behavior: SnackBarBehavior.floating,
        shape: pillShape,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.brand,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.brand,
        linearTrackColor: t.bgSurface,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.brand,
        selectionColor: t.brand.withValues(alpha: 0.25),
        selectionHandleColor: t.brand,
      ),
    );
  }
}

/// Kimi 官方链接蓝（`--color-link`）：用于输入框内 mention / command 蓝色文字。
Color kimiLinkColor(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF47A0FF)
      : const Color(0xFF0A5AD0);
}

/// Kimi 官方中性选中填充（`--color-selected` `fills.f2`）：选中态表示「位置」而非动作。
Color kimiSelectedFill(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? const Color(0x1AFFFFFF)
      : const Color(0x0D000000);
}

/// 悬浮控件（圆钮、胶囊）的柔和低饱和投影（仅用于悬浮层，平面卡片保持 elevation 0）。
const List<BoxShadow> kFloatingSoftShadow = <BoxShadow>[
  BoxShadow(color: Color(0x0A000000), blurRadius: 16, offset: Offset(0, 3)),
];

Color kimiChatCanvasColor(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? KimiTokens.of(context).bgCanvas
      : const Color(0xFFF3F4F6);
}

Color kimiChatCardSurfaceColor(BuildContext context) {
  return KimiTokens.of(context).bgElevated;
}
