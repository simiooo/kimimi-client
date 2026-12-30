import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/session_acl/ui/permission_overview_card.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar_action.dart';
import 'package:material_ui/material_ui.dart';

/// 主导航 3 个 Tab。
enum ShellTab {
  projects(Icons.folder_outlined, '/projects'),
  hosts(Icons.computer_outlined, '/hosts'),
  settings(Icons.settings_outlined, '/settings');

  const ShellTab(this.icon, this.location);

  final IconData icon;
  final String location;

  String labelOf(AppLocalizations l10n) {
    switch (this) {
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
  ShellTab build() => ShellTab.projects;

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
    try {
      ref
          .read(notificationsControllerProvider.notifier)
          .markSessionRead(hostId, sessionId);
    } catch (_) {}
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(notificationsControllerProvider.notifier)
            .ensureLoaded()
            .catchError((Object _) {}),
      );
    });
  }

  void _selectTab(int index) {
    final tab = ShellTab.values[index];
    ref.read(shellActiveTabProvider.notifier).select(tab);
    context.go(tab.location);
  }

  Widget _buildTabContent(ShellTab tab) {
    switch (tab) {
      case ShellTab.projects:
        return const ProjectsTabPage();
      case ShellTab.hosts:
        return const HostsTabPage();
      case ShellTab.settings:
        return const SettingsTabPage();
    }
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
    final notificationsUnread = ref.watch(notificationsUnreadCountProvider);

    if (!isWide) {
      if (isDetail) return widget.child;
      final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        extendBody: true,
        body: Stack(
          children: [
            Positioned.fill(child: widget.child),
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomInset + 12,
              child: Center(
                child: KeyedSubtree(
                  key: const ValueKey('shell-bottom-nav'),
                  child: KeyedSubtree(
                    key: const ValueKey('shell-bottom-bar-cluster'),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        boxShadow: kFloatingSoftShadow,
                      ),
                      child: Material(
                        color: tokens.bgElevated,
                        shape: const StadiumBorder(),
                        elevation: 0,
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            M3FloatingToolbar(
                              toolbarKey: const ValueKey(
                                'app-floating-toolbar',
                              ),
                              elevation: 0,
                              color: Colors.transparent,
                              internalPadding: const EdgeInsets.fromLTRB(
                                8,
                                8,
                                2,
                                8,
                              ),
                              actions: [
                                for (final tab in ShellTab.values)
                                  M3FloatingToolbarAction(
                                    icon: tab.icon,
                                    label: tab == mainTab
                                        ? tab.labelOf(l10n)
                                        : null,
                                    semanticLabel: tab.labelOf(l10n),
                                    tooltip: tab.labelOf(l10n),
                                    selected: tab == mainTab,
                                    onPressed: () => _selectTab(tab.index),
                                  ),
                              ],
                            ),
                            _InlineNotificationBell(
                              unreadCount: notificationsUnread,
                              onPressed: () => context.push('/notifications'),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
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
            trailing: const Padding(
              padding: EdgeInsets.only(top: 12),
              child: NotificationsRailButton(),
            ),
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
            child: leftContent,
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

/// 第 1 Tab「项目」：当前激活电脑的项目列表。
class ProjectsTabPage extends ConsumerWidget {
  const ProjectsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = ref.watch(activeHostProvider);
    final services = ref.watch(appServicesProvider);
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
    final baseUrl = host.preferredBaseUrl ?? '';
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
        onOpenSession: (sessionId, project, title) {
          unawaited(
            openSessionRoute(
              ref,
              context,
              sessionId: sessionId,
              workspaceId: project.workspaceId,
              title: title,
              projectName: project.displayName,
              tab: ShellTab.projects,
            ),
          );
        },
        onCreateDraftSession: (draftUlid, workspaceId) {
          ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
          context.push(
            Uri(
              path: '/session/new',
              queryParameters: <String, String>{
                'workspaceId': workspaceId,
                'draftUlid': draftUlid,
              },
            ).toString(),
          );
        },
        onGoLogin: () {
          context.push(
            Uri(
              path: '/login',
              queryParameters: <String, String>{
                'hostId': host.hostId,
                if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
              },
            ).toString(),
          );
        },
        onReconnectRequested: () async {
          final rt = services.runtimeManager.runtimeFor(host.hostId);
          rt?.socket?.reconnectNow();
          await ref.read(hostsNotifierProvider.notifier).probeHost(host.hostId);
          ref.invalidate(hostAuthSummaryProvider(host.hostId));
        },
        onOpenProjectPermissionRules: (project) {
          final sysRole =
              ref
                  .read(hostAuthSummaryProvider(host.hostId))
                  .value
                  ?.systemRole ??
              ref.read(authSessionManagerProvider).session?.systemRole;
          unawaited(
            showPermissionOverviewSheet(
              context,
              systemRole: sysRole,
              projectRole: project.myRole,
              projectName: project.displayName,
            ),
          );
        },
      ),
    );
  }
}

/// 第 2 Tab「电脑」：主机管理页。
class HostsTabPage extends ConsumerWidget {
  const HostsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HostsPage(
      onAddHost: () => context.push('/hosts/add'),
      onEditHost: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'edit', host.hostId]).toString(),
      ),
      onHostSelected: (host) => context.go('/projects'),
      onOpenHostDetail: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'detail', host.hostId]).toString(),
      ),
    );
  }
}

/// 第 3 Tab「设置」。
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
    final rawSnapshot =
        runtime?.currentConnection ?? const ConnectionSnapshot();
    final summary = hostId == null
        ? null
        : ref.watch(hostAuthSummaryProvider(hostId)).value;
    final appVersion = ref.watch(appVersionProvider).value ?? '';

    HostAuthConnectionState effectiveState;
    if (summary != null) {
      effectiveState = summary.connectionState;
    } else if (rawSnapshot.phase == ConnectionPhase.online) {
      effectiveState = rawSnapshot.authRequired
          ? HostAuthConnectionState.connectedUnauthenticated
          : HostAuthConnectionState.connectedAuthenticated;
    } else {
      effectiveState = HostAuthConnectionState.disconnected;
    }

    ConnectionSnapshot buildSnapshotFor(
      HostAuthConnectionState state,
      HostRuntimeState? hostRt,
    ) {
      return ConnectionSnapshot(
        phase: state == HostAuthConnectionState.disconnected
            ? ConnectionPhase.offline
            : ConnectionPhase.online,
        rttMs: rawSnapshot.rttMs ?? hostRt?.latencyMs,
        attempt: rawSnapshot.attempt,
        lastSeenAtMs: rawSnapshot.lastSeenAtMs,
        nextRetryAtMs: rawSnapshot.nextRetryAtMs,
        isWeakNetwork: rawSnapshot.isWeakNetwork,
        upstreamDegraded: rawSnapshot.upstreamDegraded,
        lastError: rawSnapshot.lastError,
        authRequired: state == HostAuthConnectionState.connectedUnauthenticated,
      );
    }

    return SettingsPage(
      userName: summary?.userName ?? session?.username,
      systemRole: summary?.systemRole ?? session?.systemRole,
      userId: summary?.userId ?? session?.userId,
      hostName: host?.name,
      gatewayUrl: host == null ? null : baseUrl,
      appVersion: appVersion.isEmpty ? null : appVersion,
      isAdmin: summary?.systemRole == 'admin' || session?.isAdmin == true,
      themeMode: themeMode,
      localeMode: localeMode,
      hostStatusLabel: host == null
          ? null
          : hostAuthConnectionLabel(effectiveState, L10n.of(context)),
      onManageHost: host == null
          ? () => context.go('/hosts')
          : () => context.push(
              Uri(pathSegments: <String>['hosts', 'detail', host.hostId])
                  .toString(),
            ),
      onOpenPermissionRules: () {
        unawaited(
          showPermissionOverviewSheet(
            context,
            systemRole: summary?.systemRole ?? session?.systemRole,
          ),
        );
      },
      onLocaleModeChanged: (modeName) {
        final mode = switch (modeName) {
          'zh' => AppLocaleMode.zh,
          'en' => AppLocaleMode.en,
          _ => AppLocaleMode.system,
        };
        unawaited(ref.read(appLocaleModeProvider.notifier).setMode(mode));
      },
      connectionSnapshot: rawSnapshot,
      onThemeModeChanged: (mode) {
        unawaited(ref.read(themeModeProvider.notifier).setMode(mode));
      },
      onRefreshProbes: () async {
        await ref.read(hostsNotifierProvider.notifier).refreshAll();
      },
      onOpenConnectionDiagnostics: hostId == null
          ? null
          : () {
              final capturedEffectiveState = effectiveState;
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => Consumer(
                    builder: (ctx, r, _) {
                      final s = r.watch(hostAuthSummaryProvider(hostId)).value;
                      final hostRt = r.watch(
                        hostsNotifierProvider.select(
                          (st) => st.runtimeFor(hostId),
                        ),
                      );
                      var state = capturedEffectiveState;
                      if (s != null) {
                        state = s.connectionState;
                      } else if (hostRt.online == true) {
                        state = rawSnapshot.authRequired
                            ? HostAuthConnectionState.connectedUnauthenticated
                            : HostAuthConnectionState.connectedAuthenticated;
                      } else if (hostRt.online == false) {
                        state = HostAuthConnectionState.disconnected;
                      }
                      final label = hostAuthConnectionLabel(
                        state,
                        L10n.of(ctx),
                      );
                      final needsLogin =
                          state ==
                          HostAuthConnectionState.connectedUnauthenticated;
                      final snap = buildSnapshotFor(state, hostRt);
                      Future<void> reconnect() async {
                        final rtNow = services.runtimeManager.runtimeFor(
                          hostId,
                        );
                        rtNow?.socket?.reconnectNow();
                        await r
                            .read(hostsNotifierProvider.notifier)
                            .probeHost(hostId);
                        r.invalidate(hostAuthSummaryProvider(hostId));
                      }

                      Future<void> refreshProbes() async {
                        await r
                            .read(hostsNotifierProvider.notifier)
                            .probeHost(hostId);
                        r.invalidate(hostAuthSummaryProvider(hostId));
                        try {
                          await r.read(hostAuthSummaryProvider(hostId).future);
                        } catch (_) {}
                      }

                      return ConnectionDiagnosticsPage(
                        initialSnapshot: snap,
                        statusLabelOverride: label,
                        needsLoginOverride: needsLogin,
                        hostUrl: baseUrl.isNotEmpty ? baseUrl : null,
                        onReconnectNow: () {
                          unawaited(reconnect());
                        },
                        onRefreshProbes: refreshProbes,
                        onRefreshSnapshot: () async {
                          await r
                              .read(hostsNotifierProvider.notifier)
                              .probeHost(hostId);
                          r.invalidate(hostAuthSummaryProvider(hostId));
                          final latestRt = r
                              .read(hostsNotifierProvider)
                              .runtimeFor(hostId);
                          final latestSummary = r
                              .read(hostAuthSummaryProvider(hostId))
                              .value;
                          final nextState =
                              latestSummary?.connectionState ??
                              ((latestRt.online == true)
                                  ? (needsLogin
                                        ? HostAuthConnectionState
                                              .connectedUnauthenticated
                                        : HostAuthConnectionState
                                              .connectedAuthenticated)
                                  : HostAuthConnectionState.disconnected);
                          return buildSnapshotFor(nextState, latestRt);
                        },
                        onReAuth: () {
                          context.push(
                            Uri(
                              path: '/login',
                              queryParameters: <String, String>{
                                'hostId': hostId,
                                if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
                              },
                            ).toString(),
                          );
                        },
                      );
                    },
                  ),
                ),
              );
            },
      onOpenCacheStorage: () => context.push('/settings/cache'),
      onOpenGatewayAdmin: host == null || host.mode == HostMode.direct
          ? null
          : () => context.push('/settings/admin'),
    );
  }
}

class _InlineNotificationBell extends StatelessWidget {
  const _InlineNotificationBell({
    required this.unreadCount,
    required this.onPressed,
  });

  final int unreadCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final icon = Icon(
      Icons.notifications_none_rounded,
      size: 24,
      color: tokens.textPrimary,
    );
    return Tooltip(
      message: L10n.of(context).navNotifications,
      child: IconButton(
        key: const ValueKey('shell-notifications-fab'),
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: unreadCount > 0
            ? Badge.count(
                count: unreadCount,
                maxCount: 99,
                backgroundColor: tokens.brand,
                textColor: Colors.white,
                child: icon,
              )
            : icon,
      ),
    );
  }
}
