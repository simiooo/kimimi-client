import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_models.dart';
import '../state/hosts_providers.dart';
import 'add_or_edit_host_page.dart';
import 'host_copy.dart';

/// 电脑 / 设备管理列表页。
///
/// 展示名称、模式短标签（协同 / 直连）、当前地址（永不含密钥）、在线状态、
/// 设备标识与当前激活高亮；支持下拉刷新重新检查、添加入口与删除确认
/// （默认保留本机未发送草稿）。
class HostsPage extends ConsumerStatefulWidget {
  const HostsPage({
    super.key,
    this.onAddHost,
    this.onEditHost,
    this.onHostSelected,
    this.autoLoad = true,
  });

  /// 自定义「添加电脑」跳转（如 go_router push）；为空时内部 Navigator 打开
  /// [AddOrEditHostPage]。
  final VoidCallback? onAddHost;

  /// 自定义「编辑电脑」跳转；为空时内部 Navigator 打开 [AddOrEditHostPage]。
  final void Function(AppHostProfile host)? onEditHost;

  /// 点击「连接」激活设备后的回调（上层可跳转会话页）。
  final void Function(AppHostProfile host)? onHostSelected;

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

  Future<void> _openEdit(AppHostProfile host) async {
    final callback = widget.onEditHost;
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

  Future<void> _confirmDelete(AppHostProfile host) async {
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
                    onTap: () =>
                        setDialogState(() => purgeDrafts = !purgeDrafts),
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
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(hostsNotifierProvider.notifier)
        .deleteHost(host.hostId, purgeDrafts: purgeDrafts);
    if (!mounted) return;
    final l10n = L10n.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          purgeDrafts ? l10n.hostDeletedWithDrafts : l10n.hostDeletedKeptDrafts,
        ),
      ),
    );
  }

  void _connect(AppHostProfile host) {
    ref.read(hostsNotifierProvider.notifier).setActiveHost(host.hostId);
    widget.onHostSelected?.call(host);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final state = ref.watch(hostsNotifierProvider);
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
      bottomNavigationBar: state.hosts.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.space4,
                  tokens.space2,
                  tokens.space4,
                  tokens.space4,
                ),
                child: _AddHostButton(onPressed: _openAdd),
              ),
            ),
      child: _buildBody(context, tokens, state, l10n),
    );
  }

  Widget _buildBody(
    BuildContext context,
    KimiTokens tokens,
    HostsState state,
    AppLocalizations l10n,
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
          final horizontalPadding = width >= 600 ? 24.0 : tokens.space4;
          final maxContent = width >= 840 ? 960.0 : 640.0;
          final contentWidth = width - horizontalPadding * 2;
          final twoColumns = width >= 840 && contentWidth >= 720;
          final cardWidth = twoColumns
              ? ((maxContent - tokens.space4) / 2).clamp(300.0, 472.0)
              : null;

          if (state.hosts.isEmpty) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                4,
                horizontalPadding,
                tokens.space6,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContent),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PageHeading(text: l10n.hostMyComputers),
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.55,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: MuseGroupCard(
                              padding: EdgeInsets.all(tokens.space5),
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

          final cards = <Widget>[
            for (final host in state.hosts)
              SizedBox(
                width: cardWidth,
                child: _HostCard(
                  host: host,
                  runtime: state.runtimeFor(host.hostId),
                  active: state.activeHostId == host.hostId,
                  onConnect: () => _connect(host),
                  onEdit: () => _openEdit(host),
                  onDelete: () => _confirmDelete(host),
                ),
              ),
          ];

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              4,
              horizontalPadding,
              tokens.space6,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContent),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PageHeading(text: l10n.hostMyComputers),
                    if (state.errorMessage != null) ...[
                      _ErrorBanner(
                        message: friendlyHostError(state.errorMessage),
                      ),
                      SizedBox(height: tokens.space3),
                    ],
                    Wrap(
                      spacing: tokens.space4,
                      runSpacing: tokens.space3,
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

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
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
            color: tokens.brandSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(KimiIcons.server, size: 34, color: tokens.brand),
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
    required this.active,
    required this.onConnect,
    required this.onEdit,
    required this.onDelete,
  });

  final AppHostProfile host;
  final HostRuntimeState runtime;
  final bool active;
  final VoidCallback onConnect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final isOnline = runtime.online;
    final dotColor = runtime.probing
        ? tokens.brand
        : (isOnline == true
              ? tokens.success
              : (isOnline == false
                    ? tokens.textTertiary
                    : tokens.borderStrong));
    final addressKindLabel = runtime.addressKind == HostAddressKind.lan
        ? l10n.hostAddressKindLan
        : runtime.addressKind == HostAddressKind.public
        ? l10n.hostAddressKindPublic
        : '';

    return _Pressable(
      child: MuseGroupCard(
        key: ValueKey('host-card-${host.hostId}'),
        color: active
            ? Color.alphaBlend(
                tokens.brand.withValues(alpha: 0.06),
                tokens.bgElevated,
              )
            : tokens.bgElevated,
        padding: EdgeInsets.all(tokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                ),
                SizedBox(width: tokens.space2),
                Expanded(
                  child: Text(
                    host.name,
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
                _Tag(
                  key: ValueKey('host-mode-tag-${host.hostId}'),
                  label: hostModeLabel(host.mode, l10n),
                  icon: host.mode == HostMode.gateway
                      ? Icons.link_rounded
                      : Icons.bolt_rounded,
                  color: host.mode == HostMode.gateway
                      ? tokens.brand
                      : tokens.thinking,
                  background: host.mode == HostMode.gateway
                      ? tokens.brandSoft
                      : tokens.thinking.withValues(alpha: 0.12),
                ),
                if (active) ...[
                  SizedBox(width: tokens.space1),
                  _Tag(
                    key: ValueKey('host-active-tag-${host.hostId}'),
                    label: l10n.hostTagActive,
                    color: tokens.brand,
                    background: tokens.brandSoft,
                  ),
                ],
              ],
            ),
            SizedBox(height: tokens.space2),
            Row(
              children: [
                Icon(KimiIcons.globe, size: 14, color: tokens.textTertiary),
                SizedBox(width: tokens.space1 + 2),
                Expanded(
                  child: Text(
                    host.preferredBaseUrl ?? l10n.hostAddressNotSet,
                    key: ValueKey('host-address-${host.hostId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      color: tokens.textSecondary,
                      fontFamilyFallback: kimiMonoFontFallback,
                    ),
                  ),
                ),
              ],
            ),
            if (host.instanceFingerprint != null) ...[
              SizedBox(height: tokens.space1),
              Text(
                l10n.hostDeviceId(host.instanceFingerprint!),
                key: ValueKey('host-fingerprint-${host.hostId}'),
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textTertiary,
                  fontFamilyFallback: kimiMonoFontFallback,
                ),
              ),
            ],
            SizedBox(height: tokens.space2),
            Row(
              children: [
                if (runtime.online == true && runtime.latencyMs != null)
                  Expanded(
                    child: Text(
                      '${runtime.latencyMs}ms$addressKindLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.success,
                      ),
                    ),
                  )
                else if (runtime.online == false)
                  Expanded(
                    child: Text(
                      friendlyHostError(
                        runtime.errorMessage,
                        fallback: l10n.hostOffline,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: runtime.mismatch
                            ? tokens.danger
                            : tokens.textTertiary,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                SizedBox(width: tokens.space2),
                IconButton(
                  key: ValueKey('edit-host-${host.hostId}'),
                  tooltip: l10n.hostEditComputer,
                  onPressed: onEdit,
                  icon: const Icon(KimiIcons.pencil, size: 18),
                ),
                IconButton(
                  key: ValueKey('delete-host-${host.hostId}'),
                  tooltip: l10n.hostDeleteComputer,
                  onPressed: onDelete,
                  icon: Icon(KimiIcons.trash2, size: 18, color: tokens.danger),
                ),
                SizedBox(width: tokens.space1),
                OutlinedButton(
                  key: ValueKey('connect-host-${host.hostId}'),
                  onPressed: onConnect,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(72, 40),
                    padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                    foregroundColor: active ? tokens.brand : tokens.textPrimary,
                  ),
                  child: Text(active ? l10n.hostConnected : l10n.hostConnect),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pressable extends StatefulWidget {
  const _Pressable({required this.child});

  final Widget child;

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

class _Tag extends StatelessWidget {
  const _Tag({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: tokens.space2, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: tokens.fontXs,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
