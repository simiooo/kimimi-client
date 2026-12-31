import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../application/instance_admin_providers.dart';
import '../data/instance_admin_api.dart';
import '../domain/provider_form_models.dart';
import 'admin_common.dart';
import 'provider_form_page.dart';
import 'kimi_account_page.dart';

class ProvidersOverviewPage extends ConsumerStatefulWidget {
  const ProvidersOverviewPage({
    super.key,
    required this.hostId,
    this.onOpenLogin,
  });

  final String hostId;
  final VoidCallback? onOpenLogin;

  @override
  ConsumerState<ProvidersOverviewPage> createState() =>
      _ProvidersOverviewPageState();
}

class _ProvidersOverviewPageState extends ConsumerState<ProvidersOverviewPage> {
  bool _initialLoading = true;
  bool _loadingInFlight = false;
  String? _error;
  Object? _rawError;
  List<ProviderSummary> _providers = const <ProviderSummary>[];
  Map<String, dynamic> _configModels = const <String, dynamic>{};
  String? _refreshingProviderId;
  Timer? _pollTimer;

  InstanceAdminApi get _api =>
      ref.read(instanceAdminApiProvider(widget.hostId));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load(silent: false));
    });
    _pollTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_load(silent: true)),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({required bool silent}) async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    if (!silent && mounted) {
      setState(() {
        _initialLoading = true;
        _error = null;
      });
    }
    try {
      final bundle = await _api.loadProvidersBundle();
      if (!mounted) return;
      setState(() {
        _providers = bundle.providers;
        _configModels = bundle.configModels;
        _initialLoading = false;
        _error = null;
        _rawError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        if (!silent || _providers.isEmpty) {
          _error = friendlyInstanceAdminError(L10n.of(context), error);
          _rawError = error;
        }
      });
    } finally {
      _loadingInFlight = false;
    }
  }

  Future<void> _openAddPage() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProviderFormPage(hostId: widget.hostId),
      ),
    );
    if (saved == true && mounted) {
      await _load(silent: true);
    }
  }

  Future<void> _openProvider(ProviderSummary p) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            ProviderFormPage(hostId: widget.hostId, providerId: p.id),
      ),
    );
    if (saved == true && mounted) {
      await _load(silent: true);
    }
  }

  Future<void> _openKimiAccount() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => KimiOfficialAccountPage(hostId: widget.hostId),
      ),
    );
    if (mounted) {
      ref.read(modelCatalogEpochProvider.notifier).bump();
      await _load(silent: true);
    }
  }

  void _goGatewayLogin() {
    if (widget.onOpenLogin != null) {
      widget.onOpenLogin!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      context.push('/login?hostId=${Uri.encodeComponent(widget.hostId)}');
    } else {
      unawaited(_load(silent: false));
    }
  }

  Future<void> _refreshManagedModels(ProviderSummary p) async {
    if (_refreshingProviderId != null) return;
    setState(() => _refreshingProviderId = p.id);
    try {
      await _api.refreshProvider(p.id);
      await _load(silent: true);
      if (mounted) {
        showAdminSnack(context, L10n.of(context).providerRefreshModelsDone);
      }
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          L10n.of(context)
              .providerRefreshModelsFailed(cleanErrorText(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingProviderId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final managed = <ProviderSummary>[
      for (final p in _providers)
        if (p.isManagedOAuth) p,
    ];
    final custom = <ProviderSummary>[
      for (final p in _providers)
        if (!p.isManagedOAuth) p,
    ];

    return MuseScaffold(
      showBackWhenCanPop: true,
      headerActions: [
        if (!_initialLoading)
          IconButton(
            key: const Key('providers-overview-refresh'),
            tooltip: l10n.providerFetchModels,
            style: IconButton.styleFrom(
              backgroundColor: tokens.bgElevated,
              shape: const CircleBorder(),
            ),
            onPressed: () => _load(silent: false),
            icon: Icon(
              Icons.refresh_rounded,
              size: 21,
              color: tokens.textPrimary,
            ),
          ),
      ],
      child: _initialLoading
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                adminPageTitle(context, l10n.providersOverviewTitle),
                const Padding(
                  padding: EdgeInsets.only(top: 120),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            )
          : RefreshIndicator(
              color: tokens.brand,
              backgroundColor: tokens.bgElevated,
              onRefresh: () => _load(silent: false),
              child: ListView(
                key: const Key('providers-overview-list'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          adminPageTitle(context, l10n.providersOverviewTitle),
                          if (_error != null &&
                              (isGatewayAuthError(_rawError ?? Object()) ||
                                  isAdminForbiddenError(
                                    _rawError ?? Object(),
                                  ))) ...[
                            AdminLockState(
                              title: l10n.providersOverviewTitle,
                              message: _error,
                              actionLabel: l10n.providerGoGatewayLogin,
                              onAction: _goGatewayLogin,
                            ),
                          ] else if (_error != null && _providers.isEmpty) ...[
                            AdminLockState(
                              title: l10n.providersOverviewTitle,
                              message: _error,
                              onAction: () => _load(silent: false),
                            ),
                          ] else ...[
                            _buildKimiSubscriptionCard(
                              context,
                              tokens,
                              l10n,
                              managed,
                            ),
                            const SizedBox(height: 24),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.providerCustomGroup,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    key: const Key('provider-add-button'),
                                    onPressed: _openAddPage,
                                    icon: const Icon(Icons.add, size: 17),
                                    label: Text(l10n.providerAddAction),
                                    style: adminDarkButtonStyle(tokens)
                                        .copyWith(
                                          minimumSize:
                                              const WidgetStatePropertyAll(
                                                Size(0, 38),
                                              ),
                                          padding: const WidgetStatePropertyAll(
                                            EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildCustomList(context, tokens, l10n, custom),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildKimiSubscriptionCard(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    List<ProviderSummary> managed,
  ) {
    final p = managed.isEmpty ? null : managed.first;
    final rowCount = p == null
        ? 0
        : providerModelRowsFor(
            p.id,
            _configModels,
            fallbackModels: p.models,
          ).length;
    return Material(
      color: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('kimi-subscription-card'),
        onTap: p != null ? () => _openProvider(p) : _openKimiAccount,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  kimiKAvatar(size: 46, radius: 13),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.providerKimiSubscriptionName,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                        adminTag(context, l10n.providerBuiltinTag),
                        adminTag(context, l10n.providerOauthTag),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (p != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${l10n.providerStatusConnected} · ${l10n.providerModelCount(rowCount)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                    InkWell(
                      key: const Key('kimi-subscription-refresh'),
                      onTap: () => _refreshManagedModels(p),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: _refreshingProviderId == p.id
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.refresh,
                                    size: 16,
                                    color: tokens.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.providerFetchModels,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.providerLoginToSeeModels,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                    FilledButton(
                      key: const Key('kimi-subscription-login-button'),
                      onPressed: _openKimiAccount,
                      style: adminDarkButtonStyle(tokens).copyWith(
                        minimumSize: const WidgetStatePropertyAll(Size(0, 34)),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                      child: Text(l10n.kimiAccountLoginAction),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomList(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    List<ProviderSummary> custom,
  ) {
    if (custom.isEmpty) {
      return MuseGroupCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.providerEmptyCustom,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.providerEmptyCustomHint,
              style: TextStyle(
                fontSize: 12.5,
                color: tokens.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }
    return MuseGroupCard(
      child: Column(
        children: [
          for (var i = 0; i < custom.length; i++) ...[
            InkWell(
              key: Key('provider-row-${custom[i].id}'),
              onTap: () => _openProvider(custom[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tokens.bgSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        custom[i].effectiveName.isEmpty
                            ? '?'
                            : custom[i].effectiveName
                                  .substring(0, 1)
                                  .toUpperCase(),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            custom[i].effectiveName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                          if (_customSubtitle(custom[i], l10n).isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              _customSubtitle(custom[i], l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      custom[i].type,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right,
                      size: 19,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            if (i < custom.length - 1) const MuseRowDivider(indent: 70),
          ],
        ],
      ),
    );
  }

  String _customSubtitle(ProviderSummary p, AppLocalizations l10n) {
    final parts = <String>[];
    if (p.status == 'error') parts.add(l10n.providerStatusError);
    if (p.status == 'unconfigured') parts.add(l10n.providerStatusUnconfigured);
    if (!p.hasApiKey) parts.add(l10n.providerKeyNotSet);
    if (p.registry != null) parts.add('api.json');
    if (parts.isEmpty) return '';
    return parts.join(' · ');
  }
}
