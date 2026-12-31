import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/app_notification.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_auth_connection_status.dart';
import '../domain/host_models.dart';
import '../state/host_auth_summary_provider.dart';
import '../state/hosts_providers.dart';
import 'add_or_edit_host_page.dart';
import 'host_copy.dart';
import 'host_detail_page.dart';

/// 电脑 / 设备列表页。
///
/// 卡片只展示设备名称、网络与延迟三类信息，点击进入 [HostDetailPage] 管理
/// （连接、编辑、重新检测、删除）；支持下拉刷新重新检查与右上角悬浮添加。
class HostsPage extends ConsumerStatefulWidget {
  const HostsPage({
    super.key,
    this.onAddHost,
    this.onEditHost,
    this.onHostSelected,
    this.onOpenHostDetail,
    this.autoLoad = true,
  });

  /// 自定义「添加电脑」跳转（如 go_router push）；为空时内部 Navigator 打开
  /// [AddOrEditHostPage]。
  final VoidCallback? onAddHost;

  /// 自定义「编辑电脑」跳转；为空时内部 Navigator 打开 [AddOrEditHostPage]。
  final void Function(AppHostProfile host)? onEditHost;

  /// 保留给上层装配的兼容参数；卡片点击现改为进入设备详情页。
  final void Function(AppHostProfile host)? onHostSelected;

  /// 自定义「设备详情」跳转；为空时内部 Navigator 打开 [HostDetailPage]。
  final void Function(AppHostProfile host)? onOpenHostDetail;

  /// 是否在首次挂载时自动加载并探测（默认 true）。
  final bool autoLoad;

  @override
  ConsumerState<HostsPage> createState() => _HostsPageState();
}

class _HostsPageState extends ConsumerState<HostsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      Future<void>.microtask(() {
        if (!mounted) return;
        ref.read(hostsNotifierProvider.notifier).refreshAll();
      });
    }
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

  Future<void> _openAdd() async {
    final callback = widget.onAddHost;
    if (callback != null) {
      callback();
      return;
    }
    final saved = await Navigator.of(context).push<AppHostProfile>(
      MaterialPageRoute<AppHostProfile>(
        builder: (_) => AddOrEditHostPage(addressProbe: _addressProbe),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      await ref.read(hostsNotifierProvider.notifier).load();
    }
  }

  bool _hasLocalCredentials(String hostId) {
    try {
      final token = ref.read(appServicesProvider).tokenFor(hostId);
      return token != null && token.trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  HostAuthConnectionState _connectionStateFor(
    AppHostProfile host,
    HostRuntimeState runtime,
    HostAuthSummary? summary,
  ) {
    if (summary != null) {
      // 实时通道离线时不把 HTTP 可达显示成「已连接」（已确认凭证被拒除外）。
      if (runtime.online == false &&
          summary.connectionState !=
              HostAuthConnectionState.connectedUnauthenticated) {
        return HostAuthConnectionState.disconnected;
      }
      return summary.connectionState;
    }
    if (runtime.online == false) return HostAuthConnectionState.disconnected;
    if (runtime.online == true) {
      return resolveHostAuthConnectionState(
        connected: true,
        authenticated: _hasLocalCredentials(host.hostId),
      );
    }
    return HostAuthConnectionState.disconnected;
  }

  Future<void> _openDetail(AppHostProfile host) async {
    final detailCallback = widget.onOpenHostDetail;
    if (detailCallback != null) {
      detailCallback(host);
      return;
    }
    final selectedCallback = widget.onHostSelected;
    if (selectedCallback != null) {
      selectedCallback(host);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HostDetailPage(
          hostId: host.hostId,
          onOpenEditor: widget.onEditHost,
        ),
      ),
    );
    if (!mounted) return;
    await ref.read(hostsNotifierProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final state = ref.watch(hostsNotifierProvider);
    final notificationItems = ref.watch(
      notificationsControllerProvider.select((s) => s.items),
    );
    final notifier = ref.read(hostsNotifierProvider.notifier);

    return MuseScaffold(
      showBackWhenCanPop: false,
      headerActions: [
        MusePlainIconButton(
          key: const ValueKey('hosts-refresh-button'),
          icon: KimiIcons.refreshCw,
          tooltip: l10n.hostRefreshTooltip,
          onPressed: () => notifier.refreshAll(),
        ),
        MusePlainIconButton(
          key: const ValueKey('hosts-add-button'),
          icon: Icons.add,
          tooltip: l10n.hostAddComputer,
          onPressed: () => _openAdd(),
        ),
      ],
      child: _buildBody(context, tokens, state, l10n, notificationItems),
    );
  }

  Widget _buildBody(
    BuildContext context,
    KimiTokens tokens,
    HostsState state,
    AppLocalizations l10n,
    List<AppNotificationItem> notificationItems,
  ) {
    if (state.loading && state.hosts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      key: const ValueKey('hosts-refresh-indicator'),
      color: tokens.brand,
      backgroundColor: tokens.bgElevated,
      onRefresh: () => ref.read(hostsNotifierProvider.notifier).refreshAll(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          const horizontalPadding = kMusePagePaddingH;
          final maxContent = width >= 840 ? 960.0 : 640.0;
          final contentWidth = width - horizontalPadding * 2;
          final twoColumns = width >= 840 && contentWidth >= 720;
          final cardWidth = twoColumns
              ? ((maxContent - kMuseGroupGap) / 2).clamp(300.0, 472.0)
              : null;

          if (state.hosts.isEmpty) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                4,
                horizontalPadding,
                96,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContent),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.55,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: MuseGroupCard(
                              padding: const EdgeInsets.all(kMuseCardPadding),
                              child: _EmptyState(
                                errorMessage: state.errorMessage == null
                                    ? null
                                    : friendlyHostError(state.errorMessage),
                                onAdd: _openAdd,
                                tokens: tokens,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final cards = <Widget>[];
          for (final host in state.hosts) {
            final runtime = state.runtimeFor(host.hostId);
            final summary = ref
                .watch(hostAuthSummaryProvider(host.hostId))
                .value;
            cards.add(
              SizedBox(
                width: cardWidth,
                child: _HostCard(
                  host: host,
                  runtime: runtime,
                  connectionState: _connectionStateFor(host, runtime, summary),
                  hasUnread: hasUnreadNotificationForHost(
                    notificationItems,
                    host.hostId,
                  ),
                  onTap: () => _openDetail(host),
                ),
              ),
            );
          }

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              4,
              horizontalPadding,
              96,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContent),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.errorMessage != null) ...[
                      _ErrorBanner(
                        message: friendlyHostError(state.errorMessage),
                      ),
                      SizedBox(height: tokens.space3),
                    ],
                    Wrap(
                      spacing: kMuseGroupGap,
                      runSpacing: kMuseGroupGap,
                      children: cards,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AddHostButton extends StatelessWidget {
  const _AddHostButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const ValueKey('add-host-button'),
        onPressed: onPressed,
        icon: const Icon(KimiIcons.plus, size: 18),
        label: Text(L10n.of(context).hostAddComputer),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.errorMessage,
    required this.onAdd,
    required this.tokens,
  });

  final String? errorMessage;
  final VoidCallback onAdd;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('hosts-empty-state'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(KimiIcons.server, size: 34, color: tokens.textSecondary),
        ),
        SizedBox(height: tokens.space4),
        Text(
          L10n.of(context).hostEmptyTitle,
          style: TextStyle(
            fontSize: tokens.fontLg,
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        if (errorMessage != null) ...[
          SizedBox(height: tokens.space3),
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.danger, fontSize: tokens.fontSm),
          ),
        ],
        SizedBox(height: tokens.space5),
        _AddHostButton(onPressed: onAdd),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return MuseGroupCard(
      radius: 24,
      color: tokens.danger.withValues(alpha: 0.08),
      padding: EdgeInsets.all(tokens.space3),
      child: Row(
        children: [
          Icon(KimiIcons.alertCircle, size: 16, color: tokens.danger),
          SizedBox(width: tokens.space2),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: tokens.danger, fontSize: tokens.fontSm),
            ),
          ),
        ],
      ),
    );
  }
}

class _HostCard extends StatelessWidget {
  const _HostCard({
    required this.host,
    required this.runtime,
    required this.connectionState,
    required this.hasUnread,
    required this.onTap,
  });

  final AppHostProfile host;
  final HostRuntimeState runtime;
  final HostAuthConnectionState connectionState;
  final bool hasUnread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final isOnline = runtime.online;
    final statusColor = switch (connectionState) {
      HostAuthConnectionState.disconnected => tokens.textTertiary,
      HostAuthConnectionState.connectedUnauthenticated => tokens.warning,
      HostAuthConnectionState.connectedAuthenticated => tokens.success,
    };
    final statusLabel = hostAuthConnectionLabel(connectionState, l10n);
    final dotColor = runtime.probing ? tokens.brand : statusColor;
    final networkLabel = isOnline == false
        ? l10n.hostNetworkOffline
        : runtime.addressKind == HostAddressKind.public
        ? l10n.hostNetworkPublicShort
        : l10n.hostNetworkLanShort;
    final latencyText = isOnline == true && runtime.latencyMs != null
        ? '${runtime.latencyMs}ms'
        : '—';

    return _Pressable(
      onTap: onTap,
      child: MuseGroupCard(
        key: ValueKey('host-card-${host.hostId}'),
        radius: 32,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: Center(
                child: runtime.probing
                    ? SizedBox(
                        key: ValueKey('host-probing-${host.hostId}'),
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.brand,
                        ),
                      )
                    : Container(
                        key: ValueKey('host-online-dot-${host.hostId}'),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          host.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      if (hasUnread) ...[
                        const SizedBox(width: 6),
                        Container(
                          key: ValueKey('host-card-unread-dot-${host.hostId}'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tokens.brand,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    statusLabel,
                    key: ValueKey('host-card-status-${host.hostId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w500,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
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
                      const SizedBox(width: 8),
                      Text(
                        latencyText,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: isOnline == true
                              ? tokens.success
                              : tokens.textTertiary,
                        ),
                      ),
                    ],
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

class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
