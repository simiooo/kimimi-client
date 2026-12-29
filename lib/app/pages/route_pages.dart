import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/app/pages/session_workspace_page.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ulid/ulid.dart';

/// 首启引导路由页。
class OnboardingRoutePage extends ConsumerWidget {
  const OnboardingRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final prefsStore = SettingsOnboardingPrefsStore(
      SettingsRepository(services.db),
    );
    final completedNotifier = ref.read(onboardingCompletedNotifierProvider);

    Future<void> finish() async {
      try {
        await prefsStore.setCompleted();
      } catch (_) {}
      completedNotifier.value = true;
      if (context.mounted) context.go('/inbox');
    }

    return OnboardingFlowPage(
      prefsStore: prefsStore,
      onConnect: (draft) async {
        try {
          final hostService = ref.read(hostServiceProvider);
          final nickname = draft.nickname?.trim() ?? '';
          final saved = await hostService.saveHost(
            name: nickname.isEmpty ? '我的电脑' : nickname,
            mode: draft.mode == 'direct' ? HostMode.direct : HostMode.gateway,
            lanBaseUrl: draft.baseUrl,
            bearerToken: draft.mode == 'direct' ? draft.accessKey : null,
            validateAddresses: false,
          );
          await services.readAccessToken(saved.hostId);
          services.configureHost(saved);
          await ref.read(hostsNotifierProvider.notifier).load();
          ref.read(hostsNotifierProvider.notifier).setActiveHost(saved.hostId);
          return true;
        } catch (_) {
          return false;
        }
      },
      onSkip: () => unawaited(finish()),
      onDone: () => unawaited(finish()),
      onInviteLink: (baseUrl, code) async {
        try {
          await prefsStore.setCompleted();
        } catch (_) {}
        completedNotifier.value = true;
        if (!context.mounted) return;
        final uri = Uri(
          path: '/invite',
          queryParameters: <String, String>{
            if (baseUrl.trim().isNotEmpty) 'baseUrl': baseUrl.trim(),
            'code': code,
          },
        );
        context.go(uri.toString());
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
    final host = ref.watch(activeHostProvider);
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
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.inbox);
        if (parts.kind == DraftScopeKind.newSession) {
          final draftUlid = scope.draftUlid ?? parts.draftUlid ?? '';
          final uri = Uri(
            path: '/session/new',
            queryParameters: <String, String>{
              'workspaceId': scope.workspaceId,
              'draftUlid': draftUlid,
              if (scope.agentId != 'main') 'agentId': scope.agentId,
            },
          );
          context.pushReplacement(uri.toString());
          return;
        }
        if (parts.kind == DraftScopeKind.session && scope.sessionId != null) {
          final uri = sessionUri(
            sessionId: scope.sessionId!,
            workspaceId: scope.workspaceId,
            agentId: scope.agentId,
          );
          context.pushReplacement(uri.toString());
        }
      },
    );
  }
}

Future<void> _completeAuthAndOpenInbox(
  BuildContext context,
  WidgetRef ref,
  AppServices services, {
  required String hostId,
  required String baseUrl,
  required AuthSessionData session,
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
    saved = await hostService.saveHost(
      hostId: hostId == 'default' ? null : hostId,
      name: '我的电脑',
      mode: HostMode.gateway,
      lanBaseUrl: effectiveBase,
      validateAddresses: false,
    );
  }
  await services.readAccessToken(hostId);
  if (saved != null && (saved.preferredBaseUrl ?? '').isNotEmpty) {
    services.configureHost(saved);
  }
  await ref.read(hostsNotifierProvider.notifier).load();
  if (saved != null) {
    ref.read(hostsNotifierProvider.notifier).setActiveHost(saved.hostId);
  } else {
    ref.read(hostsNotifierProvider.notifier).setActiveHost(hostId);
  }
  if (markOnboarding) {
    try {
      await services.onboardingPrefs.setCompleted();
    } catch (_) {}
    ref.read(onboardingCompletedNotifierProvider).value = true;
  }
  if (context.mounted) context.go('/inbox');
}

/// 登录路由页。
class LoginRoutePage extends ConsumerWidget {
  const LoginRoutePage({
    super.key,
    required this.hostId,
    required this.baseUrl,
  });

  final String hostId;
  final String baseUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final manager = services.authManagerFor(hostId: hostId, baseUrl: baseUrl);
    return LoginPage(
      hostId: hostId,
      initialGatewayUrl: baseUrl,
      sessionManager: manager,
      onAuthenticated: (session) {
        unawaited(
          _completeAuthAndOpenInbox(
            context,
            ref,
            services,
            hostId: hostId,
            baseUrl: baseUrl,
            session: session,
          ),
        );
      },
      onOpenBootstrap: () => context.push(
        Uri(
          path: '/bootstrap',
          queryParameters: <String, String>{
            'hostId': hostId,
            if (baseUrl.isNotEmpty) 'baseUrl': baseUrl,
          },
        ).toString(),
      ),
      onOpenInvite: () => context.push('/invite'),
    );
  }
}

/// 管理员初始化路由页。
class BootstrapRoutePage extends ConsumerWidget {
  const BootstrapRoutePage({
    super.key,
    required this.hostId,
    required this.baseUrl,
  });

  final String hostId;
  final String baseUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final manager = services.authManagerFor(hostId: hostId, baseUrl: baseUrl);
    return BootstrapAdminPage(
      hostId: hostId,
      initialGatewayUrl: baseUrl,
      sessionManager: manager,
      readClipboard: () async => null,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/inbox');
        }
      },
      onAuthenticated: (session) {
        unawaited(
          _completeAuthAndOpenInbox(
            context,
            ref,
            services,
            hostId: hostId,
            baseUrl: baseUrl,
            session: session,
            markOnboarding: true,
          ),
        );
      },
    );
  }
}

/// 邀请注册路由页（预填邀请码 / 邀请链接）。
class InviteRoutePage extends ConsumerStatefulWidget {
  const InviteRoutePage({
    super.key,
    this.baseUrl = '',
    this.code = '',
    this.raw = '',
    this.hostId,
  });

  final String baseUrl;
  final String code;
  final String raw;
  final String? hostId;

  @override
  ConsumerState<InviteRoutePage> createState() => _InviteRoutePageState();
}

class _InviteRoutePageState extends ConsumerState<InviteRoutePage> {
  late final String _hostId;

  @override
  void initState() {
    super.initState();
    final explicit = widget.hostId;
    if (explicit != null && explicit.isNotEmpty) {
      _hostId = explicit;
      return;
    }
    final hosts = ref.read(hostsNotifierProvider).hosts;
    final normalized = widget.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    String? matched;
    if (normalized.isNotEmpty) {
      for (final host in hosts) {
        final url = (host.preferredBaseUrl ?? '').trim().replaceAll(
          RegExp(r'/+$'),
          '',
        );
        if (url == normalized) {
          matched = host.hostId;
          break;
        }
      }
    }
    _hostId = matched ?? Ulid().toString();
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(appServicesProvider);
    final manager = services.authManagerFor(
      hostId: _hostId,
      baseUrl: widget.baseUrl,
    );
    final initial = widget.raw.trim().isNotEmpty
        ? widget.raw.trim()
        : widget.code.trim();
    return InviteRegisterPage(
      hostId: _hostId,
      initialInviteLinkOrCode: initial,
      initialGatewayUrl: widget.baseUrl,
      sessionManager: manager,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/inbox');
        }
      },
      onAuthenticated: (session) {
        unawaited(
          _completeAuthAndOpenInbox(
            context,
            ref,
            services,
            hostId: _hostId,
            baseUrl: widget.baseUrl,
            session: session,
            markOnboarding: true,
          ),
        );
      },
    );
  }
}

/// 项目会话列表路由页。
class ProjectSessionsRoutePage extends ConsumerWidget {
  const ProjectSessionsRoutePage({
    super.key,
    required this.workspaceId,
    this.projectName,
    this.projectRoot,
  });

  final String workspaceId;
  final String? projectName;
  final String? projectRoot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = ref.watch(activeHostProvider);
    final hostId = host?.hostId;
    String? titleOf(String sessionId) {
      try {
        final items = ref.read(sessionListProvider(workspaceId)).items;
        for (final item in items) {
          if (item.id == sessionId && item.title.trim().isNotEmpty) {
            return item.title.trim();
          }
        }
      } catch (_) {}
      return null;
    }

    return ProjectSessionsPage(
      workspaceId: workspaceId,
      projectName: projectName,
      projectRoot: projectRoot,
      onOpenSession: (sessionId) {
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: sessionId,
            hostId: hostId,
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
            hostId: hostId,
            workspaceId: workspaceId,
            title: session.title.trim().isEmpty ? null : session.title.trim(),
            projectName: projectName,
            tab: ShellTab.projects,
          ),
        );
      },
      onForkCreated: (result) {
        if (result.sessionId.isEmpty) {
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(const SnackBar(content: Text('已开始分叉，请稍候查看新会话')));
          return;
        }
        unawaited(
          openSessionRoute(
            ref,
            context,
            sessionId: result.sessionId,
            hostId: hostId,
            workspaceId: workspaceId,
            projectName: projectName,
            tab: ShellTab.projects,
          ),
        );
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
    return AddOrEditHostPage(
      hostId: hostId,
      readClipboard: () async => null,
      onSaved: (saved) async {
        final token = await services.readAccessToken(saved.hostId);
        try {
          services.configureHost(saved);
        } catch (_) {}
        await ref.read(hostsNotifierProvider.notifier).load();
        final state = ref.read(hostsNotifierProvider);
        if (state.activeHostId == null) {
          ref.read(hostsNotifierProvider.notifier).setActiveHost(saved.hostId);
        }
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
          path: '/invite',
          queryParameters: <String, String>{
            if (baseUrl.trim().isNotEmpty) 'baseUrl': baseUrl.trim(),
            'code': code,
          },
        );
        context.push(uri.toString());
      },
    );
  }
}

/// 缓存与存储管理路由页。
class CacheStorageRoutePage extends ConsumerWidget {
  const CacheStorageRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final host = ref.watch(activeHostProvider);
    final authManager = ref.watch(authSessionManagerProvider);
    return CacheStoragePage(
      maintenance: RepositoryCacheMaintenanceGateway(
        MaintenanceRepository(services.db),
      ),
      onResetAllData: () async {
        await MaintenanceRepository(services.db).clearRebuildableCache();
      },
      database: services.db,
      hostId: host?.hostId,
      hostName: host?.name,
      userName: authManager.session?.username,
    );
  }
}

/// 本机管理（诊断）路由页。
class GatewayAdminRoutePage extends ConsumerWidget {
  const GatewayAdminRoutePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(appServicesProvider);
    final host = ref.watch(activeHostProvider);
    final tokens = KimiTokens.of(context);
    if (host == null) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: const Text('本机管理')),
        body: const Center(child: Text('请先添加电脑')),
      );
    }
    try {
      if (!services.hostHub.hasHost(host.hostId)) {
        services.configureHost(host);
      }
    } catch (_) {}
    final client = services.hostHub.apiClientFor(host.hostId);
    final bridge = services.hostHub.bridgeFor(host.hostId);
    return GatewayAdminPage(
      api: HttpAdminGatewayApi(
        client: client,
        downloadBytes: bridge.downloadBytes,
      ),
      currentUserId: ref.read(authSessionManagerProvider).session?.userId,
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
  });

  final String sessionId;
  final String workspaceId;
  final String agentId;
  final String initialTitle;
  final String? projectName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/inbox');
      }
    }

    void openSession(String nextId) {
      final uri = sessionUri(
        sessionId: nextId,
        workspaceId: workspaceId,
        agentId: agentId,
        projectName: projectName,
      );
      context.pushReplacement(uri.toString());
    }

    return SessionWorkspacePage(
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
  });

  final String workspaceId;
  final String draftUlid;
  final String agentId;
  final String? projectName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = KimiTokens.of(context);
    if (draftUlid.trim().isEmpty) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: const Text('新会话')),
        body: const Center(child: Text('缺少草稿信息，请返回重试')),
      );
    }
    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/inbox');
      }
    }

    void openSession(String nextId) {
      final uri = sessionUri(
        sessionId: nextId,
        workspaceId: workspaceId,
        agentId: agentId,
        projectName: projectName,
      );
      context.pushReplacement(uri.toString());
    }

    return SessionWorkspacePage(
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
