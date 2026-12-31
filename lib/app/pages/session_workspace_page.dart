import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/di/host_runtime.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/services/session_workspace_service.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/app/ui/kimimi_ui_kit.dart';
import 'package:kimi_client/features/chat/data/chat_scroll_position_store.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/features/composer/domain/composer_config_scope.dart';
import 'package:kimi_client/features/composer/domain/composer_models.dart'
    as composer_models;
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:kimi_client/features/queue/queue_feature.dart';
import 'package:kimi_client/features/session_acl/session_acl_feature.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ulid/ulid.dart';
import 'package:kimi_client/features/instance_admin/application/instance_admin_providers.dart';

/// 会话详情全功能工作台：对话时间线 + CRDT 协同输入 + 附件上传 + 队列 +
/// Swarm 子任务 + 侧聊 + 权限成员 + 预览。
class SessionWorkspacePage extends ConsumerStatefulWidget {
  const SessionWorkspacePage({
    super.key,
    this.hostId,
    this.sessionId,
    this.workspaceId = '',
    this.draftUlid,
    this.agentId = 'main',
    this.initialTitle = '',
    this.projectName,
    this.onSessionCreated,
    this.onBack,
    this.onOpenSession,
    this.controller,
    this.depsBuilder,
  }) : assert(sessionId != null || draftUlid != null);

  /// 测试专用构造：注入预构造控制器，跳过运行上下文与网络初始化。
  const SessionWorkspacePage.test({
    super.key,
    required this.controller,
    this.onSessionCreated,
    this.onBack,
    this.onOpenSession,
  }) : hostId = null,
       sessionId = 'test_session',
       workspaceId = '',
       draftUlid = null,
       agentId = 'main',
       initialTitle = '',
       projectName = null,
       depsBuilder = null;

  /// 显式绑定的电脑实例 ID；为空时回退到电脑列表第一台（兼容旧入口）。
  final String? hostId;
  final String? sessionId;
  final String workspaceId;
  final String? draftUlid;
  final String agentId;
  final String initialTitle;
  final String? projectName;
  final void Function(String sessionId)? onSessionCreated;
  final VoidCallback? onBack;
  final void Function(String sessionId)? onOpenSession;
  final SessionWorkspaceController? controller;
  final Future<SessionWorkspaceDeps> Function(
    BuildContext context,
    WidgetRef ref,
  )?
  depsBuilder;

  @override
  ConsumerState<SessionWorkspacePage> createState() =>
      _SessionWorkspacePageState();
}

class _SessionWorkspacePageState extends ConsumerState<SessionWorkspacePage>
    with WidgetsBindingObserver {
  SessionWorkspaceController? _controller;
  bool _ownsController = false;
  bool _loading = true;
  String? _bootstrapError;
  bool _pinned = false;
  final GlobalKey<ComposerBarState> _composerKey =
      GlobalKey<ComposerBarState>();
  List<ComposerModelOption> _catalogModels = const <ComposerModelOption>[];
  bool _catalogRequested = false;
  int _catalogLoadSeq = 0;
  String? _draftScrollScopeKey;
  bool _manualReconnecting = false;

  Future<void> _loadModelCatalog(SessionWorkspaceController controller) async {
    final seq = ++_catalogLoadSeq;
    try {
      final response = await controller.apiClient.get('/api/v1/models');
      final data = response.dataMap ?? const <String, dynamic>{};
      final rawItems = data['items'];
      if (rawItems is! List) return;
      final options = <ComposerModelOption>[];
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final modelId = (map['model'] ?? map['id'] ?? '').toString().trim();
        if (modelId.isEmpty) continue;
        final rawLevels = map['support_efforts'];
        final levels = rawLevels is List
            ? rawLevels
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList()
            : const <String>['off', 'low', 'medium', 'high'];
        options.add(
          ComposerModelOption(
            modelId: modelId,
            label: (map['display_name'] ?? map['name'])?.toString(),
            provider: map['provider']?.toString(),
            thinkingLevels: levels.isEmpty
                ? const <String>['off', 'low', 'medium', 'high']
                : levels,
          ),
        );
      }
      if (mounted && seq == _catalogLoadSeq) {
        setState(() => _catalogModels = options);
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
      _loading = false;
      _bindController(injected);
      if (!injected.isInitialized && !injected.isDisposed) {
        unawaited(injected.initialize());
      }
    } else {
      unawaited(_bootstrap());
    }
  }

  Future<void> _bootstrap() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _bootstrapError = null;
      });
    }
    try {
      final deps = widget.depsBuilder != null
          ? await widget.depsBuilder!(context, ref)
          : await _buildProductionDeps();
      if (!mounted) return;
      final controller = SessionWorkspaceController(deps: deps);
      _controller = controller;
      _ownsController = true;
      _bindController(controller);
      await controller.initialize();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _bootstrapError = _describeError(error);
      });
    }
  }

  Future<AppHostProfile?> _resolveHostProfile(AppServices services) async {
    final explicit = widget.hostId?.trim() ?? '';
    final hosts = ref.read(hostsNotifierProvider).hosts;
    if (explicit.isNotEmpty) {
      for (final item in hosts) {
        if (item.hostId == explicit) return item;
      }
      try {
        final row = await HostProfileRepository(services.db).getHost(explicit);
        if (row != null) return AppHostProfile.fromRow(row);
      } catch (_) {}
      return null;
    }
    if (hosts.isNotEmpty) return hosts.first;
    return null;
  }

  Future<SessionWorkspaceDeps> _buildProductionDeps() async {
    final services = ref.read(appServicesProvider);
    final host = await _resolveHostProfile(services);
    if (host == null) {
      final explicit = widget.hostId?.trim() ?? '';
      throw StateError(
        explicit.isNotEmpty
            ? L10n.current.hostDetailNotFound
            : L10n.current.routeAddHostFirst,
      );
    }
    final baseUrl = host.preferredBaseUrl ?? '';
    if (baseUrl.isEmpty) throw StateError(L10n.current.routeHostNoAddress);
    final owner = services.ownerUserKeyFor(host.hostId);
    await services.readAccessToken(host.hostId);
    services.configureHost(host);

    if (!services.enableNetworkIO) {
      return SessionWorkspaceDeps(
        db: services.db,
        hostId: host.hostId,
        baseUrl: baseUrl,
        mode: host.mode.wireValue,
        ownerUserKey: owner,
        workspaceId: widget.workspaceId,
        commandPort: ref.read(commandPortForHostProvider(host.hostId)),
        apiClient: ref.read(hostApiClientForHostProvider(host.hostId)),
        sessionId: widget.sessionId,
        draftUlid: widget.draftUlid,
        initialAgentId: widget.agentId,
        enableNetworkIO: services.enableNetworkIO,
        initialTitle: widget.initialTitle,
        projectName: widget.projectName,
        userId: owner,
        userName: L10n.current.routeSelfName,
        tokenProvider: () => services.tokenFor(host.hostId) ?? '',
        loadTurns: (_, _) async => const <Map<String, dynamic>>[],
        enableRealtime: false,
        enableAttachments: false,
      );
    }

    final runtime = await services.runtimeManager.acquire(
      config: HostRuntimeConfig(
        hostId: host.hostId,
        mode: host.mode.wireValue,
        baseUrl: baseUrl,
        ownerUserKey: owner,
      ),
      tokenProvider: () => services.tokenFor(host.hostId) ?? '',
      onAuthRefresh: () => services.refreshHostToken(host.hostId),
    );
    await runtime.start();
    return SessionWorkspaceDeps(
      db: services.db,
      hostId: host.hostId,
      baseUrl: baseUrl,
      mode: host.mode.wireValue,
      ownerUserKey: owner,
      workspaceId: widget.workspaceId,
      commandPort: runtime.commandPort,
      apiClient: runtime.apiClient,
      sessionId: widget.sessionId,
      draftUlid: widget.draftUlid,
      initialAgentId: widget.agentId,
      enableNetworkIO: services.enableNetworkIO,
      initialTitle: widget.initialTitle,
      projectName: widget.projectName,
      userId: owner,
      userName: L10n.current.routeSelfName,
      tokenProvider: () => services.tokenFor(host.hostId) ?? '',
      runtime: runtime,
      enableRealtime: true,
      enableAttachments: true,
    );
  }

  void _bindController(SessionWorkspaceController controller) {
    controller.onSessionCreated = (sessionId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onSessionCreated?.call(sessionId);
      });
    };
    controller.onNotice = (message) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final draft = _controller?.draftController;
      if (draft != null && !draft.isDisposed) {
        unawaited(draft.flush());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    controller?.onNotice = null;
    controller?.onSessionCreated = null;
    if (_ownsController && controller != null && !controller.isDisposed) {
      controller.dispose();
    }
    _controller = null;
    super.dispose();
  }

  String _describeError(Object error) {
    if (error is CommandException) {
      return error.message.trim().isEmpty
          ? L10n.current.routeRequestFailed
          : error.message.trim();
    }
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    if (text.startsWith('Bad state: ')) {
      return text.substring('Bad state: '.length);
    }
    return text.isEmpty ? L10n.current.routeLoadFailedRetry : text;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    ref.listen<int>(modelCatalogEpochProvider, (previous, next) {
      if (previous == next) return;
      final controller = _controller;
      if (controller != null && !controller.isDisposed) {
        unawaited(_loadModelCatalog(controller));
      }
    });
    if (_loading) {
      return _buildLoadingSkeleton(context);
    }
    if (_bootstrapError != null) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: Text(L10n.of(context).routeSessionTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 36,
                  color: tokens.textTertiary,
                ),
                const SizedBox(height: 10),
                Text(
                  _bootstrapError!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: tokens.textSecondary),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _bootstrap,
                  child: Text(L10n.of(context).commonRetry),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return _buildWorkspace(context, controller);
      },
    );
  }

  Widget _buildWorkspace(
    BuildContext context,
    SessionWorkspaceController controller,
  ) {
    final tokens = KimiTokens.of(context);
    if (!controller.isInitialized &&
        controller.isInitializing &&
        controller.draftController == null) {
      return _buildLoadingSkeleton(context);
    }
    if (controller.draftController == null && controller.errorMessage != null) {
      return Scaffold(
        backgroundColor: tokens.bgCanvas,
        appBar: AppBar(title: Text(L10n.of(context).routeSessionTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              controller.errorMessage!,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840;
    final preview = wide ? controller.previewController : null;
    return Scaffold(
      backgroundColor: kimiChatCanvasColor(context),
      body: SafeArea(
        child: Column(
          children: [
            if (controller.sessionId != null && controller.sideChats.isNotEmpty)
              SideChatTabs(
                sideChats: controller.sideChats,
                activeAgentId: controller.activeAgentId,
                mainTitle: L10n.of(context).routeMainConversationTitle,
                onSelectAgent: (agentId) {
                  unawaited(controller.switchAgent(agentId));
                },
                onNewSideChat: () {
                  unawaited(controller.createSideChat());
                },
                onCloseAgent: (agentId) async {
                  await controller.closeSideChat(agentId);
                  return null;
                },
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _buildChatDetail(context, controller)),
                  if (preview != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      width: width * 0.42,
                      child: Material(
                        elevation: 8,
                        color: tokens.bgElevated,
                        child: CodexPreviewSidebar(
                          controller: preview,
                          onClose: controller.closePreview,
                          initialWidth: width * 0.42,
                          minWidth: 320,
                          maxWidth: 720,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _manualReconnectSession(
    SessionWorkspaceController controller,
  ) async {
    if (_manualReconnecting) return;
    final hostId = controller.deps.hostId.trim().isNotEmpty
        ? controller.deps.hostId
        : (widget.hostId ?? '').trim();
    if (hostId.isEmpty) return;
    setState(() => _manualReconnecting = true);
    try {
      final services = ref.read(appServicesProvider);
      // 先确保内存 token 已从安全存储回填，再触发 socket 立即重连与 HTTP 探活。
      await services.readAccessToken(hostId);
      await services.reconnectHostNow(
        hostId,
        host: ref.read(hostProfileProvider(hostId)),
      );
    } catch (_) {
      // 探活/重连失败由连接快照如实反馈，允许用户再次点击重连。
    } finally {
      if (mounted) {
        setState(() => _manualReconnecting = false);
        if (!controller.isDisposed) {
          unawaited(controller.refreshHistory());
        }
      }
    }
  }

  Widget _buildChatDetail(
    BuildContext context,
    SessionWorkspaceController controller,
  ) {
    _scheduleModelCatalogLoad();
    controller.ensureScopedComposerConfigLoaded();
    final state = controller.state;
    final sid = controller.sessionId;
    final draft = controller.draftController;
    final connection = controller.connection;
    if (_manualReconnecting && (connection?.isOnline ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _manualReconnecting = false);
      });
    }
    ConnectionBannerData? banner;
    if (_manualReconnecting) {
      banner = const ConnectionBannerData.reconnecting();
    } else if (connection != null && !connection.isOnline) {
      if (connection.phase == ConnectionPhase.offline ||
          connection.phase == ConnectionPhase.disconnected) {
        banner = const ConnectionBannerData.offline();
      } else {
        banner = const ConnectionBannerData.reconnecting();
      }
    }
    final onlineMembers = <PresenceMember>[
      for (final editor in controller.onlineEditors)
        PresenceMember(
          userId: editor.userId,
          name: editor.name,
          color: Color(editor.colorValue),
          isTyping: editor.isTyping,
          cursorLabel: editor.isTyping ? L10n.of(context).compTyping : null,
        ),
    ];
    final resolvedHostId = controller.deps.hostId.isNotEmpty
        ? controller.deps.hostId
        : (widget.hostId?.trim() ?? '');
    ChatScrollPositionStore? scrollStore;
    String? scrollScope;
    try {
      scrollStore = ref.watch(
        chatScrollPositionStoreForHostProvider(resolvedHostId),
      );
      final sessionKey =
          sid ??
          widget.sessionId ??
          controller.draftUlid ??
          widget.draftUlid ??
          'new';
      scrollScope = '$resolvedHostId|$sessionKey|${controller.activeAgentId}';
      if (sid == null) {
        _draftScrollScopeKey = scrollScope;
      } else if (_draftScrollScopeKey != null &&
          _draftScrollScopeKey != scrollScope) {
        final draftScope = _draftScrollScopeKey!;
        _draftScrollScopeKey = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(scrollStore!.migrate(draftScope, scrollScope!));
        });
      }
    } catch (_) {
      scrollStore = null;
      scrollScope = null;
    }
    return ChatDetailPage(
      hostId: resolvedHostId.isEmpty ? null : resolvedHostId,
      sessionId: sid ?? 'new',
      title: controller.title,
      projectName: widget.projectName ?? controller.projectName,
      workspaceId: controller.workspaceId,
      permissionMode: state.permissionMode,
      modelLabel: state.model,
      isDraftNew: controller.isNewDraft,
      state: state,
      commandPort: controller.commandPort,
      onlineMembers: onlineMembers.isEmpty ? null : onlineMembers,
      connectionBanner: banner,
      onReconnect: () => unawaited(_manualReconnectSession(controller)),
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      onPermissionModeChanged: (mode) {
        unawaited(
          controller.updatePermissionMode(mode).catchError((Object error) {
            _showSnack(
              L10n.current.routePermissionModeFailed(_describeError(error)),
            );
          }),
        );
      },
      inheritedPermissionMode: controller.scopedDefaultPermission,
      permissionScopeValues: controller.scopedPermissionMap,
      onScopedPermissionModeChanged: (scope, mode) =>
          controller.setScopedPermissionMode(
            scope: ComposerConfigScopeLabels.fromName(scope),
            mode: mode,
          ),
      onClearPermissionScope: (scope) =>
          controller.clearScopedPermissionOverride(
            ComposerConfigScopeLabels.fromName(scope),
          ),
      onModelThinkingChanged: (selection) {
        unawaited(
          controller
              .updateModelThinking(
                modelId: selection.modelId,
                thinking: selection.thinking,
              )
              .catchError((Object error) {
                _showSnack(
                  L10n.current.routeUpdateModelFailed(_describeError(error)),
                );
              }),
        );
      },
      onSwarmModeChanged: (enabled) {
        unawaited(
          controller.setSwarmModeEnabled(enabled).catchError((Object _) {}),
        );
      },
      onTowerModeChanged: (enabled) {
        unawaited(
          controller.setTowerModeEnabled(enabled).catchError((Object _) {}),
        );
      },
      onGoalControl: (action) {
        unawaited(
          controller.controlGoal(action).catchError((Object error) {
            _showSnack(
              L10n.current.routeGoalActionFailed(_describeError(error)),
            );
          }),
        );
      },
      onLoadContextItems: controller.loadContextItems,
      onLoadContextSummary: controller.loadContextSummary,
      onRespondInteraction: controller.respondInteraction,
      onOpenQueue: () => unawaited(_openQueue(context, controller)),
      onWithdrawPrompt: (promptId) =>
          unawaited(_withdrawQueuedPromptFromTimeline(controller, promptId)),
      onRefreshHistory: () => unawaited(controller.refreshHistory()),
      onLoadOlderHistory: () => controller.loadOlderHistory(),
      onRefreshRequested: () => unawaited(controller.refreshHistory()),
      onStop: (scope, includeBackground) async {
        final sessionId = controller.sessionId;
        if (sessionId == null) return null;
        final result = await controller.commandPort.stopSession(
          StopInput(
            sessionId: sessionId,
            scope: scope,
            includeBackground: includeBackground,
            includeGatewayOutbox: scope == StopScope.allPending,
          ),
        );
        unawaited(controller.refreshHistory());
        return result;
      },
      onPin: () => unawaited(_togglePin(controller)),
      onRename: () => unawaited(_renameSession(controller)),
      onForkSession: () => unawaited(_forkSession(controller)),
      onSideChat: () => unawaited(controller.createSideChat()),
      onArchive: () => unawaited(_archiveSession(controller, restore: false)),
      onRestore: () => unawaited(_archiveSession(controller, restore: true)),
      onDelete: () => unawaited(_deleteSession(controller)),
      onForkFromTurn: (turnId) =>
          unawaited(_forkSession(controller, turnId: turnId)),
      onUndoFromTurn: (turnId) => unawaited(_undoFromTurn(controller, turnId)),
      isHistoryLoading: controller.isInitialHistoryLoading,
      historyLoadError: controller.initialHistoryError,
      onRetryHistoryLoad: () => unawaited(controller.retryInitialHistory()),
      onOpenLogin: controller.initialHistoryNeedsLogin
          ? () => _openLogin(context, controller)
          : null,
      onOpenOptions: () => unawaited(_openOptionsSheet(controller)),
      composer: draft == null
          ? null
          : _buildComposer(context, controller, draft, state),
      scrollPositionStore: scrollStore,
      scrollPositionScopeKey: scrollScope,
      swarmActiveCount: controller.swarmActiveCount,
      swarmController: controller.swarmController,
      onOpenSwarm: () => unawaited(_openSwarm(context, controller)),
      onStopBackgroundTask: (taskId) async {
        await controller.swarmController?.stopTask(taskId);
      },
      sessionWritable: controller.sessionWritable,
      sessionLockHolderName: controller.sessionLockHolderName,
      onRefreshSessionAccess: () {
        unawaited(controller.refreshSessionAccess(force: true));
      },
      onTakeoverSession: (mode) async {
        final ok = await controller.requestTakeover(mode: mode);
        if (!mounted) return ok;
        final l10n = L10n.current;
        final outcome = controller.lastTakeoverOutcome;
        if (ok) {
          _showSnack(l10n.sessionLockTakenOver);
        } else if (outcome?.status == 'declined') {
          _showSnack(l10n.sessionLockTakeoverDeclined);
        } else if (outcome?.status == 'timeout') {
          _showSnack(l10n.sessionLockTakeoverTimeout);
        } else {
          _showSnack(l10n.sessionLockTakeoverFailed);
        }
        return ok;
      },
    );
  }

  void _openLogin(BuildContext context, SessionWorkspaceController controller) {
    final params = <String, String>{
      if (controller.deps.hostId.isNotEmpty) 'hostId': controller.deps.hostId,
      if (controller.deps.baseUrl.isNotEmpty)
        'baseUrl': controller.deps.baseUrl,
    };
    context.push(
      Uri(
        path: '/login',
        queryParameters: params.isEmpty ? null : params,
      ).toString(),
    );
  }

  List<ComposerModelOption> _mergedModelOptions(String currentModel) {
    final merged = <ComposerModelOption>[..._catalogModels];
    if (currentModel.isNotEmpty &&
        !merged.any((option) => option.modelId == currentModel)) {
      merged.insert(0, ComposerModelOption(modelId: currentModel));
    }
    return merged;
  }

  void _scheduleModelCatalogLoad() {
    if (_catalogRequested) return;
    bool enableNetwork = false;
    try {
      enableNetwork = ref.read(appServicesProvider).enableNetworkIO;
    } catch (_) {
      enableNetwork = false;
    }
    if (!enableNetwork) return;
    _catalogRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _controller == null || _controller!.isDisposed) return;
      unawaited(_loadModelCatalog(_controller!));
    });
  }

  Widget _buildComposer(
    BuildContext context,
    SessionWorkspaceController controller,
    ComposerDraftController draft,
    ConversationState state,
  ) {
    controller.ensureScopedComposerConfigLoaded();
    final sid = controller.sessionId;
    final model = state.model?.trim() ?? '';
    final usage = contextUsageFromState(state);
    return ComposerBar(
      key: _composerKey,
      draftController: draft,
      mentionDataSource: HostMentionDataSource(
        client: controller.apiClient,
        sessionIdProvider: () => controller.sessionId,
      ),
      onSubmit: controller.submitPrompt,
      onBuiltinAction: controller.submitBuiltinAction,
      armedWorkMode: controller.armedWorkMode,
      onSelectWorkMode: controller.selectWorkMode,
      onClearWorkMode: (mode) => controller.setArmedWorkMode(null),
      onSubmitWorkMode: controller.submitArmedWorkMode,
      onStop: () {
        if (sid == null) return;
        unawaited(
          controller.commandPort
              .stopSession(
                StopInput(
                  sessionId: sid,
                  scope: StopScope.allPending,
                  includeGatewayOutbox: true,
                ),
              )
              .then<void>((_) {}, onError: (Object _, StackTrace _) {})
              .whenComplete(() => controller.refreshHistory()),
        );
      },
      isSessionBusy: state.isAgentRunning || state.activeRunningTurn != null,
      currentModel: (state.model != null && state.model!.trim().isNotEmpty)
          ? state.model
          : controller.scopedDefaultModel,
      currentThinking:
          (state.thinking != null && state.thinking!.trim().isNotEmpty)
          ? state.thinking
          : controller.scopedDefaultThinking,
      models: _mergedModelOptions(model),
      onlineEditors: controller.onlineEditors,
      onCursorSelectionChanged: controller.updateLocalCursor,
      onRetryUploadAttachment: (attId) =>
          unawaited(controller.retryUpload(attId)),
      modelScopePickerEnabled: true,
      modelScopeValues: <String, composer_models.ModelThinkingSelection>{
        for (final e in controller.scopedModelMap.entries)
          if (e.value != null && e.value!.isNotEmpty)
            e.key.name: composer_models.ModelThinkingSelection(
              modelId: e.value!,
              thinking: controller.scopedThinkingMap[e.key] ?? 'medium',
            ),
      },
      modelScopeHasOverride: controller.modelScopeHasOverride,
      modelScopeInheritedFrom: controller.modelScopeInheritedFrom,
      onClearModelScope: (scope) {
        unawaited(
          controller.clearScopedModelOverride(
            ComposerConfigScopeLabels.fromName(scope),
          ),
        );
      },
      onModelThinkingChanged: (selection) {
        unawaited(
          controller
              .setScopedModelThinking(
                scope: ComposerConfigScopeLabels.fromName(selection.scope),
                modelId: selection.modelId,
                thinking: selection.thinking,
              )
              .catchError((Object _) {}),
        );
      },
      contextIndicator: ContextUsageRing(
        usage: usage,
        onTap: () => _openContextSheet(context, controller, state),
      ),
    );
  }

  void _openContextSheet(
    BuildContext context,
    SessionWorkspaceController controller,
    ConversationState state,
  ) {
    final sid = controller.sessionId;
    Future<CompactAck> compact(String? instruction) async {
      if (sid == null) {
        return const CompactAck(acceptedAs: 'compact', promptId: '');
      }
      final ack = await controller.commandPort.compact(
        sessionId: sid,
        instruction: instruction,
        promptId: Ulid().toString(),
        idempotencyKey: Ulid().toString(),
      );
      unawaited(controller.refreshHistory());
      return ack;
    }

    showContextUsageSheet(
      context,
      usage: contextUsageFromState(state),
      loadContextUsage: controller.loadContextSummary,
      loadContextItems: controller.loadContextItems,
      onCompact: compact,
      onRefreshUsage: () => unawaited(controller.refreshHistory()),
      compacting: state.compacting,
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Scaffold(
      key: const ValueKey('workspace-loading-skeleton'),
      backgroundColor: tokens.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final bubbleMax = constraints.maxWidth - 32;
                      const specs = <(bool, double, double)>[
                        (false, 0.62, 64),
                        (true, 0.48, 60),
                        (false, 0.78, 84),
                        (true, 0.56, 64),
                        (false, 0.70, 72),
                      ];
                      return SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final spec in specs)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Align(
                                  alignment: spec.$1
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    width: bubbleMax * spec.$2,
                                    height: spec.$3,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: tokens.bgElevated,
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          height: 10,
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: tokens.borderSubtle,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        FractionallySizedBox(
                                          widthFactor: 0.62,
                                          child: Container(
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: tokens.borderSubtle,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Container(
                height: 132,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: tokens.bgElevated,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 10,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: tokens.borderSubtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.55,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: tokens.borderSubtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          height: 10,
                          width: 96,
                          decoration: BoxDecoration(
                            color: tokens.borderSubtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: tokens.borderSubtle,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOptionsSheet(SessionWorkspaceController controller) async {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final state = controller.state;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: tokens.bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) {
        final height = MediaQuery.sizeOf(sheetContext).height;
        Widget row({
          required String id,
          required Key rowKey,
          required IconData icon,
          required String title,
          String? trailingText,
          bool danger = false,
        }) {
          return KeyedSubtree(
            key: rowKey,
            child: MuseMenuRow(
              icon: icon,
              title: title,
              trailingText: trailingText,
              showChevron: false,
              iconColor: danger ? tokens.danger : null,
              textColor: danger ? tokens.danger : null,
              onTap: () => Navigator.of(sheetContext).pop(id),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.86),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tokens.borderStrong,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Text(
                    l10n.sessionOptionsTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        row(
                          id: 'pin',
                          rowKey: const ValueKey('workspace-pin-action'),
                          icon: Icons.push_pin_outlined,
                          title: l10n.sessionOptionsPin,
                        ),
                        row(
                          id: 'rename',
                          rowKey: const ValueKey('workspace-rename-action'),
                          icon: Icons.edit_outlined,
                          title: l10n.sessionOptionsRename,
                        ),
                        row(
                          id: 'fork',
                          rowKey: const ValueKey('workspace-fork-action'),
                          icon: Icons.fork_right,
                          title: l10n.sessionOptionsFork,
                        ),
                        row(
                          id: 'side-chat',
                          rowKey: const ValueKey('workspace-side-chat-action'),
                          icon: Icons.chat_bubble_outline,
                          title: l10n.workspaceSideChatAction,
                        ),
                        const MuseRowDivider(),
                        row(
                          id: 'queue',
                          rowKey: const ValueKey('workspace-queue-action'),
                          icon: Icons.queue_outlined,
                          title: l10n.routeToolQueue,
                          trailingText: state.queue.queued.isEmpty
                              ? null
                              : '${state.queue.queued.length}',
                        ),
                        row(
                          id: 'swarm',
                          rowKey: const ValueKey('workspace-swarm-action'),
                          icon: Icons.account_tree_outlined,
                          title: l10n.routeToolSubtasks,
                          trailingText: controller.swarmActiveCount == 0
                              ? null
                              : '${controller.swarmActiveCount}',
                        ),
                        if (controller.canUseAcl)
                          row(
                            id: 'acl',
                            rowKey: const ValueKey('workspace-acl-action'),
                            icon: Icons.group_outlined,
                            title: l10n.workspaceMembersAcl,
                          ),
                        row(
                          id: 'preview',
                          rowKey: const ValueKey('workspace-preview-action'),
                          icon: Icons.description_outlined,
                          title: l10n.routeToolPreview,
                        ),
                        const MuseRowDivider(),
                        row(
                          id: 'attach',
                          rowKey: const Key('composer-menu-add'),
                          icon: Icons.image_outlined,
                          title: l10n.workspaceAttachmentsAction,
                        ),
                        const MuseRowDivider(),
                        row(
                          id: 'archive',
                          rowKey: const ValueKey('workspace-archive-action'),
                          icon: Icons.inventory_2_outlined,
                          title: l10n.sessionOptionsArchive,
                        ),
                        row(
                          id: 'delete',
                          rowKey: const ValueKey('workspace-delete-action'),
                          icon: Icons.delete_outline,
                          title: l10n.sessionOptionsDelete,
                          danger: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'pin':
        await _togglePin(controller);
        break;
      case 'rename':
        await _renameSession(controller);
        break;
      case 'fork':
        await _forkSession(controller);
        break;
      case 'side-chat':
        await controller.createSideChat();
        break;
      case 'queue':
        await _openQueue(context, controller);
        break;
      case 'swarm':
        await _openSwarm(context, controller);
        break;
      case 'acl':
        await _openAcl(context, controller);
        break;
      case 'preview':
        await _openPreviewPicker(context, controller);
        break;
      case 'attach':
        await _composerKey.currentState?.openAddSheet();
        break;
      case 'archive':
        await _archiveSession(controller, restore: false);
        break;
      case 'delete':
        await _deleteSession(controller);
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // 工具条动作
  // ---------------------------------------------------------------------------

  Future<void> _openQueue(
    BuildContext context,
    SessionWorkspaceController controller,
  ) async {
    final state = controller.state;
    final queueController = QueuePanelController(
      initialSnapshot: state.queue,
      queueStream: controller.queueStream,
      commandPort: controller.commandPort,
      sessionId: controller.sessionId ?? '',
      agentId: controller.activeAgentId,
      baseQueueRevProvider: () {
        final raw = controller.state.queue.raw;
        final rawRev = raw['queue_rev'] ?? raw['base_queue_rev'];
        return rawRev is int ? rawRev : int.tryParse('${rawRev ?? ''}') ?? 0;
      },
      onReloadQueue: () => controller.reloadQueue(),
      onPromptsWithdrawn: (texts) =>
          _restoreWithdrawnTextsToComposer(controller, texts),
    );
    unawaited(queueController.reload());
    try {
      await showQueueSheet(context, controller: queueController);
    } finally {
      queueController.dispose();
    }
  }

  void _restoreWithdrawnTextsToComposer(
    SessionWorkspaceController controller,
    List<String> texts,
  ) {
    final draft = controller.draftController;
    if (draft == null) return;
    final nextText = mergeWithdrawnTextsIntoDraft(draft.displayText, texts);
    if (nextText == draft.displayText) return;
    draft.applyDisplayEdit(
      nextText,
      baseOffset: nextText.length,
      extentOffset: nextText.length,
      notify: true,
    );
    unawaited(draft.flush());
  }

  Future<void> _withdrawQueuedPromptFromTimeline(
    SessionWorkspaceController controller,
    String promptId,
  ) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    String? text;
    for (final item in controller.state.queue.queued) {
      if (item.promptId == promptId) {
        text = item.textPreview;
        break;
      }
    }
    text ??= controller.state.optimisticOf(promptId)?.text;
    try {
      final ok = await controller.commandPort.abortQueuedPrompt(
        sessionId: sid,
        promptId: promptId,
        agentId: controller.activeAgentId,
      );
      if (!mounted) return;
      if (ok && text != null && text.trim().isNotEmpty) {
        _restoreWithdrawnTextsToComposer(controller, <String>[text]);
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(L10n.current.queueErrorWithdrawFailed);
    }
  }

  Future<void> _openSwarm(
    BuildContext context,
    SessionWorkspaceController controller,
  ) async {
    final swarm = controller.swarmController;
    await showGentleSheet<void>(
      context,
      titleRow: Text(L10n.of(context).routeToolSubtasks),
      child: SizedBox(
        height: 380,
        child: swarm == null
            ? const SwarmPanel()
            : SwarmPanel(
                controller: swarm,
                onOpenTaskDetail: (task) {
                  Navigator.of(context).maybePop();
                  Navigator.of(context, rootNavigator: true).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => SubAgentDetailPage(
                        controller: swarm,
                        taskId: task.taskId,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _openAcl(
    BuildContext context,
    SessionWorkspaceController controller,
  ) async {
    final sid = controller.sessionId;
    if (sid == null) {
      _showSnack(L10n.of(context).routeSendFirstBeforeCreate);
      return;
    }
    await showSessionAclSheet(
      context,
      api: HttpSessionAclApi(client: controller.apiClient),
      sessionId: sid,
      canManage: null,
    );
  }

  List<String> _extractPreviewPaths(ConversationState state) {
    final texts = <String>[];
    for (final turn in state.turns) {
      for (final item in turn.items) {
        if (item is AssistantMessageItem) texts.add(item.text);
        if (item is UserMessageItem) texts.add(item.text);
        if (item is ReasoningItem) texts.add(item.text);
        if (item is ModelContextItem) {
          final path = item.path;
          if (path != null && path.isNotEmpty) texts.add(path);
          texts.add(item.text);
        }
        if (item is ToolCallItem) {
          texts.add(item.inputText);
          texts.add(item.output);
        }
      }
    }
    final seen = <String>{};
    final paths = <String>[];
    final pattern = RegExp(r'`([^`\n]{1,200})`');
    for (final text in texts) {
      if (text.isEmpty) continue;
      for (final match in pattern.allMatches(text)) {
        final candidate = (match.group(1) ?? '').trim();
        if (candidate.isEmpty) continue;
        if (!candidate.contains('/') &&
            !candidate.contains('.') &&
            !candidate.startsWith('src')) {
          continue;
        }
        if (candidate.contains('://') || candidate.contains(' ')) continue;
        if (seen.add(candidate)) paths.add(candidate);
        if (paths.length >= 8) return paths;
      }
    }
    return paths;
  }

  Future<void> _openPreviewPicker(
    BuildContext context,
    SessionWorkspaceController controller,
  ) async {
    final candidates = _extractPreviewPaths(controller.state);
    final textController = TextEditingController();
    final chosen = await showGentleSheet<String>(
      context,
      titleRow: Text(L10n.of(context).routeToolPreview),
      child: Builder(
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (candidates.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final path in candidates)
                      ActionChip(
                        label: Text(
                          path.split('/').isEmpty ? path : path.split('/').last,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => Navigator.of(sheetContext).pop(path),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const ValueKey('preview-path-field'),
                controller: textController,
                decoration: InputDecoration(
                  hintText: L10n.of(context).routePreviewPathHint,
                ),
                onSubmitted: (value) {
                  final trimmed = value.trim();
                  if (trimmed.isNotEmpty) {
                    Navigator.of(sheetContext).pop(trimmed);
                  }
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('preview-open-button'),
                onPressed: () {
                  final trimmed = textController.text.trim();
                  if (trimmed.isNotEmpty) {
                    Navigator.of(sheetContext).pop(trimmed);
                  }
                },
                child: Text(L10n.of(context).routeOpenPreview),
              ),
            ],
          );
        },
      ),
    );
    textController.dispose();
    if (chosen == null || chosen.isEmpty || !context.mounted) return;
    await _openPreview(context, controller, chosen);
  }

  Future<void> _openPreview(
    BuildContext context,
    SessionWorkspaceController controller,
    String path,
  ) async {
    final sid = controller.sessionId;
    final target = sid != null
        ? PreviewTargets.forSessionFile(sid, path)
        : PreviewTargets.forWorkspaceFile(controller.workspaceId, path);
    final api = HttpPreviewApiClient(
      hostApiClient: controller.apiClient,
      baseUrl: controller.deps.baseUrl,
    );
    final previewController = PreviewSessionController(
      initialTarget: target,
      api: api,
      previewBaseUrl: controller.deps.baseUrl,
    );
    final wide = MediaQuery.sizeOf(context).width >= 840;
    controller.setPreviewController(previewController);
    if (!wide && mounted) {
      await Navigator.of(context, rootNavigator: true).push<void>(
        PreviewPage.route(
          controller: previewController,
          onClose: () {
            Navigator.of(context, rootNavigator: true).maybePop();
            controller.closePreview();
          },
        ),
      );
      if (controller.previewController == previewController) {
        controller.closePreview();
      }
    }
  }

  Future<void> _togglePin(SessionWorkspaceController controller) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    final next = !_pinned;
    try {
      await controller.commandPort.setPin(sessionId: sid, pinned: next);
      if (mounted) setState(() => _pinned = next);
      final l10n = L10n.current;
      _showSnack(next ? l10n.routePinned : l10n.routeUnpinned);
    } catch (error) {
      _showSnack(L10n.current.routeActionFailed(_describeError(error)));
    }
  }

  Future<void> _renameSession(SessionWorkspaceController controller) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    final textController = TextEditingController(text: controller.title);
    final nextTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(L10n.of(context).routeRenameSessionTitle),
        content: TextField(
          key: const ValueKey('rename-session-field'),
          controller: textController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: L10n.of(dialogContext).routeSessionNameHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(L10n.of(dialogContext).commonCancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(textController.text.trim()),
            child: Text(L10n.of(dialogContext).commonSave),
          ),
        ],
      ),
      useRootNavigator: true,
    );
    textController.dispose();
    if (nextTitle == null || nextTitle.isEmpty || !mounted) return;
    try {
      await controller.commandPort.renameSession(
        sessionId: sid,
        title: nextTitle,
        idempotencyKey: Ulid().toString(),
      );
      controller.setTitle(nextTitle);
      _showSnack(L10n.current.routeRenamed);
    } catch (error) {
      _showSnack(L10n.current.routeRenameFailed(_describeError(error)));
    }
  }

  Future<void> _forkSession(
    SessionWorkspaceController controller, {
    String? turnId,
  }) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    try {
      final result = await controller.commandPort.forkSession(
        ForkInput(
          sessionId: sid,
          mode: turnId == null ? ForkMode.clone : ForkMode.forkAfter,
          turnId: turnId,
          idempotencyKey: Ulid().toString(),
        ),
      );
      if (!mounted) return;
      if (result.sessionId.isNotEmpty) {
        widget.onOpenSession?.call(result.sessionId);
      } else {
        _showSnack(L10n.current.routeForkSubmitted);
      }
    } catch (error) {
      _showSnack(L10n.current.routeForkFailed(_describeError(error)));
    }
  }

  Future<void> _undoFromTurn(
    SessionWorkspaceController controller,
    String turnId,
  ) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    try {
      await controller.commandPort.undo(
        sessionId: sid,
        turnId: turnId,
        agentId: controller.activeAgentId,
        idempotencyKey: Ulid().toString(),
      );
      await controller.refreshHistory();
    } catch (error) {
      _showSnack(L10n.current.routeUndoFailed(_describeError(error)));
    }
  }

  Future<void> _archiveSession(
    SessionWorkspaceController controller, {
    required bool restore,
  }) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    try {
      if (restore) {
        await controller.commandPort.restoreSession(sid);
      } else {
        await controller.commandPort.archiveSession(sid);
      }
      if (!mounted) return;
      final l10n = L10n.of(context);
      _showSnack(
        restore ? l10n.routeSessionRestored : l10n.routeSessionArchived,
      );
      widget.onBack?.call();
    } catch (error) {
      _showSnack(L10n.of(context).routeActionFailed(_describeError(error)));
    }
  }

  Future<void> _deleteSession(SessionWorkspaceController controller) async {
    final sid = controller.sessionId;
    if (sid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(L10n.of(dialogContext).routeDeleteSessionTitle),
        content: Text(L10n.of(dialogContext).routeDeleteSessionBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(L10n.of(dialogContext).commonCancel),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-session'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(L10n.of(dialogContext).commonDelete),
          ),
        ],
      ),
      useRootNavigator: true,
    );
    if (confirmed != true || !mounted) return;
    try {
      await controller.commandPort.deleteSession(sid);
      if (!mounted) return;
      _showSnack(L10n.current.routeSessionDeleted);
      widget.onBack?.call();
    } catch (error) {
      _showSnack(L10n.current.routeDeleteFailed(_describeError(error)));
    }
  }
}
