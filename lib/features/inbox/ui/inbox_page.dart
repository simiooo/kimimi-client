import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../application/inbox_controller.dart';
import '../domain/inbox_deep_link.dart';
import '../domain/inbox_models.dart';
import '../../../l10n/l10n.dart';
import 'inbox_deep_link_router.dart';

/// 多主机聚合收件箱页面。
///
/// [controller] 由外部传入并托管生命周期：页面不会 dispose 外部 controller，
/// 仅在 [autoRefresh] 为 true 时负责启动并在卸载时停止自动刷新 Timer。
class InboxPage extends StatefulWidget {
  const InboxPage({
    super.key,
    required this.controller,
    required this.onOpenSession,
    this.autoRefresh = true,
    this.onOpenDeepLink,
    this.title,
    this.embedded = false,
    this.clock,
  });

  final InboxController controller;
  final void Function(InboxOpenSessionIntent intent) onOpenSession;
  final bool autoRefresh;
  final void Function(DeepLinkParseResult result)? onOpenDeepLink;
  final String? title;

  /// 嵌入平板双栏左栏时为 true（不显示返回按钮）。
  final bool embedded;
  final DateTime Function()? clock;

  @override
  InboxPageState createState() => InboxPageState();
}

class InboxPageState extends State<InboxPage> {
  bool _startedAutoRefresh = false;

  @override
  void initState() {
    super.initState();
    _maybeStartAutoRefresh();
    final controller = widget.controller;
    if (controller.lastRefreshAt == null &&
        !controller.isLoading &&
        !controller.isRefreshing) {
      controller.refresh();
    }
  }

  @override
  void didUpdateWidget(covariant InboxPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_startedAutoRefresh) {
        oldWidget.controller.stopAutoRefresh();
        _startedAutoRefresh = false;
      }
      _maybeStartAutoRefresh();
    } else if (oldWidget.autoRefresh != widget.autoRefresh) {
      if (widget.autoRefresh) {
        _maybeStartAutoRefresh();
      } else if (_startedAutoRefresh) {
        widget.controller.stopAutoRefresh();
        _startedAutoRefresh = false;
      }
    }
  }

  void _maybeStartAutoRefresh() {
    if (!widget.autoRefresh) return;
    widget.controller.startAutoRefresh();
    _startedAutoRefresh = true;
  }

  @override
  void dispose() {
    if (_startedAutoRefresh) {
      widget.controller.stopAutoRefresh();
      _startedAutoRefresh = false;
    }
    super.dispose();
  }

  /// 处理深链：校验本机已知主机后跳转，未知主机/非法格式弹 SnackBar 提示。
  DeepLinkParseResult handleDeepLink(String rawLink) {
    final router = InboxDeepLinkRouter(
      knownHostIds: widget.controller.hosts
          .map((host) => host.hostId)
          .toList(growable: false),
      onOpenSession: widget.onOpenSession,
      onOpenDeepLink: widget.onOpenDeepLink,
      onUnknownHost: (_) =>
          _showSnack(L10n.of(context).inboxDeepLinkUnknownHost),
      onInvalid: (_) => _showSnack(L10n.of(context).inboxDeepLinkInvalid),
    );
    return router.route(rawLink);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _openItem(InboxItem item, {required bool focusInteraction}) {
    widget.onOpenSession(
      InboxOpenSessionIntent(
        hostId: item.hostId,
        sessionId: item.sessionId,
        workspaceId: item.workspaceId.isEmpty ? null : item.workspaceId,
        interactionId: item.interactionId,
        focusInteraction: focusInteraction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return Scaffold(
          backgroundColor: tokens.bgCanvas,
          appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded,
            backgroundColor: tokens.bgCanvas,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: widget.embedded ? 16 : null,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.title ?? l10n.navInbox,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                if (controller.totalBadgeCount > 0) ...[
                  const SizedBox(width: 8),
                  _TotalBadge(count: controller.totalBadgeCount),
                ],
              ],
            ),
            actions: [
              IconButton(
                key: const Key('inbox-refresh-button'),
                tooltip: l10n.inboxRefresh,
                onPressed: controller.isRefreshing
                    ? null
                    : () => controller.refresh(),
                icon: controller.isRefreshing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.textSecondary,
                        ),
                      )
                    : const Icon(Icons.refresh),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FilterBar(controller: controller, tokens: tokens),
              if (controller.failedHosts.isNotEmpty)
                _HostErrorBanners(
                  controller: controller,
                  tokens: tokens,
                  theme: theme,
                ),
              Expanded(child: _buildBody(context, controller, tokens, theme)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    InboxController controller,
    KimiTokens tokens,
    ThemeData theme,
  ) {
    final l10n = L10n.of(context);
    if (controller.hosts.isEmpty) {
      return _EmptyState(
        key: const Key('inbox-no-hosts'),
        icon: Icons.dns_outlined,
        iconColor: tokens.textTertiary,
        message: l10n.inboxNoHosts,
      );
    }
    if (controller.allHostsFailed) {
      return _EmptyState(
        key: const Key('inbox-all-failed'),
        icon: Icons.cloud_off_outlined,
        iconColor: tokens.danger,
        message: l10n.inboxAllHostsUnreachable,
        action: FilledButton(
          key: const Key('inbox-retry-all'),
          onPressed: () => controller.refresh(force: true),
          child: Text(l10n.inboxRetryAll),
        ),
      );
    }
    if (controller.isInitialLoading ||
        (controller.isLoading && controller.items.isEmpty)) {
      return Center(
        key: const Key('inbox-loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              l10n.inboxLoadingSummary,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => controller.refresh(force: true),
      child: _buildList(context, controller, tokens, theme),
    );
  }

  Widget _buildList(
    BuildContext context,
    InboxController controller,
    KimiTokens tokens,
    ThemeData theme,
  ) {
    final l10n = L10n.of(context);
    final filtered = controller.filteredItems;
    final pending = filtered.where((item) => item.isPending).toList();
    final running = filtered.where((item) => item.isRunning).toList();
    final now = (widget.clock ?? DateTime.now)();

    final children = <Widget>[];
    if (filtered.isEmpty) {
      if (controller.items.isEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 120),
            child: _EmptyState(
              key: const Key('inbox-empty'),
              icon: Icons.check_circle_outline,
              iconColor: tokens.success,
              message: l10n.inboxAllQuiet,
            ),
          ),
        );
      } else {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 120),
            child: _EmptyState(
              key: const Key('inbox-filter-empty'),
              icon: Icons.filter_list_off,
              iconColor: tokens.textTertiary,
              message: l10n.inboxFilterEmpty,
            ),
          ),
        );
      }
    }
    if (pending.isNotEmpty) {
      children.add(
        _SectionHeader(
          key: const Key('inbox-section-pending'),
          title: l10n.inboxSectionPending,
          count: pending.length,
        ),
      );
      for (final item in pending) {
        children.add(
          _PendingTile(
            item: item,
            tokens: tokens,
            theme: theme,
            relativeTime: formatInboxRelativeTime(
              item.updatedAtMs,
              now: now,
              l10n: l10n,
            ),
            onOpen: () => _openItem(item, focusInteraction: true),
          ),
        );
      }
    }
    if (running.isNotEmpty) {
      children.add(
        _SectionHeader(
          key: const Key('inbox-section-running'),
          title: l10n.inboxSectionRunning,
          count: running.length,
        ),
      );
      for (final item in running) {
        children.add(
          _RunningTile(
            item: item,
            tokens: tokens,
            theme: theme,
            relativeTime: formatInboxRelativeTime(
              item.updatedAtMs,
              now: now,
              l10n: l10n,
            ),
            onOpen: () => _openItem(item, focusInteraction: false),
          ),
        );
      }
    }

    return ListView(
      key: const Key('inbox-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: children,
    );
  }
}

class _TotalBadge extends StatelessWidget {
  const _TotalBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      key: const Key('inbox-total-badge'),
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tokens.warning,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white,
          height: 1.2,
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.controller, required this.tokens});

  final InboxController controller;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('inbox-filter-all'),
                label: Text(l10n.inboxFilterAll),
                selected: controller.filter == InboxFilter.all,
                onSelected: (_) => controller.setFilter(InboxFilter.all),
              ),
              ChoiceChip(
                key: const Key('inbox-filter-pending'),
                label: Text(
                  l10n.inboxFilterPending(controller.pendingSessionCount),
                ),
                selected: controller.filter == InboxFilter.pending,
                onSelected: (_) => controller.setFilter(InboxFilter.pending),
              ),
              ChoiceChip(
                key: const Key('inbox-filter-running'),
                label: Text(
                  l10n.inboxFilterRunning(controller.runningSessionCount),
                ),
                selected: controller.filter == InboxFilter.running,
                onSelected: (_) => controller.setFilter(InboxFilter.running),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('inbox-host-filter-all'),
                label: Text(l10n.inboxFilterAllHosts),
                selected: controller.filterHostId == null,
                onSelected: (_) => controller.setFilterHostId(null),
              ),
              for (final host in controller.hosts)
                ChoiceChip(
                  key: Key('inbox-host-filter-${host.hostId}'),
                  selected: controller.filterHostId == host.hostId,
                  onSelected: (_) => controller.setFilterHostId(host.hostId),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: host.online
                              ? tokens.success
                              : tokens.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          host.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HostErrorBanners extends StatelessWidget {
  const _HostErrorBanners({
    required this.controller,
    required this.tokens,
    required this.theme,
  });

  final InboxController controller;
  final KimiTokens tokens;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final failed = controller.failedHosts;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 150),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final host in failed)
              Container(
                key: Key('inbox-host-error-${host.hostId}'),
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tokens.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  border: Border.all(
                    color: tokens.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off, size: 16, color: tokens.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.inboxHostConnectFailed(host.name),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.warning,
                        ),
                      ),
                    ),
                    TextButton(
                      key: Key('inbox-retry-host-${host.hostId}'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      onPressed: () => controller.refreshHost(host.hostId),
                      child: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({super.key, required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8, left: 4),
      child: Row(
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: tokens.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: tokens.bgMuted,
              borderRadius: BorderRadius.circular(tokens.radiusPill),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: color,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HostPill extends StatelessWidget {
  const _HostPill({
    super.key,
    required this.hostId,
    required this.hostName,
    required this.tokens,
  });

  final String hostId;
  final String hostName;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final accent = inboxHostAccentColor(hostId, tokens);
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Text(
        hostName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: accent,
          height: 1.2,
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.projectName, required this.relativeTime});

  final String projectName;
  final String relativeTime;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: tokens.textTertiary);
    if (projectName.isEmpty && relativeTime.isEmpty) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            projectName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (projectName.isNotEmpty && relativeTime.isNotEmpty)
          Text(' · ', style: style),
        if (relativeTime.isNotEmpty) Text(relativeTime, style: style),
      ],
    );
  }
}

class _PendingTile extends StatelessWidget {
  const _PendingTile({
    required this.item,
    required this.tokens,
    required this.theme,
    required this.relativeTime,
    required this.onOpen,
  });

  final InboxItem item;
  final KimiTokens tokens;
  final ThemeData theme;
  final String relativeTime;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final isApproval = item.isPendingApproval;
    final accent = isApproval ? tokens.warning : tokens.brand;
    final icon = isApproval ? Icons.shield_outlined : Icons.help_outline;
    final count = item.totalPendingCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: tokens.bgElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('inbox-item-${item.hostId}-${item.sessionId}'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                        ),
                        child: Icon(icon, size: 20, color: accent),
                      ),
                      if (count > 1)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            key: Key(
                              'inbox-pending-count-${item.hostId}-${item.sessionId}',
                            ),
                            constraints: const BoxConstraints(minWidth: 16),
                            height: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.displayTitleFor(l10n),
                              key: Key(
                                'inbox-title-${item.hostId}-${item.sessionId}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _HostPill(
                            key: Key(
                              'inbox-host-pill-${item.hostId}-${item.sessionId}',
                            ),
                            hostId: item.hostId,
                            hostName: item.hostName,
                            tokens: tokens,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _MetaRow(
                        projectName: item.projectName,
                        relativeTime: relativeTime,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (item.isPendingApproval)
                            _Tag(
                              label: l10n.inboxTagPendingApproval,
                              color: tokens.warning,
                            ),
                          if (item.isPendingQuestion)
                            _Tag(
                              label: l10n.inboxTagPendingQuestion,
                              color: tokens.brand,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: Key('inbox-action-${item.hostId}-${item.sessionId}'),
                  onPressed: onOpen,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(l10n.inboxActionReview),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RunningTile extends StatelessWidget {
  const _RunningTile({
    required this.item,
    required this.tokens,
    required this.theme,
    required this.relativeTime,
    required this.onOpen,
  });

  final InboxItem item;
  final KimiTokens tokens;
  final ThemeData theme;
  final String relativeTime;
  final VoidCallback onOpen;

  String _activityLabel(AppLocalizations l10n) {
    switch (item.activity) {
      case 'turn':
        return l10n.inboxActivityTurn;
      case 'background':
        return l10n.inboxActivityBackground;
      default:
        return l10n.inboxActivityRunning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final accent = item.activity == 'background'
        ? tokens.brand
        : tokens.success;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: tokens.bgElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('inbox-item-${item.hostId}-${item.sessionId}'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(tokens.radiusMd),
                  ),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.displayTitleFor(l10n),
                              key: Key(
                                'inbox-title-${item.hostId}-${item.sessionId}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _HostPill(
                            key: Key(
                              'inbox-host-pill-${item.hostId}-${item.sessionId}',
                            ),
                            hostId: item.hostId,
                            hostName: item.hostName,
                            tokens: tokens,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _MetaRow(
                        projectName: item.projectName,
                        relativeTime: relativeTime,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Tag(label: _activityLabel(l10n), color: accent),
                          if (item.runningSubagentCount > 0)
                            _Tag(
                              key: Key(
                                'inbox-subagents-${item.hostId}-${item.sessionId}',
                              ),
                              label: l10n.inboxSubtaskCount(
                                item.runningSubagentCount,
                              ),
                              color: tokens.thinking,
                              icon: Icons.account_tree_outlined,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.message,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: iconColor),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// 按 hostId 稳定映射主机标识色（与主机列表顺序无关）。
Color inboxHostAccentColor(String hostId, KimiTokens tokens) {
  final palette = tokens.collaboratorColors;
  if (palette.isEmpty) return tokens.brand;
  return palette[_stableStringHash(hostId) % palette.length];
}

int _stableStringHash(String value) {
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash;
}
