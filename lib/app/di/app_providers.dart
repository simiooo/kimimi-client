import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:kimi_client/app/di/host_scoped_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/services/direct_projects_data_source.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

export 'host_scoped_providers.dart';

/// 引导完成状态通知器（由 `KimimiApp` 注入，驱动路由重定向与首启流程）。
final onboardingCompletedNotifierProvider = Provider<ValueNotifier<bool>>((
  ref,
) {
  throw UnimplementedError('onboardingCompletedNotifierProvider 未配置');
});

/// 草稿箱本地草稿数量（主 Shell 顶栏角标）。
final draftBoxCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final services = ref.watch(appServicesProvider);
  final host = ref.watch(activeHostProvider);
  if (host == null) return 0;
  final owner = services.ownerUserKeyFor(host.hostId);
  final rows = await DraftRepository(services.db)
      .listDraftsForUser(hostId: host.hostId, ownerUserKey: owner);
  return rows.length;
});

/// 应用级组合服务容器（由 `KimimiApp` 注入）。
final appServicesProvider = Provider<AppServices>((ref) {
  throw UnimplementedError('appServicesProvider 未配置：请通过 KimimiApp 注入');
});

/// 当前激活的主机档案（随 `hostsNotifierProvider` 联动）。
final activeHostProvider = Provider<AppHostProfile?>((ref) {
  final state = ref.watch(hostsNotifierProvider);
  final activeId = state.activeHostId;
  if (activeId != null) {
    for (final host in state.hosts) {
      if (host.hostId == activeId) return host;
    }
  }
  return state.hosts.isEmpty ? null : state.hosts.first;
});

/// 语言偏好（持久化在本地设置表 `app_locale_mode`：`system` / `zh` / `en`）。
enum AppLocaleMode {
  system,
  zh,
  en;

  Locale? get overrideLocale => switch (this) {
    AppLocaleMode.zh => const Locale('zh'),
    AppLocaleMode.en => const Locale('en'),
    AppLocaleMode.system => null,
  };
}

final appLocaleModeProvider =
    NotifierProvider<AppLocaleModeNotifier, AppLocaleMode>(
      AppLocaleModeNotifier.new,
    );

class AppLocaleModeNotifier extends Notifier<AppLocaleMode> {
  static const String _key = 'app_locale_mode';
  static const String _owner = 'device';
  static const String _hostId = 'global';

  @override
  AppLocaleMode build() => AppLocaleMode.system;

  Future<void> load() async {
    final services = ref.read(appServicesProvider);
    try {
      final raw = await SettingsRepository(services.db)
          .getSetting(key: _key, ownerUserKey: _owner, hostId: _hostId);
      state = switch (raw) {
        'zh' => AppLocaleMode.zh,
        'en' => AppLocaleMode.en,
        _ => AppLocaleMode.system,
      };
    } catch (_) {}
  }

  Future<void> setMode(AppLocaleMode mode) async {
    state = mode;
    final services = ref.read(appServicesProvider);
    try {
      await SettingsRepository(services.db).upsertSetting(
        key: _key,
        ownerUserKey: _owner,
        hostId: _hostId,
        value: mode.name,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }
}

/// 当前激活主机的本地所有者键（已登录用户 ID，未登录回退 `device`）。
final activeOwnerUserKeyProvider = Provider<String>((ref) {
  final services = ref.watch(appServicesProvider);
  final host = ref.watch(activeHostProvider);
  return services.ownerUserKeyFor(host?.hostId ?? 'device');
});

/// 主题模式（持久化在本地设置表 `theme_mode`）。
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _key = 'theme_mode';
  static const String _owner = 'device';
  static const String _hostId = 'global';

  @override
  ThemeMode build() => ThemeMode.system;

  Future<void> load() async {
    final services = ref.read(appServicesProvider);
    try {
      final raw = await SettingsRepository(services.db)
          .getSetting(key: _key, ownerUserKey: _owner, hostId: _hostId);
      final restored = _parse(raw);
      if (restored != null) state = restored;
    } catch (_) {
      // 本地设置读取失败时保留系统主题。
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final services = ref.read(appServicesProvider);
    try {
      await SettingsRepository(services.db).upsertSetting(
        key: _key,
        ownerUserKey: _owner,
        hostId: _hostId,
        value: mode.name,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      // 本地持久化失败不影响本次主题切换。
    }
  }

  ThemeMode? _parse(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return null;
    }
  }
}

TransportSender _errorSender(String message) {
  return (
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    final response = TransportResponse(
      statusCode: 503,
      headers: const <String, dynamic>{},
      body: <String, dynamic>{'code': -1, 'msg': message},
    );
    return response;
  };
}

class _UnavailableCommandPort implements SessionCommandPort {
  const _UnavailableCommandPort();

  Future<T> _fail<T>() => Future<T>.error(
    CommandException(code: -1, message: L10n.current.commonAddDeviceFirst),
  );

  @override
  Future<SendPromptResult> sendPrompt(SendPromptInput input) => _fail();

  @override
  Future<StopResult> stopSession(StopInput input) => _fail();

  @override
  Future<ForkResult> forkSession(ForkInput input) => _fail();

  @override
  Future<List<String>> undo({
    required String sessionId,
    required String turnId,
    String agentId = 'main',
    String? idempotencyKey,
  }) => _fail();

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) => _fail();

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) => _fail();

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) => _fail();

  @override
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  }) => _fail();

  @override
  Future<Map<String, dynamic>> renameSession({
    required String sessionId,
    required String title,
    String? idempotencyKey,
  }) => _fail();

  @override
  Future<void> archiveSession(String sessionId) => _fail();

  @override
  Future<void> restoreSession(String sessionId) => _fail();

  @override
  Future<void> deleteSession(String sessionId, {bool removeWorktree = false}) =>
      _fail();

  @override
  Future<void> setPin({required String sessionId, required bool pinned}) =>
      _fail();

  @override
  Future<String> createSession({
    required String workspaceId,
    required String draftUlid,
    String? title,
    String? cwd,
    List<String>? additionalDirs,
    String? agentId,
    String? idempotencyKey,
  }) => _fail();

  @override
  Future<Map<String, dynamic>> setAgentConfig({
    required String sessionId,
    required AgentConfigPatch patch,
    String agentId = 'main',
  }) => _fail();

  @override
  Future<Map<String, dynamic>?> reconcilePrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) => _fail();
}

HostApiClient _configureHost(Ref ref, AppHostProfile host) {
  final services = ref.read(appServicesProvider);
  unawaited(services.readAccessToken(host.hostId));
  return services.configureHost(host);
}

/// 构造 `ProviderScope` 所需的默认 overrides（测试可再追加自定义 override）。
List<Override> appProviderOverrides(
  AppServices services, {
  List<Override> extra = const <Override>[],
}) {
  // ignore: invalid_use_of_visible_for_testing_member
  final extraOrigins = <Object>{for (final override in extra) override.origin};
  final defaults = <Override>[
    appServicesProvider.overrideWithValue(services),
    hostRepositoryProvider.overrideWithValue(
      HostProfileRepository(services.db),
    ),
    secureCredentialStoreProvider.overrideWithValue(
      services.secureCredentialStore,
    ),
    hostProbeClientProvider.overrideWithValue(services.hostProbeClient),
    hostServiceProvider.overrideWith((ref) {
      return HostService(
        repository: HostProfileRepository(services.db),
        credentialStore: services.secureCredentialStore,
        probeClient: services.hostProbeClient,
        accessTokenLoader: (hostId) => services.readAccessToken(hostId),
      );
    }),
    authCredentialStoreProvider.overrideWithValue(services.authCredentialStore),
    authTransportSenderProvider.overrideWith((ref) {
      return (
        String method,
        String path, {
        Object? body,
        Map<String, String>? headers,
        Map<String, String>? queryParameters,
        Duration? timeout,
      }) async {
        final host = ref.read(activeHostProvider);
        final baseUrl = host?.preferredBaseUrl ?? '';
        final client = services.authClientForBaseUrl(baseUrl);
        final sender = hostApiTransportSender(client, apiPrefix: '');
        return sender(
          method,
          path,
          body: body,
          headers: headers,
          queryParameters: queryParameters,
          timeout: timeout,
        );
      };
    }),
    authSessionManagerProvider.overrideWith((ref) {
      final host = ref.watch(activeHostProvider);
      return services.authManagerFor(
        hostId: host?.hostId ?? 'default',
        baseUrl: host?.preferredBaseUrl ?? '',
      );
    }),
    sessionCommandPortProvider.overrideWith((ref) {
      final host = ref.watch(activeHostProvider);
      if (host == null || (host.preferredBaseUrl ?? '').isEmpty) {
        return const _UnavailableCommandPort();
      }
      _configureHost(ref, host);
      return services.hostHub.commandPortFor(host.hostId);
    }),
    sessionsListDataSourceProvider.overrideWith((ref) {
      final host = ref.watch(activeHostProvider);
      if (host == null || (host.preferredBaseUrl ?? '').isEmpty) {
        return HttpSessionsListDataSource(
          _errorSender(L10n.current.commonAddDeviceFirst),
        );
      }
      _configureHost(ref, host);
      return HttpSessionsListDataSource(
        services.hostHub.bridgeFor(host.hostId).call,
      );
    }),
    projectsDataSourceProvider.overrideWith((ref) {
      final host = ref.watch(activeHostProvider);
      if (host == null || (host.preferredBaseUrl ?? '').isEmpty) {
        return HttpProjectsDataSource(
          _errorSender(L10n.current.commonAddDeviceFirst),
        );
      }
      _configureHost(ref, host);
      if (host.mode == HostMode.direct) {
        return DirectProjectsDataSource(
          services.hostHub.apiClientFor(host.hostId),
        );
      }
      return HttpProjectsDataSource(
        services.hostHub.bridgeFor(host.hostId).call,
      );
    }),
    draftSummaryProvider.overrideWith((ref) {
      return (String workspaceId) async {
        final host = ref.read(activeHostProvider);
        if (host == null) return const <String, String>{};
        final owner = services.ownerUserKeyFor(host.hostId);
        final rows = await DraftRepository(services.db)
            .listDraftsForUser(hostId: host.hostId, ownerUserKey: owner);
        final summary = <String, String>{};
        for (final row in rows) {
          final preview = row.plainTextPreview.trim();
          if (preview.isEmpty) continue;
          final parts = parseDraftScopeKey(row.scopeKey);
          if (parts.kind == DraftScopeKind.session && parts.sessionId != null) {
            summary[parts.sessionId!] = preview;
          }
        }
        return summary;
      };
    }),
    hostApiClientForHostProvider.overrideWith((ref, hostId) {
      final host = ref.watch(hostProfileProvider(hostId));
      if (host == null) {
        throw StateError('Host $hostId is not configured');
      }
      _configureHost(ref, host);
      return services.hostHub.apiClientFor(hostId);
    }),
    commandPortForHostProvider.overrideWith((ref, hostId) {
      final host = ref.watch(hostProfileProvider(hostId));
      if (host == null) {
        throw StateError('Host $hostId is not configured');
      }
      if ((host.preferredBaseUrl ?? '').isEmpty) {
        return const _UnavailableCommandPort();
      }
      _configureHost(ref, host);
      return services.hostHub.commandPortFor(hostId);
    }),
    projectsDataSourceForHostProvider.overrideWith((ref, hostId) {
      final host = ref.watch(hostProfileProvider(hostId));
      if (host == null || (host.preferredBaseUrl ?? '').isEmpty) {
        return HttpProjectsDataSource(
          _errorSender(L10n.current.commonAddDeviceFirst),
        );
      }
      _configureHost(ref, host);
      if (host.mode == HostMode.direct) {
        return DirectProjectsDataSource(services.hostHub.apiClientFor(hostId));
      }
      return HttpProjectsDataSource(services.hostHub.bridgeFor(hostId).call);
    }),
    sessionsListDataSourceForHostProvider.overrideWith((ref, hostId) {
      final host = ref.watch(hostProfileProvider(hostId));
      if (host == null || (host.preferredBaseUrl ?? '').isEmpty) {
        return HttpSessionsListDataSource(
          _errorSender(L10n.current.commonAddDeviceFirst),
        );
      }
      _configureHost(ref, host);
      return HttpSessionsListDataSource(
        services.hostHub.bridgeFor(hostId).call,
      );
    }),
    authSessionManagerForHostProvider.overrideWith((ref, hostId) {
      final host = ref.watch(hostProfileProvider(hostId));
      return services.authManagerFor(
        hostId: hostId,
        baseUrl: host?.preferredBaseUrl ?? '',
      );
    }),
    draftSummaryForHostProvider.overrideWith((ref, hostId) {
      return (String workspaceId) async {
        final host = ref.read(hostProfileProvider(hostId));
        if (host == null) return const <String, String>{};
        final owner = services.ownerUserKeyFor(hostId);
        final rows = await DraftRepository(services.db)
            .listDraftsForUser(hostId: hostId, ownerUserKey: owner);
        final summary = <String, String>{};
        for (final row in rows) {
          final preview = row.plainTextPreview.trim();
          if (preview.isEmpty) continue;
          final parts = parseDraftScopeKey(row.scopeKey);
          if (parts.kind == DraftScopeKind.session && parts.sessionId != null) {
            summary[parts.sessionId!] = preview;
          }
        }
        return summary;
      };
    }),
  ];
  final filtered = <Override>[
    for (final override in defaults)
      // ignore: invalid_use_of_visible_for_testing_member
      if (!extraOrigins.contains(override.origin)) override,
  ];
  return <Override>[...filtered, ...extra];
}

/// 真实应用版本号（读取平台 versionName；GitHub Release 构建以 tag 作为 build-name）。
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.version.trim();
  } catch (_) {
    return '';
  }
});
