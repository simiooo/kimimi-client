import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../application/instance_admin_providers.dart';
import '../data/instance_admin_api.dart';
import '../domain/kimi_account_models.dart';
import 'admin_common.dart';
import 'kimi_oauth_login_sheet.dart';

class KimiOfficialAccountPage extends ConsumerStatefulWidget {
  const KimiOfficialAccountPage({
    super.key,
    required this.hostId,
    this.onOpenGatewayLogin,
  });

  final String hostId;
  final VoidCallback? onOpenGatewayLogin;

  @override
  ConsumerState<KimiOfficialAccountPage> createState() =>
      _KimiOfficialAccountPageState();
}

class _KimiOfficialAccountPageState
    extends ConsumerState<KimiOfficialAccountPage> {
  bool _initialLoading = true;
  bool _loadingInFlight = false;
  String? _error;
  Object? _rawError;
  KimiUserInfoResult? _userInfo;
  KimiUsageResult? _usage;
  QuotaResetCardsResult? _cards;
  List<KimiWorkspaceItem> _workspaces = const <KimiWorkspaceItem>[];
  String _region = 'mainland-cn';
  OAuthFlowInfo? _pendingFlow;

  Timer? _silentRefreshTimer;
  Timer? _clockTimer;
  Timer? _flowBannerTimer;
  bool _loggingOut = false;
  bool _switchingWorkspace = false;

  InstanceAdminApi get _api =>
      ref.read(instanceAdminApiProvider(widget.hostId));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadAll(silent: false));
    });
    _silentRefreshTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => unawaited(_loadAll(silent: true)),
    );
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _userInfo?.ok == true) setState(() {});
    });
    _flowBannerTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(_pollPendingFlowOnly()),
    );
  }

  @override
  void dispose() {
    _silentRefreshTimer?.cancel();
    _clockTimer?.cancel();
    _flowBannerTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollPendingFlowOnly() async {
    if (!mounted || _loadingInFlight) return;
    if (_userInfo?.ok == true) return;
    try {
      final flow = await _api.oauthLoginPoll();
      if (!mounted || _userInfo?.ok == true) return;
      if ((flow?.isPending ?? false) != (_pendingFlow?.isPending ?? false) ||
          flow?.flowId != _pendingFlow?.flowId) {
        setState(
          () => _pendingFlow = flow != null && flow.isPending ? flow : null,
        );
      }
    } catch (_) {}
  }

  Future<Object?> _orNull(Future<Object?> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadAll({required bool silent}) async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    if (!silent && mounted) {
      setState(() {
        if (_userInfo == null) _initialLoading = true;
        _error = null;
      });
    }
    try {
      final userInfo = await _api.oauthUserInfo();
      if (!mounted) return;
      if (!userInfo.ok) {
        setState(() {
          _userInfo = userInfo;
          _usage = null;
          _cards = null;
          _workspaces = const <KimiWorkspaceItem>[];
          _initialLoading = false;
          _error = null;
          _rawError = null;
        });
        unawaited(_fetchRegionAndPending());
        return;
      }

      final results = await Future.wait<Object?>(<Future<Object?>>[
        _orNull(_api.oauthUsage()),
        _orNull(_api.quotaResetCards()),
        _orNull(_api.oauthWorkspaces()),
      ]);
      if (!mounted) return;
      setState(() {
        _userInfo = userInfo;
        if (results[0] is KimiUsageResult) {
          _usage = results[0]! as KimiUsageResult;
        }
        if (results[1] is QuotaResetCardsResult) {
          _cards = results[1]! as QuotaResetCardsResult;
        }
        _workspaces = results[2] as List<KimiWorkspaceItem>? ?? _workspaces;
        _pendingFlow = null;
        _initialLoading = false;
        _error = null;
        _rawError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _error = friendlyInstanceAdminError(L10n.of(context), error);
        _rawError = error;
      });
    } finally {
      _loadingInFlight = false;
    }
  }

  Future<void> _fetchRegionAndPending() async {
    final region = await _api.oauthRegion();
    OAuthFlowInfo? flow;
    try {
      flow = await _api.oauthLoginPoll();
    } catch (_) {}
    if (!mounted || _userInfo?.ok == true) return;
    setState(() {
      _region = region;
      _pendingFlow = flow != null && flow.isPending ? flow : null;
    });
  }

  Future<void> _openLoginSheet({OAuthFlowInfo? existing}) async {
    final ok = await showKimiOAuthLoginSheet(
      context,
      api: _api,
      initialRegion: _region,
      existingFlow: existing ?? _pendingFlow,
    );
    if (!mounted) return;
    if (ok == true) {
      showAdminSnack(context, L10n.of(context).kimiOauthLoginSuccess);
      ref.read(modelCatalogEpochProvider.notifier).bump();
      await _loadAll(silent: false);
    } else {
      // 若用户直接关闭弹层，刷新一次进行中流程状态以便接续。
      await _fetchRegionAndPending();
      if (mounted) await _loadAll(silent: true);
    }
  }

  Future<void> _confirmLogout() async {
    if (_loggingOut) return;
    final l10n = L10n.of(context);
    final ok = await confirmAdminAction(
      context,
      title: l10n.kimiAccountLogoutConfirmTitle,
      body: l10n.kimiAccountLogoutConfirmBody,
      confirmLabel: l10n.kimiAccountLogoutAction,
      danger: true,
    );
    if (!mounted || !ok) return;
    setState(() => _loggingOut = true);
    try {
      await _api.oauthLogout();
      ref.read(modelCatalogEpochProvider.notifier).bump();
      if (!mounted) return;
      setState(() {
        _userInfo = const KimiUserInfoResult(ok: false, status: 401);
        _usage = null;
        _cards = null;
        _workspaces = const <KimiWorkspaceItem>[];
        _loggingOut = false;
      });
      showAdminSnack(context, l10n.kimiAccountLogoutDone);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loggingOut = false);
      showAdminSnack(context, friendlyInstanceAdminError(l10n, error));
    }
  }

  void _goGatewayLogin() {
    if (widget.onOpenGatewayLogin != null) {
      widget.onOpenGatewayLogin!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      context.push('/login?hostId=${Uri.encodeComponent(widget.hostId)}');
    } else {
      unawaited(_loadAll(silent: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);

    Widget body;
    if (_initialLoading && _userInfo == null) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          adminPageTitle(context, l10n.kimiAccountPageTitle),
          const SizedBox(height: 40),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    } else if (_error != null && _userInfo == null) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          adminPageTitle(context, l10n.kimiAccountPageTitle),
          if (isGatewayAuthError(_rawError ?? Object()) ||
              isAdminForbiddenError(_rawError ?? Object()))
            AdminLockState(
              title: l10n.kimiAccountPageTitle,
              message: _error,
              actionLabel: l10n.providerGoGatewayLogin,
              onAction: _goGatewayLogin,
            )
          else
            AdminLockState(
              title: l10n.kimiAccountPageTitle,
              message: _error,
              onAction: () => _loadAll(silent: false),
            ),
        ],
      );
    } else {
      body = RefreshIndicator(
        color: tokens.brand,
        backgroundColor: tokens.bgElevated,
        onRefresh: () => _loadAll(silent: false),
        child: ListView(
          key: const Key('kimi-account-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    adminPageTitle(context, l10n.kimiAccountPageTitle),
                    if (_userInfo?.ok == true)
                      ..._buildSignedIn(context, tokens, l10n)
                    else
                      ..._buildSignedOut(context, tokens, l10n),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return MuseScaffold(
      showBackWhenCanPop: true,
      headerActions: [
        IconButton(
          key: const Key('kimi-account-refresh'),
          tooltip: l10n.providerFetchModels,
          style: IconButton.styleFrom(
            backgroundColor: tokens.bgElevated,
            shape: const CircleBorder(),
          ),
          onPressed: () => _loadAll(silent: false),
          icon: Icon(
            Icons.refresh_rounded,
            size: 21,
            color: tokens.textPrimary,
          ),
        ),
      ],
      child: body,
    );
  }

  List<Widget> _buildSignedOut(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final flow = _pendingFlow;
    return [
      if (flow != null && flow.isPending) ...[
        MuseGroupCard(
          key: const Key('kimi-shared-login-banner'),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.kimiOauthSharedInProgress,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${l10n.kimiOauthUserCodeLabel}: ${flow.userCode}',
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton(
                    key: const Key('kimi-join-flow-button'),
                    onPressed: () => _openLoginSheet(existing: flow),
                    style: adminDarkButtonStyle(tokens).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
                    ),
                    child: Text(l10n.kimiOauthContinueFlow),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: const Key('kimi-cancel-pending-flow'),
                    onPressed: () => _confirmCancelOtherFlow(flow),
                    child: Text(
                      l10n.kimiOauthCancelAction,
                      style: TextStyle(color: tokens.danger),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      MuseGroupCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                kimiKAvatar(size: 48, radius: 14),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.kimiAccountLoggedOutTitle,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.kimiAccountLoggedOutSub,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            adminFieldLabel(context, l10n.kimiAccountRegionLabel),
            Row(
              children: [
                Expanded(
                  child: _regionPill(
                    tokens,
                    l10n.kimiAccountRegionCn,
                    'mainland-cn',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _regionPill(
                    tokens,
                    l10n.kimiAccountRegionGlobal,
                    'global',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('kimi-account-login-button'),
              onPressed: _openLoginSheet,
              style: adminDarkButtonStyle(tokens).copyWith(
                minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
              ),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(l10n.kimiAccountLoginAction),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _confirmCancelOtherFlow(OAuthFlowInfo flow) async {
    final ok = await confirmAdminAction(
      context,
      title: L10n.of(context).kimiOauthCancelOtherConfirm,
      body: '${L10n.of(context).kimiOauthUserCodeLabel}: ${flow.userCode}',
      confirmLabel: L10n.of(context).kimiOauthCancelAction,
      danger: true,
    );
    if (!mounted || !ok) return;
    try {
      await _api.oauthLoginCancel();
      if (mounted) setState(() => _pendingFlow = null);
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          friendlyInstanceAdminError(L10n.of(context), error),
        );
      }
    }
  }

  Widget _regionPill(KimiTokens tokens, String label, String value) {
    final selected = _region == value;
    return InkWell(
      key: Key('account-region-$value'),
      onTap: () => setState(() => _region = value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: selected
              ? tokens.textPrimary.withValues(alpha: 0.1)
              : tokens.bgSurface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: tokens.textPrimary,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSignedIn(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final user = _userInfo!.userInfo!;
    final isZh = l10n.localeName.startsWith('zh');
    final currentWs = _workspaces.cast<KimiWorkspaceItem?>().firstWhere(
      (w) => w!.current,
      orElse: () => null,
    );
    return [
      MuseGroupCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _avatarWidget(user.avatar, user.displayName, tokens),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.displayName,
                              key: const Key('kimi-account-user-name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          if (user.userLevelName.trim().isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              user.userLevelName,
                              key: const Key('kimi-account-plan-badge'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.kimiAccountStatusLoggedIn,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const Key('kimi-account-logout-button'),
                  onPressed: _loggingOut ? null : _confirmLogout,
                  child: _loggingOut
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          l10n.kimiAccountLogoutAction,
                          style: TextStyle(color: tokens.danger),
                        ),
                ),
              ],
            ),
            if (_workspaces.length > 1) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1, thickness: 1),
              ),
              InkWell(
                key: const Key('kimi-workspace-row'),
                onTap: _switchingWorkspace ? null : _openWorkspacePicker,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.kimiWorkspaceLabel,
                        style: TextStyle(
                          fontSize: 14.5,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      currentWs?.name ?? user.workspaceName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 19,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 22),
      Text(
        l10n.kimiPlanUsageTitle,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
      const SizedBox(height: 10),
      MuseGroupCard(
        key: const Key('kimi-plan-usage-card'),
        padding: const EdgeInsets.all(20),
        child: _buildUsageContent(context, tokens, l10n, isZh),
      ),
      if (_usage?.extraUsage != null) ...[
        const SizedBox(height: 22),
        Text(
          l10n.kimiBoosterTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        _buildBoosterCard(context, tokens, l10n, _usage!.extraUsage!),
      ],
      const SizedBox(height: 22),
      Text(
        l10n.kimiResetCardTitle,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
      const SizedBox(height: 10),
      _buildResetCardsCard(context, tokens, l10n),
    ];
  }

  Widget _avatarWidget(String? url, String name, KimiTokens tokens) {
    final fallback = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        name.isEmpty ? 'K' : name.substring(0, 1).toUpperCase(),
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
    );
    if (url == null || url.trim().isEmpty) return fallback;
    return ClipOval(
      child: SizedBox(
        width: 48,
        height: 48,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : fallback,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }

  Widget _buildUsageContent(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    bool isZh,
  ) {
    final usage = _usage;
    if (usage == null) {
      return Row(
        children: [
          Text(
            l10n.kimiPlanUsageTitle,
            style: TextStyle(color: tokens.textSecondary),
          ),
          const Spacer(),
          TextButton(
            key: const Key('kimi-usage-load-retry'),
            onPressed: () => _loadAll(silent: false),
            child: Text(l10n.commonRetry),
          ),
        ],
      );
    }
    if (!usage.ok) {
      if (usage.isFreeAccountError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.kimiPlanFreeTitle,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.kimiPlanFreeHint,
              style: TextStyle(
                fontSize: 13,
                color: tokens.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        );
      }
      return Row(
        children: [
          Expanded(
            child: Text(
              usage.message?.isNotEmpty == true
                  ? usage.message!
                  : l10n.kimiPlanEmpty,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: tokens.textSecondary),
            ),
          ),
          TextButton(
            key: const Key('kimi-usage-retry'),
            onPressed: () => _loadAll(silent: false),
            child: Text(l10n.commonRetry),
          ),
        ],
      );
    }
    final rows = usage.rows;
    if (rows.isEmpty) {
      return Text(
        l10n.kimiPlanEmpty,
        style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
      );
    }
    final now = DateTime.now();
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          _quotaRow(
            context,
            tokens,
            l10n,
            rows[i].key,
            rows[i].entry,
            now,
            isZh,
          ),
          if (i < rows.length - 1) const SizedBox(height: 18),
        ],
      ],
    );
  }

  Widget _quotaRow(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    String key,
    QuotaEntry entry,
    DateTime now,
    bool isZh,
  ) {
    final label = switch (key) {
      'limit5h' => l10n.kimiPlanHourLimit(5),
      'limit7d' => l10n.kimiPlanWeekLimit,
      _ => l10n.kimiPlanMonthlyLimit,
    };
    final countdown = entry.resetAt != null
        ? formatResetCountdown(entry.resetAt!, now, isZh: isZh)
        : '';
    final resetText = countdown.isEmpty
        ? (countdown.isEmpty && entry.resetAt != null
              ? l10n.kimiPlanResetDone
              : '')
        : l10n.kimiPlanResetsIn(countdown);
    final pct = usagePercent(entry.usedRatio);
    final breakdown = key == 'monthTotal' ? _usage?.monthlyBreakdown : null;

    Widget meter;
    if (breakdown != null) {
      final totalFlex = 10000;
      final kimiFlex = (breakdown.kimiRatio * totalFlex).round().clamp(
        0,
        totalFlex,
      );
      final codeFlex = (breakdown.codeRatio * totalFlex).round().clamp(
        0,
        totalFlex - kimiFlex,
      );
      final restFlex = (totalFlex - kimiFlex - codeFlex).clamp(0, totalFlex);
      meter = ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 6,
          child: Row(
            children: [
              if (kimiFlex > 0)
                Flexible(
                  flex: kimiFlex,
                  child: ColoredBox(color: tokens.textPrimary),
                ),
              if (codeFlex > 0)
                Flexible(
                  flex: codeFlex,
                  child: ColoredBox(color: tokens.brand),
                ),
              if (restFlex > 0)
                Flexible(
                  flex: restFlex,
                  child: ColoredBox(color: tokens.bgSurface),
                ),
            ],
          ),
        ),
      );
    } else {
      final barColor = entry.usedRatio >= 0.85
          ? tokens.danger
          : entry.usedRatio >= 0.5
          ? tokens.warning
          : tokens.brand;
      meter = ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: entry.usedRatio.clamp(0.0, 1.0),
          minHeight: 6,
          backgroundColor: tokens.bgSurface,
          valueColor: AlwaysStoppedAnimation<Color>(barColor),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (resetText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      resetText,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              l10n.kimiPlanUsedPct(pct),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        meter,
        if (breakdown != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: tokens.textPrimary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Kimi',
                key: const Key('kimi-legend-label'),
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
              const SizedBox(width: 14),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: tokens.brand,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Code',
                key: const Key('code-legend-label'),
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBoosterCard(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    BoosterWallet wallet,
  ) {
    final hasLimit =
        wallet.monthlyChargeLimitEnabled && wallet.monthlyChargeLimitCents > 0;
    return MuseGroupCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.kimiBoosterMonthlyUsed,
                  style: TextStyle(color: tokens.textPrimary),
                ),
              ),
              Text(
                hasLimit
                    ? '${formatKimiMoney(wallet.monthlyUsedCents, wallet.currency)} / ${formatKimiMoney(wallet.monthlyChargeLimitCents, wallet.currency)}'
                    : formatKimiMoney(wallet.monthlyUsedCents, wallet.currency),
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.kimiBoosterMonthlyLimit,
                  style: TextStyle(color: tokens.textPrimary),
                ),
              ),
              Text(
                hasLimit
                    ? formatKimiMoney(
                        wallet.monthlyChargeLimitCents,
                        wallet.currency,
                      )
                    : l10n.kimiBoosterUnlimited,
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.kimiBoosterBalance,
                  style: TextStyle(color: tokens.textPrimary),
                ),
              ),
              Text(
                formatKimiMoney(wallet.balanceCents, wallet.currency),
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResetCardsCard(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final cards = _cards;
    return MuseGroupCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('kimi-reset-history-button'),
            onTap: cards != null && cards.ok
                ? _openResetHistorySheet
                : () => _loadAll(silent: false),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cards != null && cards.ok
                          ? l10n.kimiResetCardAvailableCount(
                              cards.availableCards.length,
                            )
                          : l10n.kimiResetCardTitle,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    l10n.kimiResetCardHistory,
                    style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 19,
                    color: tokens.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (cards == null || !cards.ok)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                cards?.message ?? l10n.kimiPlanUsageTitle,
                style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
              ),
            )
          else if (cards.availableCards.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                l10n.kimiResetCardEmptyAvailable,
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            )
          else
            for (final card in cards.availableCards)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.cardName.isEmpty
                                ? l10n.kimiResetCardTitle
                                : card.cardName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.kimiResetCardExpireAt(
                              _formatDate(card.expiredAt),
                            ),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: Key('kimi-reset-card-use-${card.id}'),
                      onPressed: () => _confirmUseCard(card),
                      child: Text(l10n.kimiResetCardUse),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String p(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}/${p(dt.month)}/${p(dt.day)} ${p(dt.hour)}:${p(dt.minute)}';
  }

  void _openResetHistorySheet() {
    final cards = _cards?.historyCards ?? const <QuotaResetCardItem>[];
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: tokens.bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              children: [
                Text(
                  l10n.kimiResetCardHistoryTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                if (cards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      l10n.kimiResetCardEmptyHistory,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tokens.textSecondary),
                    ),
                  )
                else
                  for (final c in cards)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        c.cardName,
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                      subtitle: Text(
                        c.status == 'used'
                            ? l10n.kimiResetCardUsedAt(
                                _formatDate(c.usedAt ?? c.expiredAt),
                              )
                            : l10n.kimiResetCardExpiredAt(
                                _formatDate(c.expiredAt),
                              ),
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      trailing: adminTag(
                        ctx,
                        c.status == 'used'
                            ? l10n.kimiResetCardStatusUsed
                            : l10n.kimiResetCardStatusExpired,
                      ),
                    ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    l10n.kimiResetCardHistoryFooter,
                    style: TextStyle(fontSize: 12, color: tokens.textTertiary),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmUseCard(QuotaResetCardItem card) async {
    final l10n = L10n.of(context);
    final name = card.cardName.trim().isEmpty
        ? l10n.kimiResetCardTitle
        : card.cardName;
    final match = RegExp(r'(\d+(?:\.\d+)?%)').firstMatch(card.cardName);
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final tokens = KimiTokens.of(ctx);
        return AlertDialog(
          backgroundColor: tokens.bgElevated,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(l10n.kimiResetCardConfirmTitle(name)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                match != null
                    ? l10n.kimiResetCardRuleMonthly(match.group(1)!)
                    : l10n.kimiResetCardRuleMonthlyFallback,
              ),
              const SizedBox(height: 8),
              Text(l10n.kimiResetCardRuleWindows),
              const SizedBox(height: 8),
              Text(
                l10n.kimiResetCardRuleSchedule,
                style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('kimi-reset-card-confirm-use'),
              onPressed: () => Navigator.of(ctx).pop(true),
              style: adminDarkButtonStyle(tokens),
              child: Text(l10n.kimiResetCardUse),
            ),
          ],
        );
      },
    );
    if (!mounted || ok != true) return;
    try {
      final res = await _api.useQuotaResetCard(card.id);
      if (!mounted) return;
      if (!res.ok) {
        if (res.errorCode == 'REASON_QUOTA_RESET_NO_QUOTA_USED') {
          await showDialog<void>(
            context: context,
            useRootNavigator: true,
            builder: (ctx) => AlertDialog(
              title: Text(L10n.of(ctx).kimiResetCardNoQuotaUsed),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(L10n.of(ctx).kimiResetCardGotIt),
                ),
              ],
            ),
          );
          await _loadAll(silent: true);
          return;
        }
        showAdminSnack(context, res.message ?? l10n.kimiResetCardToastFailed);
        return;
      }
      showAdminSnack(
        context,
        res.quotaRefreshed
            ? l10n.kimiResetCardToastRefreshed
            : l10n.kimiResetCardToastSuccess,
      );
      await _loadAll(silent: true);
    } catch (error) {
      if (mounted) {
        showAdminSnack(context, friendlyInstanceAdminError(l10n, error));
      }
    }
  }

  Future<void> _openWorkspacePicker() async {
    final picked = await showModalBottomSheet<KimiWorkspaceItem>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final tokens = KimiTokens.of(ctx);
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            children: [
              for (final w in _workspaces)
                ListTile(
                  enabled: w.switchable && !w.disabled,
                  title: Text(
                    w.name,
                    style: TextStyle(color: tokens.textPrimary),
                  ),
                  trailing: w.current
                      ? Icon(Icons.check_rounded, color: tokens.brand)
                      : null,
                  onTap: w.switchable && !w.disabled
                      ? () => Navigator.of(ctx).pop(w)
                      : null,
                ),
            ],
          ),
        );
      },
    );
    if (!mounted || picked == null || picked.current) return;
    setState(() => _switchingWorkspace = true);
    try {
      final err = await _api.oauthSwitchWorkspace(picked.toTargetJson());
      if (!mounted) return;
      if (err != null) {
        showAdminSnack(
          context,
          L10n.of(context).kimiWorkspaceSwitchFailed(err),
        );
      } else {
        ref.read(modelCatalogEpochProvider.notifier).bump();
        await _loadAll(silent: false);
      }
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          L10n.of(context)
              .kimiWorkspaceSwitchFailed(cleanErrorText(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _switchingWorkspace = false);
    }
  }
}
