import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../core/connection/connection_state.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';

/// 设置主页（纯本机 / 应用级设置）：外观与语言、已归档入口、存储缓存入口与
/// 版本号。电脑实例的用户、连接状态、认证与维护入口都挂在各自电脑详情下。
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.userName,
    this.systemRole,
    this.userId,
    this.hostName,
    this.gatewayUrl,
    this.gatewayVersion,
    this.appVersion,
    this.isAdmin = false,
    this.showAdminEntry = false,
    this.themeMode = ThemeMode.system,
    this.connectionSnapshot = const ConnectionSnapshot(),
    this.connectionStream,
    this.onThemeModeChanged,
    this.localeMode = 'system',
    this.onLocaleModeChanged,
    this.onOpenArchived,
    this.onOpenConnectionDiagnostics,
    this.onReconnectNow,
    this.onRefreshProbes,
    this.onReAuth,
    this.onOpenCacheStorage,
    this.cacheStorageBuilder,
    this.onOpenGatewayAdmin,
    this.gatewayAdminBuilder,
    this.adminApi,
    this.saveBytesCallback,
    this.onToggleLiveDiag,
    this.sessionCandidates = const <String>[],
    this.onChangePassword,
    this.onOpenAccountManagement,
    this.onLogout,
    this.hostStatusLabel,
    this.onManageHost,
    this.onOpenPermissionRules,
  });

  final String localeMode;
  final ValueChanged<String>? onLocaleModeChanged;

  final String? userName;
  final String? systemRole;
  final String? userId;
  final String? hostName;
  final String? gatewayUrl;
  final String? gatewayVersion;
  final String? appVersion;

  /// 兼容旧参数：设置页不再展示单实例维护入口。
  final bool isAdmin;

  /// 兼容旧参数：设置页不再展示单实例维护入口。
  final bool showAdminEntry;

  final ThemeMode themeMode;
  final ConnectionSnapshot connectionSnapshot;
  final Stream<ConnectionSnapshot>? connectionStream;

  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback? onOpenArchived;

  /// 兼容旧参数：连接诊断已迁到电脑详情。
  final VoidCallback? onOpenConnectionDiagnostics;
  final VoidCallback? onReconnectNow;
  final Future<void> Function()? onRefreshProbes;
  final VoidCallback? onReAuth;

  final VoidCallback? onOpenCacheStorage;
  final WidgetBuilder? cacheStorageBuilder;

  /// 兼容旧参数：维护后台已迁到电脑详情。
  final VoidCallback? onOpenGatewayAdmin;
  final WidgetBuilder? gatewayAdminBuilder;
  final AdminGatewayApi? adminApi;
  final SaveDiagnosticBytesCallback? saveBytesCallback;
  final ValueChanged<bool>? onToggleLiveDiag;
  final List<String> sessionCandidates;

  /// 兼容旧参数：账号操作已迁到电脑详情。
  final VoidCallback? onChangePassword;
  final VoidCallback? onOpenAccountManagement;
  final VoidCallback? onLogout;

  /// 兼容旧参数：三态连接文案已迁到电脑详情。
  final String? hostStatusLabel;

  /// 兼容旧参数：电脑详情入口已迁到电脑列表。
  final VoidCallback? onManageHost;

  /// 兼容旧参数：权限说明已迁到电脑详情。
  final VoidCallback? onOpenPermissionRules;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late ThemeMode _themeMode;
  late String _localeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.themeMode;
    _localeMode = widget.localeMode;
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeMode != widget.themeMode) {
      _themeMode = widget.themeMode;
    }
    if (widget.localeMode != oldWidget.localeMode) {
      _localeMode = widget.localeMode;
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openCacheStorage() {
    if (widget.onOpenCacheStorage != null) {
      widget.onOpenCacheStorage!.call();
      return;
    }
    final builder = widget.cacheStorageBuilder;
    if (builder != null) {
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: builder));
      return;
    }
    try {
      context.push('/settings/cache');
      return;
    } catch (_) {
      // 独立 widget 场景未挂载路由时回退为轻量提示。
    }
    _showSnack(L10n.of(context).settingsStorageNotConfigured);
  }

  void _openArchivedProjects() {
    widget.onOpenArchived?.call();
  }

  Widget _centered(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);

    return MuseScaffold(
      child: ListView(
        key: const ValueKey('settings-list'),
        padding: const EdgeInsets.fromLTRB(
          kMusePagePaddingH,
          4,
          kMusePagePaddingH,
          96,
        ),
        children: [
          _centered(
            MuseGroupCard(
              child: Column(
                children: [
                  MuseMenuRow(
                    key: const ValueKey('theme-settings-tile'),
                    icon: Icons.color_lens_outlined,
                    title: l10n.settingsThemeModeTitle,
                    trailingText: _themeModeLabel(l10n, _themeMode),
                    onTap: () => _openThemeSheet(context),
                  ),
                  const MuseRowDivider(),
                  MuseMenuRow(
                    key: const ValueKey('language-settings-tile'),
                    icon: Icons.language_outlined,
                    title: l10n.languageTitle,
                    trailingText: _localeModeLabel(l10n, _localeMode),
                    onTap: () => _openLanguageSheet(context),
                  ),
                  const MuseRowDivider(),
                  MuseMenuRow(
                    key: const ValueKey('archived-projects-tile'),
                    icon: Icons.archive_outlined,
                    title: l10n.projArchived,
                    onTap: _openArchivedProjects,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: kMuseSectionGap),
          _centered(
            MuseGroupCard(
              child: MuseMenuRow(
                key: const ValueKey('cache-storage-tile'),
                icon: Icons.storage_outlined,
                title: l10n.settingsStorageSection,
                subtitle: l10n.settingsStorageSubtitle,
                onTap: _openCacheStorage,
              ),
            ),
          ),
          if (widget.appVersion != null) ...[
            const SizedBox(height: kMuseSectionGap),
            Center(
              child: Text(
                l10n.settingsVersionLabel(widget.appVersion!),
                key: const ValueKey('settings-version-label'),
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textTertiary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openThemeSheet(BuildContext context) async {
    final l10n = L10n.of(context);
    await showGentleSheet<void>(
      context,
      titleRow: Text(l10n.settingsThemeModeTitle),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in <(ThemeMode, String, String)>[
              (ThemeMode.system, 'system', l10n.settingsThemeSystem),
              (ThemeMode.light, 'light', l10n.settingsThemeLight),
              (ThemeMode.dark, 'dark', l10n.settingsThemeDark),
            ])
              ListTile(
                key: ValueKey('theme-option-${entry.$2}'),
                title: Text(entry.$3),
                trailing: _themeMode == entry.$1
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : const Icon(Icons.circle_outlined),
                onTap: () {
                  setState(() => _themeMode = entry.$1);
                  widget.onThemeModeChanged?.call(entry.$1);
                  Navigator.of(context).maybePop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openLanguageSheet(BuildContext context) async {
    final l10n = L10n.of(context);
    await showGentleSheet<void>(
      context,
      titleRow: Text(l10n.languageTitle),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in <(String, String)>[
              ('system', l10n.languageSystem),
              ('zh', l10n.languageChinese),
              ('en', l10n.languageEnglish),
            ])
              ListTile(
                key: ValueKey('language-option-${entry.$1}'),
                title: Text(entry.$2),
                trailing: _localeMode == entry.$1
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : const Icon(Icons.circle_outlined),
                onTap: () {
                  setState(() => _localeMode = entry.$1);
                  widget.onLocaleModeChanged?.call(entry.$1);
                  Navigator.of(context).maybePop();
                },
              ),
          ],
        ),
      ),
    );
  }
}

String _themeModeLabel(AppLocalizations l10n, ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return l10n.settingsThemeLight;
    case ThemeMode.dark:
      return l10n.settingsThemeDark;
    case ThemeMode.system:
      return l10n.settingsThemeSystem;
  }
}

String _localeModeLabel(AppLocalizations l10n, String mode) {
  switch (mode) {
    case 'zh':
      return l10n.languageChinese;
    case 'en':
      return l10n.languageEnglish;
    default:
      return l10n.languageSystem;
  }
}
