import 'package:material_ui/material_ui.dart';

/// 官方线性图标（Lucide）在本端的常量封装。
///
/// `lucide_icons` 包在 Flutter 3.50 下其 `LucideIconData extends IconData`
/// 无法通过编译（`IconData` 已标记为 `final`），这里直接使用同一套
/// `Lucide` 字体与官方码点构造 `IconData`，保持视觉一致。
abstract final class KimiIcons {
  static const String _family = 'Lucide';
  static const String _package = 'lucide_icons';

  static const IconData alertCircle = IconData(
    0xf10b,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData arrowLeft = IconData(
    0xf14f,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData cameraOff = IconData(
    0xf1e0,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData check = IconData(
    0xf1ee,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData checkCircle = IconData(
    0xf1f0,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData clipboard = IconData(
    0xf218,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData eye = IconData(
    0xf29c,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData eyeOff = IconData(
    0xf29d,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData globe = IconData(
    0xf33a,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData keyRound = IconData(
    0xf377,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData keyboard = IconData(
    0xf379,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData lock = IconData(
    0xf3ae,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData pencil = IconData(
    0xf43d,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData plus = IconData(
    0xf45e,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData refreshCw = IconData(
    0xf480,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData scanLine = IconData(
    0xf4a4,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData server = IconData(
    0xf4b5,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData shieldCheck = IconData(
    0xf4c1,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData sparkles = IconData(
    0xf4e8,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData trash2 = IconData(
    0xf546,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData user = IconData(
    0xf564,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData userPlus = IconData(
    0xf56e,
    fontFamily: _family,
    fontPackage: _package,
  );
  static const IconData wifi = IconData(
    0xf596,
    fontFamily: _family,
    fontPackage: _package,
  );
}
