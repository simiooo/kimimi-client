import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../core/connection/connection_state.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'connection_diagnostics_page.dart';
import 'gateway_admin_page.dart';

/// 设置主页：Muse 风格灰底白卡，包含账户/状态卡、外观与语言、已归档入口、
/// 连接诊断与设备维护、存储缓存入口与账号安全（退出登录不删除本地草稿与未发送消息）。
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

  /// 是否展示「连接与设备维护」入口。
  final bool isAdmin;

  /// 非管理员也展示管理入口时置为 true（进入后由 403 友好提示兜底）。
  final bool showAdminEntry;

  final ThemeMode themeMode;
  final ConnectionSnapshot connectionSnapshot;
  final Stream<ConnectionSnapshot>? connectionStream;

  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback? onOpenArchived;
  final VoidCallback? onOpenConnectionDiagnostics;
  final VoidCallback? onReconnectNow;
  final Future<void> Function()? onRefreshProbes;
  final VoidCallback? onReAuth;

  final VoidCallback? onOpenCacheStorage;
  final WidgetBuilder? cacheStorageBuilder;

  final VoidCallback? onOpenGatewayAdmin;
  final WidgetBuilder? gatewayAdminBuilder;
  final AdminGatewayApi? adminApi;
  final SaveDiagnosticBytesCallback? saveBytesCallback;
  final ValueChanged<bool>? onToggleLiveDiag;
  final List<String> sessionCandidates;

  final VoidCallback? onChangePassword;
  final VoidCallback? onOpenAccountManagement;
  final VoidCallback? onLogout;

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

  String get _displayName {
    final name = widget.userName?.trim() ?? '';
    return name.isEmpty ? L10n.of(context).settingsGuestUser : name;
  }

  String get _roleLabel {
    final l10n = L10n.of(context);
    switch ((widget.systemRole ?? '').trim().toLowerCase()) {
      case 'admin':
        return l10n.settingsRoleAdmin;
      case 'member':
        return l10n.settingsRoleMember;
      case 'owner':
        return l10n.settingsRoleOwner;
      default:
        return l10n.settingsRoleGuest;
    }
  }

  Color _phaseColor(KimiTokens tokens, ConnectionPhase phase) {
    switch (phase) {
      case ConnectionPhase.online:
        return tokens.success;
      case ConnectionPhase.connecting:
      case ConnectionPhase.reconnecting:
        return tokens.warning;
      case ConnectionPhase.offline:
        return tokens.danger;
      case ConnectionPhase.disconnected:
        return tokens.textTertiary;
    }
  }

  void _openConnectionDiagnostics() {
    if (widget.onOpenConnectionDiagnostics != null) {
      widget.onOpenConnectionDiagnostics!.call();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ConnectionDiagnosticsPage(
          initialSnapshot: widget.connectionSnapshot,
          connectionStream: widget.connectionStream,
          hostUrl: widget.gatewayUrl,
          onReconnectNow: widget.onReconnectNow,
          onRefreshProbes: widget.onRefreshProbes,
          onReAuth: widget.onReAuth,
        ),
      ),
    );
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
    _showSnack(L10n.of(context).settingsStorageNotConfigured);
  }

  void _openGatewayAdmin() {
    if (widget.onOpenGatewayAdmin != null) {
      widget.onOpenGatewayAdmin!.call();
      return;
    }
    final builder = widget.gatewayAdminBuilder;
    if (builder != null) {
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: builder));
      return;
    }
    final api = widget.adminApi;
    if (api != null) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => GatewayAdminPage(
            api: api,
            currentUserId: widget.userId,
            saveBytesCallback: widget.saveBytesCallback,
            onToggleLiveDiag: widget.onToggleLiveDiag,
            sessionCandidates: widget.sessionCandidates,
          ),
        ),
      );
      return;
    }
    _showSnack(L10n.of(context).settingsAdminNotConfigured);
  }

  void _handleChangePassword() {
    if (widget.onChangePassword != null) {
      widget.onChangePassword!.call();
      return;
    }
    _showSnack(L10n.of(context).settingsChangePasswordOnLogin);
  }

  void _openArchivedProjects() {
    widget.onOpenArchived?.call();
  }

  Future<void> _confirmLogout() async {
    final l10n = L10n.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsLogoutTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.settingsLogoutConfirmBody),
              const SizedBox(height: 8),
              Text(
                l10n.settingsLogoutCurrentAccount(_displayName),
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('logout-cancel-button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('logout-confirm-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsLogoutAction),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    widget.onLogout?.call();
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
    final snapshot = widget.connectionSnapshot;
    final showAdminEntry = widget.isAdmin || widget.showAdminEntry;

    return MuseScaffold(
      child: ListView(
        key: const ValueKey('settings-list'),
        padding: const EdgeInsets.fromLTRB(
          kMusePagePaddingH,
          4,
          kMusePagePaddingH,
          120,
        ),
        children: [
          _centered(_buildProfileCard(tokens, l10n, snapshot)),
          const SizedBox(height: kMuseSectionGap),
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
              child: Column(
                children: [
                  MuseMenuRow(
                    key: const ValueKey('connection-diagnostics-tile'),
                    icon: Icons.network_check_outlined,
                    title: l10n.settingsConnectionStatusTitle,
                    onTap: _openConnectionDiagnostics,
                  ),
                  if (showAdminEntry) ...[
                    const MuseRowDivider(),
                    MuseMenuRow(
                      key: const ValueKey('admin-entry-tile'),
                      icon: Icons.tune_outlined,
                      title: l10n.settingsMaintenanceTitle,
                      subtitle: l10n.settingsMaintenanceSubtitle,
                      onTap: _openGatewayAdmin,
                    ),
                  ],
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
          const SizedBox(height: kMuseSectionGap),
          _centered(
            MuseGroupCard(
              child: Column(
                children: [
                  if (widget.isAdmin) ...[
                    MuseMenuRow(
                      key: const ValueKey('account-management-tile'),
                      icon: Icons.manage_accounts_outlined,
                      title: l10n.accountManagementTitle,
                      onTap: widget.onOpenAccountManagement ?? () {},
                    ),
                    const MuseRowDivider(),
                  ],
                  MuseMenuRow(
                    key: const ValueKey('change-password-tile'),
                    icon: Icons.lock_outline,
                    title: l10n.settingsChangePassword,
                    onTap: _handleChangePassword,
                  ),
                  const MuseRowDivider(),
                  MuseMenuRow(
                    key: const ValueKey('logout-tile'),
                    icon: Icons.logout,
                    title: l10n.settingsLogoutTitle,
                    subtitle: l10n.settingsLogoutSubtitle,
                    iconColor: tokens.danger,
                    textColor: tokens.danger,
                    onTap: _confirmLogout,
                  ),
                ],
              ),
            ),
          ),
          if (widget.appVersion != null) ...[
            const SizedBox(height: kMuseSectionGap),
            Center(
              child: Text(
                l10n.settingsVersionLabel(widget.appVersion!),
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

  Widget _buildProfileCard(
    KimiTokens tokens,
    AppLocalizations l10n,
    ConnectionSnapshot snapshot,
  ) {
    final phaseColor = _phaseColor(tokens, snapshot.phase);
    final phaseLabel = connectionPhaseLabel(
      snapshot.phase,
      attempt: snapshot.attempt,
      l10n: l10n,
    );
    final hostLabel = widget.hostName?.trim().isNotEmpty == true
        ? widget.hostName!.trim()
        : l10n.settingsNoHost;

    return MuseGroupCard(
      key: const ValueKey('settings-profile-card'),
      padding: const EdgeInsets.all(kMuseCardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _roleLabel,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  fontWeight: FontWeight.w500,
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hostLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: phaseColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    phaseLabel,
                    key: const ValueKey('settings-connection-phase'),
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
              if (widget.gatewayVersion?.trim().isNotEmpty == true)
                Text(
                  l10n.settingsVersionLabel(widget.gatewayVersion!.trim()),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: kMuseItemGap),
            child: Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
          ),
          const SizedBox(height: 4),
          TextButton(
            key: const ValueKey('profile-connection-action'),
            onPressed: _openConnectionDiagnostics,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
              foregroundColor: tokens.brand,
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            child: Text(l10n.settingsConnectionStatusSubtitle),
          ),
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
