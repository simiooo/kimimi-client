import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show RenderViewport, ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/minimum_visible.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';
import '../../notifications/application/focused_session_provider.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../sessions/domain/session_models.dart';
import '../../sessions/presentation/kimi_lucide_icons.dart';
import '../../sessions/presentation/session_options_sheet.dart';
import '../../swarm/application/swarm_controller.dart';
import '../../composer/domain/composer_config_scope.dart';
import '../../swarm/domain/swarm_task_item.dart';
import '../domain/conversation_domain.dart';
import '../data/chat_scroll_position_store.dart';
import '../domain/json_read.dart';
import 'chat_anchor_scroll_controller.dart';
import 'chat_context_usage_sheet.dart';
import 'chat_fallback_composer.dart';
import 'chat_interaction_cards.dart';
import 'chat_model_picker_sheet.dart';
import 'chat_models.dart';
import 'chat_header_thinking.dart';
import 'chat_status_widgets.dart';
import 'chat_goal_floating.dart';
import 'chat_mode_floating.dart';
import 'chat_todo_floating.dart';
import 'session_access_banner.dart';
import 'chat_bubble_attachments.dart' show BubbleAttachmentMetaLoader;
import 'chat_markdown_image.dart' show ChatImageBytesLoader;
import 'chat_timeline.dart';
import 'chat_view_controller.dart';
import 'chat_work_activity.dart';
import 'detail/chat_command_actions.dart';
import 'detail/chat_detail_sheets.dart';
import 'detail/chat_floating_scroll_thumb.dart';
import 'detail/chat_history_assembler.dart';
import 'detail/chat_history_states.dart';
import 'detail/chat_notice_presenter.dart';
import 'turn_file_changes_card.dart';

/// 停止会话回调：返回 `StopResult`（可为 null）以驱动 outbox 未投递提示。
typedef ChatStopCallback = Future<StopResult?> Function(
  StopScope scope,
  bool includeBackground,
);

/// 会话详情核心页面（官方 Kimi App 风格 + 默认全折叠流式渲染）。
class ChatDetailPage extends StatefulWidget {
  const ChatDetailPage({
    super.key,
    this.hostId,
    required this.sessionId,
    this.title = '',
    this.projectName,
    this.workspaceId,
    this.permissionMode,
    this.inheritedPermissionMode,
    this.permissionScopeValues,
    this.onScopedPermissionModeChanged,
    this.onClearPermissionScope,
    this.modelLabel,
    this.isDraftNew = false,
    this.state = const ConversationState(),
    this.stateStream,
    this.controller,
    this.composer,
    this.locale = 'zh',
    this.activityRunFolding = true,
    this.connectionBanner,
    this.onlineMembers,
    this.modelOptions,
    this.onBack,
    this.onPermissionModeChanged,
    this.onOpenOptions,
    this.onPin,
    this.onRename,
    this.onForkSession,
    this.onSideChat,
    this.onArchive,
    this.onRestore,
    this.onDelete,
    this.onForkFromTurn,
    this.onUndoFromTurn,
    this.onRetryPrompt,
    this.onWithdrawPrompt,
    this.onSteerPrompt,
    this.onOpenQueue,
    this.onRetryNotice,
    this.onRefreshHistory,
    this.onLoadOlderHistory,
    this.onSendMessage,
    this.onStop,
    this.onWithdrawAllOutbox,
    this.onReconnect,
    this.onRetryNow,
    this.onGoalControl,
    this.onSwarmModeChanged,
    this.onTowerModeChanged,
    this.onRespondInteraction,
    this.onRefreshRequested,
    this.imageBytesLoader,
    this.attachmentMetaLoader,
    this.onLoadContextItems,
    this.onLoadContextSummary,
    this.onCompact,
    this.onRefreshUsage,
    this.onShowModelContextOnlyChanged,
    this.onOpenModelPicker,
    this.onModelThinkingChanged,
    this.onNoticeConsumed,
    this.commandPort,
    this.clock,
    this.isHistoryLoading = false,
    this.historyLoadError,
    this.onRetryHistoryLoad,
    this.onOpenLogin,
    this.scrollPositionStore,
    this.scrollPositionScopeKey,
    this.swarmActiveCount = 0,
    this.swarmController,
    this.backgroundBashTasks = const <BackgroundBashTaskInfo>[],
    this.onOpenSwarm,
    this.onStopBackgroundTask,
    this.sessionWritable = true,
    this.sessionLockHolderName,
    this.onTakeoverSession,
    this.onRefreshSessionAccess,
  });

  /// 显式绑定的电脑实例 ID（图片等按该实例鉴权加载）。
  final String? hostId;

  final String sessionId;

  /// 会话标题（AppBar 单行省略）。
  final String title;

  /// 副标题：当前所在项目名（如 `kimimi`）。
  final String? projectName;
  final String? workspaceId;

  /// `manual` | `yolo` | `auto`；缺省取 `state.permissionMode`。
  final String? permissionMode;
  final String? modelLabel;

  /// 新建未落会话态（空态提示文案不同）。
  final bool isDraftNew;

  /// 受控状态（无 controller/stream 时随父级 rebuild 同步更新）。
  final ConversationState state;

  /// 状态流；与 [controller] 二选一（controller 优先）。
  final Stream<ConversationState>? stateStream;

  /// 外部注入控制器（页面不负责 dispose）。
  final ChatViewController? controller;

  /// 外部正式 Composer；为空时显示内置 [FallbackComposer]。
  final Widget? composer;

  /// 时间线活动汇总/思考标题语言：`zh`（默认）或 `en`。
  final String locale;

  /// 是否开启连续工具调用汇总（官方默认开启）。
  final bool activityRunFolding;

  /// 底部弱网/离线横幅（`online` 或 null 不显示）。
  final ConnectionBannerData? connectionBanner;

  /// 在线成员（叠放头像与成员面板）；为空不显示。
  final List<PresenceMember>? onlineMembers;

  /// 可选模型列表（点击模型 pill 时弹出内置选择器）。
  final List<ModelOption>? modelOptions;

  final VoidCallback? onBack;
  final ValueChanged<String>? onPermissionModeChanged;
  final String? inheritedPermissionMode;
  final Map<ComposerConfigScope, String?>? permissionScopeValues;
  final Future<void> Function(String scope, String mode)?
  onScopedPermissionModeChanged;
  final Future<void> Function(String scope)? onClearPermissionScope;
  final VoidCallback? onOpenOptions;

  // Options 菜单各项回调。
  final VoidCallback? onPin;
  final VoidCallback? onRename;
  final VoidCallback? onForkSession;
  final VoidCallback? onSideChat;
  final VoidCallback? onArchive;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;

  final ValueChanged<String>? onForkFromTurn;
  final ValueChanged<String>? onUndoFromTurn;
  final ValueChanged<String>? onRetryPrompt;
  final ValueChanged<String>? onWithdrawPrompt;
  final ValueChanged<String>? onSteerPrompt;
  final VoidCallback? onOpenQueue;
  final ValueChanged<String>? onRetryNotice;
  final VoidCallback? onRefreshHistory;
  final Future<void> Function()? onLoadOlderHistory;
  final ValueChanged<String>? onSendMessage;

  /// 停止回调（优先于内置 `commandPort.stopSession`）。
  final ChatStopCallback? onStop;

  /// 未投递 outbox 消息「一并撤回」回调。
  final VoidCallback? onWithdrawAllOutbox;
  final VoidCallback? onReconnect;
  final VoidCallback? onRetryNow;
  final ValueChanged<String>? onGoalControl;
  final ValueChanged<bool>? onSwarmModeChanged;
  final ValueChanged<bool>? onTowerModeChanged;

  /// 审批/问答回复回调（返回幂等收敛结果）。
  final Future<InteractionReplyOutcome> Function(
    String sessionId,
    String interactionId,
    InteractionReplyInput reply,
  )?
  onRespondInteraction;

  final VoidCallback? onRefreshRequested;

  /// 上下文条目加载回调（`GET /context/items` 注入）。
  final Future<List<Map<String, dynamic>>> Function()? onLoadContextItems;
  final Future<ContextUsage> Function()? onLoadContextSummary;
  final ChatImageBytesLoader? imageBytesLoader;
  final BubbleAttachmentMetaLoader? attachmentMetaLoader;

  /// 手动压缩回调；缺省回退 `commandPort.compact`。
  final Future<CompactAck> Function(String? instruction)? onCompact;
  final VoidCallback? onRefreshUsage;
  final ValueChanged<bool>? onShowModelContextOnlyChanged;
  final VoidCallback? onOpenModelPicker;
  final ValueChanged<ModelThinkingSelection>? onModelThinkingChanged;

  /// `state.lastNotice` 展示一次性 Snackbar 后的消费回调。
  final VoidCallback? onNoticeConsumed;

  /// 可选命令端口（用于权限切换、停止、压缩等内置兜底）。
  final SessionCommandPort? commandPort;

  /// 可注入时钟（审批倒计时与重试倒计时测试用）。
  final DateTime Function()? clock;

  /// 初次加载历史消息期间显示会话骨架，避免空态闪烁。
  final bool isHistoryLoading;

  /// 初次加载失败时的用户可读错误文案；非空且无内容时渲染错误态。
  final String? historyLoadError;

  /// 错误态「重试」回调。
  final VoidCallback? onRetryHistoryLoad;

  /// 登录失效时错误态「去登录」回调；为空则不显示入口。
  final VoidCallback? onOpenLogin;

  /// 会话滚动位置存储；为空时不读写本地持久化（测试/无依赖场景）。
  final ChatScrollPositionStore? scrollPositionStore;

  /// 滚动位置隔离 scope；为空时回退到 [sessionId]。
  final String? scrollPositionScopeKey;

  /// 活跃子代理数量（由工作台传入；为 0 时回退读取 [swarmController]）。
  final int swarmActiveCount;

  /// Swarm 控制器（实时监听任务变化并作为后台 Bash 任务数据源）。
  final SwarmController? swarmController;

  /// 外部显式提供的后台 Bash 任务明细（为空时由任务帧/时间线推导）。
  final List<BackgroundBashTaskInfo> backgroundBashTasks;

  /// 打开子代理面板回调；为空时在弹层内嵌 SwarmPanel。
  final VoidCallback? onOpenSwarm;

  /// 停止单个后台任务回调；为空时只做信息查看。
  final Future<void> Function(String taskId)? onStopBackgroundTask;

  /// 当前会话是否可写（被其他客户端占用时为 false，仅展示只读提示）。
  final bool sessionWritable;

  /// 占锁客户端的友好名称；为空时回退通用占用文案。
  final String? sessionLockHolderName;

  /// 接管会话回调：传 `graceful` / `cancel` / `kill_background`。
  final SessionTakeoverHandler? onTakeoverSession;

  /// 接管后刷新会话写锁状态的回调。
  final VoidCallback? onRefreshSessionAccess;

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage>
    with WidgetsBindingObserver {
  late final ChatAnchorScrollController _scrollController;
  late Listenable _pageListenable;
  late ChatViewController _listenedController;
  int _lastObservedTurnCount = 0;
  String? _lastObservedFirstTurnId;
  ChatViewController? _ownedController;
  bool _autoFollow = true;
  bool _showJumpToBottom = false;
  bool _todoExpanded = false;
  String? _localPermissionMode;
  final ChatCompactIdempotency _compactAction = ChatCompactIdempotency();

  final GlobalKey _listViewportKey = GlobalKey();
  final Map<String, GlobalKey> _itemGlobalKeys = <String, GlobalKey>{};
  List<String> _currentItemKeys = const <String>[];
  List<String> _pendingItemKeys = const <String>[];
  bool _pendingItemKeysDirty = false;
  bool _pendingItemKeysChanged = false;
  bool _itemKeysCommitScheduled = false;
  Object? _itemKeysSource;
  List<String> _itemKeysCache = const <String>[];
  Map<String, int> _itemIndexByKey = const <String, int>{};
  Timer? _saveDebounce;
  bool _restoring = false;
  bool _initialRestoreDone = false;
  bool _userInterruptedRestore = false;
  bool _positionPersistedOnTeardown = false;
  String? _restoredScopeKey;
  int _restoreToken = 0;
  int _scrollSettleToken = 0;
  ChatScrollPosition? _lastCaptured;

  double _bottomOverlayHeight = 150;
  bool _bottomMeasureScheduled = false;
  bool _initialBottomPinScheduled = false;
  bool _jumpAnimating = false;

  List<UiTimelineEntry>? _timelineCache;
  Object? _projTurns;
  Object? _projOptimistic;
  Object? _projQueue;
  Object? _projSettledPromptIds;
  Object? _projLastNotice;
  bool? _projShowModelContextOnly;
  String? _projLocale;
  bool? _projActivityRunFolding;
  ChatHistoryAssembly? _assemblyCache;
  Object? _assemblyStateRef;
  Object? _assemblyEntriesRef;
  String? _assemblyHostId;
  bool? _assemblyHistoryLoading;
  String? _assemblyHistoryLoadError;
  bool? _assemblyCanLoadOlder;

  ConversationStatus? _statusCache;
  ConversationState? _statusStateRef;
  bool? _statusUserHalting;
  int? _statusActiveBackground;
  int? _statusNowMs;

  List<BackgroundBashTaskInfo>? _backgroundTasksCache;
  ConversationState? _backgroundTasksStateRef;
  SwarmController? _backgroundTasksControllerRef;
  List<SwarmTaskItem> _backgroundTasksSwarmSnapshot = const <SwarmTaskItem>[];

  final GlobalKey _bottomOverlayKey = GlobalKey();
  bool _userTouchActive = false;

  bool get _userInteractingWithList {
    if (!_scrollController.hasClients) return _userTouchActive;
    return _scrollController.isUserInteractingWithList(
      touchActive: _userTouchActive,
    );
  }

  static const int _maxAnchorRestoreAttempts = 12;

  final ChatNoticePresenter _noticePresenter = ChatNoticePresenter();

  ProviderContainer? _focusedSessionContainer;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  bool _routeIsCurrent = true;
  bool _focusSyncScheduled = false;
  String? _focusedHostId;
  String? _focusedSessionId;

  ChatViewController get _controller => widget.controller ?? _ownedController!;

  String? _scopeKeyFor(ChatDetailPage page) {
    if (page.scrollPositionStore == null) return null;
    final key = (page.scrollPositionScopeKey ?? page.sessionId).trim();
    return key.isEmpty ? null : key;
  }

  String? get _scopeKey => _scopeKeyFor(widget);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleState =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _scrollController = ChatAnchorScrollController(
      shouldCompensate: () =>
          mounted && !_restoring && !_userInteractingWithList,
      shouldFollowContent: () =>
          mounted && _autoFollow && !_restoring && !_userInteractingWithList,
      shouldKeepPrependHold: () => mounted && !_restoring,
      estimatePrependHoldTargetPixels: _estimatePrependHoldTargetPixels,
    );
    _scrollController.addListener(_handleScroll);
    _initialRestoreDone = _scopeKey == null;
    if (widget.controller == null) {
      _ownedController = ChatViewController(
        initialState: widget.state,
        stateStream: widget.stateStream,
      );
    }
    _pageListenable = _createPageListenable();
    _autoFollow = _controller.uiPrefs.stickyScrollBottom;
    _listenedController = _controller;
    _listenedController.addListener(_observePrependForAnchor);
    final turns = _controller.state.turns;
    _lastObservedTurnCount = turns.length;
    _lastObservedFirstTurnId = turns.isEmpty ? null : turns.first.turnId;
  }

  Listenable _createPageListenable() {
    final swarm = widget.swarmController;
    if (swarm == null) return _controller;
    return Listenable.merge(<Listenable>[_controller, swarm]);
  }

  @override
  void activate() {
    super.activate();
    _positionPersistedOnTeardown = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focusedSessionContainer = _resolveFocusedSessionContainer();
    _routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _scheduleFocusedSessionSync();
  }

  ProviderContainer? _resolveFocusedSessionContainer() {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  String? get _focusableSessionId {
    final sessionId = widget.sessionId.trim();
    if (sessionId.isEmpty || sessionId == 'new' || widget.isDraftNew) {
      return null;
    }
    return sessionId;
  }

  void _scheduleFocusedSessionSync() {
    if (_focusSyncScheduled) return;
    _focusSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusSyncScheduled = false;
      _applyFocusedSessionSync();
    });
  }

  void _applyFocusedSessionSync() {
    if (!mounted) return;
    final container =
        _focusedSessionContainer ?? _resolveFocusedSessionContainer();
    _focusedSessionContainer = container;
    if (container == null) return;
    final foreground = _lifecycleState == AppLifecycleState.resumed;
    final sessionId = _focusableSessionId;
    final visible = foreground && _routeIsCurrent && sessionId != null;
    try {
      final focused = container.read(focusedSessionProvider.notifier);
      focused.setAppForeground(foreground);
      if (visible) {
        final hostId = widget.hostId?.trim() ?? '';
        if (_focusedSessionId != sessionId || _focusedHostId != hostId) {
          focused.setFocusedSession(hostId: hostId, sessionId: sessionId);
          _focusedHostId = hostId;
          _focusedSessionId = sessionId;
          if (hostId.isNotEmpty) {
            try {
              container
                  .read(notificationsControllerProvider.notifier)
                  .markSessionRead(hostId, sessionId);
            } catch (_) {}
          }
        }
        return;
      }
      final expectedHostId = _focusedHostId;
      final expectedSessionId = _focusedSessionId;
      _focusedHostId = null;
      _focusedSessionId = null;
      if (expectedSessionId != null) {
        focused.clearFocusedSession(
          expectedHostId: expectedHostId,
          expectedSessionId: expectedSessionId,
        );
      }
    } catch (_) {}
  }

  void _clearFocusedSessionOnDispose() {
    final container = _focusedSessionContainer;
    final hostId = _focusedHostId;
    final sessionId = _focusedSessionId;
    _focusedHostId = null;
    _focusedSessionId = null;
    if (container == null || sessionId == null) return;
    Future<void>.microtask(() {
      try {
        container
            .read(focusedSessionProvider.notifier)
            .clearFocusedSession(
              expectedHostId: hostId,
              expectedSessionId: sessionId,
            );
      } catch (_) {}
    });
  }

  @override
  void didUpdateWidget(covariant ChatDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _listenedController.removeListener(_observePrependForAnchor);
      if (widget.controller == null && _ownedController == null) {
        _ownedController = ChatViewController(
          initialState: widget.state,
          stateStream: widget.stateStream,
        );
      }
      if (widget.controller != null && _ownedController != null) {
        _ownedController!.dispose();
        _ownedController = null;
      }
      _autoFollow = _controller.uiPrefs.stickyScrollBottom;
      _prependHoldSafetyTimer?.cancel();
      _prependHoldAwaitingData = false;
      _scrollController.clearPrependHold();
      _listenedController = _controller;
      _listenedController.addListener(_observePrependForAnchor);
      final turns = _controller.state.turns;
      _lastObservedTurnCount = turns.length;
      _lastObservedFirstTurnId = turns.isEmpty ? null : turns.first.turnId;
    } else if (widget.controller == null && _ownedController != null) {
      if (widget.stateStream != oldWidget.stateStream) {
        _ownedController!.attachStream(widget.stateStream);
        if (widget.stateStream == null) {
          _ownedController!.updateState(widget.state);
        }
      } else if (widget.stateStream == null &&
          !identical(widget.state, oldWidget.state)) {
        _ownedController!.updateState(widget.state);
      }
    }
    if (widget.controller != oldWidget.controller ||
        widget.swarmController != oldWidget.swarmController) {
      _pageListenable = _createPageListenable();
    }
    final previousScope = _scopeKeyFor(oldWidget);
    final nextScope = _scopeKey;
    if (widget.sessionId != oldWidget.sessionId ||
        previousScope != nextScope ||
        widget.scrollPositionStore != oldWidget.scrollPositionStore) {
      _handleScopeTransition(oldWidget, previousScope, nextScope);
    }
    if (widget.sessionId != oldWidget.sessionId ||
        widget.hostId != oldWidget.hostId ||
        widget.isDraftNew != oldWidget.isDraftNew) {
      _scheduleFocusedSessionSync();
    }
  }

  void _handleScopeTransition(
    ChatDetailPage oldWidget,
    String? previousScope,
    String? nextScope,
  ) {
    _prependHoldAwaitingData = false;
    _scrollController.clearPrependHold();
    final wasRestoring = _restoring;
    _saveDebounce?.cancel();
    _saveDebounce = null;
    final oldAutoFollow = _autoFollow;
    if (!wasRestoring &&
        previousScope != null &&
        oldWidget.scrollPositionStore != null) {
      final captured = _capturePosition(followBottom: oldAutoFollow);
      if (captured != null) {
        unawaited(
          oldWidget.scrollPositionStore!.write(previousScope, captured),
        );
      }
    }
    final store = widget.scrollPositionStore;
    final wasDraft = oldWidget.isDraftNew || oldWidget.sessionId == 'new';
    final nowReal = !widget.isDraftNew && widget.sessionId != 'new';
    if (store != null &&
        wasDraft &&
        nowReal &&
        previousScope != null &&
        nextScope != null &&
        previousScope != nextScope) {
      unawaited(store.migrate(previousScope, nextScope));
    }
    _restoreToken++;
    _restoredScopeKey = null;
    final turns = _controller.state.turns;
    _lastObservedTurnCount = turns.length;
    _lastObservedFirstTurnId = turns.isEmpty ? null : turns.first.turnId;
    _todoExpanded = false;
    _userInterruptedRestore = false;
    _lastCaptured = null;
    _autoFollow = _controller.uiPrefs.stickyScrollBottom;
    _showJumpToBottom = false;
    _restoring = store != null && nextScope != null;
    _initialBottomPinScheduled = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _flushPosition();
    }
    _applyFocusedSessionSync();
  }

  @override
  void deactivate() {
    _saveDebounce?.cancel();
    _saveDebounce = null;
    _persistOnDispose();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listenedController.removeListener(_observePrependForAnchor);
    _prependHoldSafetyTimer?.cancel();
    _clearFocusedSessionOnDispose();
    _saveDebounce?.cancel();
    _saveDebounce = null;
    _persistOnDispose();
    _restoreToken++;
    _ownedController?.dispose();
    _ownedController = null;
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  List<UiTimelineEntry> _projectTimelineCached(
    ConversationState state, {
    required String locale,
    required bool activityRunFolding,
  }) {
    // 展开态由条目构建时实时读取 controller.isExpanded，不进投影缓存键，
    // 避免每次展开/收起都全量重算时间线投影。
    final cached = _timelineCache;
    if (cached != null &&
        identical(_projTurns, state.turns) &&
        identical(_projOptimistic, state.optimistic) &&
        identical(_projQueue, state.queue) &&
        identical(_projSettledPromptIds, state.settledPromptIds) &&
        identical(_projLastNotice, state.lastNotice) &&
        _projShowModelContextOnly == state.ui.showModelContextOnly &&
        _projLocale == locale &&
        _projActivityRunFolding == activityRunFolding) {
      return cached;
    }
    final next = projectTimeline(
      state,
      locale: locale,
      activityRunFolding: activityRunFolding,
    );
    _projTurns = state.turns;
    _projOptimistic = state.optimistic;
    _projQueue = state.queue;
    _projSettledPromptIds = state.settledPromptIds;
    _projLastNotice = state.lastNotice;
    _projShowModelContextOnly = state.ui.showModelContextOnly;
    _projLocale = locale;
    _projActivityRunFolding = activityRunFolding;
    _timelineCache = next;
    return next;
  }

  void _scheduleScrollToBottom() {
    if (_userInteractingWithList) return;
    final token = ++_scrollSettleToken;
    _scheduleBottomStep(token, 4);
  }

  void _scheduleBottomStep(int token, int remaining) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_autoFollow ||
          _restoring ||
          token != _scrollSettleToken ||
          _userInteractingWithList) {
        return;
      }
      if (!_scrollController.hasClients) return;
      _scrollController.pinToBottom();
      if (remaining > 1) {
        _scheduleBottomStep(token, remaining - 1);
      }
    });
  }

  bool _loadingOlderInFlight = false;

  void _maybeAutoLoadOlder(ScrollMetrics metrics) {
    if (widget.onLoadOlderHistory == null ||
        _loadingOlderInFlight ||
        _restoring ||
        _autoFollow) {
      return;
    }
    final state = _controller.state;
    if (!state.hasMoreHistory ||
        state.isLoadingOlder ||
        state.historyError != null) {
      return;
    }
    if (metrics.pixels > metrics.minScrollExtent + 160) return;
    unawaited(_triggerLoadOlder());
  }

  /// 滚动收起键盘的唯一入口：仅响应纵向主列表的拖拽更新或非 idle 方向通知。
  ///
  /// 横向表格等内层滚动（`depth != 0` 或非纵向）直接忽略，不抢焦点；
  /// 只有当前焦点作用域内确实存在焦点时才失焦，避免重复通知反复 unfocus。
  bool _maybeDismissKeyboardForScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final dismissForDrag =
        notification is ScrollUpdateNotification &&
        notification.dragDetails != null;
    final dismissForUserScroll =
        notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle;
    if (!dismissForDrag && !dismissForUserScroll) return false;
    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus == null ||
        primaryFocus is FocusScopeNode ||
        !primaryFocus.hasFocus) {
      return false;
    }
    primaryFocus.unfocus();
    return true;
  }

  double? _viewportTop() {
    final viewportBox = _listViewportKey.currentContext?.findRenderObject();
    if (viewportBox is! RenderBox ||
        !viewportBox.attached ||
        !viewportBox.hasSize) {
      return null;
    }
    return viewportBox.localToGlobal(Offset.zero).dy;
  }

  double? _itemOffsetWithinViewport(String itemKey, double viewportTop) {
    final box = _itemGlobalKeys[itemKey]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy - viewportTop;
  }

  /// 定位当前视口顶部第一个可见条目（条目 key + 相对视口顶部偏移）。
  ///
  /// [skipSystemItems] 为 true 时跳过历史错误/加载更早历史等系统行，用于分页前插
  /// 锚点；持久化滚动位置时保留完整条目语义。
  ({String key, double topOffset})? _findTopVisibleAnchor({
    bool skipSystemItems = false,
  }) {
    if (!_scrollController.hasClients) return null;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return null;
    final viewportTop = _viewportTop();
    if (viewportTop == null) return null;
    for (final key in _currentItemKeys) {
      if (skipSystemItems &&
          (key == 'history-error' ||
              key == 'loading-older' ||
              key == 'load-older-action')) {
        continue;
      }
      final box = _itemGlobalKeys[key]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy - viewportTop;
      if (top + box.size.height > 2) {
        return (key: key, topOffset: top);
      }
    }
    return null;
  }

  double _clampToExtent(double pixels, ScrollPosition position) {
    if (!pixels.isFinite) return position.minScrollExtent;
    return pixels
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
  }

  Timer? _prependHoldSafetyTimer;
  bool _prependHoldAwaitingData = false;

  Future<void> _triggerLoadOlder() async {
    final callback = widget.onLoadOlderHistory;
    if (callback == null || _loadingOlderInFlight || _restoring) return;
    final state = _controller.state;
    if (!state.hasMoreHistory || state.isLoadingOlder) return;
    _commitPendingItemKeysIfNeeded();
    if (_scrollController.hasClients && !_scrollController.hasPrependHold) {
      final anchor = _findTopVisibleAnchor(skipSystemItems: true);
      if (anchor != null) {
        final offsetInViewport = _itemViewportOffsetFromLayout(anchor.key);
        if (offsetInViewport != null) {
          _startPrependHold(anchor.key, offsetInViewport);
        }
      }
    }
    final turnCountBefore = state.turns.length;
    _loadingOlderInFlight = true;
    try {
      await callback();
    } catch (_) {
    } finally {
      _loadingOlderInFlight = false;
    }
    if (!mounted) return;
    final turnsNow = _controller.state.turns;
    final prepended =
        turnsNow.length > turnCountBefore || _controller.state.isLoadingOlder;
    if (prepended) {
      _markPrependDataArrived();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _restoring) {
        _scrollController.clearPrependHold();
        return;
      }
      final latest = _controller.state.turns;
      if (latest.length <= turnCountBefore) {
        _scrollController.clearPrependHold();
      } else {
        _markPrependDataArrived();
      }
    });
  }

  void _startPrependHold(String anchorKey, double topOffset) {
    _prependHoldSafetyTimer?.cancel();
    _prependHoldAwaitingData = true;
    _scrollController.beginPrependHold(
      anchorKey: anchorKey,
      topOffset: topOffset,
    );
    _prependHoldSafetyTimer = Timer(const Duration(seconds: 4), () {
      _prependHoldAwaitingData = false;
      _scrollController.clearPrependHold();
    });
  }

  /// 外部直接前插（未经 `_triggerLoadOlder`）时，在 turns 头部新增但尚未
  /// build/layout 新列表的同步时刻捕获锚点；已有 hold 则只标记数据到达。
  void _observePrependForAnchor() {
    if (!mounted) return;
    final turns = _controller.state.turns;
    final firstId = turns.isEmpty ? null : turns.first.turnId;
    final prevCount = _lastObservedTurnCount;
    final prevFirstId = _lastObservedFirstTurnId;
    _lastObservedTurnCount = turns.length;
    _lastObservedFirstTurnId = firstId;
    if (prevFirstId == null ||
        firstId == null ||
        firstId == prevFirstId ||
        turns.length <= prevCount ||
        _restoring) {
      return;
    }
    if (_scrollController.hasPrependHold) {
      _markPrependDataArrived();
      return;
    }
    _commitPendingItemKeysIfNeeded();
    final anchor = _findTopVisibleAnchor(skipSystemItems: true);
    if (anchor == null) return;
    final offsetInViewport = _itemViewportOffsetFromLayout(anchor.key);
    if (offsetInViewport == null) return;
    _startPrependHold(anchor.key, offsetInViewport);
    _markPrependDataArrived();
  }

  void _markPrependDataArrived() {
    _prependHoldAwaitingData = false;
    _scrollController.markPrependHoldDataArrived();
  }

  /// 相对 `RenderViewport` 顶部的条目偏移；只沿条目到 `RenderViewport` 的祖先链计算，
  /// 不经过外层 `StretchingOverscrollIndicator` 的 `RenderTransform`/`RenderFractionalTranslation`，
  /// 因此布局期测量既不触发子节点 `size` 访问断言，也不受回弹拉伸位移干扰。
  double? _itemViewportOffsetFromLayout(String itemKey) {
    final ctx = _itemGlobalKeys[itemKey]?.currentContext;
    if (ctx == null) return null;
    RenderObject? ro;
    try {
      ro = ctx.findRenderObject();
    } on FlutterError {
      return null;
    }
    if (ro is! RenderBox || !ro.attached) return null;
    RenderObject? viewport = ro.parent;
    while (viewport != null && viewport is! RenderViewport) {
      viewport = viewport.parent;
    }
    if (viewport == null || !viewport.attached) return null;
    return ro.localToGlobal(Offset.zero, ancestor: viewport).dy;
  }

  bool _prependAnchorRefreshScheduled = false;

  void _schedulePrependHoldAnchorRefresh() {
    if (_prependAnchorRefreshScheduled) return;
    _prependAnchorRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prependAnchorRefreshScheduled = false;
      if (!mounted || !_prependHoldAwaitingData) return;
      if (_scrollController.hasPrependHold) {
        _refreshPrependHoldAnchor();
      } else {
        _prependHoldAwaitingData = false;
      }
    });
  }

  void _refreshPrependHoldAnchor() {
    final anchor = _findTopVisibleAnchor(skipSystemItems: true);
    if (anchor == null) return;
    final offsetInViewport = _itemViewportOffsetFromLayout(anchor.key);
    if (offsetInViewport == null) return;
    _scrollController.updatePrependHoldTarget(
      anchorKey: anchor.key,
      topOffset: offsetInViewport,
    );
  }

  double? _estimatePrependHoldTargetPixels(
    String anchorKey,
    double targetTopOffset,
  ) {
    if (!_scrollController.hasClients) return null;
    final position = _scrollController.position;

    final anchorOffset = _itemViewportOffsetFromLayout(anchorKey);
    if (anchorOffset != null) {
      return _clampToExtent(
        position.pixels + (anchorOffset - targetTopOffset),
        position,
      );
    }

    final anchorIdx = _itemIndexByKey[anchorKey];
    if (anchorIdx == null) return null;
    var minIdx = 1 << 30;
    var maxIdx = -1;
    var minTop = 0.0;
    var maxTop = 0.0;
    for (final entry in _itemGlobalKeys.entries) {
      final key = entry.key;
      if (key == 'history-error' ||
          key == 'loading-older' ||
          key == 'load-older-action') {
        continue;
      }
      final idx = _itemIndexByKey[key];
      if (idx == null) continue;
      final top = _itemViewportOffsetFromLayout(key);
      if (top == null) continue;
      if (idx < minIdx) {
        minIdx = idx;
        minTop = top;
      }
      if (idx > maxIdx) {
        maxIdx = idx;
        maxTop = top;
      }
    }
    if (maxIdx <= minIdx) return null;

    final slope = (maxTop - minTop) / (maxIdx - minIdx);
    if (slope <= 0) return null;
    final estTop = anchorIdx < minIdx
        ? minTop - (minIdx - anchorIdx) * slope
        : maxTop + (anchorIdx - maxIdx) * slope;
    return _clampToExtent(
      position.pixels + (estTop - targetTopOffset),
      position,
    );
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    if (_prependHoldAwaitingData) {
      _schedulePrependHoldAnchorRefresh();
    }
    if (_restoring) return;
    if (_jumpAnimating) {
      if (_showJumpToBottom && mounted) {
        setState(() => _showJumpToBottom = false);
      }
      return;
    }
    final position = _scrollController.position;
    final distance = position.maxScrollExtent - position.pixels;
    final nearBottom = distance <= 80;
    if (nearBottom) {
      if (!_autoFollow || _showJumpToBottom) {
        setState(() {
          _autoFollow = true;
          _showJumpToBottom = false;
        });
      }
    } else {
      final nextShowJump = _showJumpToBottom ? distance > 56 : distance > 120;
      if (_autoFollow || _showJumpToBottom != nextShowJump) {
        setState(() {
          _autoFollow = false;
          _showJumpToBottom = nextShowJump;
        });
      }
    }
    _syncStickyPref(_autoFollow);
    _scheduleSavePosition();
  }

  void _jumpToBottom() {
    if (_restoring) _userInterruptedRestore = true;
    _restoreToken++;
    _restoring = false;
    _initialRestoreDone = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _jumpAnimating = !reduceMotion;
    setState(() {
      _autoFollow = true;
      _showJumpToBottom = false;
    });
    _syncStickyPref(true);
    if (_scrollController.hasClients) {
      if (reduceMotion) {
        _scrollController.pinToBottom();
      } else {
        final target = _scrollController.position.maxScrollExtent;
        _scrollController
            .animateTo(
              target,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            )
            .then((_) {
              _jumpAnimating = false;
              if (!mounted ||
                  !_autoFollow ||
                  _userInteractingWithList ||
                  !_scrollController.hasClients) {
                return;
              }
              _scrollController.pinToBottom();
            });
      }
    }
    _persistCurrent(followBottomOverride: true);
  }

  void _syncStickyPref(bool value) {
    try {
      if (_controller.stickyScrollBottom == value) return;
      _controller.setStickyScrollBottom(value);
    } catch (_) {}
  }

  void _scheduleSavePosition() {
    if (widget.scrollPositionStore == null || _scopeKey == null) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 250), () {
      _saveDebounce = null;
      if (!mounted || _restoring) return;
      _persistCurrent();
    });
  }

  void _persistCurrent({bool? followBottomOverride}) {
    if (_restoring) return;
    final store = widget.scrollPositionStore;
    final scope = _scopeKey;
    if (store == null || scope == null) return;
    final captured = _capturePosition(
      followBottom: followBottomOverride ?? _autoFollow,
    );
    if (captured == null) return;
    final value =
        followBottomOverride != null &&
            captured.followBottom != followBottomOverride
        ? captured.copyWith(followBottom: followBottomOverride)
        : captured;
    unawaited(store.write(scope, value));
  }

  void _flushPosition() {
    _saveDebounce?.cancel();
    _saveDebounce = null;
    if (!mounted || _restoring) return;
    _persistCurrent();
  }

  void _persistOnDispose() {
    if (_positionPersistedOnTeardown) return;
    try {
      if (_restoring) return;
      final store = widget.scrollPositionStore;
      final scope = _scopeKey;
      if (store == null || scope == null) return;
      final captured = _capturePosition(followBottom: _autoFollow);
      if (captured != null) {
        unawaited(store.write(scope, captured));
        _positionPersistedOnTeardown = true;
      }
    } catch (_) {}
  }

  ChatScrollPosition? _capturePosition({required bool followBottom}) {
    if (!_scrollController.hasClients) return null;
    _commitPendingItemKeysIfNeeded();
    try {
      final position = _scrollController.position;
      final pixels = position.pixels.isFinite ? position.pixels : 0.0;
      final maxExtent = position.maxScrollExtent.isFinite
          ? position.maxScrollExtent
          : pixels;
      final nearBottom = maxExtent - pixels <= 80;
      final followsBottom = followBottom || nearBottom;
      final anchor = _findTopVisibleAnchor();
      final pos = ChatScrollPosition(
        followBottom: followsBottom,
        anchorKey: anchor?.key,
        offsetWithinItem: anchor?.topOffset ?? 0,
        pixels: pixels,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      _lastCaptured = pos;
      return pos;
    } catch (_) {
      try {
        final position = _scrollController.position;
        final pixels = position.pixels.isFinite ? position.pixels : 0.0;
        final pos = ChatScrollPosition(
          followBottom: followBottom || (_lastCaptured?.followBottom ?? false),
          anchorKey: _lastCaptured?.anchorKey,
          offsetWithinItem: _lastCaptured?.offsetWithinItem ?? 0,
          pixels: pixels,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        );
        _lastCaptured = pos;
        return pos;
      } catch (_) {
        return _lastCaptured;
      }
    }
  }

  void _maybeStartRestore() {
    final store = widget.scrollPositionStore;
    final scope = _scopeKey;
    if (store == null || scope == null) return;
    if (_restoredScopeKey == scope) return;
    _restoredScopeKey = scope;
    final token = ++_restoreToken;
    _restoring = true;
    _userInterruptedRestore = false;
    _saveDebounce?.cancel();
    _saveDebounce = null;
    unawaited(_readAndRestore(store, scope, token));
  }

  Future<void> _readAndRestore(
    ChatScrollPositionStore store,
    String scope,
    int token,
  ) async {
    ChatScrollPosition? saved;
    try {
      saved = await store.read(scope);
    } catch (_) {
      saved = null;
    }
    if (!mounted || token != _restoreToken || _scopeKey != scope) return;
    if (saved == null || saved.followBottom) {
      _beginFollowBottomRestore(token);
    } else {
      _beginAnchorRestore(saved, token);
    }
  }

  void _beginFollowBottomRestore(int token) {
    _autoFollow = true;
    _showJumpToBottom = false;
    _settleFollowBottom(token, remaining: 3);
  }

  void _settleFollowBottom(int token, {required int remaining}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _restoreToken) return;
      if (!_userInterruptedRestore &&
          !_userInteractingWithList &&
          _scrollController.hasClients) {
        _scrollController.pinToBottom();
      }
      if (_userInterruptedRestore) {
        _finishRestore(token, followBottom: false);
        return;
      }
      if (remaining > 1) {
        _settleFollowBottom(token, remaining: remaining - 1);
        return;
      }
      _finishRestore(token, followBottom: true);
    });
  }

  void _beginAnchorRestore(ChatScrollPosition saved, int token) {
    _autoFollow = false;
    _showJumpToBottom = true;
    if (mounted) {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _restoreToken) return;
      _runAnchorRestore(saved, token, 0);
    });
  }

  void _scheduleAnchorAttempt(
    ChatScrollPosition saved,
    int token,
    int attempt,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _restoreToken) return;
      _runAnchorRestore(saved, token, attempt);
    });
  }

  void _runAnchorRestore(ChatScrollPosition saved, int token, int attempt) {
    if (!mounted || token != _restoreToken) return;
    _commitPendingItemKeysIfNeeded();
    if (_userInterruptedRestore) {
      _finishRestore(token, followBottom: false);
      return;
    }
    if (!_scrollController.hasClients) {
      if (attempt >= _maxAnchorRestoreAttempts) {
        _finishRestore(token, followBottom: false);
        return;
      }
      _scheduleAnchorAttempt(saved, token, attempt + 1);
      return;
    }
    final position = _scrollController.position;
    final anchorKey = saved.anchorKey;
    final hasAnchor =
        anchorKey != null &&
        anchorKey.isNotEmpty &&
        _currentItemKeys.contains(anchorKey);
    if (!hasAnchor) {
      _jumpToClamped(saved.pixels, position);
      _finishRestore(token, followBottom: false);
      return;
    }
    if (attempt == 0) {
      _jumpToClamped(saved.pixels, position);
      _scheduleAnchorAttempt(saved, token, 1);
      return;
    }
    final delta = _measureAnchorDelta(anchorKey, saved.offsetWithinItem);
    if (delta == null) {
      if (attempt >= _maxAnchorRestoreAttempts) {
        _jumpToClamped(saved.pixels, position);
        _finishRestore(token, followBottom: false);
        return;
      }
      _scheduleAnchorAttempt(saved, token, attempt + 1);
      return;
    }
    if (delta.abs() > 1.0) {
      final next = _clampToExtent(position.pixels + delta, position);
      if ((next - position.pixels).abs() > 0.1) {
        _scrollController.jumpTo(next);
      }
      if (attempt >= _maxAnchorRestoreAttempts) {
        _finishRestore(token, followBottom: false);
        return;
      }
      _scheduleAnchorAttempt(saved, token, attempt + 1);
      return;
    }
    if (attempt >= 2) {
      _finishRestore(token, followBottom: false);
      return;
    }
    _scheduleAnchorAttempt(saved, token, attempt + 1);
  }

  void _jumpToClamped(double pixels, ScrollPosition position) {
    final target = _clampToExtent(pixels, position);
    if ((target - position.pixels).abs() > 0.1) {
      _scrollController.jumpTo(target);
    }
  }

  double? _measureAnchorDelta(String anchorKey, double savedOffset) {
    final viewportTop = _viewportTop();
    if (viewportTop == null) return null;
    final offset = _itemOffsetWithinViewport(anchorKey, viewportTop);
    if (offset == null) return null;
    return offset - savedOffset;
  }

  void _finishRestore(int token, {required bool followBottom}) {
    if (!mounted || token != _restoreToken) return;
    final position = _scrollController.hasClients
        ? _scrollController.position
        : null;
    final distance = position == null
        ? 0.0
        : position.maxScrollExtent - position.pixels;
    final nearBottom = distance <= 80;
    final nextFollow = followBottom ? true : nearBottom;
    final nextShowPill = followBottom ? false : distance > 80;
    _syncStickyPref(nextFollow);
    _restoring = false;
    _initialRestoreDone = true;
    if (!mounted) return;
    setState(() {
      _autoFollow = nextFollow;
      _showJumpToBottom = nextShowPill;
    });
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _presentNotice(Map<String, dynamic> notice) {
    final l10n = L10n.of(context);
    final title =
        readString(notice['title']) ??
        readString(notice['code']) ??
        l10n.chatNoticeFallbackTitle;
    final detail =
        readString(notice['detail']) ??
        readString(notice['msg']) ??
        readString(notice['message']) ??
        '';
    final text = detail.isEmpty || detail == title ? title : '$title：$detail';
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, key: const Key('notice-snackbar-text')),
          action: SnackBarAction(
            label: l10n.commonClose,
            onPressed: () => messenger.hideCurrentSnackBar(),
          ),
        ),
      );
    widget.onNoticeConsumed?.call();
  }

  void _scheduleNoticePresentation(ConversationState state) {
    final notice = state.lastNotice;
    final signature = _noticePresenter.beginSchedule(notice);
    if (signature == null || notice == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _noticePresenter.cancelPending(signature);
        return;
      }
      if (!_noticePresenter.markPresented(signature)) return;
      _presentNotice(notice);
    });
  }

  void _scheduleBottomOverlayMeasure() {
    if (_bottomMeasureScheduled) return;
    _bottomMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bottomMeasureScheduled = false;
      if (!mounted) return;
      final box = _bottomOverlayKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return;
      final height = box.size.height;
      if ((height - _bottomOverlayHeight).abs() < 0.5) return;
      setState(() => _bottomOverlayHeight = height);
    });
  }

  @override
  Widget build(BuildContext context) {
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (routeCurrent != _routeIsCurrent) {
      _routeIsCurrent = routeCurrent;
      _scheduleFocusedSessionSync();
    }
    return ListenableBuilder(
      listenable: _pageListenable,
      builder: (context, _) => _buildPage(context),
    );
  }

  ConversationStatus _deriveStatus(ConversationState state, int nowMs) {
    final userHalting = _controller.userHalting;
    final activeBackground = _controller.activeBackgroundTasks;
    final cached = _statusCache;
    if (cached != null &&
        identical(_statusStateRef, state) &&
        _statusUserHalting == userHalting &&
        _statusActiveBackground == activeBackground &&
        (cached.retryAtMs == null || _statusNowMs == nowMs)) {
      return cached;
    }
    final status = deriveConversationStatus(
      state,
      userHalting: userHalting,
      activeBackgroundTasks: activeBackground,
      nowMs: nowMs,
    );
    _statusCache = status;
    _statusStateRef = state;
    _statusUserHalting = userHalting;
    _statusActiveBackground = activeBackground;
    _statusNowMs = nowMs;
    return status;
  }

  ChatHistoryAssembly _historyAssembly(
    ConversationState state,
    List<UiTimelineEntry> entries,
  ) {
    final hostId = widget.hostId;
    final loading = widget.isHistoryLoading;
    final historyError = widget.historyLoadError;
    final canLoadOlder = widget.onLoadOlderHistory != null;
    final cached = _assemblyCache;
    if (cached != null &&
        identical(_assemblyStateRef, state) &&
        identical(_assemblyEntriesRef, entries) &&
        _assemblyHostId == hostId &&
        _assemblyHistoryLoading == loading &&
        _assemblyHistoryLoadError == historyError &&
        _assemblyCanLoadOlder == canLoadOlder) {
      return cached;
    }
    final next = assembleChatHistory(
      state: state,
      entries: entries,
      hostId: hostId ?? '',
      isHistoryLoading: loading,
      historyLoadError: historyError,
      canLoadOlderHistory: canLoadOlder,
    );
    _assemblyCache = next;
    _assemblyStateRef = state;
    _assemblyEntriesRef = entries;
    _assemblyHostId = hostId;
    _assemblyHistoryLoading = loading;
    _assemblyHistoryLoadError = historyError;
    _assemblyCanLoadOlder = canLoadOlder;
    return next;
  }

  void _syncItemKeys(List<ChatHistoryItemSpec> items) {
    if (identical(_itemKeysSource, items)) return;
    _itemKeysSource = items;
    final keys = <String>[];
    final indexByKey = <String, int>{};
    for (var i = 0; i < items.length; i++) {
      final key = items[i].key;
      keys.add(key);
      indexByKey.putIfAbsent(key, () => i);
    }
    _itemKeysCache = List<String>.unmodifiable(keys);
    _itemIndexByKey = Map<String, int>.unmodifiable(indexByKey);
    _pendingItemKeys = _itemKeysCache;
    _pendingItemKeysChanged = !listEquals(_currentItemKeys, _itemKeysCache);
    _pendingItemKeysDirty = true;
    if (!_itemKeysCommitScheduled) {
      _itemKeysCommitScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _itemKeysCommitScheduled = false;
        if (!mounted) return;
        _commitPendingItemKeysIfNeeded();
      });
    }
  }

  void _commitPendingItemKeysIfNeeded() {
    if (!_pendingItemKeysDirty) return;
    _pendingItemKeysDirty = false;
    _currentItemKeys = _pendingItemKeys;
    final changed = _pendingItemKeysChanged;
    _pendingItemKeysChanged = false;
    if (!changed) return;
    final validKeys = _pendingItemKeys.toSet();
    _itemGlobalKeys.removeWhere((key, _) => !validKeys.contains(key));
  }

  bool _sameSwarmTaskSnapshot(List<SwarmTaskItem> next) {
    final prev = _backgroundTasksSwarmSnapshot;
    if (identical(prev, next)) return true;
    if (prev.length != next.length) return false;
    for (var i = 0; i < prev.length; i++) {
      if (!identical(prev[i], next[i])) return false;
    }
    return true;
  }

  List<BackgroundBashTaskInfo> _resolveBackgroundTasks(
    ConversationState state,
  ) {
    final explicit = widget.backgroundBashTasks;
    if (explicit.isNotEmpty) return explicit;
    final controller = widget.swarmController;
    final swarmTasks = controller?.allTasks ?? const <SwarmTaskItem>[];
    final cached = _backgroundTasksCache;
    if (cached != null &&
        identical(_backgroundTasksStateRef, state) &&
        identical(_backgroundTasksControllerRef, controller) &&
        _sameSwarmTaskSnapshot(swarmTasks)) {
      return cached;
    }
    final resolved = resolveChatBackgroundTasks(
      state: state,
      explicitTasks: explicit,
      swarmTasks: swarmTasks,
    );
    _backgroundTasksCache = resolved;
    _backgroundTasksStateRef = state;
    _backgroundTasksControllerRef = controller;
    _backgroundTasksSwarmSnapshot = swarmTasks;
    return resolved;
  }

  VoidCallback? _historyErrorRetryAction() {
    if (widget.onLoadOlderHistory != null) {
      return () => unawaited(_triggerLoadOlder());
    }
    return widget.onRefreshHistory;
  }

  Widget _buildHistoryItemWidget(
    BuildContext context,
    ChatHistoryItemSpec spec,
    ConversationState state,
    String effectiveLocale,
    ChatTimelineActions timelineActions,
  ) {
    switch (spec) {
      case ChatHistoryErrorItemSpec():
        return buildChatHistoryErrorCard(
          context,
          error: '${state.historyError}',
          onRetry: _historyErrorRetryAction(),
        );
      case ChatHistoryLoadingOlderItemSpec():
        return buildChatLoadingOlderRow(context);
      case ChatHistoryLoadOlderActionItemSpec():
        return buildChatLoadOlderAction(
          context,
          onTap: () => unawaited(_triggerLoadOlder()),
        );
      case ChatHistoryEntryItemSpec(:final entry):
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: KeyedSubtree(
            key: ValueKey(entry.key),
            child: buildTimelineEntryWidget(
              context,
              entry,
              controller: _controller,
              actions: timelineActions,
              locale: effectiveLocale,
            ),
          ),
        );
      case ChatHistoryFileChangesItemSpec(:final turnId, :final turnNumber):
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TurnFileChangesCard(
            hostId: widget.hostId?.trim() ?? '',
            sessionId: widget.sessionId,
            turnNumber: turnNumber,
            turnKey: turnId,
          ),
        );
      case ChatHistoryInteractionItemSpec(
        :final interactionId,
        :final interaction,
      ):
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildInteractionCard(interactionId, interaction),
        );
      case ChatHistoryEmptyItemSpec():
        return buildChatEmptyState(context, isDraftNew: widget.isDraftNew);
    }
  }

  Widget _buildPage(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final state = _controller.state;
    final now = widget.clock?.call() ?? DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final status = _deriveStatus(state, nowMs);
    final busy = _isBusy(state, status);
    final usage = contextUsageFromState(state);
    _scheduleNoticePresentation(state);

    final effectiveLocale = resolveChatLocale(context, widget.locale);
    final entries = _projectTimelineCached(
      state,
      locale: effectiveLocale,
      activityRunFolding: widget.activityRunFolding,
    );
    final assembly = _historyAssembly(state, entries);
    final items = assembly.items;
    final showSkeleton = assembly.showSkeleton;
    final showHistoryError = assembly.showHistoryError;
    _syncItemKeys(items);
    final timelineActions = ChatTimelineActions(
      onForkFromTurn: widget.onForkFromTurn,
      onUndoFromTurn: widget.onUndoFromTurn,
      onRetryPrompt: widget.onRetryPrompt,
      onWithdrawPrompt: widget.onWithdrawPrompt,
      onSteerPrompt: widget.onSteerPrompt,
      onOpenQueue: widget.onOpenQueue,
      onRetryNotice: widget.onRetryNotice,
      onRefreshHistory: widget.onRefreshHistory,
      hostId: widget.hostId,
      sessionId: widget.sessionId,
      workspaceId: widget.workspaceId,
      imageBytesLoader: widget.imageBytesLoader,
      bubbleAttachmentMetaLoader: widget.attachmentMetaLoader,
    );
    final banner = widget.connectionBanner;
    final showConnectionBanner =
        !showSkeleton &&
        !showHistoryError &&
        banner != null &&
        banner.kind != ConnectionBannerKind.online;

    final safeTop = MediaQuery.paddingOf(context).top;
    final listTopPadding =
        safeTop + kMuseHeaderTopOffset + kMuseHeaderButtonExtent + 8;
    final swarmController = widget.swarmController;
    final resolvedBackgroundTasks = _resolveBackgroundTasks(state);
    final activeBackgroundCount = _controller.activeBackgroundTasks;
    final backgroundTaskCount =
        activeBackgroundCount > resolvedBackgroundTasks.length
        ? activeBackgroundCount
        : resolvedBackgroundTasks.length;
    final swarmActiveCount = widget.swarmActiveCount > 0
        ? widget.swarmActiveCount
        : (swarmController?.activeSwarmCount ?? 0);
    final bottomOverlayHeight = _bottomOverlayHeight;
    if (!showSkeleton && !showHistoryError && items.isNotEmpty) {
      _maybeStartRestore();
    }
    if (_autoFollow && !_restoring && !_initialBottomPinScheduled) {
      _initialBottomPinScheduled = true;
      _scheduleScrollToBottom();
    }

    _scheduleBottomOverlayMeasure();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kimiSystemOverlayStyle(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: kimiChatCanvasColor(context),
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: showSkeleton
                          ? ChatHistorySkeleton(
                              key: const ValueKey('chat-history-skeleton'),
                              topPadding: listTopPadding,
                            )
                          : showHistoryError
                          ? buildChatHistoryErrorView(
                              context,
                              message: widget.historyLoadError?.trim() ?? '',
                              onRetry:
                                  widget.onRetryHistoryLoad ??
                                  widget.onRefreshHistory,
                              onOpenLogin: widget.onOpenLogin,
                            )
                          : AnimatedOpacity(
                              opacity: (_restoring && !_initialRestoreDone)
                                  ? 0.0
                                  : 1.0,
                              duration: const Duration(milliseconds: 120),
                              child: Listener(
                                key: _listViewportKey,
                                onPointerDown: (_) {
                                  _userTouchActive = true;
                                  _jumpAnimating = false;
                                  _scrollSettleToken++;
                                  if (_restoring) {
                                    _userInterruptedRestore = true;
                                  }
                                },
                                onPointerUp: (_) {
                                  _userTouchActive = false;
                                },
                                onPointerCancel: (_) {
                                  _userTouchActive = false;
                                },
                                child: NotificationListener<ScrollNotification>(
                                  onNotification: (notification) {
                                    if (notification.depth != 0 ||
                                        notification.metrics.axis !=
                                            Axis.vertical) {
                                      return false;
                                    }
                                    if (notification
                                            is ScrollStartNotification &&
                                        notification.dragDetails != null) {
                                      _scrollSettleToken++;
                                    }
                                    _maybeDismissKeyboardForScroll(
                                      notification,
                                    );
                                    if (_restoring) {
                                      if (notification
                                              is ScrollStartNotification &&
                                          notification.dragDetails != null) {
                                        _userInterruptedRestore = true;
                                      } else if (notification
                                              is UserScrollNotification &&
                                          notification.direction !=
                                              ScrollDirection.idle) {
                                        _userInterruptedRestore = true;
                                      }
                                    }
                                    if (notification
                                            is ScrollUpdateNotification ||
                                        notification
                                            is OverscrollNotification ||
                                        notification is ScrollEndNotification) {
                                      _maybeAutoLoadOlder(notification.metrics);
                                    }
                                    return false;
                                  },
                                  child: SelectionArea(
                                    child: ListView.builder(
                                      key: const ValueKey('chat-history-list'),
                                      controller: _scrollController,
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .manual,
                                      padding: EdgeInsets.fromLTRB(
                                        16,
                                        listTopPadding,
                                        16,
                                        bottomOverlayHeight + 8,
                                      ),
                                      itemCount: items.length,
                                      findChildIndexCallback: (key) {
                                        if (key is ValueKey<String> &&
                                            key.value.startsWith(
                                              'chat-scroll-item-',
                                            )) {
                                          final itemKey = key.value.substring(
                                            'chat-scroll-item-'.length,
                                          );
                                          return _itemIndexByKey[itemKey];
                                        }
                                        return null;
                                      },
                                      itemBuilder: (context, index) {
                                        final spec = items[index];
                                        final itemKey = spec.key;
                                        final globalKey = _itemGlobalKeys
                                            .putIfAbsent(
                                              itemKey,
                                              () => GlobalKey(
                                                debugLabel:
                                                    'chat-scroll-item-$itemKey',
                                              ),
                                            );
                                        return KeyedSubtree(
                                          key: ValueKey<String>(
                                            'chat-scroll-item-$itemKey',
                                          ),
                                          child: KeyedSubtree(
                                            key: globalKey,
                                            child: _buildHistoryItemWidget(
                                              context,
                                              spec,
                                              state,
                                              effectiveLocale,
                                              timelineActions,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: listTopPadding,
                bottom: bottomOverlayHeight + 8,
                left: 0,
                right: 0,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: ChatFloatingScrollThumb(
                      controller: _scrollController,
                      enabled:
                          !showSkeleton && !showHistoryError && !_restoring,
                    ),
                  ),
                ),
              ),
              Positioned(
                key: const ValueKey('chat-header-scrim'),
                top: 0,
                left: 0,
                right: 0,
                height: listTopPadding + 10,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          kimiChatCanvasColor(context),
                          kimiChatCanvasColor(context).withValues(alpha: 0.95),
                          kimiChatCanvasColor(context).withValues(alpha: 0),
                        ],
                        stops: const <double>[0.0, 0.68, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: listTopPadding - 2,
                left: 16,
                right: 16,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: MinimumVisible(
                      visible: showConnectionBanner,
                      minVisible: const Duration(milliseconds: 500),
                      child: banner == null
                          ? const SizedBox.shrink()
                          : Material(
                              elevation: 0,
                              color: tokens.bgElevated,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ConnectionBannerWidget(
                                data: banner,
                                onReconnect: widget.onReconnect,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: safeTop + kMuseHeaderTopOffset,
                left: 16,
                right: 16,
                child: _buildFloatingHeader(context, state, status),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    _scheduleBottomOverlayMeasure();
                    return true;
                  },
                  child: SizeChangedLayoutNotifier(
                    child: Center(
                      child: ConstrainedBox(
                        key: const ValueKey('chat-bottom-overlay'),
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          key: _bottomOverlayKey,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!widget.sessionWritable &&
                                !showSkeleton &&
                                !showHistoryError)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  12,
                                  6,
                                ),
                                child: SessionAccessBanner(
                                  holderLabel: widget.sessionLockHolderName,
                                  onTakeover: widget.onTakeoverSession,
                                  onRefresh: widget.onRefreshSessionAccess,
                                ),
                              ),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final contentWidth = constraints.maxWidth - 32;
                                final hasCompactTodoBar =
                                    state.todos.isNotEmpty && !_todoExpanded;
                                final putTodoInStatusBar =
                                    hasCompactTodoBar &&
                                    contentWidth >= 300 &&
                                    (backgroundTaskCount <= 0 &&
                                            swarmActiveCount <= 0 ||
                                        contentWidth >= 520);
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildFloatingLayers(
                                      context,
                                      state,
                                      swarmActiveCount: swarmActiveCount,
                                      includeCompactTodo:
                                          hasCompactTodoBar &&
                                          !putTodoInStatusBar,
                                    ),
                                    if (putTodoInStatusBar ||
                                        backgroundTaskCount > 0 ||
                                        swarmActiveCount > 0 ||
                                        (_showJumpToBottom &&
                                            !showSkeleton &&
                                            !showHistoryError))
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          6,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  if (putTodoInStatusBar)
                                                    Flexible(
                                                      flex: 3,
                                                      child: Align(
                                                        alignment: Alignment
                                                            .centerLeft,
                                                        child: ChatTodoFloatingWidget(
                                                          todos: state.todos,
                                                          expanded:
                                                              _todoExpanded,
                                                          onExpandedChanged:
                                                              (
                                                                value,
                                                              ) => setState(
                                                                () =>
                                                                    _todoExpanded =
                                                                        value,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                  if (backgroundTaskCount > 0 ||
                                                      swarmActiveCount > 0) ...[
                                                    if (putTodoInStatusBar)
                                                      const SizedBox(width: 6),
                                                    Flexible(
                                                      flex: 2,
                                                      child: Align(
                                                        alignment: Alignment
                                                            .centerLeft,
                                                        child: ChatWorkActivityPills(
                                                          backgroundTaskCount:
                                                              backgroundTaskCount,
                                                          backgroundTasks:
                                                              resolvedBackgroundTasks,
                                                          onStopBackgroundTask:
                                                              widget
                                                                  .onStopBackgroundTask,
                                                          swarmActiveCount:
                                                              swarmActiveCount,
                                                          onOpenSwarm: widget
                                                              .onOpenSwarm,
                                                          swarmController:
                                                              swarmController,
                                                          clock: widget.clock,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            if (_showJumpToBottom &&
                                                !showSkeleton &&
                                                !showHistoryError)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 8,
                                                ),
                                                child: ChatJumpToBottomPill(
                                                  onTap: _jumpToBottom,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            if (widget.composer == null)
                              ChatMetaBar(
                                usage: usage,
                                modelPillLabel: _modelPillLabel(state),
                                onTapModel: _handleModelPillTap,
                                onTapContext: () =>
                                    _openContextSheet(usage, state),
                              ),
                            if (widget.composer == null ||
                                !kAnimatedConversationPhases.contains(
                                  status.phase,
                                ))
                              ConversationStatusBar(
                                status: status,
                                state: state,
                                nowMs: nowMs,
                                showStopButton: busy && widget.composer == null,
                                onStop: _showStopScopeSheet,
                                onRetryNow: widget.onRetryNow,
                              ),
                            widget.composer ??
                                FallbackComposer(
                                  isRunning: busy || _controller.userHalting,
                                  onSend: widget.onSendMessage,
                                  onStop: _showStopScopeSheet,
                                  hintText: widget.isDraftNew
                                      ? l10n.chatDraftHint
                                      : l10n.chatInputHint,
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
        ),
      ),
    );
  }

  Future<void> _setSwarmMode(bool enabled) async {
    await applySwarmModeCommand(
      enabled: enabled,
      onSwarmModeChanged: widget.onSwarmModeChanged,
      commandPort: widget.commandPort,
      sessionId: widget.sessionId,
      readState: () => _controller.state,
      applyState: _controller.updateState,
    );
  }

  Future<void> _setTowerMode(bool enabled) async {
    await applyTowerModeCommand(
      enabled: enabled,
      onTowerModeChanged: widget.onTowerModeChanged,
      commandPort: widget.commandPort,
      sessionId: widget.sessionId,
      readState: () => _controller.state,
      applyState: _controller.updateState,
    );
  }

  Widget _buildFloatingLayers(
    BuildContext context,
    ConversationState state, {
    required int swarmActiveCount,
    bool includeCompactTodo = false,
  }) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final layers = <Widget>[
      if (state.swarmMode)
        ChatModeFloatingPill(
          modeKey: 'swarm',
          icon: Icons.hub_outlined,
          label: l10n.swarmModeLabel,
          statusLabel: l10n.modeStatusOn,
          extraInfo: swarmActiveCount > 0
              ? '${l10n.routeToolSubtasks} $swarmActiveCount'
              : null,
          secondaryLabel: widget.onOpenSwarm != null
              ? l10n.routeToolSubtasks
              : null,
          onSecondaryAction: widget.onOpenSwarm,
          onTurnOff: () => _setSwarmMode(false),
        ),
      if (state.towerMode)
        ChatModeFloatingPill(
          modeKey: 'tower',
          icon: Icons.account_tree_outlined,
          label: l10n.towerModeLabel,
          statusLabel: l10n.modeStatusOn,
          onTurnOff: () => _setTowerMode(false),
        ),
      if (state.todos.isNotEmpty && (_todoExpanded || includeCompactTodo))
        ChatTodoFloatingWidget(
          todos: state.todos,
          expanded: _todoExpanded,
          onExpandedChanged: (value) => setState(() => _todoExpanded = value),
        ),
    ];
    final queued = state.queue.queued;
    if (queued.isNotEmpty) {
      final preview = queued.first.textPreview.trim();
      layers.add(
        Container(
          key: const ValueKey('chat-queue-floating'),
          decoration: BoxDecoration(
            color: tokens.bgElevated,
            borderRadius: BorderRadius.circular(28),
            boxShadow: kFloatingSoftShadow,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onOpenQueue,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.queue_outlined,
                      size: 18,
                      color: tokens.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.chatQueueFloatingLabel(queued.length),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (state.planMode) {
      layers.add(
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            key: const ValueKey('chat-plan-floating'),
            decoration: BoxDecoration(
              color: tokens.bgElevated,
              borderRadius: BorderRadius.circular(28),
              boxShadow: kFloatingSoftShadow,
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_outlined, size: 16, color: tokens.brand),
                    const SizedBox(width: 6),
                    Text(
                      l10n.chatPlanFloatingLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (state.goal != null) {
      layers.add(
        ChatGoalFloatingWidget(
          goal: state.goal!,
          onGoalControl: widget.onGoalControl,
        ),
      );
    }
    if (layers.isEmpty) return const SizedBox.shrink();
    final children = <Widget>[];
    for (var i = 0; i < layers.length; i++) {
      if (i > 0) children.add(const SizedBox(height: 6));
      children.add(layers[i]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  bool _isBusy(ConversationState state, ConversationStatus status) {
    if (_controller.userHalting) return false;
    if (status.phase == ConversationPhase.stopping) return false;
    if (state.agentStatus == 'running' || state.activeRunningTurn != null) {
      return true;
    }
    switch (status.phase) {
      case ConversationPhase.thinking:
      case ConversationPhase.generating:
      case ConversationPhase.toolRunning:
      case ConversationPhase.retrying:
      case ConversationPhase.compacting:
      case ConversationPhase.awaitingApproval:
        return true;
      case ConversationPhase.idle:
      case ConversationPhase.scheduledCompaction:
      case ConversationPhase.stopping:
      case ConversationPhase.interrupted:
      case ConversationPhase.failed:
      case ConversationPhase.failedRecoverable:
      case ConversationPhase.backgroundRunning:
        return false;
    }
  }

  String? _modelPillLabel(ConversationState state) {
    final modelText = (state.model != null && state.model!.isNotEmpty)
        ? state.model
        : widget.modelLabel;
    final thinking = state.thinking;
    if (modelText == null || modelText.isEmpty) {
      if (thinking != null && thinking.isNotEmpty) {
        return 'thinking: $thinking';
      }
      return null;
    }
    if (thinking != null && thinking.isNotEmpty) {
      return '$modelText · thinking: $thinking';
    }
    return modelText;
  }

  Widget _buildFloatingHeader(
    BuildContext context,
    ConversationState state,
    ConversationStatus status,
  ) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final members = widget.onlineMembers ?? const <PresenceMember>[];
    final permission = _effectivePermissionMode(state);
    final (permIcon, permColor) = _permissionIcon(permission, tokens);
    return Row(
      children: [
        MuseCircleButton(
          key: const Key('chat-back-button'),
          icon: Icons.chevron_left,
          tooltip: l10n.commonBack,
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MinimumVisible(
                visible:
                    widget.composer != null &&
                    kAnimatedConversationPhases.contains(status.phase),
                minVisible: const Duration(milliseconds: 400),
                child: ChatHeaderThinkingIndicator(
                  label:
                      conversationPhaseLabel(l10n, status, state) ??
                      l10n.chatHeaderThinkingShort,
                  shortLabel: l10n.chatHeaderThinkingShort,
                ),
              ),
            ),
          ),
        ),
        MuseActionCapsule(
          children: [
            if (members.length > 1)
              IconButton(
                key: const Key('chat-presence-status-button'),
                tooltip: l10n.chatPresenceSheetTitle,
                icon: Icon(
                  Icons.people_outline_rounded,
                  size: 21,
                  color: tokens.textPrimary,
                ),
                onPressed: () => _showPresenceSheet(members),
              ),
            IconButton(
              key: const Key('chat-permission-button'),
              tooltip: l10n.chatPermissionTooltip,
              icon: Icon(
                permIcon,
                key: const Key('chat-permission-icon'),
                color: permColor,
                size: 22,
              ),
              onPressed: () => _showPermissionSheet(permission),
            ),
            IconButton(
              key: const Key('chat-options-button'),
              tooltip: 'Options',
              icon: const Icon(KimiLucideIcons.moreHorizontal, size: 22),
              onPressed: () => _openOptions(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInteractionCard(
    String interactionId,
    Map<String, dynamic> interaction,
  ) {
    final kind = readString(interaction['kind']) ?? 'approval';
    final request =
        readMap(interaction['request']) ??
        readMap(interaction['payload']) ??
        const <String, dynamic>{};
    Future<InteractionReplyOutcome> responder(
      String id,
      InteractionReplyInput reply,
    ) async {
      final callback = widget.onRespondInteraction;
      if (callback == null) return const InteractionReplyOutcome.success();
      return callback(widget.sessionId, id, reply);
    }

    if (kind == 'question') {
      return QuestionCard(
        key: ValueKey('interaction-card-$interactionId'),
        interactionId: interactionId,
        request: request,
        responder: responder,
        onRefreshRequested: widget.onRefreshRequested,
      );
    }
    return ApprovalCard(
      key: ValueKey('interaction-card-$interactionId'),
      interactionId: interactionId,
      request: request,
      responder: responder,
      onRefreshRequested: widget.onRefreshRequested,
      clock: widget.clock,
    );
  }

  // ---------------------------------------------------------------------------
  // 顶栏权限 / Options / 在线成员
  // ---------------------------------------------------------------------------

  String _effectivePermissionMode(ConversationState state) {
    return _localPermissionMode ??
        widget.permissionMode ??
        state.permissionMode ??
        widget.inheritedPermissionMode ??
        'manual';
  }

  (IconData, Color) _permissionIcon(String mode, KimiTokens tokens) {
    switch (mode) {
      case 'auto':
        return (Icons.error_outline, tokens.danger);
      case 'yolo':
        return (Icons.shield_outlined, tokens.warning);
      case 'manual':
      default:
        return (Icons.back_hand_outlined, tokens.textSecondary);
    }
  }

  Future<void> _showPermissionSheet(String currentMode) async {
    final selected = await showModalBottomSheet<({String mode, String scope})>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => PermissionSheet(
        currentMode: currentMode,
        scopeValues: widget.permissionScopeValues,
        onClearScope: widget.onClearPermissionScope == null
            ? null
            : (scope) async {
                Navigator.of(sheetContext).pop();
                await widget.onClearPermissionScope!(scope);
              },
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _localPermissionMode = selected.mode);
    final scopedCallback = widget.onScopedPermissionModeChanged;
    if (scopedCallback != null) {
      await scopedCallback(selected.scope, selected.mode);
      return;
    }
    final callback = widget.onPermissionModeChanged;
    if (callback != null) {
      callback(selected.mode);
      return;
    }
    final port = widget.commandPort;
    if (port != null) {
      try {
        await applyPermissionModeCommand(
          commandPort: port,
          sessionId: widget.sessionId,
          mode: selected.mode,
        );
      } catch (error) {
        if (!mounted) return;
        setState(() => _localPermissionMode = null);
        _showSnack(L10n.of(context).chatPermissionChangeFailed('$error'));
      }
    }
  }

  Future<void> _openOptions() async {
    final callback = widget.onOpenOptions;
    if (callback != null) {
      callback();
      return;
    }
    final state = _controller.state;
    var approvalCount = 0;
    var questionCount = 0;
    for (final interaction in state.interactions.values) {
      if (readString(interaction['status']) == 'ended') continue;
      if (readString(interaction['kind']) == 'question') {
        questionCount++;
      } else {
        approvalCount++;
      }
    }
    final session = SessionListItem(
      id: widget.sessionId,
      workspaceId: widget.workspaceId ?? '',
      title: widget.title,
      isBusy: state.agentStatus == 'running' || state.activeRunningTurn != null,
      hasPendingApproval: approvalCount > 0,
      pendingApprovalCount: approvalCount,
      hasPendingQuestion: questionCount > 0,
      pendingQuestionCount: questionCount,
      lastTurnId: state.latestTurn?.turnId,
    );
    await showSessionOptionsSheet(
      context,
      session: session,
      callbacks: SessionOptionsCallbacks(
        onPin: () => widget.onPin?.call(),
        onRename: () => widget.onRename?.call(),
        onFork: () => widget.onForkSession?.call(),
        onSideChat: () => widget.onSideChat?.call(),
        onArchive: () => widget.onArchive?.call(),
        onRestore: () => widget.onRestore?.call(),
        onDelete: () => widget.onDelete?.call(),
      ),
    );
  }

  Future<void> _showPresenceSheet(List<PresenceMember> members) async {
    await showChatPresenceSheet(context, members);
  }

  // ---------------------------------------------------------------------------
  // 上下文占用 / 模型选择
  // ---------------------------------------------------------------------------

  void _openContextSheet(ContextUsage usage, ConversationState state) {
    final customCompact = widget.onCompact;
    final port = widget.commandPort;
    Future<CompactAck> Function(String?) compactCallback;
    if (customCompact != null) {
      compactCallback = customCompact;
    } else if (port != null) {
      compactCallback = _defaultCompact;
    } else {
      compactCallback = (instruction) async =>
          const CompactAck(acceptedAs: 'compact', promptId: '');
    }
    showContextUsageSheet(
      context,
      usage: usage,
      loadContextUsage: widget.onLoadContextSummary,
      loadContextItems: widget.onLoadContextItems,
      initialShowModelContextOnly: _controller.showModelContextOnly,
      onShowModelContextOnlyChanged: (value) {
        _controller.setShowModelContextOnly(value);
        widget.onShowModelContextOnlyChanged?.call(value);
      },
      onCompact: compactCallback,
      onRefreshUsage: widget.onRefreshUsage,
      compacting: state.compacting,
    );
  }

  Future<CompactAck> _defaultCompact(String? instruction) {
    return _compactAction.compact(
      commandPort: widget.commandPort!,
      sessionId: widget.sessionId,
      instruction: instruction,
    );
  }

  Future<void> _handleModelPillTap() async {
    final external = widget.onOpenModelPicker;
    if (external != null) {
      external();
      return;
    }
    final models = widget.modelOptions;
    if (models == null || models.isEmpty) return;
    final state = _controller.state;
    final initialModel = (state.model != null && state.model!.isNotEmpty)
        ? state.model!
        : widget.modelLabel ?? models.first.id;
    final initialThinking = state.thinking ?? models.first.defaultEffort;
    final result = await showModelThinkingPickerSheet(
      context,
      models: models,
      initialSelection: ModelThinkingSelection(
        modelId: initialModel,
        thinking: initialThinking,
      ),
    );
    if (!mounted || result == null) return;
    final callback = widget.onModelThinkingChanged;
    if (callback != null) {
      callback(result);
      return;
    }
    final port = widget.commandPort;
    if (port != null) {
      try {
        await applyModelThinkingCommand(
          commandPort: port,
          sessionId: widget.sessionId,
          modelId: result.modelId,
          thinking: result.thinking,
        );
      } catch (error) {
        if (!mounted) return;
        _showSnack(L10n.of(context).chatModelUpdateFailed('$error'));
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 停止与 outbox 撤回
  // ---------------------------------------------------------------------------

  Future<void> _showStopScopeSheet() async {
    final scope = await showModalBottomSheet<StopScope>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => const StopScopeSheet(),
    );
    if (!mounted || scope == null) return;
    await _performStop(scope, includeBackground: false);
  }

  Future<void> _performStop(
    StopScope scope, {
    bool includeBackground = false,
  }) async {
    _controller.setUserHalting(true);
    StopResult? result;
    try {
      result = await executeStopCommand(
        onStop: widget.onStop,
        commandPort: widget.commandPort,
        sessionId: widget.sessionId,
        scope: scope,
        includeBackground: includeBackground,
      );
    } catch (error) {
      if (!mounted) return;
      _controller.setUserHalting(false);
      _showSnack(L10n.of(context).chatStopFailed('$error'));
      return;
    }
    if (!mounted) return;
    final pendingCount = result?.gatewayOutboxPendingCount ?? 0;
    if (pendingCount > 0) {
      final l10n = L10n.of(context);
      _showSnack(
        l10n.chatOutboxPendingNotice(pendingCount),
        action: SnackBarAction(
          label: l10n.chatWithdrawAll,
          onPressed: _withdrawAllOutbox,
        ),
      );
    }
  }

  Future<void> _withdrawAllOutbox() async {
    try {
      await executeWithdrawAllOutboxCommand(
        onWithdrawAllOutbox: widget.onWithdrawAllOutbox,
        commandPort: widget.commandPort,
        sessionId: widget.sessionId,
      );
    } catch (error) {
      if (!mounted) return;
      _showSnack(L10n.of(context).chatWithdrawFailed('$error'));
    }
  }
}
