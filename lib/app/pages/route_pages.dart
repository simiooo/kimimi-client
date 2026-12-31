import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/app/pages/session_workspace_page.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/muse_ui.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/session_acl/ui/permission_overview_card.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ulid/ulid.dart';

/// 首启引导路由页。
class OnboardingRoutePage extends ConsumerStatefulWidget {
  const OnboardingRoutePage({super.key});

  @override
  ConsumerState<OnboardingRoutePage> createState() =>
      _OnboardingRoutePageState();
}

class _OnboardingRoutePageState extends ConsumerState<OnboardingRoutePage> {
  String? _savedHostId;

  Future<void> _markCompleted(
    SettingsOnboardingPrefsStore prefsStore,
    ValueNotifier<bool> completedNotifier,
  ) async {
    try {
      await prefsStore.setCompleted();
    } catch (_) {}
    completedNotifier.value = true;
  }

  String _resolveHostIdForBaseUrl(String baseUrl) {
    final normalized =
        tryNormalizeGatewayAddressInput(baseUrl) ?? baseUrl.trim();
    final hosts = ref.read(hostsNotifierProvider).hosts;
    if (normalized.isNotEmpty) {
      for (final host in hosts) {
        final url =
            tryNormalizeGatewayAddressInput(host.preferredBaseUrl ?? '') ??
            (host.preferredBaseUrl ?? '').trim();
        if (url == normalized) return host.hostId;
      }
      return Ulid().toString();
    }
    return 'default';
  }

  Future<bool> _addressProbe(String normalizedBaseUrl) async {
    final services = ref.read(appServicesProvider);
    if (services.enableNetworkIO) {
      return probeGatewayAddressReachable(normalizedBaseUrl);
    }
    try {
      final result = await services.hostProbeClient.probe(
        normalizedBaseUrl,
        timeout: const Duration(seconds: 4),
      );
      return result.reachable;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _probeConnection(OnboardingConnectDraft draft) async {
    try {
      final services = ref.read(appServicesProvider);
      final result = await services.hostProbeClient.probe(
        draft.baseUrl,
        bearerToken: draft.mode == 'direct' ? draft.accessKey : null,
        timeout: const Duration(seconds: 4),
      );
      return result.reachable;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _scanQr(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const HostQrScannerPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(appServicesProvider);
    final prefsStore = SettingsOnboardingPrefsStore(
      SettingsRepository(services.db),
    );
    final completedNotifier = ref.read(onboardingCompletedNotifierProvider);

    Future<void> finish() async {
      await _markCompleted(prefsStore, completedNotifier);
      if (context.mounted) context.go('/projects');
    }

    Future<void> handleConnectFinished(OnboardingConnectDraft draft) async {
      final savedHostId = _savedHostId;
      await _markCompleted(prefsStore, completedNotifier);
      if (!mounted || !context.mounted) return;
      String? token;
      if (savedHostId != null) {
        try {
          token = await services.readAccessToken(savedHostId);
        } catch (_) {
          token = null;
        }
      }
      if (!mounted || !context.mounted) return;
      if (savedHostId != null && token != null && token.isNotEmpty) {
        context.go('/projects');
        return;
      }
      final params = <String, String>{
        'hostId': ?savedHostId,
        if (draft.baseUrl.trim().isNotEmpty) 'baseUrl': draft.baseUrl.trim(),
      };
      final bootstrapToken = draft.bootstrapToken?.trim() ?? '';
      final inviteCode = draft.inviteCode?.trim() ?? '';
      if (bootstrapToken.isNotEmpty) {
        params['tab'] = 'bootstrap';
        params['token'] = bootstrapToken;
      } else if (draft.isInvite && inviteCode.isNotEmpty) {
        params['tab'] = 'invite';
        params['code'] = inviteCode;
      }
      final uri = Uri(path: '/login', queryParameters: params);
      context.go(uri.toString());
    }

    Future<void> handleBootstrapLink(
      String baseUrl,
      String bootstrapToken,
    ) async {
      await _markCompleted(prefsStore, completedNotifier);
      if (!mounted || !context.mounted) return;
      final hostId = _resolveHostIdForBaseUrl(baseUrl);
      final uri = Uri(
        path: '/login',
        queryParameters: <String, String>{
          'tab': 'bootstrap',
          'hostId': hostId,
          if (baseUrl.trim().isNotEmpty) 'baseUrl': baseUrl.trim(),
          'token': bootstrapToken,
        },
      );
      context.go(uri.toString());
    }

    Future<void> handleInviteLink(String baseUrl, String code) async {
      await _markCompleted(prefsStore, completedNotifier);
      if (!mounted || !context.mounted) return;
      final hostId = _resolveHostIdForBaseUrl(baseUrl);
      final uri = Uri(
        path: '/login',
        queryParameters: <String, String>{
          'tab': 'invite',
          'hostId': hostId,
          if (baseUrl.trim().isNotEmpty) 'baseUrl': baseUrl.trim(),
          'code': code,
        },
      );
      context.go(uri.toString());
    }

    return OnboardingFlowPage(
      prefsStore: prefsStore,
      addressProbe: _addressProbe,
      probeConnection: _probeConnection,
      onScanQr: _scanQr,
      onBootstrapLink: handleBootstrapLink,
      onConnect: (draft) async {
        try {
          final hostService = ref.read(hostServiceProvider);
          final nickname = draft.nickname?.trim() ?? '';
          final normalizedUrl =
              tryNormalizeGatewayAddressInput(draft.baseUrl) ?? draft.baseUrl;
          final resolvedName = await _resolveDefaultHostName(
            ref,
            baseUrl: normalizedUrl,
            currentName: nickname.isEmpty
                ? L10n.current.routeDefaultHostName
                : nickname,
          );
          if (!context.mounted) return false;
          final saved = await hostService.saveHost(
            name: resolvedName,
            mode: draft.mode == 'direct' ? HostMode.direct : HostMode.gateway,
            lanBaseUrl: normalizedUrl,
            bearerToken: draft.mode == 'direct' ? draft.accessKey : null,
            validateAddresses: false,
          );
          _savedHostId = saved.hostId;
          await services.readAccessToken(saved.hostId);
          services.configureHost(saved);
          await ref.read(hostsNotifierProvider.notifier).load();
          ref.invalidate(hostAuthSummaryProvider(saved.hostId));
          return true;
        } catch (_) {
          return false;
        }
      },
      onConnectFinished: (draft) => unawaited(handleConnectFinished(draft)),
      onSkip: () => unawaited(finish()),
      onDone: () => unawaited(finish()),
      onInviteLink: (baseUrl, code) =>
          unawaited(handleInviteLink(baseUrl, code)),
      onLogin: (draft, username, password) async {
        try {
          final baseUrl =
              (tryNormalizeGatewayAddressInput(draft.baseUrl) ?? draft.baseUrl)
                  .trim();
          if (baseUrl.isEmpty) return L10n.current.onbConnectFailed;
          final hostService = ref.read(hostServiceProvider);
          if (draft.mode == 'direct') {
            final nickname = draft.nickname?.trim() ?? '';
            final resolvedName = await _resolveDefaultHostName(
              ref,
              baseUrl: baseUrl,
              currentName: nickname.isEmpty
                  ? L10n.current.routeDefaultHostName
                  : nickname,
            );
            final saved = await hostService.saveHost(
              name: resolvedName,
              mode: HostMode.direct,
              lanBaseUrl: baseUrl,
              bearerToken: draft.accessKey ?? password,
              validateAddresses: false,
            );
            await services.readAccessToken(saved.hostId);
            services.configureHost(saved);
            await ref.read(hostsNotifierProvider.notifier).load();
            ref.invalidate(hostAuthSummaryProvider(saved.hostId));
            await _markCompleted(prefsStore, completedNotifier);
            if (!context.mounted) return null;
            context.go('/projects');
            return null;
          }
          final hostId = _resolveHostIdForBaseUrl(baseUrl);
          final manager = services.authManagerFor(
            hostId: hostId,
            baseUrl: baseUrl,
          );
          final u = (username ?? '').trim();
          final p = password ?? '';
          final boot = draft.bootstrapToken?.trim() ?? '';
          final code = draft.inviteCode?.trim() ?? '';
          final session = boot.isNotEmpty
              ? await manager.bootstrap(
                  hostId: hostId,
                  baseUrl: baseUrl,
                  token: boot,
                  username: u,
                  password: p,
                )
              : (draft.isInvite && code.isNotEmpty)
              ? await manager.registerWithInvite(
                  hostId: hostId,
                  baseUrl: baseUrl,
                  inviteCode: code,
                  username: u,
                  password: p,
                )
              : await manager.login(
                  hostId: hostId,
                  baseUrl: baseUrl,
                  username: u,
                  password: p,
                );
          if (!context.mounted) return null;
          await _completeAuthAndEnterProjects(
            context,
            ref,
            services,
            hostId: hostId,
            baseUrl: baseUrl,
            session: session,
            markOnboarding: true,
          );
          return null;
        } catch (error) {
          return friendlyAuthError(
            error,
            fallbackMessage: L10n.current.onbConnectFailed,
          );
        }
      },
    );
  }
}

/// 草稿箱路由页（独立全屏路由）。
class DraftsRoutePage extends ConsumerWidget {
  const DraftsRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final host = hosts.isEmpty ? null : hosts.first;
    final hostId = host?.hostId ?? 'global';
    final owner = services.ownerUserKeyFor(hostId);
    DraftCloudLoader? cloudLoader;
    if (host != null &&
        host.mode == HostMode.gateway &&
        services.enableNetworkIO) {
      cloudLoader = () async {
        try {
          services.configureHost(host);
          final client = services.hostHub.apiClientFor(host.hostId);
          return await HttpDraftCloudLoader(client).load();
        } catch (_) {
          return const <Map<String, dynamic>>[];
        }
      };
    }
    return DraftBoxPage.fromDependencies(
      database: services.db,
      hostId: hostId,
      ownerUserKey: owner,
      cloudDraftsLoader: cloudLoader,
      onOpenDraft: (item, scope) {
        final parts = item.parts;
        final itemHostId = item.hostId.trim();
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
        if (parts.kind == DraftScopeKind.newSession) {
          final draftUlid = scope.draftUlid ?? parts.draftUlid ?? '';
          final uri = Uri(
            path: '/session/new',
            queryParameters: <String, String>{
              'workspaceId': scope.workspaceId,
              'draftUlid': draftUlid,
              if (itemHostId.isNotEmpty) 'hostId': itemHostId,
              if (scope.agentId != 'main') 'agentId': scope.agentId,
            },
          );
          context.pushReplacement(uri.toString());
          return;
        }
        if (parts.kind == DraftScopeKind.session && scope.sessionId != null) {
          final uri = sessionUri(
            sessionId: scope.sessionId!,
            hostId: itemHostId.isEmpty ? null : itemHostId,
            workspaceId: scope.workspaceId,
            agentId: scope.agentId,
          );
          context.pushReplacement(uri.toString());
        }
      },
    );
  }
}

String? _sanitizeReturnTo(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  if (!trimmed.startsWith('/') || trimmed.startsWith('//')) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return trimmed;
}

Future<void> _completeAuthAndEnterProjects(
  BuildContext context,
  WidgetRef ref,
  AppServices services, {
  required String hostId,
  required String baseUrl,
  required AuthSessionData session,
  String? returnTo,
  bool markOnboarding = false,
}) async {
  services.rememberSession(hostId: hostId, baseUrl: baseUrl, session: session);
  var effectiveBase = baseUrl.trim();
  if (effectiveBase.isEmpty) {
    effectiveBase =
        await services.authCredentialStore.read(
          AuthCredentialKeys.gatewayBaseUrl(hostId),
        ) ??
        '';
  }
  final hostService = ref.read(hostServiceProvider);
  var saved = await hostService.getHost(hostId);
  if (saved == null && effectiveBase.isNotEmpty) {
    final defaultName = await _resolveDefaultHostName(
      ref,
      baseUrl: effectiveBase,
      currentName: L10n.current.routeDefaultHostName,
    );
    if (!context.mounted) return;
    saved = await hostService.saveHost(
      hostId: hostId == 'default' ? null : hostId,
      name: defaultName,
      mode: HostMode.gateway,
      lanBaseUrl: effectiveBase,
      validateAddresses: false,
    );
  }
  await services.readAccessToken(hostId);
  final resolvedHostId = saved?.hostId ?? hostId;
  if (saved != null && saved.hostId != hostId) {
    services.rememberSession(
      hostId: saved.hostId,
      baseUrl: effectiveBase,
      session: session,
    );
    await services.readAccessToken(saved.hostId);
  }
  if (saved != null && (saved.preferredBaseUrl ?? '').isNotEmpty) {
    services.configureHost(saved);
    try {
      await services.reconnectHostNow(saved.hostId, host: saved);
    } catch (_) {}
  }
  await ref.read(hostsNotifierProvider.notifier).load();
  ref.invalidate(hostAuthSummaryProvider(resolvedHostId));
  if (resolvedHostId != hostId) {
    ref.invalidate(hostAuthSummaryProvider(hostId));
  }
  try {
    await ref.read(hostAuthSummaryProvider(resolvedHostId).future);
  } catch (_) {}
  try {
    await ref.read(projectsListProvider.notifier).refresh();
  } catch (_) {}
  if (markOnboarding) {
    try {
      await services.onboardingPrefs.setCompleted();
    } catch (_) {}
    ref.read(onboardingCompletedNotifierProvider).value = true;
  }
  if (!context.mounted) return;
  final safeReturn = _sanitizeReturnTo(returnTo);
  if (safeReturn != null) {
    context.go(safeReturn);
    return;
  }
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go('/projects');
}

/// 统一认证路由页：解析 `/login` 的 query 并渲染 [AuthFlowPage]。
class LoginRoutePage extends ConsumerStatefulWidget {
  const LoginRoutePage({
    super.key,
    this.hostId,
    this.baseUrl = '',
    this.tab,
    this.code = '',
    this.raw = '',
    this.token = '',
    this.returnTo,
  });

  final String? hostId;
  final String baseUrl;
  final String? tab;
  final String code;
  final String raw;
  final String token;
  final String? returnTo;

  @override
  ConsumerState<LoginRoutePage> createState() => _LoginRoutePageState();
}

class _LoginRoutePageState extends ConsumerState<LoginRoutePage> {
  late String _hostId;

  @override
  void initState() {
    super.initState();
    _hostId = _resolveHostId();
  }

  @override
  void didUpdateWidget(covariant LoginRoutePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hostId != widget.hostId ||
        oldWidget.baseUrl != widget.baseUrl ||
        oldWidget.tab != widget.tab) {
      _hostId = _resolveHostId();
    }
  }

  String _resolveHostId() {
    final explicit = widget.hostId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    if (AuthFlowTab.fromValue(widget.tab) == AuthFlowTab.invite) {
      final normalized =
          tryNormalizeGatewayAddressInput(widget.baseUrl) ??
          widget.baseUrl.trim();
      final hosts = ref.read(hostsNotifierProvider).hosts;
      if (normalized.isNotEmpty) {
        for (final host in hosts) {
          final url =
              tryNormalizeGatewayAddressInput(host.preferredBaseUrl ?? '') ??
              (host.preferredBaseUrl ?? '').trim();
          if (url == normalized) return host.hostId;
        }
      }
      return Ulid().toString();
    }
    return 'default';
  }

  Future<bool> _loadBootstrapStatus(
    AppServices services,
    String baseUrl,
  ) async {
    if (!services.enableNetworkIO) return false;
    final normalized = tryNormalizeGatewayAddressInput(baseUrl);
    if (normalized == null) return false;
    try {
      return await fetchNeedsBootstrapStatus(
        services.authClientForBaseUrl(normalized),
        timeout: const Duration(seconds: 4),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> _addressProbe(AppServices services, String baseUrl) async {
    if (services.enableNetworkIO) {
      return probeGatewayAddressReachable(baseUrl);
    }
    try {
      final result = await services.hostProbeClient.probe(
        baseUrl,
        timeout: const Duration(seconds: 4),
      );
      return result.reachable;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(appServicesProvider);
    final manager = services.authManagerFor(
      hostId: _hostId,
      baseUrl: widget.baseUrl,
    );
    final tab = AuthFlowTab.fromValue(widget.tab);
    final initialInvite = widget.raw.trim().isNotEmpty
        ? widget.raw.trim()
        : widget.code.trim();
    final markOnboarding =
        tab == AuthFlowTab.bootstrap || tab == AuthFlowTab.invite;
    return AuthFlowPage(
      hostId: _hostId,
      initialGatewayUrl: widget.baseUrl,
      initialTab: tab?.value,
      initialInviteCodeOrLink: initialInvite,
      initialBootstrapToken: widget.token,
      sessionManager: manager,
      needsBootstrapLoader: (baseUrl) =>
          _loadBootstrapStatus(services, baseUrl),
      addressProbe: (baseUrl) => _addressProbe(services, baseUrl),
      onBack: context.canPop() ? () => context.pop() : null,
      onScanCode: (context) => Navigator.of(context).push<String>(
        MaterialPageRoute<String>(builder: (_) => const HostQrScannerPage()),
      ),
      onAuthenticated: (session) {
        unawaited(
          _completeAuthAndEnterProjects(
            context,
            ref,
            services,
            hostId: _hostId,
            baseUrl: widget.baseUrl,
            session: session,
            returnTo: widget.returnTo,
            markOnboarding: markOnboarding,
          ),
        );
      },
    );
  }
}

/// 项目会话列表路由页（显式绑定 `hostId`，不读取全局激活电脑）。
class ProjectSessionsRoutePage extends ConsumerWidget {
  const ProjectSessionsRoutePage({
    super.key,
    required this.workspaceId,
    this.projectName,
    this.projectRoot,
    this.hostId,
  });

  final String workspaceId;
  final String? projectName;
  final String? projectRoot;
  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final explicit = hostId?.trim() ?? '';
    final fallbackHostId = hosts.isEmpty ? null : hosts.first.hostId;
    final resolvedHostId = explicit.isNotEmpty ? explicit : fallbackHostId;
    final hostKnown =
        resolvedHostId != null &&
        hosts.any((host) => host.hostId == resolvedHostId);

    final hid = resolvedHostId;
    String? titleOf(String sessionId) {
      try {
        final items = (hid != null && hostKnown)
            ? ref
                  .read(
                    sessionListForHostProvider((
                      hostId: hid,
                      workspaceId: workspaceId,
                    )),
                  )
                  .items
            : ref.read(sessionListProvider(workspaceId)).items;
        for (final item in items) {
          if (item.id == sessionId && item.title.trim().isNotEmpty) {
            return item.title.trim();
          }
        }
      } catch (_) {}
      return null;
    }

    return ProjectSessionsPage(
      hostId: resolvedHostId,
      workspaceId: workspaceId,
      projectName: projectName,
      projectRoot: projectRoot,
      onOpenSession: (sessionId) {
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: sessionId,
            hostId: resolvedHostId,
            workspaceId: workspaceId,
            title: titleOf(sessionId),
            projectName: projectName,
            tab: ShellTab.projects,
          ),
        );
      },
      onCreateDraftSession: (draftUlid, ws) {
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
        final uri = Uri(
          path: '/session/new',
          queryParameters: <String, String>{
            'workspaceId': ws,
            'draftUlid': draftUlid,
            if (resolvedHostId != null && resolvedHostId.isNotEmpty)
              'hostId': resolvedHostId,
            if (projectName != null && projectName!.trim().isNotEmpty)
              'projectName': projectName!.trim(),
          },
        );
        context.push(uri.toString());
      },
      onOpenSideChat: (session) {
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: session.id,
            hostId: resolvedHostId,
            workspaceId: workspaceId,
            title: session.title.trim().isEmpty ? null : session.title.trim(),
            projectName: projectName,
            tab: ShellTab.projects,
          ),
        );
      },
      onForkCreated: (result) {
        if (result.sessionId.isEmpty) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(L10n.of(context).routeForkStarted)),
          );
          return;
        }
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: result.sessionId,
            hostId: resolvedHostId,
            workspaceId: workspaceId,
            projectName: projectName,
            tab: ShellTab.projects,
          ),
        );
      },
    );
  }
}

Future<String> _resolveDefaultHostName(
  WidgetRef ref, {
  required String baseUrl,
  required String currentName,
}) async {
  final trimmed = currentName.trim();
  final isDefault =
      trimmed.isEmpty || trimmed == L10n.current.routeDefaultHostName;
  if (!isDefault || baseUrl.trim().isEmpty) return trimmed;
  try {
    final result = await ref
        .read(hostProbeClientProvider)
        .probe(baseUrl.trim(), timeout: const Duration(seconds: 2));
    final suggested = result.instanceName?.trim() ?? '';
    if (result.reachable && suggested.isNotEmpty) return suggested;
  } catch (_) {}
  return trimmed.isEmpty ? L10n.current.routeDefaultHostName : trimmed;
}

/// 管理员账号管理路由页（显式电脑实例上的账号、邀请码管理）。
class AccountManagementRoutePage extends ConsumerWidget {
  const AccountManagementRoutePage({super.key, this.hostId});

  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final services = ref.watch(appServicesProvider);
    final explicit = hostId?.trim() ?? '';
    AppHostProfile? profile;
    if (explicit.isNotEmpty) {
      for (final item in hosts) {
        if (item.hostId == explicit) {
          profile = item;
          break;
        }
      }
    } else {
      for (final item in hosts) {
        if (item.mode == HostMode.gateway) {
          profile = item;
          break;
        }
      }
    }
    if (profile == null) {
      return MuseScaffold(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              L10n.of(context).shellProjectsNoHost,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final resolvedHost = profile;
    final targetId = resolvedHost.hostId;
    try {
      services.configureHost(resolvedHost);
    } catch (_) {}
    final baseUrl = resolvedHost.preferredBaseUrl ?? '';
    final session = services
        .authManagerFor(hostId: targetId, baseUrl: baseUrl)
        .session;
    return AccountManagementPage(
      api: HttpAccountAdminApi(client: services.hostHub.apiClientFor(targetId)),
      currentUserId: session?.userId ?? '',
      baseUrl: baseUrl,
    );
  }
}

/// 通知中心路由页（由底部悬浮栏铃铛进入）。
class NotificationsRoutePage extends ConsumerWidget {
  const NotificationsRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NotificationsPage(
      onOpenNotification: (item) {
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: item.sessionId,
            hostId: item.hostId,
            workspaceId: item.workspaceId.trim().isEmpty
                ? null
                : item.workspaceId.trim(),
            title: item.title.trim().isEmpty ? null : item.title.trim(),
            projectName: item.projectName,
            tab: ShellTab.projects,
          ),
        );
      },
    );
  }
}

/// 设备详情管理路由页（由电脑列表卡片点击进入）。
class HostDetailRoutePage extends ConsumerWidget {
  const HostDetailRoutePage({super.key, required this.hostId});

  final String hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final services = ref.watch(appServicesProvider);
    AppHostProfile? profile;
    for (final item in hosts) {
      if (item.hostId == hostId) {
        profile = item;
        break;
      }
    }
    final currentProfile = profile;
    final baseUrl = currentProfile?.preferredBaseUrl ?? '';

    void openLogin() {
      context.push(
        Uri(
          path: '/login',
          queryParameters: <String, String>{
            'hostId': hostId,
            if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
          },
        ).toString(),
      );
    }

    Future<void> refreshHostState() async {
      try {
        await services.reconnectHostNow(
          hostId,
          host: ref.read(hostProfileProvider(hostId)) ?? currentProfile,
        );
      } catch (_) {}
      await ref.read(hostsNotifierProvider.notifier).probeHost(hostId);
      ref.invalidate(hostAuthSummaryProvider(hostId));
      try {
        await ref.read(hostAuthSummaryProvider(hostId).future);
      } catch (_) {}
    }

    Future<void> logoutThisHost() async {
      final manager = services.authManagerFor(hostId: hostId, baseUrl: baseUrl);
      await manager.logout(hostId: hostId, baseUrl: baseUrl);
      services.clearSession(hostId);
      final rt = services.runtimeManager.runtimeFor(hostId);
      rt?.socket?.disconnect();
      try {
        await services.reconnectHostNow(
          hostId,
          host: ref.read(hostProfileProvider(hostId)) ?? currentProfile,
        );
      } catch (_) {}
      await ref.read(hostsNotifierProvider.notifier).probeHost(hostId);
      ref.invalidate(hostAuthSummaryProvider(hostId));
      try {
        await ref.read(hostAuthSummaryProvider(hostId).future);
      } catch (_) {}
    }

    void openDiagnostics() {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Consumer(
            builder: (ctx, r, _) {
              final summary = r.watch(hostAuthSummaryProvider(hostId)).value;
              final hostRt = r.watch(
                hostsNotifierProvider.select((st) => st.runtimeFor(hostId)),
              );
              final raw =
                  services.runtimeManager
                      .runtimeFor(hostId)
                      ?.currentConnection ??
                  const ConnectionSnapshot();
              final state =
                  summary?.connectionState ??
                  resolveHostAuthConnectionState(
                    connected: hostRt.online == true,
                    authenticated: false,
                  );
              final label = hostAuthConnectionLabel(state, L10n.of(ctx));
              final needsLogin =
                  state == HostAuthConnectionState.connectedUnauthenticated;
              ConnectionSnapshot snapshotFor(
                HostAuthConnectionState nextState,
                HostRuntimeState nextRt,
              ) {
                final latest =
                    services.runtimeManager
                        .runtimeFor(hostId)
                        ?.currentConnection ??
                    raw;
                return ConnectionSnapshot(
                  phase: nextState == HostAuthConnectionState.disconnected
                      ? ConnectionPhase.offline
                      : ConnectionPhase.online,
                  rttMs: latest.rttMs ?? nextRt.latencyMs,
                  attempt: latest.attempt,
                  lastSeenAtMs: latest.lastSeenAtMs,
                  nextRetryAtMs: latest.nextRetryAtMs,
                  isWeakNetwork: latest.isWeakNetwork,
                  upstreamDegraded: latest.upstreamDegraded,
                  lastError: latest.lastError,
                  authRequired:
                      nextState ==
                      HostAuthConnectionState.connectedUnauthenticated,
                );
              }

              return ConnectionDiagnosticsPage(
                initialSnapshot: snapshotFor(state, hostRt),
                statusLabelOverride: label,
                needsLoginOverride: needsLogin,
                hostUrl: baseUrl.isNotEmpty ? baseUrl : null,
                gatewayInstanceId: hostRt.gatewayInstanceId,
                onReconnectNow: () async {
                  await refreshHostState();
                },
                onRefreshProbes: () async {
                  await r
                      .read(hostsNotifierProvider.notifier)
                      .probeHost(hostId);
                  r.invalidate(hostAuthSummaryProvider(hostId));
                  try {
                    await r.read(hostAuthSummaryProvider(hostId).future);
                  } catch (_) {}
                },
                onRefreshSnapshot: () async {
                  await r
                      .read(hostsNotifierProvider.notifier)
                      .probeHost(hostId);
                  r.invalidate(hostAuthSummaryProvider(hostId));
                  HostAuthSummary? latestSummary;
                  try {
                    latestSummary = await r.read(
                      hostAuthSummaryProvider(hostId).future,
                    );
                  } catch (_) {}
                  final latestRt = r
                      .read(hostsNotifierProvider)
                      .runtimeFor(hostId);
                  final nextState =
                      latestSummary?.connectionState ??
                      resolveHostAuthConnectionState(
                        connected: latestRt.online == true,
                        authenticated: false,
                      );
                  return snapshotFor(nextState, latestRt);
                },
                onReAuth: openLogin,
              );
            },
          ),
        ),
      );
    }

    return HostDetailPage(
      hostId: hostId,
      onOpenEditor: (host) => context.push(
        Uri(pathSegments: <String>['hosts', 'edit', host.hostId]).toString(),
      ),
      onDeleted: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/hosts');
        }
      },
      onReconnectNow: refreshHostState,
      onOpenDiagnostics: openDiagnostics,
      onLoginRequested: openLogin,
      onLogoutRequested: logoutThisHost,
      onOpenAccountAdmin: () {
        context.push(
          Uri(
            path: '/settings/accounts',
            queryParameters: <String, String>{'hostId': hostId},
          ).toString(),
        );
      },
      onOpenGatewayAdmin: currentProfile != null
          ? () {
              context.push(
                Uri(
                  path: '/settings/admin',
                  queryParameters: <String, String>{'hostId': hostId},
                ).toString(),
              );
            }
          : null,
      showAdminEntry: currentProfile?.mode == HostMode.gateway,
      onChangePasswordRequested: () async {
        if (currentProfile != null) {
          try {
            services.configureHost(currentProfile);
          } catch (_) {}
        }
        final api = HttpAccountAdminApi(
          client: services.hostHub.apiClientFor(hostId),
        );
        final ok = await showChangePasswordSheet(context, api: api);
        if (ok != true || !context.mounted) return;
        await logoutThisHost();
        if (!context.mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(L10n.of(context).changePasswordSuccessSnack)),
        );
        openLogin();
      },
      onOpenPermissionRules: () {
        var role = ref.read(hostAuthSummaryProvider(hostId)).value?.systemRole;
        role ??= services
            .authManagerFor(hostId: hostId, baseUrl: baseUrl)
            .session
            ?.systemRole;
        unawaited(showPermissionOverviewSheet(context, systemRole: role));
      },
    );
  }
}

/// 已归档项目查看列表路由页（由设置页「已归档」进入）。
class ArchivedProjectsRoutePage extends ConsumerWidget {
  const ArchivedProjectsRoutePage({super.key, this.hostId});

  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final explicit = hostId?.trim() ?? '';
    final fallbackHostId = hosts.isEmpty ? null : hosts.first.hostId;
    final resolvedHostId = explicit.isNotEmpty ? explicit : fallbackHostId;
    return ArchivedProjectsPage(
      hostId: resolvedHostId,
      onOpenProject: (project) {
        final uri = Uri(
          pathSegments: <String>['projects', project.workspaceId, 'sessions'],
          queryParameters: <String, String>{
            if (resolvedHostId != null && resolvedHostId.isNotEmpty)
              'hostId': resolvedHostId,
            if (project.displayName.trim().isNotEmpty)
              'name': project.displayName.trim(),
            if (project.root.trim().isNotEmpty) 'root': project.root.trim(),
          },
        );
        context.push(uri.toString());
      },
    );
  }
}

/// 添加 / 编辑电脑路由页。
class HostEditorRoutePage extends ConsumerWidget {
  const HostEditorRoutePage({super.key, this.hostId});

  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    Future<bool> addressProbe(String normalizedBaseUrl) async {
      if (services.enableNetworkIO) {
        return probeGatewayAddressReachable(normalizedBaseUrl);
      }
      try {
        final result = await services.hostProbeClient.probe(
          normalizedBaseUrl,
          timeout: const Duration(seconds: 4),
        );
        return result.reachable;
      } catch (_) {
        return false;
      }
    }

    return AddOrEditHostPage(
      hostId: hostId,
      readClipboard: () async => null,
      addressProbe: addressProbe,
      onSaved: (saved) async {
        final token = await services.readAccessToken(saved.hostId);
        try {
          services.configureHost(saved);
        } catch (_) {}
        await ref.read(hostsNotifierProvider.notifier).load();
        ref.invalidate(hostAuthSummaryProvider(saved.hostId));
        if (!context.mounted) return;
        final baseUrl = saved.preferredBaseUrl ?? '';
        if (saved.mode == HostMode.gateway &&
            (token == null || token.isEmpty) &&
            baseUrl.isNotEmpty) {
          final uri = Uri(
            path: '/login',
            queryParameters: <String, String>{
              'hostId': saved.hostId,
              'baseUrl': baseUrl,
            },
          );
          context.push(uri.toString());
          return;
        }
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/hosts');
        }
      },
      onInviteLink: (baseUrl, code) {
        final uri = Uri(
          path: '/login',
          queryParameters: <String, String>{
            'tab': 'invite',
            if (baseUrl.trim().isNotEmpty) 'baseUrl': baseUrl.trim(),
            'code': code,
          },
        );
        context.push(uri.toString());
      },
    );
  }
}

/// 缓存与存储管理路由页（应用级清理，覆盖本机全部电脑数据）。
class CacheStorageRoutePage extends ConsumerWidget {
  const CacheStorageRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    return CacheStoragePage(
      maintenance: RepositoryCacheMaintenanceGateway(
        MaintenanceRepository(services.db),
      ),
      onResetAllData: () async {
        await MaintenanceRepository(services.db).clearRebuildableCache();
      },
      database: services.db,
    );
  }
}

/// 本机管理（诊断）路由页（显式绑定电脑实例）。
class GatewayAdminRoutePage extends ConsumerWidget {
  const GatewayAdminRoutePage({super.key, this.hostId});

  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final explicit = hostId?.trim() ?? '';
    AppHostProfile? target;
    if (explicit.isNotEmpty) {
      for (final item in hosts) {
        if (item.hostId == explicit) {
          target = item;
          break;
        }
      }
    } else {
      for (final item in hosts) {
        if (item.mode == HostMode.gateway) {
          target = item;
          break;
        }
      }
    }
    if (target == null) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: Text(l10n.routeLocalAdminTitle)),
        body: Center(child: Text(l10n.shellProjectsNoHost)),
      );
    }
    final targetHost = target;
    try {
      if (!services.hostHub.hasHost(targetHost.hostId)) {
        services.configureHost(targetHost);
      }
    } catch (_) {}
    final client = services.hostHub.apiClientFor(targetHost.hostId);
    final bridge = services.hostHub.bridgeFor(targetHost.hostId);
    final baseUrl = targetHost.preferredBaseUrl ?? '';
    final manager = services.authManagerFor(
      hostId: targetHost.hostId,
      baseUrl: baseUrl,
    );
    return GatewayAdminPage(
      api: HttpAdminGatewayApi(
        client: client,
        downloadBytes: bridge.downloadBytes,
      ),
      currentUserId: manager.session?.userId,
      autoLoad: services.enableNetworkIO,
    );
  }
}

/// 会话详情路由页（正式会话）。
class SessionRoutePage extends ConsumerWidget {
  const SessionRoutePage({
    super.key,
    required this.sessionId,
    this.workspaceId = '',
    this.agentId = 'main',
    this.initialTitle = '',
    this.projectName,
    this.hostId,
  });

  final String sessionId;
  final String workspaceId;
  final String agentId;
  final String initialTitle;
  final String? projectName;
  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/projects');
      }
    }

    void openSession(String nextId) {
      final uri = sessionUri(
        sessionId: nextId,
        hostId: hostId,
        workspaceId: workspaceId,
        agentId: agentId,
        projectName: projectName,
      );
      context.pushReplacement(uri.toString());
    }

    return SessionWorkspacePage(
      hostId: hostId,
      sessionId: sessionId,
      workspaceId: workspaceId,
      agentId: agentId,
      initialTitle: initialTitle,
      projectName: projectName,
      onBack: goBack,
      onSessionCreated: openSession,
      onOpenSession: openSession,
    );
  }
}

/// 新建草稿会话路由页（首次发送时才创建会话）。
class NewSessionRoutePage extends ConsumerWidget {
  const NewSessionRoutePage({
    super.key,
    required this.workspaceId,
    required this.draftUlid,
    this.agentId = 'main',
    this.projectName,
    this.hostId,
  });

  final String workspaceId;
  final String draftUlid;
  final String agentId;
  final String? projectName;
  final String? hostId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    if (draftUlid.trim().isEmpty) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: Text(l10n.routeNewSessionTitle)),
        body: Center(child: Text(l10n.routeMissingDraftInfo)),
      );
    }
    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/projects');
      }
    }

    void openSession(String nextId) {
      final uri = sessionUri(
        sessionId: nextId,
        hostId: hostId,
        workspaceId: workspaceId,
        agentId: agentId,
        projectName: projectName,
      );
      context.pushReplacement(uri.toString());
    }

    return SessionWorkspacePage(
      hostId: hostId,
      workspaceId: workspaceId,
      draftUlid: draftUlid,
      agentId: agentId,
      projectName: projectName,
      onBack: goBack,
      onSessionCreated: openSession,
      onOpenSession: openSession,
    );
  }
}
