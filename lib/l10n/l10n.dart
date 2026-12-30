import 'package:material_ui/material_ui.dart'
    show BuildContext, Locale, Localizations;

import 'gen/app_localizations.dart';
import 'gen/app_localizations_en.dart';
import 'gen/app_localizations_zh.dart';

export 'gen/app_localizations.dart';

/// 统一文案入口：优先读取当前上下文的 `AppLocalizations`；若调用方处于未注册
/// 本地化代理的独立测试或旧外壳中，回落中文实例避免旧断言失效。
abstract final class L10n {
  static AppLocalizations current = AppLocalizationsZh();

  static AppLocalizations of(BuildContext context) {
    final found = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return found ?? current;
  }

  static AppLocalizations forLocale(Locale locale) =>
      forCode(locale.languageCode);

  static AppLocalizations forCode(String code) {
    if (code.toLowerCase().startsWith('en')) return AppLocalizationsEn();
    return AppLocalizationsZh();
  }

  static Locale resolveLocale(Locale? deviceLocale) {
    if (deviceLocale?.languageCode.toLowerCase() == 'zh') {
      return const Locale('zh');
    }
    return const Locale('en');
  }
}
