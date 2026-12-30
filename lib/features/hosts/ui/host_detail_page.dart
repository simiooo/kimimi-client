import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_models.dart';
import '../state/hosts_providers.dart';
import 'add_or_edit_host_page.dart';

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
  });

  final String hostId;

  /// 自定义「编辑电脑」跳转；为空时内部 Navigator 打开 [AddOrEditHostPage]。
  final void Function(AppHostProfile host)? onOpenEditor;

  /// 删除成功后的自定义回调（如 go_router 返回列表）；为空时 `maybePop`。
  final VoidCallback? onDeleted;

  @override
  ConsumerState<HostDetailPage> createState() => _HostDetailPageState();
}

class _HostDetailPageState extends ConsumerState<HostDetailPage> {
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

  void _setActive(AppHostProfile host, AppLocalizations l10n) {
    ref.read(hostsNotifierProvider.notifier).setActiveHost(host.hostId);
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(l10n.hostDetailSetActiveDone)));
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
    final isActive = state.activeHostId == current.hostId;
    final networkLabel = _networkLabel(runtime, l10n);
    final latencyText = runtime.online == true && runtime.latencyMs != null
        ? '${runtime.latencyMs} ms'
        : '—';
    final String? statusText;
    if (runtime.probing) {
      statusText = l10n.hostChecking;
    } else if (runtime.online == true) {
      statusText = isActive ? l10n.hostConnected : l10n.hostAddressProbeOk;
    } else if (runtime.online == false) {
      statusText = l10n.hostOffline;
    } else {
      statusText = null;
    }
    final statusColor = runtime.probing
        ? tokens.brand
        : (runtime.online == true
              ? tokens.success
              : (runtime.online == false
                    ? tokens.textTertiary
                    : tokens.borderStrong));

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
                    child: Row(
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
                              if (statusText != null) ...[
                                const SizedBox(height: kMuseItemGap),
                                Text(
                                  statusText,
                                  key: const ValueKey('host-detail-status'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: tokens.fontSm,
                                    color: runtime.online == true
                                        ? tokens.success
                                        : tokens.textTertiary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: kMuseSectionGap),
                  MuseGroupCard(
                    child: Column(
                      children: [
                        MuseMenuRow(
                          key: ValueKey('set-active-host-${current.hostId}'),
                          icon: Icons.link_outlined,
                          title: l10n.hostDetailSetActive,
                          trailingText: isActive ? l10n.hostTagActive : null,
                          showChevron: !isActive,
                          onTap: () => _setActive(current, l10n),
                        ),
                        const MuseRowDivider(),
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
                          title: l10n.hostRefreshTooltip,
                          onTap: () => ref
                              .read(hostsNotifierProvider.notifier)
                              .refreshAll(),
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
}
