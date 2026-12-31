import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/session_acl/ui/permission_overview_card.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/features/update/application/app_update_controller.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar.dart';
import 'package:m3_floating_toolbar/m3_floating_toolbar_action.dart';
import 'package:material_ui/material_ui.dart';

import 'session_navigation.dart';

export 'session_navigation.dart';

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
      final updateController = ref.read(appUpdateControllerProvider);
      if (updateController.supportsAutoCheck) {
        unawaited(updateController.check(manual: false));
      }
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
    return ShellOuterRouteScope(
      isCurrent: ModalRoute.of(context)?.isCurrent ?? true,
      child: _buildShellContent(context),
    );
  }

  Widget _buildShellContent(BuildContext context) {
    // 图片预览路由在 ShellRoute 内层 Navigator 内与会话页共享 Navigator 以支持 Hero，
    // 但展示时全屏直通，不渲染底部 Tab 栏或平板左侧栏。
    if (widget.location == kChatImagePreviewRoutePath) {
      return widget.child;
    }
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
      return _wrapMainTabBackScope(
        context,
        mainTab: mainTab,
        child: Scaffold(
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
        ),
      );
    }

    final leftContent = isDetail
        ? KeyedSubtree(
            key: ValueKey('shell-left-${activeTab.name}'),
            child: _buildTabContent(activeTab),
          )
        : widget.child;
    return _wrapMainTabBackScope(
      context,
      mainTab: mainTab,
      child: Scaffold(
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
            Expanded(
              child: isDetail ? widget.child : const _DetailEmptyState(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wrapMainTabBackScope(
    BuildContext context, {
    required ShellTab? mainTab,
    required Widget child,
  }) {
    final isNonHomeMainTab =
        mainTab == ShellTab.hosts || mainTab == ShellTab.settings;
    return PopScope(
      canPop: !isNonHomeMainTab,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
        context.go(ShellTab.projects.location);
      },
      child: child,
    );
  }
}

/// 外层 ShellRoute 是否仍处于根导航栈当前路由（用于阻断内层页面抢占预测返回手势）。
class ShellOuterRouteScope extends InheritedWidget {
  const ShellOuterRouteScope({
    super.key,
    required this.isCurrent,
    required super.child,
  });

  final bool isCurrent;

  static bool of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ShellOuterRouteScope>();
    return scope?.isCurrent ?? true;
  }

  @override
  bool updateShouldNotify(ShellOuterRouteScope oldWidget) =>
      isCurrent != oldWidget.isCurrent;
}

/// 包在 ShellRoute 每个子路由页面内部：外层 ShellRoute 被其他顶层路由（如图片
/// 预览）覆盖时 canPop=false，使内层 ModalRoute 的 popGestureEnabled=false，
/// 避免一次全面屏边缘预测返回同时 pop 掉预览页和内层会话页。
class ShellInnerPopGuard extends StatelessWidget {
  const ShellInnerPopGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: ShellOuterRouteScope.of(context), child: child);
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

/// 第 1 Tab「项目」：多台电脑（Gateway）项目聚合列表。
class ProjectsTabPage extends ConsumerWidget {
  const ProjectsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(
      hostsNotifierProvider.select((state) => state.hosts),
    );
    final services = ref.watch(appServicesProvider);
    if (hosts.isEmpty) {
      final l10n = L10n.of(context);
      return _SimpleHintScaffold(
        title: l10n.navProjects,
        icon: Icons.folder_outlined,
        message: l10n.shellProjectsNoHost,
        actionLabel: l10n.shellProjectsAddHost,
        onAction: () => context.go('/hosts'),
      );
    }
    AppHostProfile? profileFor(String hostId) {
      for (final host in hosts) {
        if (host.hostId == hostId) return host;
      }
      return null;
    }

    Future<void> openProjectEditor(
      ProjectItem? project, {
      String? hostId,
    }) async {
      final effectiveHostId = (hostId ?? project?.hostId ?? '').trim();
      final uri = Uri(
        path: project == null ? '/projects/new' : '/projects/edit',
        queryParameters: <String, String>{
          if (project != null && project.workspaceId.trim().isNotEmpty)
            'workspaceId': project.workspaceId,
          if (effectiveHostId.isNotEmpty) 'hostId': effectiveHostId,
        },
      );
      final result = await context.push<ProjectItem>(
        uri.toString(),
        extra: project,
      );
      if (!context.mounted || result == null) return;
      ref.read(projectsListProvider.notifier).upsertProject(result);
    }

    Future<void> openMembers(ProjectItem project, ProjectMembersTab tab) async {
      final hostId = project.hostId.trim();
      final uri = Uri(
        path: '/projects/members',
        queryParameters: <String, String>{
          'tab': tab.name,
          if (hostId.isNotEmpty) 'hostId': hostId,
        },
      );
      await context.push<void>(uri.toString(), extra: project);
      if (!context.mounted) return;
      await ref.read(projectsListProvider.notifier).refresh();
    }

    return ProjectsListPage(
      onOpenProjectEditor: (project) {
        unawaited(openProjectEditor(project, hostId: project?.hostId));
      },
      onCreateProjectForHost: (hostId) {
        unawaited(openProjectEditor(null, hostId: hostId));
      },
      onOpenMembers: openMembers,
      onOpenProject: (project) {
        final hostId = project.hostId.trim();
        final uri = Uri(
          pathSegments: <String>['projects', project.workspaceId, 'sessions'],
          queryParameters: <String, String>{
            if (project.displayName.trim().isNotEmpty)
              'name': project.displayName.trim(),
            if (project.root.trim().isNotEmpty) 'root': project.root.trim(),
            if (hostId.isNotEmpty) 'hostId': hostId,
          },
        );
        context.push(uri.toString());
      },
      onOpenSession: (sessionId, project, title) {
        final hostId = project.hostId.trim();
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: sessionId,
            hostId: hostId.isEmpty ? null : hostId,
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
      onCreateDraftSessionForHost: (draftUlid, workspaceId, hostId) {
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
        context.push(
          Uri(
            path: '/session/new',
            queryParameters: <String, String>{
              'workspaceId': workspaceId,
              'draftUlid': draftUlid,
              'hostId': hostId,
            },
          ).toString(),
        );
      },
      onGoLogin: () {
        context.push(
          Uri(
            path: '/login',
            queryParameters: const <String, String>{'returnTo': '/projects'},
          ).toString(),
        );
      },
      onGoLoginForHost: (hostId, baseUrl) {
        final resolvedBase = baseUrl.trim().isNotEmpty
            ? baseUrl.trim()
            : (profileFor(hostId)?.preferredBaseUrl ?? '');
        context.push(
          Uri(
            path: '/login',
            queryParameters: <String, String>{
              'hostId': hostId,
              if (resolvedBase.isNotEmpty) 'baseUrl': resolvedBase,
              'returnTo': '/projects',
            },
          ).toString(),
        );
      },
      onReconnectRequested: () async {
        for (final host in hosts) {
          if (host.mode != HostMode.gateway) continue;
          await _reconnectHost(ref, services, host, hostId: host.hostId);
        }
      },
      onReconnectHostRequested: (hostId) async {
        final profile = profileFor(hostId);
        await _reconnectHost(
          ref,
          services,
          profile,
          hostId: profile?.hostId ?? hostId,
        );
      },
      onOpenProjectPermissionRules: (project) {
        final hostId = project.hostId.trim();
        String? systemRole;
        if (hostId.isNotEmpty) {
          try {
            systemRole = ref
                .read(hostAuthSummaryProvider(hostId))
                .value
                ?.systemRole;
          } catch (_) {
            systemRole = null;
          }
        }
        unawaited(
          showPermissionOverviewSheet(
            context,
            systemRole: systemRole,
            projectRole: project.myRole,
            projectName: project.displayName,
          ),
        );
      },
    );
  }
}

Future<void> _reconnectHost(
  WidgetRef ref,
  AppServices services,
  AppHostProfile? host, {
  required String hostId,
}) async {
  try {
    await services.reconnectHostNow(hostId, host: host);
  } catch (_) {
    // 重连失败由列表刷新与会话错误态给出反馈。
  }
  try {
    await ref.read(hostsNotifierProvider.notifier).probeHost(hostId);
  } catch (_) {}
  ref.invalidate(hostAuthSummaryProvider(hostId));
}

/// 第 2 Tab「电脑」：电脑管理页。
class HostsTabPage extends ConsumerWidget {
  const HostsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HostsPage(
      onAddHost: () => context.push('/hosts/add'),
      onEditHost: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'edit', host.hostId]).toString(),
      ),
      onHostSelected: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'detail', host.hostId]).toString(),
      ),
      onOpenHostDetail: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'detail', host.hostId]).toString(),
      ),
    );
  }
}

/// 第 3 Tab「设置」：仅传全局设置参数，实例相关展示交由各自电脑页面。
class SettingsTabPage extends ConsumerWidget {
  const SettingsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final localeMode = ref.watch(appLocaleModeProvider).name;
    final appVersion = ref.watch(appVersionProvider).value ?? '';
    return SettingsPage(
      appVersion: appVersion.isEmpty ? null : appVersion,
      appUpdateController: ref.watch(appUpdateControllerProvider),
      themeMode: themeMode,
      localeMode: localeMode,
      onThemeModeChanged: (mode) {
        unawaited(ref.read(themeModeProvider.notifier).setMode(mode));
      },
      onLocaleModeChanged: (modeName) {
        final mode = switch (modeName) {
          'zh' => AppLocaleMode.zh,
          'en' => AppLocaleMode.en,
          _ => AppLocaleMode.system,
        };
        unawaited(ref.read(appLocaleModeProvider.notifier).setMode(mode));
      },
      onOpenArchived: () => context.push('/projects/archived'),
      onOpenCacheStorage: () => context.push('/settings/cache'),
      onRefreshProbes: () async {
        await ref.read(hostsNotifierProvider.notifier).refreshAll();
      },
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
