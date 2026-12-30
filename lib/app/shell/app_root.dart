import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:kimi_client/core/deep_link/session_deep_link.dart';
import 'package:kimi_client/app/router.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/services/os_deep_link_bridge.dart';
import 'package:kimi_client/app/shell/app_shell.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

String _hostRuntimeSignature(AppHostProfile host) =>
    '${host.hostId}\u0001${host.preferredBaseUrl ?? ''}\u0001'
    '${host.mode.wireValue}\u0001${host.enabled}';

Map<String, String> _parseHostRuntimeSignatures(String raw) {
  final result = <String, String>{};
  if (raw.isEmpty) return result;
  for (final entry in raw.split('\u0000')) {
    if (entry.isEmpty) continue;
    final hostId = entry.split('\u0001').first;
    if (hostId.isEmpty) continue;
    result[hostId] = entry;
  }
  return result;
}

/// 应用根 Widget：注入 `AppServices`、默认 providers overrides 与路由。
///
/// 生产在 `main()` 里打开全局 `AppDatabase` 后传入 `services`；测试可传入
/// `services`（内存库 + 内存凭据存储）与额外 `providerOverrides` 注入 fake 数据源。
class KimimiApp extends StatefulWidget {
  const KimimiApp({
    super.key,
    this.services,
    this.database,
    this.providerOverrides = const <Override>[],
    this.onboardingCompleted,
    this.initialDeepLink,
    this.enableNetworkIO = true,
  });

  final AppServices? services;
  final AppDatabase? database;
  final List<Override> providerOverrides;
  final bool? onboardingCompleted;
  final String? initialDeepLink;
  final bool enableNetworkIO;

  @override
  State<KimimiApp> createState() => _KimimiAppState();
}

class _KimimiAppState extends State<KimimiApp> {
  late final AppServices _services;
  late final bool _ownsServices;
  late final ValueNotifier<bool> _onboardingNotifier;

  @override
  void initState() {
    super.initState();
    final injected = widget.services;
    if (injected != null) {
      _services = injected;
      _ownsServices = false;
    } else {
      final database = widget.database;
      if (database == null) {
        throw ArgumentError(
          'KimimiApp 需要传入 services 或 database（全局 AppDatabase）',
        );
      }
      _services = AppServices.create(
        db: database,
        enableNetworkIO: widget.enableNetworkIO,
      );
      _ownsServices = true;
    }
    _onboardingNotifier = ValueNotifier<bool>(
      widget.onboardingCompleted ?? false,
    );
  }

  @override
  void dispose() {
    _onboardingNotifier.dispose();
    if (_ownsServices) {
      unawaited(_services.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overrides = appProviderOverrides(
      _services,
      extra: <Override>[
        onboardingCompletedNotifierProvider.overrideWithValue(
          _onboardingNotifier,
        ),
        ...widget.providerOverrides,
      ],
    );
    return ProviderScope(
      overrides: overrides,
      child: _KimimiRoot(
        services: _services,
        onboardingNotifier: _onboardingNotifier,
        initialOnboardingCompleted: widget.onboardingCompleted,
        initialDeepLink: widget.initialDeepLink,
      ),
    );
  }
}

class _KimimiRoot extends ConsumerStatefulWidget {
  const _KimimiRoot({
    required this.services,
    required this.onboardingNotifier,
    this.initialOnboardingCompleted,
    this.initialDeepLink,
  });

  final AppServices services;
  final ValueNotifier<bool> onboardingNotifier;
  final bool? initialOnboardingCompleted;
  final String? initialDeepLink;

  @override
  ConsumerState<_KimimiRoot> createState() => _KimimiRootState();
}

class _KimimiRootState extends ConsumerState<_KimimiRoot>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  late final AppRouter _appRouter;
  late final Future<void> Function(String raw) _deepLinkFn;
  late final OsDeepLinkBridge _osDeepLinkBridge;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appRouter = AppRouter(
      services: widget.services,
      onboardingCompleted: widget.onboardingNotifier,
      messengerKey: _messengerKey,
      activateHost: (hostId) => activateHostForRef(ref, hostId),
      onBeforeOpenSession: () {
        ref.read(shellActiveTabProvider.notifier).select(ShellTab.projects);
      },
    );
    _deepLinkFn = _appRouter.handleDeepLink;
    widget.services.registerDeepLinkHandler(_deepLinkFn);
    _osDeepLinkBridge = OsDeepLinkBridge(
      onLink: (raw) async {
        if (!mounted) return;
        await widget.services.handleDeepLink(raw);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_osDeepLinkBridge.start());
      unawaited(_bootstrap());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(notificationsLiveBridgeProvider).start());
    });
  }

  Future<void> _bootstrap() async {
    final services = widget.services;
    if (widget.initialOnboardingCompleted == null) {
      var completed = false;
      try {
        completed = await services.onboardingPrefs.isCompleted().timeout(
          const Duration(seconds: 2),
        );
      } catch (_) {
        completed = false;
      }
      if (!mounted) return;
      if (completed) {
        widget.onboardingNotifier.value = true;
        final location =
            _appRouter.router.routerDelegate.currentConfiguration.uri.path;
        if (location == '/onboarding' || location == '/' || location.isEmpty) {
          _appRouter.router.go('/projects');
        }
      }
    } else {
      widget.onboardingNotifier.value = widget.initialOnboardingCompleted!;
    }
    if (!mounted) return;
    try {
      await ref.read(hostsNotifierProvider.notifier).load();
    } catch (_) {}
    if (!mounted) return;
    final hosts = ref.read(hostsNotifierProvider).hosts;
    await Future.wait<void>([
      for (final host in hosts) services.readAccessToken(host.hostId),
    ]);
    if (!mounted) return;
    if (services.enableNetworkIO) {
      unawaited(services.ensureAllHostsRuntimes(hosts));
    }
    unawaited(ref.read(themeModeProvider.notifier).load());
    unawaited(ref.read(appLocaleModeProvider.notifier).load());
    final deepLink = widget.initialDeepLink?.trim() ?? '';
    if (deepLink.isNotEmpty) {
      await _appRouter.handleDeepLink(deepLink);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.services.runtimeManager.onAppResumed());
    }
  }

  @override
  void dispose() {
    _osDeepLinkBridge.dispose();
    WidgetsBinding.instance.removeObserver(this);
    widget.services.unregisterDeepLinkHandler(_deepLinkFn);
    _appRouter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      hostsNotifierProvider.select(
        (state) => state.hosts.map(_hostRuntimeSignature).join('\u0000'),
      ),
      (previous, next) {
        if (previous == null) return;
        final previousHosts = _parseHostRuntimeSignatures(previous);
        final nextHosts = _parseHostRuntimeSignatures(next);
        final services = widget.services;
        for (final removed in previousHosts.keys.where(
          (id) => !nextHosts.containsKey(id),
        )) {
          unawaited(services.runtimeManager.remove(removed));
        }
        for (final entry in nextHosts.entries) {
          if (previousHosts[entry.key] == entry.value) continue;
          AppHostProfile? profile;
          for (final host in ref.read(hostsNotifierProvider).hosts) {
            if (host.hostId == entry.key) {
              profile = host;
              break;
            }
          }
          if (profile == null) continue;
          if (!profile.enabled) {
            unawaited(services.runtimeManager.remove(profile.hostId));
            continue;
          }
          if (!services.enableNetworkIO) continue;
          unawaited(
            services
                .ensureHostRuntimeStarted(profile)
                .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          );
        }
      },
    );
    final themeMode = ref.watch(themeModeProvider);
    final localeMode = ref.watch(appLocaleModeProvider);
    return MaterialApp.router(
      title: 'Kimimi',
      locale: localeMode.overrideLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeResolutionCallback: (deviceLocale, _) =>
          L10n.resolveLocale(deviceLocale),
      builder: (context, child) {
        L10n.current = L10n.forLocale(Localizations.localeOf(context));
        return NotificationsAlertHost(
          onOpenNotification: (item) {
            final ws = item.workspaceId.trim();
            unawaited(
              widget.services.handleDeepLink(
                buildSessionDeepLink(
                  hostId: item.hostId,
                  sessionId: item.sessionId,
                  workspaceId: ws.isEmpty ? null : ws,
                  focusInteraction:
                      item.kind == AppNotificationKinds.approval ||
                      item.kind == AppNotificationKinds.question,
                ),
              ),
            );
          },
          child: child ?? const SizedBox.shrink(),
        );
      },
      debugShowCheckedModeBanner: false,
      theme: KimiTheme.light(),
      darkTheme: KimiTheme.dark(),
      themeMode: themeMode,
      scaffoldMessengerKey: _messengerKey,
      routerConfig: _appRouter.router,
    );
  }
}
