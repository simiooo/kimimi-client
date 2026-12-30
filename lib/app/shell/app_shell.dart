import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/kimimi_ui_kit.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/inbox/inbox_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar_action.dart';
import 'package:material_ui/material_ui.dart';

/// 主导航 4 个 Tab。
enum ShellTab {
  inbox(Icons.inbox_outlined, '/inbox'),
  projects(Icons.folder_outlined, '/projects'),
  hosts(Icons.computer_outlined, '/hosts'),
  settings(Icons.settings_outlined, '/settings');

  const ShellTab(this.icon, this.location);

  final IconData icon;
  final String location;

  String labelOf(AppLocalizations l10n) {
    switch (this) {
      case ShellTab.inbox:
        return l10n.navInbox;
      case ShellTab.projects:
        return l10n.navProjects;
      case ShellTab.hosts:
        return l10n.navHosts;
      case ShellTab.settings:
        return l10n.navSettings;
    }
  }

  static ShellTab? fromLocation(String location) {
    for (final tab in values) {
      if (tab.location == location) return tab;
    }
    return null;
  }
}

/// 平板详情路由下左侧栏保持的当前 Tab。
final shellActiveTabProvider =
    NotifierProvider<ShellActiveTabNotifier, ShellTab>(
      ShellActiveTabNotifier.new,
    );

class ShellActiveTabNotifier extends Notifier<ShellTab> {
  @override
  ShellTab build() => ShellTab.inbox;

  void select(ShellTab tab) {
    if (state != tab) state = tab;
  }
}

/// 切换激活电脑（若主机列表尚未加载先补一次加载）。
Future<void> activateHostForRef(WidgetRef ref, String hostId) async {
  if (hostId.isEmpty) return;
  final notifier = ref.read(hostsNotifierProvider.notifier);
  var hosts = ref.read(hostsNotifierProvider).hosts;
  if (!hosts.any((host) => host.hostId == hostId)) {
    await notifier.load();
    hosts = ref.read(hostsNotifierProvider).hosts;
  }
  if (hosts.any((host) => host.hostId == hostId)) {
    notifier.setActiveHost(hostId);
  }
}

Uri sessionUri({
  required String sessionId,
  String? workspaceId,
  String? interactionId,
  String? title,
  String? agentId,
  String? projectName,
}) {
  final query = <String, String>{
    if (workspaceId != null && workspaceId.trim().isNotEmpty)
      'workspaceId': workspaceId.trim(),
    if (interactionId != null && interactionId.trim().isNotEmpty)
      'interactionId': interactionId.trim(),
    if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
    if (agentId != null && agentId.trim().isNotEmpty && agentId != 'main')
      'agentId': agentId.trim(),
    if (projectName != null && projectName.trim().isNotEmpty)
      'projectName': projectName.trim(),
  };
  return Uri(
    pathSegments: <String>['session', sessionId],
    queryParameters: query.isEmpty ? null : query,
  );
}

Future<void> openSessionRoute(
  WidgetRef ref,
  BuildContext context, {
  required String sessionId,
  String? hostId,
  String? workspaceId,
  String? interactionId,
  String? title,
  String? agentId,
  String? projectName,
  ShellTab? tab,
}) async {
  if (tab != null) ref.read(shellActiveTabProvider.notifier).select(tab);
  if (hostId != null && hostId.isNotEmpty) {
    await activateHostForRef(ref, hostId);
    if (!context.mounted) return;
  }
  final uri = sessionUri(
    sessionId: sessionId,
    workspaceId: workspaceId,
    interactionId: interactionId,
    title: title,
    agentId: agentId,
    projectName: projectName,
  );
  await context.push(uri.toString());
}

Future<void> openInboxIntent(
  WidgetRef ref,
  BuildContext context,
  InboxOpenSessionIntent intent,
) async {
  String? title;
  try {
    final controller = ref.read(inboxControllerProvider);
    for (final item in controller.items) {
      if (item.hostId == intent.hostId && item.sessionId == intent.sessionId) {
        title = item.title;
        break;
      }
    }
  } catch (_) {
    title = null;
  }
  await openSessionRoute(
    ref,
    context,
    sessionId: intent.sessionId,
    hostId: intent.hostId,
    workspaceId: intent.workspaceId,
    interactionId: intent.interactionId,
    title: title,
    tab: ShellTab.inbox,
  );
}

/// 响应式外壳：
/// - 手机（< 840dp）：主 Tab 显示底部悬浮 `M3FloatingToolbar` 胶囊，详情路由整页展示；
/// - 平板（≥ 840dp）：左侧 `NavigationRail` + 左中列当前 Tab 列表 + 右侧详情区。
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _draftCount = 0;
  int _draftRequestSeq = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_reloadDraftCount());
    });
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      unawaited(_reloadDraftCount());
    }
  }

  Future<void> _reloadDraftCount() async {
    final seq = ++_draftRequestSeq;
    try {
      final services = ref.read(appServicesProvider);
      final host = ref.read(activeHostProvider);
      if (host != null) {
        await services.readAccessToken(host.hostId);
      }
      if (host == null) {
        if (mounted && seq == _draftRequestSeq) {
          setState(() => _draftCount = 0);
        }
        return;
      }
      final owner = services.ownerUserKeyFor(host.hostId);
      final rows = await DraftRepository(services.db)
          .listDraftsForUser(hostId: host.hostId, ownerUserKey: owner);
      if (!mounted || seq != _draftRequestSeq) return;
      setState(() => _draftCount = rows.length);
    } catch (_) {
      if (!mounted || seq != _draftRequestSeq) return;
      setState(() => _draftCount = 0);
    }
  }

  void _selectTab(int index) {
    final tab = ShellTab.values[index];
    ref.read(shellActiveTabProvider.notifier).select(tab);
    context.go(tab.location);
  }

  void _openDrafts() {
    context.push('/drafts').whenComplete(() {
      if (mounted) unawaited(_reloadDraftCount());
    });
  }

  Widget _buildTabContent(ShellTab tab) {
    switch (tab) {
      case ShellTab.inbox:
        return const InboxTabPage();
      case ShellTab.projects:
        return const ProjectsTabPage();
      case ShellTab.hosts:
        return const HostsTabPage();
      case ShellTab.settings:
        return const SettingsTabPage();
    }
  }

  double _draftPillRightInset(ShellTab tab) {
    switch (tab) {
      case ShellTab.inbox:
        return 56.0;
      case ShellTab.projects:
        return 152.0;
      case ShellTab.hosts:
        return 56.0;
      case ShellTab.settings:
        return 8.0;
    }
  }

  Widget _withDraftPill(Widget content, ShellTab tab) {
    final topInset = MediaQuery.paddingOf(context).top + 6;
    return Stack(
      children: [
        Positioned.fill(child: content),
        Positioned(
          top: topInset,
          right: _draftPillRightInset(tab),
          child: IconPillAction(
            key: const ValueKey('shell-drafts-action'),
            icon: Icons.drafts_outlined,
            tooltip: L10n.of(context).navDrafts,
            badgeCount: _draftCount,
            onTap: _openDrafts,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 840;
    final mainTab = ShellTab.fromLocation(widget.location);
    final storedTab = ref.watch(shellActiveTabProvider);
    final activeTab = mainTab ?? storedTab;
    final isDetail = mainTab == null;

    ref.listen(activeHostProvider, (previous, next) {
      if (previous?.hostId != next?.hostId) {
        unawaited(_reloadDraftCount());
      }
    });

    if (!isWide) {
      if (isDetail) return widget.child;
      final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
      final floatingBarReserve = 64.0 + 12.0 + bottomInset + 24.0;
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        extendBody: true,
        body: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(bottom: floatingBarReserve),
                child: _withDraftPill(widget.child, mainTab),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    bottom: 12,
                  ),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.bottomCenter,
                    child: KeyedSubtree(
                      key: const ValueKey('shell-bottom-nav'),
                      child: M3FloatingToolbar(
                        toolbarKey: const ValueKey('app-floating-toolbar'),
                        elevation: 4,
                        actions: [
                          for (final tab in ShellTab.values)
                            M3FloatingToolbarAction(
                              icon: tab.icon,
                              label: tab == mainTab ? tab.labelOf(l10n) : null,
                              semanticLabel: tab.labelOf(l10n),
                              tooltip: tab.labelOf(l10n),
                              selected: tab == mainTab,
                              onPressed: () => _selectTab(tab.index),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final leftContent = isDetail
        ? KeyedSubtree(
            key: ValueKey('shell-left-${activeTab.name}'),
            child: _buildTabContent(activeTab),
          )
        : widget.child;
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: Row(
        children: [
          NavigationRail(
            key: const ValueKey('shell-navigation-rail'),
            selectedIndex: activeTab.index,
            labelType: NavigationRailLabelType.all,
            minWidth: 72,
            backgroundColor: tokens.bgCanvas,
            indicatorColor: tokens.brandSoft,
            onDestinationSelected: _selectTab,
            destinations: [
              for (final tab in ShellTab.values)
                NavigationRailDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.icon, color: tokens.brand),
                  label: Text(tab.labelOf(l10n)),
                ),
            ],
          ),
          VerticalDivider(width: 1, color: tokens.borderSubtle),
          SizedBox(
            width: (width * 0.32).clamp(340.0, 380.0).toDouble(),
            child: _withDraftPill(leftContent, activeTab),
          ),
          VerticalDivider(width: 1, color: tokens.borderSubtle),
          Expanded(child: isDetail ? widget.child : const _DetailEmptyState()),
        ],
      ),
    );
  }
}

class _DetailEmptyState extends StatelessWidget {
  const _DetailEmptyState();

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Center(
      key: const ValueKey('shell-detail-empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 44,
            color: tokens.textTertiary,
          ),
          const SizedBox(height: 12),
          Text(
            L10n.of(context).shellDetailEmpty,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: tokens.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _SimpleHintScaffold extends StatelessWidget {
  const _SimpleHintScaffold({
    required this.title,
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44, color: tokens.textTertiary),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: tokens.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 第 1 Tab「收件箱」：多电脑聚合收件箱。
class InboxTabPage extends ConsumerWidget {
  const InboxTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(inboxControllerProvider);
    final services = ref.watch(appServicesProvider);
    return InboxPage(
      controller: controller,
      embedded: true,
      autoRefresh: services.enableNetworkIO,
      onOpenSession: (intent) {
        unawaited(openInboxIntent(ref, context, intent));
      },
    );
  }
}

/// 第 2 Tab「项目」：当前激活电脑的项目列表。
class ProjectsTabPage extends ConsumerWidget {
  const ProjectsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = ref.watch(activeHostProvider);
    if (host == null) {
      final l10n = L10n.of(context);
      return _SimpleHintScaffold(
        title: l10n.navProjects,
        icon: Icons.folder_outlined,
        message: l10n.shellProjectsNoHost,
        actionLabel: l10n.shellProjectsAddHost,
        onAction: () => context.go('/hosts'),
      );
    }
    if (host.mode == HostMode.direct) {
      final l10n = L10n.of(context);
      return _SimpleHintScaffold(
        title: l10n.navProjects,
        icon: Icons.folder_outlined,
        message: l10n.shellProjectsCollabHint,
        actionLabel: l10n.shellProjectsSwitch,
        onAction: () => context.go('/hosts'),
      );
    }
    return KeyedSubtree(
      key: ValueKey('projects-${host.hostId}'),
      child: ProjectsListPage(
        onOpenProject: (project) {
          final uri = Uri(
            pathSegments: <String>['projects', project.workspaceId, 'sessions'],
            queryParameters: <String, String>{
              if (project.displayName.trim().isNotEmpty)
                'name': project.displayName.trim(),
              if (project.root.trim().isNotEmpty) 'root': project.root.trim(),
            },
          );
          context.push(uri.toString());
        },
      ),
    );
  }
}

/// 第 3 Tab「电脑」：主机管理页。
class HostsTabPage extends ConsumerWidget {
  const HostsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HostsPage(
      onAddHost: () => context.push('/hosts/add'),
      onEditHost: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'edit', host.hostId]).toString(),
      ),
      onHostSelected: (host) => context.go('/inbox'),
    );
  }
}

/// 第 4 Tab「设置」。
class SettingsTabPage extends ConsumerWidget {
  const SettingsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = ref.watch(activeHostProvider);
    final services = ref.watch(appServicesProvider);
    final themeMode = ref.watch(themeModeProvider);
    final localeMode = ref.watch(appLocaleModeProvider).name;
    final authManager = ref.watch(authSessionManagerProvider);
    final session = authManager.session;
    final hostId = host?.hostId;
    final baseUrl = host?.preferredBaseUrl ?? '';
    final runtime = hostId == null
        ? null
        : services.runtimeManager.runtimeFor(hostId);
    final connectionSnapshot =
        runtime?.currentConnection ?? const ConnectionSnapshot();

    return SettingsPage(
      userName: session?.username,
      systemRole: session?.systemRole,
      userId: session?.userId,
      hostName: host?.name,
      gatewayUrl: host == null ? null : baseUrl,
      appVersion: '1.0.0',
      isAdmin: session?.isAdmin ?? false,
      themeMode: themeMode,
      localeMode: localeMode,
      onLocaleModeChanged: (modeName) {
        final mode = switch (modeName) {
          'zh' => AppLocaleMode.zh,
          'en' => AppLocaleMode.en,
          _ => AppLocaleMode.system,
        };
        unawaited(ref.read(appLocaleModeProvider.notifier).setMode(mode));
      },
      connectionSnapshot: connectionSnapshot,
      connectionStream: runtime?.connectionSnapshots,
      onThemeModeChanged: (mode) {
        unawaited(ref.read(themeModeProvider.notifier).setMode(mode));
      },
      onRefreshProbes: () async {
        await ref.read(hostsNotifierProvider.notifier).refreshAll();
      },
      onReconnectNow: runtime?.onAppResumed,
      onReAuth: host == null
          ? null
          : () => context.push(
              Uri(
                path: '/login',
                queryParameters: <String, String>{
                  'hostId': host.hostId,
                  if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
                },
              ).toString(),
            ),
      onOpenCacheStorage: () => context.push('/settings/cache'),
      onOpenGatewayAdmin: host == null || host.mode == HostMode.direct
          ? null
          : () => context.push('/settings/admin'),
      onLogout: host == null
          ? null
          : () async {
              final manager = services.authManagerFor(
                hostId: host.hostId,
                baseUrl: baseUrl,
              );
              await manager.logout(hostId: host.hostId, baseUrl: baseUrl);
              services.clearSession(host.hostId);
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(L10n.of(context).shellLoggedOutDraftsKept),
                  ),
                );
              }
            },
    );
  }
}
