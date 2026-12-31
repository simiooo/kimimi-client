import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_auth_connection_status.dart';
import '../domain/host_models.dart';
import '../state/host_auth_summary_provider.dart';
import '../state/hosts_providers.dart';
import 'add_or_edit_host_page.dart';
import '../../instance_admin/ui/kimi_account_page.dart';
import '../../instance_admin/ui/providers_overview_page.dart';

/// 删除电脑确认弹窗 + 删除逻辑（列表页与详情页共用）。
///
/// 默认保留本机未发送草稿，勾选后才 `purgeDrafts=true`。删除成功后关闭详情页：
/// [onDeleted] 非空时回调上层导航，否则 `Navigator.maybePop`。
Future<void> confirmDeleteHost(
  BuildContext context,
  WidgetRef ref,
  AppHostProfile host, {
  VoidCallback? onDeleted,
}) async {
  var purgeDrafts = false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final tokens = KimiTokens.of(context);
          final l10n = L10n.of(context);
          return AlertDialog(
            key: const ValueKey('delete-host-dialog'),
            title: Text(l10n.hostDeleteDialogTitle(host.name)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.hostDeleteDialogBody,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textSecondary,
                    height: 1.5,
                  ),
                ),
                SizedBox(height: tokens.space3),
                InkWell(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  onTap: () => setDialogState(() => purgeDrafts = !purgeDrafts),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: tokens.space1),
                    child: Row(
                      children: [
                        Checkbox(
                          key: const ValueKey('purge-drafts-checkbox'),
                          value: purgeDrafts,
                          activeColor: tokens.danger,
                          onChanged: (value) => setDialogState(
                            () => purgeDrafts = value ?? false,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            l10n.hostDeletePurgeDrafts,
                            style: TextStyle(
                              fontSize: tokens.fontSm,
                              color: tokens.danger,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                key: const ValueKey('cancel-delete-host-button'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: const ValueKey('confirm-delete-host-button'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.danger,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  purgeDrafts
                      ? l10n.hostDeleteWithDrafts
                      : l10n.hostDeleteComputer,
                ),
              ),
            ],
          );
        },
      );
    },
    useRootNavigator: true,
  );
  if (confirmed != true || !context.mounted) return;
  await ref
      .read(hostsNotifierProvider.notifier)
      .deleteHost(host.hostId, purgeDrafts: purgeDrafts);
  if (!context.mounted) return;
  final l10n = L10n.of(context);
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text(
        purgeDrafts ? l10n.hostDeletedWithDrafts : l10n.hostDeletedKeptDrafts,
      ),
    ),
  );
  final callback = onDeleted;
  if (callback != null) {
    callback();
  } else {
    Navigator.of(context).maybePop();
  }
}

/// 设备详情管理页：概览卡片 + 连接/编辑/重新检测/删除。
class HostDetailPage extends ConsumerStatefulWidget {
  const HostDetailPage({
    super.key,
    required this.hostId,
    this.onOpenEditor,
    this.onDeleted,
    this.onReconnectNow,
    this.onOpenDiagnostics,
    this.onLoginRequested,
    this.onLogoutRequested,
    this.onOpenAccountAdmin,
    this.onOpenKimiAccount,
    this.onOpenProviders,
    this.onChangePasswordRequested,
    this.onOpenPermissionRules,
    this.onOpenGatewayAdmin,
    this.showAdminEntry = false,
    this.authSummaryOverride,
  });

  final String hostId;

  /// 自定义「编辑电脑」跳转；为空时内部 Navigator 打开 [AddOrEditHostPage]。
  final void Function(AppHostProfile host)? onOpenEditor;

  /// 删除成功后的自定义回调（如 go_router 返回列表）；为空时 `maybePop`。
  final VoidCallback? onDeleted;

  /// 立即重连/重新检查连接。
  final Future<void> Function()? onReconnectNow;

  /// 查看延迟与网络波动（打开连接诊断页）。
  final VoidCallback? onOpenDiagnostics;

  /// 跳转这台电脑的登录页。
  final VoidCallback? onLoginRequested;

  /// 退出这台电脑的登录（只影响该电脑实例）。
  final Future<void> Function()? onLogoutRequested;

  /// 打开 Gateway 成员管理（仅管理员可见）。
  final VoidCallback? onOpenAccountAdmin;

  /// 打开 Kimi 官方账户与套餐管理。
  final VoidCallback? onOpenKimiAccount;

  /// 打开模型供应商管理。
  final VoidCallback? onOpenProviders;

  /// 修改密码（当前账号）。
  final Future<void> Function()? onChangePasswordRequested;

  /// 打开权限规则说明；为空时不显示该行。
  final VoidCallback? onOpenPermissionRules;

  /// 打开这台电脑的维护后台（仅管理员或显式开放时展示）。
  final VoidCallback? onOpenGatewayAdmin;

  /// 非管理员也展示维护入口时置为 true（进入后由 403 友好提示兜底）。
  final bool showAdminEntry;

  /// 只读展示覆盖（纯 widget 测试注入三态）；为空时读取
  /// `hostAuthSummaryProvider(hostId)`。
  final HostAuthSummary? authSummaryOverride;

  @override
  ConsumerState<HostDetailPage> createState() => _HostDetailPageState();
}

class _HostDetailPageState extends ConsumerState<HostDetailPage> {
  bool _reconnecting = false;
  bool _loggingOut = false;
  bool _changingPassword = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(hostsNotifierProvider);
      if (state.loading) return;
      if (state.hosts.any((host) => host.hostId == widget.hostId)) return;
      Future<void>.microtask(() async {
        if (!mounted) return;
        try {
          await ref.read(hostsNotifierProvider.notifier).load();
        } catch (_) {}
      });
    });
  }

  Future<bool> _addressProbe(String normalizedBaseUrl) async {
    try {
      final probe = ref.read(hostProbeClientProvider);
      final result = await probe.probe(
        normalizedBaseUrl,
        timeout: const Duration(seconds: 4),
      );
      return result.reachable;
    } catch (_) {
      return false;
    }
  }

  Future<void> _openEditor(AppHostProfile host) async {
    final callback = widget.onOpenEditor;
    if (callback != null) {
      callback(host);
      return;
    }
    final saved = await Navigator.of(context).push<AppHostProfile>(
      MaterialPageRoute<AppHostProfile>(
        builder: (_) =>
            AddOrEditHostPage(hostId: host.hostId, addressProbe: _addressProbe),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      await ref.read(hostsNotifierProvider.notifier).load();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showUnavailable() {
    _showSnack(L10n.of(context).hostDetailActionUnavailable);
  }

  void _handleLoginRequested() {
    final callback = widget.onLoginRequested;
    if (callback == null) {
      _showUnavailable();
      return;
    }
    callback();
  }

  Future<void> _handleChangePassword() async {
    if (_changingPassword) return;
    final callback = widget.onChangePasswordRequested;
    if (callback == null) {
      _showUnavailable();
      return;
    }
    setState(() => _changingPassword = true);
    try {
      await callback();
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  Future<void> _reconnectHost(AppHostProfile host) async {
    if (_reconnecting) return;
    setState(() => _reconnecting = true);
    try {
      final callback = widget.onReconnectNow;
      if (callback != null) {
        await callback();
      } else {
        try {
          final services = ref.read(appServicesProvider);
          await services.reconnectHostNow(host.hostId, host: host);
        } catch (_) {
          // 未装配 appServicesProvider 的纯 widget 单测场景：仅做探活刷新。
        }
      }
    } finally {
      if (mounted) setState(() => _reconnecting = false);
    }
    if (!mounted) return;
    ref.invalidate(hostAuthSummaryProvider(widget.hostId));
    await ref.read(hostsNotifierProvider.notifier).probeHost(widget.hostId);
  }

  Future<void> _confirmLogout(
    AppHostProfile host,
    HostAuthSummary? summary,
    AppLocalizations l10n,
  ) async {
    if (_loggingOut) return;
    final account = summary?.userName?.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = KimiTokens.of(dialogContext);
        final dialogL10n = L10n.of(dialogContext);
        return Dialog(
          key: const ValueKey('host-logout-dialog'),
          backgroundColor: tokens.bgElevated,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dialogL10n.hostLogoutConfirmTitle(host.name),
                    style: TextStyle(
                      fontSize: tokens.fontLg,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dialogL10n.hostLogoutConfirmBody,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    account != null && account.isNotEmpty
                        ? dialogL10n.hostLogoutConfirmAccount(account)
                        : dialogL10n.hostLogoutConfirmNoAccount,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        key: const ValueKey('host-detail-logout-cancel'),
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: Text(dialogL10n.commonCancel),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const ValueKey('host-detail-logout-confirm'),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.danger,
                          foregroundColor: Colors.white,
                          shape: const RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.all(Radius.circular(23)),
                          ),
                        ),
                        child: Text(dialogL10n.hostLogoutConfirmAction),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
      useRootNavigator: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      final callback = widget.onLogoutRequested;
      if (callback == null) {
        _showUnavailable();
      } else {
        await callback();
      }
      if (!mounted) return;
      ref.invalidate(hostAuthSummaryProvider(widget.hostId));
      _showSnack(L10n.of(context).hostAccountLogoutDone);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  String _networkLabel(HostRuntimeState runtime, AppLocalizations l10n) {
    if (runtime.online == false) return l10n.hostNetworkOffline;
    if (runtime.addressKind == HostAddressKind.public) {
      return l10n.hostNetworkPublicShort;
    }
    return l10n.hostNetworkLanShort;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final state = ref.watch(hostsNotifierProvider);

    AppHostProfile? host;
    for (final item in state.hosts) {
      if (item.hostId == widget.hostId) {
        host = item;
        break;
      }
    }

    if (host == null) {
      return MuseScaffold(
        showBackWhenCanPop: true,
        child: Center(
          child: state.loading
              ? const CircularProgressIndicator()
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: MuseGroupCard(
                    padding: const EdgeInsets.all(kMuseCardPadding),
                    child: Text(
                      l10n.hostDetailNotFound,
                      key: const ValueKey('host-detail-not-found'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: tokens.fontLg,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
        ),
      );
    }

    final current = host;
    final runtime = state.runtimeFor(current.hostId);
    final networkLabel = _networkLabel(runtime, l10n);
    final latencyText = runtime.online == true && runtime.latencyMs != null
        ? '${runtime.latencyMs} ms'
        : '—';
    final summary =
        widget.authSummaryOverride ??
        ref.watch(hostAuthSummaryProvider(widget.hostId)).value;
    final rawConnectionState =
        summary?.connectionState ??
        resolveHostAuthConnectionState(
          connected: runtime.online == true,
          authenticated: false,
        );
    final connectionState =
        runtime.online == false &&
            rawConnectionState !=
                HostAuthConnectionState.connectedUnauthenticated
        ? HostAuthConnectionState.disconnected
        : rawConnectionState;
    final statusLabel = hostAuthConnectionLabel(connectionState, l10n);
    final statusColor = switch (connectionState) {
      HostAuthConnectionState.disconnected => tokens.textTertiary,
      HostAuthConnectionState.connectedUnauthenticated => tokens.warning,
      HostAuthConnectionState.connectedAuthenticated => tokens.success,
    };

    return MuseScaffold(
      showBackWhenCanPop: true,
      child: ListView(
        key: const ValueKey('host-detail-list'),
        padding: const EdgeInsets.fromLTRB(
          kMusePagePaddingH,
          4,
          kMusePagePaddingH,
          110,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MuseGroupCard(
                    padding: const EdgeInsets.all(kMuseCardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: tokens.bgSurface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.computer_outlined,
                                size: 26,
                                color: tokens.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    current.name,
                                    key: const ValueKey('host-detail-name'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: kMuseItemGap),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          networkLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        latencyText,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: runtime.online == true
                                              ? tokens.success
                                              : tokens.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: kMuseItemGap),
                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          statusLabel,
                                          key: const ValueKey(
                                            'host-detail-status',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: tokens.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('host-detail-diagnostics'),
                            onPressed:
                                widget.onOpenDiagnostics ?? _showUnavailable,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              alignment: Alignment.centerLeft,
                              foregroundColor: tokens.brand,
                              textStyle: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            icon: const Icon(Icons.speed_outlined, size: 18),
                            label: Text(l10n.settingsConnectionStatusSubtitle),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: kMuseSectionGap),
                  _buildKimiAccountCard(
                    tokens: tokens,
                    l10n: l10n,
                    host: current,
                    summary: summary,
                  ),
                  const SizedBox(height: kMuseSectionGap),
                  _buildAccountCard(
                    tokens: tokens,
                    l10n: l10n,
                    host: current,
                    summary: summary,
                    connectionState: connectionState,
                  ),
                  const SizedBox(height: kMuseSectionGap),
                  if (widget.showAdminEntry ||
                      summary?.systemRole == 'admin') ...[
                    MuseGroupCard(
                      child: MuseMenuRow(
                        key: const ValueKey('host-detail-maintenance'),
                        icon: Icons.tune_outlined,
                        title: l10n.settingsMaintenanceTitle,
                        subtitle: l10n.settingsMaintenanceSubtitle,
                        onTap: widget.onOpenGatewayAdmin ?? _showUnavailable,
                      ),
                    ),
                  ],
                  const SizedBox(height: kMuseSectionGap),
                  MuseGroupCard(
                    child: Column(
                      children: [
                        MuseMenuRow(
                          key: ValueKey('edit-host-${current.hostId}'),
                          icon: Icons.edit_outlined,
                          title: l10n.hostEditComputer,
                          onTap: () => _openEditor(current),
                        ),
                        const MuseRowDivider(),
                        MuseMenuRow(
                          key: ValueKey('refresh-host-${current.hostId}'),
                          icon: Icons.refresh_rounded,
                          trailing: _reconnecting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : null,
                          title: l10n.hostRefreshTooltip,
                          onTap: _reconnecting
                              ? null
                              : () => _reconnectHost(current),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: kMuseSectionGap),
                  MuseGroupCard(
                    child: MuseMenuRow(
                      key: ValueKey('delete-host-${current.hostId}'),
                      icon: Icons.delete_outline,
                      title: l10n.hostDeleteComputer,
                      iconColor: tokens.danger,
                      textColor: tokens.danger,
                      onTap: () => confirmDeleteHost(
                        context,
                        ref,
                        current,
                        onDeleted: widget.onDeleted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _showAdminOnlyTag(HostAuthSummary? summary) {
    return summary != null &&
        summary.connectionState ==
            HostAuthConnectionState.connectedAuthenticated &&
        summary.systemRole != 'admin';
  }

  Widget _buildKimiAccountCard({
    required KimiTokens tokens,
    required AppLocalizations l10n,
    required AppHostProfile host,
    HostAuthSummary? summary,
  }) {
    return MuseGroupCard(
      key: const ValueKey('host-detail-kimi-account-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF161616),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'K',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.kimiAccountPageTitle,
                    key: const ValueKey('host-detail-kimi-account-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontLg,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const MuseRowDivider(indent: 20),
          MuseMenuRow(
            key: const ValueKey('host-detail-kimi-account-entry'),
            icon: Icons.speed_outlined,
            title: l10n.kimiAccountSectionEntry,
            trailingText: _showAdminOnlyTag(summary)
                ? l10n.providerAdminLockTag
                : null,
            onTap:
                widget.onOpenKimiAccount ??
                () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          KimiOfficialAccountPage(hostId: host.hostId),
                    ),
                  );
                },
          ),
          const MuseRowDivider(),
          MuseMenuRow(
            key: const ValueKey('host-detail-providers-entry'),
            icon: Icons.view_in_ar_outlined,
            title: l10n.providersManageEntry,
            trailingText: _showAdminOnlyTag(summary)
                ? l10n.providerAdminLockTag
                : null,
            onTap:
                widget.onOpenProviders ??
                () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ProvidersOverviewPage(hostId: host.hostId),
                    ),
                  );
                },
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard({
    required KimiTokens tokens,
    required AppLocalizations l10n,
    required AppHostProfile host,
    required HostAuthSummary? summary,
    required HostAuthConnectionState connectionState,
  }) {
    final Widget section;
    switch (connectionState) {
      case HostAuthConnectionState.connectedAuthenticated:
        section = _buildAuthenticatedSection(
          tokens: tokens,
          l10n: l10n,
          host: host,
          summary: summary,
        );
      case HostAuthConnectionState.connectedUnauthenticated:
        section = _buildUnauthenticatedSection(
          tokens: tokens,
          l10n: l10n,
          host: host,
        );
      case HostAuthConnectionState.disconnected:
        section = _buildDisconnectedSection(
          tokens: tokens,
          l10n: l10n,
          host: host,
        );
    }
    return MuseGroupCard(
      key: const ValueKey('host-detail-account-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.hostAccountCardTitle,
                  key: const ValueKey('host-detail-account-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontLg,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.hostAccountCardSubtitle(host.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          section,
        ],
      ),
    );
  }

  Widget _buildAuthenticatedSection({
    required KimiTokens tokens,
    required AppLocalizations l10n,
    required AppHostProfile host,
    required HostAuthSummary? summary,
  }) {
    final userName = summary?.userName?.trim();
    final systemRole = summary?.systemRole?.trim();
    final String? roleLabel;
    if (systemRole == 'admin') {
      roleLabel = l10n.accountRoleAdmin;
    } else if (systemRole != null && systemRole.isNotEmpty) {
      roleLabel = l10n.accountRoleMember;
    } else {
      roleLabel = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tokens.bgSurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      userName != null && userName.isNotEmpty
                          ? userName
                          : l10n.hostAccountLoggedInFallback,
                      key: const ValueKey('host-detail-account-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (roleLabel != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        roleLabel,
                        key: const ValueKey('host-detail-account-role'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontSm,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const MuseRowDivider(),
        MuseMenuRow(
          key: const ValueKey('host-detail-change-password'),
          icon: Icons.lock_outline,
          title: l10n.settingsChangePassword,
          trailing: _changingPassword
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _changingPassword ? null : _handleChangePassword,
        ),
        if (widget.onOpenPermissionRules != null) ...[
          const MuseRowDivider(),
          MuseMenuRow(
            key: const ValueKey('host-detail-permission-rules'),
            icon: Icons.verified_user_outlined,
            title: l10n.permissionManageTitle,
            trailingText: _showAdminOnlyTag(summary)
                ? l10n.providerAdminLockTag
                : null,
            onTap: widget.onOpenPermissionRules,
          ),
        ],
        if (systemRole == 'admin') ...[
          const MuseRowDivider(),
          MuseMenuRow(
            key: const ValueKey('host-detail-account-admin'),
            icon: Icons.people_outline_rounded,
            title: l10n.gatewayMembersRowTitle,
            onTap: widget.onOpenAccountAdmin ?? _showUnavailable,
          ),
        ],
        const MuseRowDivider(),
        MuseMenuRow(
          key: const ValueKey('host-detail-logout'),
          icon: Icons.logout,
          title: l10n.hostAccountLogoutThisComputer,
          iconColor: tokens.danger,
          textColor: tokens.danger,
          onTap: _loggingOut ? null : () => _confirmLogout(host, summary, l10n),
        ),
      ],
    );
  }

  Widget _buildUnauthenticatedSection({
    required KimiTokens tokens,
    required AppLocalizations l10n,
    required AppHostProfile host,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.hostAccountSignInHint,
            key: const ValueKey('host-detail-auth-hint'),
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const ValueKey('host-detail-login-button'),
              onPressed: _handleLoginRequested,
              style: FilledButton.styleFrom(
                backgroundColor: tokens.brand,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: const RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.all(Radius.circular(23)),
                ),
              ),
              child: Text(l10n.hostAccountLoginButton),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('host-detail-recheck-button'),
              onPressed: _reconnecting ? null : () => _reconnectHost(host),
              icon: _reconnecting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.hostAccountRecheckButton),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisconnectedSection({
    required KimiTokens tokens,
    required AppLocalizations l10n,
    required AppHostProfile host,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.hostAccountDisconnectedHint,
            key: const ValueKey('host-detail-auth-hint'),
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const ValueKey('host-detail-reconnect-button'),
              onPressed: _reconnecting ? null : () => _reconnectHost(host),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.brand,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: const RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.all(Radius.circular(23)),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_reconnecting) ...[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(l10n.hostAccountReconnectButton),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
