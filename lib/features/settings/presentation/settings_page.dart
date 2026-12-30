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

/// 设置主页：当前用户/主机信息卡、主题模式、连接诊断与网关管理入口、
/// 存储缓存入口与账号安全（退出登录不删除本地草稿与未发送消息）。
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

  /// 是否展示「网关管理与诊断」入口。
  final bool isAdmin;

  /// 非管理员也展示管理入口时置为 true（进入后由 403 友好提示兜底）。
  final bool showAdminEntry;

  final ThemeMode themeMode;
  final ConnectionSnapshot connectionSnapshot;
  final Stream<ConnectionSnapshot>? connectionStream;

  final ValueChanged<ThemeMode>? onThemeModeChanged;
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

  String get _avatarText {
    final name = widget.userName?.trim() ?? '';
    if (name.isEmpty) return 'K';
    return name.substring(0, 1).toUpperCase();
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

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final snapshot = widget.connectionSnapshot;
    final showAdminEntry = widget.isAdmin || widget.showAdminEntry;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                tokens.space4,
                tokens.space4,
                tokens.space4,
                tokens.space6,
              ),
              children: [
                _buildProfileCard(tokens, l10n, snapshot),
                SizedBox(height: tokens.space5),
                _SectionLabel(l10n.settingsAppearanceSection),
                SizedBox(height: tokens.space2),
                _GroupCard(
                  child: Padding(
                    padding: EdgeInsets.all(tokens.space3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.settingsThemeModeTitle,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        SizedBox(height: tokens.space2),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<ThemeMode>(
                            key: const ValueKey('theme-mode-segmented'),
                            showSelectedIcon: false,
                            style: SegmentedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            segments: [
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                icon: const Icon(
                                  Icons.brightness_auto_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.settingsThemeSystem),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                icon: const Icon(
                                  Icons.light_mode_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.settingsThemeLight),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                icon: const Icon(
                                  Icons.dark_mode_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.settingsThemeDark),
                              ),
                            ],
                            selected: <ThemeMode>{_themeMode},
                            onSelectionChanged: (selection) {
                              if (selection.isEmpty) return;
                              final next = selection.first;
                              setState(() => _themeMode = next);
                              widget.onThemeModeChanged?.call(next);
                            },
                          ),
                        ),
                        const Divider(height: 24),
                        ListTile(
                          key: const ValueKey('language-settings-tile'),
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.language_outlined),
                          title: Text(L10n.of(context).languageTitle),
                          subtitle: Text(
                            _localeModeLabel(L10n.of(context), _localeMode),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openLanguageSheet(context),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: tokens.space5),
                _SectionLabel(l10n.settingsConnectionSection),
                SizedBox(height: tokens.space2),
                _GroupCard(
                  child: Column(
                    children: [
                      ListTile(
                        key: const ValueKey('connection-diagnostics-tile'),
                        leading: const Icon(Icons.network_check_outlined),
                        title: Text(l10n.settingsConnectionStatusTitle),
                        subtitle: Text(l10n.settingsConnectionStatusSubtitle),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openConnectionDiagnostics,
                      ),
                      if (showAdminEntry) ...[
                        Divider(height: 1, color: tokens.borderSubtle),
                        ListTile(
                          key: const ValueKey('admin-entry-tile'),
                          leading: const Icon(
                            Icons.admin_panel_settings_outlined,
                          ),
                          title: Text(l10n.settingsMaintenanceTitle),
                          subtitle: Text(l10n.settingsMaintenanceSubtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _openGatewayAdmin,
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: tokens.space5),
                _SectionLabel(l10n.settingsStorageSection),
                SizedBox(height: tokens.space2),
                _GroupCard(
                  child: ListTile(
                    key: const ValueKey('cache-storage-tile'),
                    leading: const Icon(Icons.storage_outlined),
                    title: Text(l10n.settingsStorageSection),
                    subtitle: Text(l10n.settingsStorageSubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openCacheStorage,
                  ),
                ),
                SizedBox(height: tokens.space5),
                _SectionLabel(l10n.settingsAccountSection),
                SizedBox(height: tokens.space2),
                _GroupCard(
                  child: Column(
                    children: [
                      ListTile(
                        key: const ValueKey('change-password-tile'),
                        leading: const Icon(Icons.lock_outline),
                        title: Text(l10n.settingsChangePassword),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _handleChangePassword,
                      ),
                      Divider(height: 1, color: tokens.borderSubtle),
                      ListTile(
                        key: const ValueKey('logout-tile'),
                        leading: Icon(Icons.logout, color: tokens.danger),
                        title: Text(
                          l10n.settingsLogoutTitle,
                          style: TextStyle(color: tokens.danger),
                        ),
                        subtitle: Text(l10n.settingsLogoutSubtitle),
                        onTap: _confirmLogout,
                      ),
                    ],
                  ),
                ),
                if (widget.appVersion != null) ...[
                  SizedBox(height: tokens.space5),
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
          ),
        ),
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
    return Container(
      key: const ValueKey('settings-profile-card'),
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: tokens.brandSoft,
            child: Text(
              _avatarText,
              style: TextStyle(
                fontSize: tokens.fontXl,
                fontWeight: FontWeight.w600,
                color: tokens.brand,
              ),
            ),
          ),
          SizedBox(width: tokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontLg,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: tokens.space2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.brandSoft,
                        borderRadius: BorderRadius.circular(tokens.radiusPill),
                      ),
                      child: Text(
                        _roleLabel,
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          fontWeight: FontWeight.w600,
                          color: tokens.brand,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tokens.space1),
                Text(
                  widget.hostName?.trim().isNotEmpty == true
                      ? widget.hostName!.trim()
                      : l10n.settingsNoHost,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textSecondary,
                  ),
                ),
                SizedBox(height: tokens.space1),
                Text(
                  widget.gatewayUrl?.trim().isNotEmpty == true
                      ? widget.gatewayUrl!.trim()
                      : '--',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
                SizedBox(height: tokens.space2),
                Wrap(
                  spacing: tokens.space3,
                  runSpacing: tokens.space1,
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
                        SizedBox(width: tokens.space1),
                        Text(
                          phaseLabel,
                          key: const ValueKey('settings-connection-phase'),
                          style: TextStyle(
                            fontSize: tokens.fontXs,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (widget.gatewayVersion?.trim().isNotEmpty == true)
                      Text(
                        l10n.settingsVersionLabel(
                          widget.gatewayVersion!.trim(),
                        ),
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          color: tokens.textTertiary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(left: tokens.space1),
      child: Text(
        text,
        style: TextStyle(
          fontSize: tokens.fontSm,
          fontWeight: FontWeight.w600,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: tokens.bgElevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        side: BorderSide(color: tokens.borderSubtle),
      ),
      child: child,
    );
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
