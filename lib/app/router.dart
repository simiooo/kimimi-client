import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/route_observers.dart';
import 'package:kimi_client/app/pages/route_pages.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/instance_admin/ui/kimi_account_page.dart';
import 'package:kimi_client/features/instance_admin/ui/provider_form_page.dart';
import 'package:kimi_client/features/instance_admin/ui/providers_overview_page.dart';
import 'package:kimi_client/features/permission_admin/ui/permission_management_page.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/core/deep_link/session_deep_link.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

GoRoute _shellChildRoute({
  required String path,
  required Widget Function(BuildContext, GoRouterState) builder,
}) {
  return GoRoute(
    path: path,
    builder: (context, state) =>
        ShellInnerPopGuard(child: builder(context, state)),
  );
}

/// 应用路由总表、首启重定向与深链接入。
class AppRouter {
  AppRouter({
    required this.services,
    required this.onboardingCompleted,
    required this.messengerKey,
    required this.onBeforeOpenSession,
  }) {
    router = GoRouter(
      initialLocation: onboardingCompleted.value ? '/projects' : '/onboarding',
      refreshListenable: onboardingCompleted,
      observers: <NavigatorObserver>[appRouteObserver],
      redirect: (context, state) {
        final location = state.uri.path;
        final completed = onboardingCompleted.value;
        if (location == '/bootstrap' || location == '/invite') {
          final params = <String, String>{
            ...state.uri.queryParameters,
            'tab': location == '/bootstrap' ? 'bootstrap' : 'invite',
          };
          return Uri(path: '/login', queryParameters: params).toString();
        }
        if (location == '/inbox') {
          return completed ? '/projects' : '/onboarding';
        }
        if (location == '/') {
          return completed ? '/projects' : '/onboarding';
        }
        if (!completed) {
          const allowed = <String>{'/onboarding', '/login'};
          if (allowed.contains(location)) return null;
          return '/onboarding';
        }
        if (location == '/onboarding') return '/projects';
        return null;
      },
      routes: <RouteBase>[
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingRoutePage(),
        ),
        GoRoute(
          path: '/projects/archived',
          builder: (context, state) => ArchivedProjectsRoutePage(
            hostId: state.uri.queryParameters['hostId'],
          ),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsRoutePage(),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId',
          builder: (context, state) =>
              HostDetailRoutePage(hostId: state.pathParameters['hostId'] ?? ''),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/kimi-account',
          builder: (context, state) => KimiOfficialAccountPage(
            hostId: state.pathParameters['hostId'] ?? '',
          ),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/providers',
          builder: (context, state) => ProvidersOverviewPage(
            hostId: state.pathParameters['hostId'] ?? '',
          ),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/providers/new',
          builder: (context, state) => ProviderFormPage(
            hostId: state.pathParameters['hostId'] ?? '',
            initialPresetKey:
                state.uri.queryParameters['preset'] ?? 'kimi-for-coding',
          ),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/providers/edit',
          builder: (context, state) => ProviderFormPage(
            hostId: state.pathParameters['hostId'] ?? '',
            providerId: state.uri.queryParameters['providerId'],
          ),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/permissions',
          builder: (context, state) => PermissionManagementPage(
            hostId: state.pathParameters['hostId'] ?? '',
          ),
        ),
        GoRoute(
          path: '/hosts/detail/:hostId/gateway-members',
          builder: (context, state) => AccountManagementRoutePage(
            hostId: state.pathParameters['hostId'],
            headerTitle: L10n.of(context).gatewayMembersRowTitle,
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginRoutePage(
            hostId: state.uri.queryParameters['hostId'],
            baseUrl: state.uri.queryParameters['baseUrl'] ?? '',
            tab: state.uri.queryParameters['tab'],
            code: state.uri.queryParameters['code'] ?? '',
            raw: state.uri.queryParameters['raw'] ?? '',
            token: state.uri.queryParameters['token'] ?? '',
            returnTo: state.uri.queryParameters['returnTo'],
          ),
        ),
        GoRoute(
          path: '/projects/new',
          builder: (context, state) {
            final hostId = state.uri.queryParameters['hostId']?.trim() ?? '';
            return ProjectEditorPage(
              project: null,
              hostId: hostId.isEmpty ? null : hostId,
            );
          },
        ),
        GoRoute(
          path: '/projects/edit',
          builder: (context, state) {
            final query = state.uri.queryParameters;
            final hostId = query['hostId']?.trim() ?? '';
            final project = state.extra is ProjectItem
                ? state.extra as ProjectItem
                : ProjectItem(
                    workspaceId: query['workspaceId'] ?? '',
                    hostId: hostId,
                    name: query['name'] ?? '',
                    root: query['root'] ?? '',
                  );
            return ProjectEditorPage(
              project: project,
              hostId: hostId.isEmpty
                  ? (project.hostId.isEmpty ? null : project.hostId)
                  : hostId,
            );
          },
        ),
        GoRoute(
          path: '/projects/members',
          builder: (context, state) {
            final query = state.uri.queryParameters;
            final hostId = query['hostId']?.trim() ?? '';
            final project = state.extra is ProjectItem
                ? state.extra as ProjectItem
                : ProjectItem(
                    workspaceId: query['workspaceId'] ?? '',
                    hostId: hostId,
                    name: query['name'] ?? '',
                  );
            final tabParam = query['tab'] ?? '';
            final tab = ProjectMembersTab.values.firstWhere(
              (value) => value.name == tabParam,
              orElse: () => ProjectMembersTab.members,
            );
            return ProjectMembersPage(
              project: project,
              initialTab: tab,
              hostId: hostId.isEmpty
                  ? (project.hostId.isEmpty ? null : project.hostId)
                  : hostId,
            );
          },
        ),
        ShellRoute(
          builder: (context, state, child) =>
              AppShell(location: state.uri.path, child: child),
          routes: <RouteBase>[
            GoRoute(
              path: kChatImagePreviewRoutePath,
              pageBuilder: (context, state) => CustomTransitionPage<void>(
                key: state.pageKey,
                opaque: false,
                transitionDuration: const Duration(milliseconds: 320),
                reverseTransitionDuration: const Duration(milliseconds: 280),
                transitionsBuilder: (context, animation, secondary, child) =>
                    child,
                child: buildChatImagePreviewRoutePage(state),
              ),
            ),
            _shellChildRoute(
              path: '/projects',
              builder: (context, state) => const ProjectsTabPage(),
            ),
            _shellChildRoute(
              path: '/projects/:workspaceId/sessions',
              builder: (context, state) => ProjectSessionsRoutePage(
                workspaceId: state.pathParameters['workspaceId'] ?? '',
                projectName: state.uri.queryParameters['name'],
                projectRoot: state.uri.queryParameters['root'],
                hostId: state.uri.queryParameters['hostId'],
              ),
            ),
            _shellChildRoute(
              path: '/hosts',
              builder: (context, state) => const HostsTabPage(),
            ),
            _shellChildRoute(
              path: '/hosts/add',
              builder: (context, state) => const HostEditorRoutePage(),
            ),
            _shellChildRoute(
              path: '/hosts/edit/:hostId',
              builder: (context, state) =>
                  HostEditorRoutePage(hostId: state.pathParameters['hostId']),
            ),
            _shellChildRoute(
              path: '/settings',
              builder: (context, state) => const SettingsTabPage(),
            ),
            _shellChildRoute(
              path: '/settings/cache',
              builder: (context, state) => const CacheStorageRoutePage(),
            ),
            _shellChildRoute(
              path: '/settings/admin',
              builder: (context, state) => GatewayAdminRoutePage(
                hostId: state.uri.queryParameters['hostId'],
              ),
            ),
            _shellChildRoute(
              path: '/settings/accounts',
              builder: (context, state) => AccountManagementRoutePage(
                hostId: state.uri.queryParameters['hostId'],
              ),
            ),
            _shellChildRoute(
              path: '/session/new',
              builder: (context, state) => NewSessionRoutePage(
                workspaceId: state.uri.queryParameters['workspaceId'] ?? '',
                draftUlid: state.uri.queryParameters['draftUlid'] ?? '',
                agentId: state.uri.queryParameters['agentId'] ?? 'main',
                projectName: state.uri.queryParameters['projectName'],
                hostId: state.uri.queryParameters['hostId'],
              ),
            ),
            _shellChildRoute(
              path: '/session/:sessionId',
              builder: (context, state) => SessionRoutePage(
                sessionId: state.pathParameters['sessionId'] ?? '',
                workspaceId: state.uri.queryParameters['workspaceId'] ?? '',
                agentId: state.uri.queryParameters['agentId'] ?? 'main',
                initialTitle: state.uri.queryParameters['title'] ?? '',
                projectName: state.uri.queryParameters['projectName'],
                hostId: state.uri.queryParameters['hostId'],
              ),
            ),
          ],
        ),
      ],
    );
  }

  final AppServices services;
  final ValueNotifier<bool> onboardingCompleted;
  final GlobalKey<ScaffoldMessengerState> messengerKey;

  /// 打开会话前的导航状态钩子（切回项目 Tab）。
  final VoidCallback onBeforeOpenSession;

  late final GoRouter router;

  void _showMessage(String message) {
    final messenger = messengerKey.currentState;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isInviteLink(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'kimiapp' && scheme != 'kimi-gateway') return false;
    return uri.host == 'invite' || uri.path.startsWith('/invite');
  }

  /// 公开深链入口：邀请链接 → 邀请注册页；会话链接 → 白名单校验后打开会话。
  Future<void> handleDeepLink(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _showMessage(L10n.current.routeInvalidLink);
      return;
    }
    if (_isInviteLink(trimmed)) {
      try {
        final invite = parseInviteLink(trimmed);
        final uri = Uri(
          path: '/login',
          queryParameters: <String, String>{
            'tab': 'invite',
            if (invite.baseUrl != null && invite.baseUrl!.isNotEmpty)
              'baseUrl': invite.baseUrl!,
            'code': invite.code,
            'raw': trimmed,
          },
        );
        router.push(uri.toString());
      } on FormatException {
        _showMessage(L10n.current.routeInvalidLink);
      }
      return;
    }
    if (isBootstrapLink(trimmed)) {
      try {
        final bootstrap = parseBootstrapLink(trimmed);
        final uri = Uri(
          path: '/login',
          queryParameters: <String, String>{
            'tab': 'bootstrap',
            if (bootstrap.hasBaseUrl) 'baseUrl': bootstrap.baseUrl!,
            'token': bootstrap.token,
          },
        );
        router.push(uri.toString());
      } on FormatException {
        _showMessage(L10n.current.routeInvalidLink);
      }
      return;
    }
    final qrPayload = parseConnectionQrPayload(trimmed);
    if (qrPayload != null && qrPayload.isBootstrap) {
      final uri = Uri(
        path: '/login',
        queryParameters: <String, String>{
          'tab': 'bootstrap',
          if (qrPayload.baseUrl.isNotEmpty) 'baseUrl': qrPayload.baseUrl,
          'token': qrPayload.token ?? '',
        },
      );
      router.push(uri.toString());
      return;
    }
    if (qrPayload != null && qrPayload.isInvite) {
      final uri = Uri(
        path: '/login',
        queryParameters: <String, String>{
          'tab': 'invite',
          if (qrPayload.baseUrl.isNotEmpty) 'baseUrl': qrPayload.baseUrl,
          'code': qrPayload.inviteCode ?? '',
        },
      );
      router.push(uri.toString());
      return;
    }

    final rows = await HostProfileRepository(services.db).listHosts();
    final knownHostIds = rows.map((row) => row.hostId).toList(growable: false);
    final result = parseSessionDeepLinkDetailed(
      trimmed,
      knownHostIds: knownHostIds,
    );
    if (result.isOk && result.deepLink != null) {
      final link = result.deepLink!;
      onBeforeOpenSession();
      final uri = sessionUri(
        sessionId: link.sessionId,
        hostId: link.hostId,
        workspaceId: link.workspaceId,
        interactionId: link.interactionId,
      );
      router.push(uri.toString());
      return;
    }
    if (result.isUnknownHost) {
      _showMessage(L10n.current.routeUnknownHostLink);
      return;
    }
    _showMessage(L10n.current.routeInvalidLink);
  }

  void dispose() {
    router.dispose();
  }
}
