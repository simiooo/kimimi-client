import 'package:material_ui/material_ui.dart';

/// Lucide 线性图标常量（与 `lucide_icons` 0.257.0 的 codepoint / 字体一致）。
///
/// `lucide_icons` 包内 `LucideIconData extends IconData` 在当前 Flutter
/// （`IconData` 为 `final class`）下无法通过 kernel 编译，因此在 feature 内
/// 直接声明等价的 `IconData` 常量，避免依赖该包源码同时保留 Lucide 视觉。
abstract final class KimiLucideIcons {
  static const String _family = 'Lucide';
  static const String _package = 'lucide_icons';

  static const IconData activitySquare = IconData(
    0xf102,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData alertCircle = IconData(
    0xf10b,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData alertTriangle = IconData(
    0xf10d,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData archive = IconData(
    0xf130,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData archiveRestore = IconData(
    0xf131,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData arrowUp = IconData(
    0xf15b,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData check = IconData(
    0xf1ee,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData chevronRight = IconData(
    0xf1fb,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData circle = IconData(
    0xf20b,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData edit3 = IconData(
    0xf292,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData file = IconData(
    0xf2a5,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData folder = IconData(
    0xf2f8,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData folderPlus = IconData(
    0xf30d,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData gitFork = IconData(
    0xf331,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData home = IconData(
    0xf35e,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData lock = IconData(
    0xf3ae,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData messageCircle = IconData(
    0xf3cd,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData moreHorizontal = IconData(
    0xf3ed,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData pencil = IconData(
    0xf43d,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData pin = IconData(
    0xf450,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData plus = IconData(
    0xf45e,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData search = IconData(
    0xf4ad,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData shield = IconData(
    0xf4bf,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData shieldAlert = IconData(
    0xf4c0,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData trash2 = IconData(
    0xf546,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData userPlus = IconData(
    0xf56e,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData users = IconData(
    0xf574,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData x = IconData(
    0xf59e,
    fontFamily: _family,
    fontPackage: _package,
  );
}
