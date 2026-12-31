import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../app/ui/minimum_visible.dart';
import '../../../app/ui/scope_picker_bar.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';
import '../../notifications/application/focused_session_provider.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../sessions/domain/session_ids.dart';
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
  ChatViewController? _ownedController;
  bool _autoFollow = true;
  bool _showJumpToBottom = false;
  bool _todoExpanded = false;
  String? _localPermissionMode;
  String? _compactPromptId;
  String? _compactIdempotencyKey;

  final GlobalKey _listViewportKey = GlobalKey();
  final Map<String, GlobalKey> _itemGlobalKeys = <String, GlobalKey>{};
  List<String> _currentItemKeys = const <String>[];
  Timer? _saveDebounce;
  bool _restoring = false;
  bool _initialRestoreDone = false;
  bool _userInterruptedRestore = false;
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
  Set<String>? _projExpandedIds;
  bool? _projShowModelContextOnly;
  String? _projLocale;
  bool? _projActivityRunFolding;
  final GlobalKey _bottomOverlayKey = GlobalKey();
  bool _userTouchActive = false;

  bool get _userInteractingWithList {
    if (!_scrollController.hasClients) return _userTouchActive;
    return _scrollController.isUserInteractingWithList(
      touchActive: _userTouchActive,
    );
  }

  static const int _maxAnchorRestoreAttempts = 12;

  final Set<String> _shownNoticeSignatures = <String>{};
  final Set<String> _pendingNoticeSignatures = <String>{};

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
    );
    _scrollController.addListener(_handleScroll);
    _initialRestoreDone = _scopeKey == null;
    if (widget.controller == null) {
      _ownedController = ChatViewController(
        initialState: widget.state,
        stateStream: widget.stateStream,
      );
    }
    _autoFollow = _controller.uiPrefs.stickyScrollBottom;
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
    final cached = _timelineCache;
    final expandedIds = state.ui.expandedIds;
    if (cached != null &&
        identical(_projTurns, state.turns) &&
        identical(_projOptimistic, state.optimistic) &&
        identical(_projQueue, state.queue) &&
        identical(_projSettledPromptIds, state.settledPromptIds) &&
        identical(_projLastNotice, state.lastNotice) &&
        _projExpandedIds != null &&
        setEquals(_projExpandedIds, expandedIds) &&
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
    _projExpandedIds = expandedIds;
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

  ({String key, double topOffset})? _captureTopVisibleAnchor() {
    if (!_scrollController.hasClients) return null;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return null;
    final viewportBox = _listViewportKey.currentContext?.findRenderObject();
    if (viewportBox is! RenderBox ||
        !viewportBox.attached ||
        !viewportBox.hasSize) {
      return null;
    }
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    for (final key in _currentItemKeys) {
      if (key == 'history-error' ||
          key == 'loading-older' ||
          key == 'load-older-action') {
        continue;
      }
      final box = _itemGlobalKeys[key]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top + box.size.height > viewportTop + 2) {
        return (key: key, topOffset: top - viewportTop);
      }
    }
    return null;
  }

  Future<void> _triggerLoadOlder() async {
    final callback = widget.onLoadOlderHistory;
    if (callback == null || _loadingOlderInFlight || _restoring) return;
    final state = _controller.state;
    if (!state.hasMoreHistory || state.isLoadingOlder) return;
    final anchor = _captureTopVisibleAnchor();
    final wasNearTop =
        _scrollController.hasClients &&
        _scrollController.position.pixels <=
            _scrollController.position.minScrollExtent + 320;
    final pixelsBefore = _scrollController.hasClients
        ? _scrollController.position.pixels
        : 0.0;
    final maxExtentBefore = _scrollController.hasClients
        ? _scrollController.position.maxScrollExtent
        : 0.0;
    _loadingOlderInFlight = true;
    try {
      await callback();
    } catch (_) {
    } finally {
      _loadingOlderInFlight = false;
    }
    if (!mounted || anchor == null || !wasNearTop) return;
    _schedulePrependAnchorSettle(
      anchor,
      0,
      pixelsBefore: pixelsBefore,
      maxExtentBefore: maxExtentBefore,
    );
  }

  void _schedulePrependAnchorSettle(
    ({String key, double topOffset}) anchor,
    int attempt, {
    required double pixelsBefore,
    required double maxExtentBefore,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _userTouchActive || _restoring || attempt > 40) return;
      if (!_scrollController.hasClients) return;
      if (!_currentItemKeys.contains(anchor.key)) return;
      final position = _scrollController.position;
      final delta = _measureAnchorDelta(anchor.key, anchor.topOffset);
      if (delta != null) {
        if (delta.abs() > 0.5) {
          final target = (position.pixels + delta)
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
          if ((target - position.pixels).abs() > 0.1) {
            _scrollController.jumpTo(target);
          }
        }
        if (delta.abs() > 1.0 && attempt < 30) {
          _schedulePrependAnchorSettle(
            anchor,
            attempt + 1,
            pixelsBefore: pixelsBefore,
            maxExtentBefore: maxExtentBefore,
          );
        }
        return;
      }
      var target = position.pixels;
      if (attempt == 0) {
        final extentDelta = position.maxScrollExtent - maxExtentBefore;
        if (extentDelta > 0) {
          target = (pixelsBefore + extentDelta)
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
        }
      } else {
        var minMounted = _currentItemKeys.length;
        var maxMounted = -1;
        for (var i = 0; i < _currentItemKeys.length; i++) {
          final ctx = _itemGlobalKeys[_currentItemKeys[i]]?.currentContext;
          if (ctx != null && ctx.findRenderObject() != null) {
            if (i < minMounted) minMounted = i;
            if (i > maxMounted) maxMounted = i;
          }
        }
        final anchorIdx = _currentItemKeys.indexOf(anchor.key);
        final page = position.viewportDimension * 0.9;
        if (maxMounted >= 0 && anchorIdx < minMounted) {
          target = position.pixels - page;
        } else if (maxMounted >= 0 && anchorIdx > maxMounted) {
          target = position.pixels + page;
        } else {
          target = position.pixels <= position.maxScrollExtent / 2
              ? position.pixels + page
              : position.pixels - page;
        }
        target = target
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
      }
      if ((target - position.pixels).abs() > 0.1) {
        _scrollController.jumpTo(target);
      }
      _schedulePrependAnchorSettle(
        anchor,
        attempt + 1,
        pixelsBefore: pixelsBefore,
        maxExtentBefore: maxExtentBefore,
      );
    });
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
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
    _restoreToken++;
    _restoring = false;
    _initialRestoreDone = true;
    _userInterruptedRestore = true;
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
    try {
      if (_restoring) return;
      final store = widget.scrollPositionStore;
      final scope = _scopeKey;
      if (store == null || scope == null) return;
      final captured = _capturePosition(followBottom: _autoFollow);
      if (captured != null) {
        unawaited(store.write(scope, captured));
      }
    } catch (_) {}
  }

  ChatScrollPosition? _capturePosition({required bool followBottom}) {
    if (!_scrollController.hasClients) return null;
    try {
      final position = _scrollController.position;
      final pixels = position.pixels.isFinite ? position.pixels : 0.0;
      final maxExtent = position.maxScrollExtent.isFinite
          ? position.maxScrollExtent
          : pixels;
      final nearBottom = maxExtent - pixels <= 80;
      final followsBottom = followBottom || nearBottom;
      String? anchorKey;
      double offsetWithinItem = 0;
      final viewportBox = _listViewportKey.currentContext?.findRenderObject();
      if (viewportBox is RenderBox &&
          viewportBox.attached &&
          viewportBox.hasSize) {
        final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
        for (final key in _currentItemKeys) {
          final itemContext = _itemGlobalKeys[key]?.currentContext;
          final box = itemContext?.findRenderObject();
          if (box is! RenderBox || !box.attached || !box.hasSize) continue;
          final top = box.localToGlobal(Offset.zero).dy;
          final bottom = top + box.size.height;
          if (bottom > viewportTop + 2) {
            anchorKey = key;
            offsetWithinItem = top - viewportTop;
            break;
          }
        }
      }
      final pos = ChatScrollPosition(
        followBottom: followsBottom,
        anchorKey: anchorKey,
        offsetWithinItem: offsetWithinItem,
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
      final next = (position.pixels + delta).clamp(
        0.0,
        position.maxScrollExtent,
      );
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
    final target = pixels.isFinite
        ? pixels.clamp(0.0, position.maxScrollExtent).toDouble()
        : 0.0;
    if ((target - position.pixels).abs() > 0.1) {
      _scrollController.jumpTo(target);
    }
  }

  double? _measureAnchorDelta(String anchorKey, double savedOffset) {
    final viewportBox = _listViewportKey.currentContext?.findRenderObject();
    if (viewportBox is! RenderBox ||
        !viewportBox.attached ||
        !viewportBox.hasSize) {
      return null;
    }
    final itemBox = _itemGlobalKeys[anchorKey]?.currentContext
        ?.findRenderObject();
    if (itemBox is! RenderBox || !itemBox.attached || !itemBox.hasSize) {
      return null;
    }
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final itemTop = itemBox.localToGlobal(Offset.zero).dy;
    return (itemTop - viewportTop) - savedOffset;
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

  void _presentNotice(String signature, Map<String, dynamic> notice) {
    _pendingNoticeSignatures.remove(signature);
    if (!mounted) return;
    if (_shownNoticeSignatures.contains(signature)) return;
    _shownNoticeSignatures.add(signature);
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

  String _noticeSignature(Map<String, dynamic> notice) {
    final id =
        readString(notice['notice_id']) ??
        readString(notice['id']) ??
        readString(notice['code']) ??
        '';
    final ts =
        readString(notice['event_created_at']) ??
        readString(notice['created_at']) ??
        '';
    final title = readString(notice['title']) ?? '';
    final body =
        readString(notice['detail']) ??
        readString(notice['msg']) ??
        readString(notice['message']) ??
        '';
    return '$id|$ts|$title|$body';
  }

  void _scheduleNoticePresentation(ConversationState state) {
    final notice = state.lastNotice;
    if (notice == null) return;
    final signature = _noticeSignature(notice);
    if (_shownNoticeSignatures.contains(signature) ||
        _pendingNoticeSignatures.contains(signature)) {
      return;
    }
    _pendingNoticeSignatures.add(signature);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _pendingNoticeSignatures.remove(signature);
        return;
      }
      _presentNotice(signature, notice);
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
      listenable: Listenable.merge(<Listenable?>[
        _controller,
        widget.swarmController,
      ]),
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final state = _controller.state;
    final now = widget.clock?.call() ?? DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final status = deriveConversationStatus(
      state,
      userHalting: _controller.userHalting,
      activeBackgroundTasks: _controller.activeBackgroundTasks,
      nowMs: nowMs,
    );
    final busy = _isBusy(state, status);
    final usage = contextUsageFromState(state);
    _scheduleNoticePresentation(state);

    final effectiveLocale = resolveChatLocale(context, widget.locale);
    final entries = _projectTimelineCached(
      state,
      locale: effectiveLocale,
      activityRunFolding: widget.activityRunFolding,
    );
    final pendingInteractions = <MapEntry<String, Map<String, dynamic>>>[
      for (final entry in state.interactions.entries)
        if (readString(entry.value['status']) != 'ended') entry,
    ];

    final items = <Widget>[];
    final itemKeys = <String>[];
    void addItem(String key, Widget item) {
      items.add(item);
      itemKeys.add(key);
    }

    if (state.historyError != null) {
      addItem('history-error', _buildHistoryErrorCard(context, state));
    }
    if (state.isLoadingOlder) {
      itemKeys.add('loading-older');
      items.add(
        Padding(
          key: const Key('chat-loading-older'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Center(
            child: Text(
              l10n.chatLoadingOlderHistory,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.textTertiary),
            ),
          ),
        ),
      );
    } else if (state.hasMoreHistory && widget.onLoadOlderHistory != null) {
      addItem(
        'load-older-action',
        Align(
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              key: const Key('chat-load-older-button'),
              borderRadius: BorderRadius.circular(999),
              onTap: () => unawaited(_triggerLoadOlder()),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  l10n.chatLoadEarlierHistory,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textTertiary,
                    fontSize: tokens.fontSm,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final turnById = <String, ChatTurn>{
      for (final turn in state.turns) turn.turnId: turn,
    };
    final lastEntryIndexByTurnId = <String, int>{};
    for (var i = 0; i < entries.length; i++) {
      final turnId = _timelineEntryTurnId(entries[i]);
      if (turnId != null && turnId.isNotEmpty) {
        lastEntryIndexByTurnId[turnId] = i;
      }
    }
    final fileHistoryHostId = widget.hostId?.trim() ?? '';
    final canShowFileChanges = fileHistoryHostId.isNotEmpty;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry is QueueInlineEntry) continue;
      addItem(
        'entry:${entry.key}',
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: KeyedSubtree(
            key: ValueKey(entry.key),
            child: buildTimelineEntryWidget(
              context,
              entry,
              controller: _controller,
              actions: ChatTimelineActions(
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
              ),
              locale: effectiveLocale,
            ),
          ),
        ),
      );
      if (canShowFileChanges) {
        final turnId = _timelineEntryTurnId(entry);
        if (turnId != null &&
            turnId.isNotEmpty &&
            lastEntryIndexByTurnId[turnId] == i) {
          final turn = turnById[turnId];
          if (turn != null && turn.isEnded) {
            final turnNumber = turn.turnNumber ?? turn.ordinal;
            addItem(
              'file-changes-${turn.turnId}',
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TurnFileChangesCard(
                  hostId: fileHistoryHostId,
                  sessionId: widget.sessionId,
                  turnNumber: turnNumber,
                  turnKey: turn.turnId,
                ),
              ),
            );
          }
        }
      }
    }
    for (final entry in pendingInteractions) {
      addItem(
        'interaction:${entry.key}',
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildInteractionCard(entry.key, entry.value),
        ),
      );
    }
    final historyErrorText = widget.historyLoadError?.trim() ?? '';
    final hasVisibleContent =
        items.isNotEmpty ||
        state.turns.isNotEmpty ||
        state.optimistic.isNotEmpty;
    final showSkeleton = widget.isHistoryLoading && !hasVisibleContent;
    final showHistoryError =
        !widget.isHistoryLoading &&
        historyErrorText.isNotEmpty &&
        !hasVisibleContent;
    if (items.isEmpty && !showSkeleton && !showHistoryError) {
      addItem('empty', _buildEmptyState(context));
    }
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
    final resolvedBackgroundTasks = widget.backgroundBashTasks.isNotEmpty
        ? widget.backgroundBashTasks
        : deriveBackgroundBashTasks(
            state: state,
            taskStates: swarmController?.allTasks ?? const <SwarmTaskItem>[],
          );
    final activeBackgroundCount = _controller.activeBackgroundTasks;
    final backgroundTaskCount =
        activeBackgroundCount > resolvedBackgroundTasks.length
        ? activeBackgroundCount
        : resolvedBackgroundTasks.length;
    final swarmActiveCount = widget.swarmActiveCount > 0
        ? widget.swarmActiveCount
        : (swarmController?.activeSwarmCount ?? 0);
    final bottomOverlayHeight = _bottomOverlayHeight;
    _currentItemKeys = List<String>.unmodifiable(itemKeys);
    final validItemKeys = itemKeys.toSet();
    if (_itemGlobalKeys.length > validItemKeys.length) {
      _itemGlobalKeys.removeWhere((key, _) => !validItemKeys.contains(key));
    }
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
                          ? MinimumVisible(
                              key: const ValueKey('chat-history-skeleton-slot'),
                              visible: showSkeleton,
                              minVisible: const Duration(milliseconds: 250),
                              child: _ChatHistorySkeleton(
                                key: const ValueKey('chat-history-skeleton'),
                                topPadding: listTopPadding,
                              ),
                            )
                          : showHistoryError
                          ? _buildHistoryErrorView(context)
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
                                    if (notification
                                            is UserScrollNotification &&
                                        notification.direction !=
                                            ScrollDirection.idle) {
                                      FocusManager.instance.primaryFocus
                                          ?.unfocus();
                                    }
                                    if (notification
                                            is ScrollUpdateNotification &&
                                        notification.dragDetails != null) {
                                      final currentScope = FocusScope.of(
                                        context,
                                      );
                                      if (!currentScope.hasPrimaryFocus &&
                                          currentScope.hasFocus) {
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                      }
                                    }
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
                                    child: ScrollConfiguration(
                                      behavior: ScrollConfiguration.of(context)
                                          .copyWith(
                                            keyboardDismissBehavior:
                                                ScrollViewKeyboardDismissBehavior
                                                    .manual,
                                          ),
                                      child: ListView.builder(
                                        key: const ValueKey(
                                          'chat-history-list',
                                        ),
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
                                            final index = itemKeys.indexOf(
                                              itemKey,
                                            );
                                            return index >= 0 ? index : null;
                                          }
                                          return null;
                                        },
                                        itemBuilder: (context, index) {
                                          final itemKey = itemKeys[index];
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
                                              child: items[index],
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
                                                child: _JumpToBottomPill(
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

  String? _timelineEntryTurnId(UiTimelineEntry entry) {
    return switch (entry) {
      TurnMessageEntry e => e.turnId,
      ThinkingFoldEntry e => e.turnId,
      ToolFoldEntry e => e.turnId,
      ActivityRunGroupEntry e => e.turnId,
      CompactionDividerEntry e => e.turnId,
      SystemNoticeEntry e => e.turnId,
      OptimisticBubbleEntry _ => null,
      QueueInlineEntry _ => null,
    };
  }

  Widget _buildHistoryErrorView(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final message = widget.historyLoadError?.trim() ?? '';
    final retry = widget.onRetryHistoryLoad ?? widget.onRefreshHistory;
    return Center(
      key: const ValueKey('chat-history-error-view'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 96, 32, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 36,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: tokens.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                FilledButton(
                  key: const ValueKey('chat-history-retry-button'),
                  style: FilledButton.styleFrom(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(23),
                    ),
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 10,
                    ),
                  ),
                  onPressed: retry,
                  child: Text(l10n.commonRetry),
                ),
                if (widget.onOpenLogin != null)
                  TextButton(
                    key: const ValueKey('chat-error-login-button'),
                    onPressed: widget.onOpenLogin,
                    child: Text(l10n.sessionLoadLoginAction),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setSwarmMode(bool enabled) async {
    final cb = widget.onSwarmModeChanged;
    if (cb != null) {
      cb(enabled);
      return;
    }
    final port = widget.commandPort;
    final sid = widget.sessionId;
    if (port != null && sid != 'new') {
      await port.setAgentConfig(
        sessionId: sid,
        patch: AgentConfigPatch(swarmMode: enabled),
      );
    }
    _controller.updateState(_controller.state.copyWith(swarmMode: enabled));
  }

  Future<void> _setTowerMode(bool enabled) async {
    final cb = widget.onTowerModeChanged;
    if (cb != null) {
      cb(enabled);
      return;
    }
    final port = widget.commandPort;
    final sid = widget.sessionId;
    if (port != null && sid != 'new') {
      await port.setAgentConfig(
        sessionId: sid,
        patch: AgentConfigPatch(towerMode: enabled),
      );
    }
    _controller.updateState(_controller.state.copyWith(towerMode: enabled));
  }

  Widget _buildFloatingLayers(
    BuildContext context,
    ConversationState state, {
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
          extraInfo: (() {
            final activeCount = widget.swarmActiveCount > 0
                ? widget.swarmActiveCount
                : (widget.swarmController?.activeSwarmCount ?? 0);
            return activeCount > 0
                ? '${l10n.routeToolSubtasks} $activeCount'
                : null;
          })(),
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

  Widget _buildHistoryErrorCard(BuildContext context, ConversationState state) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: const Key('history-error-card'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 16, color: tokens.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.chatHistoryLoadFailed('${state.historyError}'),
              style: theme.textTheme.bodySmall?.copyWith(color: tokens.danger),
            ),
          ),
          if (widget.onLoadOlderHistory != null)
            TextButton(
              key: const Key('history-retry-button'),
              onPressed: () => unawaited(_triggerLoadOlder()),
              child: Text(l10n.commonRetry),
            )
          else if (widget.onRefreshHistory != null)
            TextButton(
              key: const Key('history-retry-button'),
              onPressed: widget.onRefreshHistory,
              child: Text(l10n.commonRetry),
            ),
        ],
      ),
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

  Widget _buildEmptyState(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return Padding(
      key: const Key('chat-empty-state'),
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(Icons.chat_bubble_outline, size: 32, color: tokens.textTertiary),
          const SizedBox(height: 10),
          Text(
            widget.isDraftNew ? l10n.chatStartNewChat : l10n.chatNoMessages,
            style: theme.textTheme.titleSmall?.copyWith(
              color: tokens.textSecondary,
            ),
          ),
          if (widget.isDraftNew)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.chatFirstMessageHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ),
        ],
      ),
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
      builder: (sheetContext) => _PermissionSheet(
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
        await port.setAgentConfig(
          sessionId: widget.sessionId,
          patch: AgentConfigPatch(permissionMode: selected.mode),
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
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    await showGentleSheet<void>(
      context,
      titleRow: Row(
        children: [
          Flexible(
            child: Text(
              l10n.chatPresenceSheetTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l10n.chatOnlineCount(members.length),
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
        ],
      ),
      child: _PresenceSheet(members: members),
    );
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

  Future<CompactAck> _defaultCompact(String? instruction) async {
    final port = widget.commandPort!;
    final promptId = _compactPromptId ??= generateCommandIdempotencyKey();
    final idempotencyKey = _compactIdempotencyKey ??=
        generateCommandIdempotencyKey();
    final ack = await port.compact(
      sessionId: widget.sessionId,
      instruction: instruction,
      promptId: promptId,
      idempotencyKey: idempotencyKey,
    );
    _compactPromptId = null;
    _compactIdempotencyKey = null;
    return ack;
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
        await port.setAgentConfig(
          sessionId: widget.sessionId,
          patch: AgentConfigPatch(
            model: result.modelId,
            thinking: result.thinking,
          ),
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
      builder: (sheetContext) => _StopScopeSheet(),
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
      final callback = widget.onStop;
      if (callback != null) {
        result = await callback(scope, includeBackground);
      } else if (widget.commandPort != null) {
        result = await widget.commandPort!.stopSession(
          StopInput(
            sessionId: widget.sessionId,
            scope: scope,
            includeBackground: includeBackground,
            includeGatewayOutbox: scope == StopScope.allPending,
          ),
        );
      } else {
        result = const StopResult(cancelled: true);
      }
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
    final callback = widget.onWithdrawAllOutbox;
    if (callback != null) {
      callback();
      return;
    }
    final port = widget.commandPort;
    if (port == null) return;
    try {
      await port.stopSession(
        StopInput(
          sessionId: widget.sessionId,
          scope: StopScope.allPending,
          includeGatewayOutbox: true,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showSnack(L10n.of(context).chatWithdrawFailed('$error'));
    }
  }
}

// -----------------------------------------------------------------------------
// 辅助 Widget
// -----------------------------------------------------------------------------

class _JumpToBottomPill extends StatelessWidget {
  const _JumpToBottomPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: const StadiumBorder(),
        shadows: kFloatingSoftShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        elevation: 0,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('chat-jump-to-bottom'),
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_downward,
                  size: 14,
                  color: tokens.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.chatBackToBottom,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresenceSheet extends StatelessWidget {
  const _PresenceSheet({required this.members});

  final List<PresenceMember> members;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: const Key('presence-sheet'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: ShapeDecoration(
        color: tokens.bgCanvas,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: members.length,
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final member = members[index];
            final trimmed = member.name.trim();
            final initial = trimmed.isEmpty
                ? '?'
                : trimmed.substring(0, 1).toUpperCase();
            return Padding(
              key: ValueKey('presence-member-${member.userId}'),
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tokens.bgElevated,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          initial,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          key: ValueKey('presence-online-dot-${member.userId}'),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: tokens.success,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: tokens.bgElevated,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          member.name,
                          key: ValueKey('presence-name-${member.userId}'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        if (member.isTyping)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.chatMemberTyping(member.name),
                              key: ValueKey('presence-typing-${member.userId}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        if (member.cursorLabel != null &&
                            member.cursorLabel!.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.chatMemberCursor(member.cursorLabel!.trim()),
                              key: ValueKey('presence-cursor-${member.userId}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.textTertiary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PermissionSheet extends StatefulWidget {
  const _PermissionSheet({
    required this.currentMode,
    this.scopeValues,
    this.onClearScope,
  });

  final String currentMode;
  final Map<ComposerConfigScope, String?>? scopeValues;
  final Future<void> Function(String scope)? onClearScope;

  @override
  State<_PermissionSheet> createState() => _PermissionSheetState();
}

class _PermissionSheetState extends State<_PermissionSheet> {
  ComposerConfigScope _scope = ComposerConfigScope.session;

  List<({String mode, String title, String description, IconData icon})>
  _options(AppLocalizations l10n) => [
    (
      mode: 'manual',
      title: l10n.chatPermissionManualTitle,
      description: l10n.chatPermissionManualDesc,
      icon: Icons.back_hand_outlined,
    ),
    (
      mode: 'yolo',
      title: l10n.chatPermissionYoloTitle,
      description: l10n.chatPermissionYoloDesc,
      icon: Icons.shield_outlined,
    ),
    (
      mode: 'auto',
      title: l10n.chatPermissionAutoTitle,
      description: l10n.chatPermissionAutoDesc,
      icon: Icons.error_outline,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final options = _options(l10n);
    final values = widget.scopeValues ?? const <ComposerConfigScope, String?>{};
    final rawValue = values[_scope]?.trim() ?? '';
    final hasOverride = rawValue.isNotEmpty;
    final resolved = resolveScopedValueFor(_scope, values);
    final highlightMode = resolved.value ?? widget.currentMode;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        child: Column(
          key: const Key('permission-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                l10n.chatPermissionSheetTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (widget.scopeValues != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ScopePickerBar(
                  key: const Key('permission-scope-picker'),
                  selected: _scope,
                  hasOverride: hasOverride,
                  inheritedSource: resolved.source == _scope
                      ? null
                      : resolved.source,
                  onChanged: (scope) => setState(() => _scope = scope),
                  onClear: widget.onClearScope == null
                      ? null
                      : () => widget.onClearScope!(_scope.name),
                ),
              ),
              const SizedBox(height: 6),
            ],
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: ValueKey('permission-option-${option.mode}'),
                  borderRadius: BorderRadius.circular(tokens.radiusLg),
                  onTap: () =>
                      Navigator.of(context)
                          .pop((mode: option.mode, scope: _scope.name)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: option.mode == highlightMode
                          ? tokens.brandSoft
                          : tokens.bgSurface,
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          option.icon,
                          size: 20,
                          color: option.mode == 'auto'
                              ? tokens.danger
                              : option.mode == 'yolo'
                              ? tokens.warning
                              : tokens.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.title,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                option.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (option.mode == highlightMode)
                          Icon(
                            Icons.check,
                            key: const Key('permission-selected-check'),
                            size: 18,
                            color: tokens.brand,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StopScopeSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: Column(
          key: const Key('stop-scope-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Text(
                l10n.chatStopSheetTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ListTile(
              key: const Key('stop-option-active'),
              leading: Icon(Icons.stop_circle_outlined, color: tokens.danger),
              title: Text(l10n.chatStopActiveTitle),
              subtitle: Text(l10n.chatStopActiveSubtitle),
              onTap: () => Navigator.of(context).pop(StopScope.active),
            ),
            ListTile(
              key: const Key('stop-option-all-pending'),
              leading: Icon(Icons.delete_sweep_outlined, color: tokens.danger),
              title: Text(l10n.chatStopAllPendingTitle),
              subtitle: Text(l10n.chatStopAllPendingSubtitle),
              onTap: () => Navigator.of(context).pop(StopScope.allPending),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatHistorySkeleton extends StatelessWidget {
  const _ChatHistorySkeleton({super.key, this.topPadding = 12});

  final double topPadding;

  static const List<(bool right, double widthFactor, double height)> _specs =
      <(bool, double, double)>[
        (false, 0.62, 64),
        (true, 0.48, 60),
        (false, 0.78, 84),
        (true, 0.56, 64),
        (false, 0.70, 72),
        (true, 0.44, 60),
      ];

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth > 860
            ? 860.0
            : constraints.maxWidth;
        final bubbleMax = available - 32;
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, topPadding, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final spec in _specs)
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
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
                            widthFactor: 0.62,
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                color: tokens.borderSubtle,
                                borderRadius: BorderRadius.circular(999),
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
    );
  }
}
