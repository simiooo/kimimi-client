import 'dart:async';
import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../domain/conversation_domain.dart';

/// 会话详情页本地 UI 控制器。
///
/// 持有最新的 [ConversationState] 与纯 UI 视图偏好（默认 `expandedIds` 为空
/// = 全部折叠），并负责把流式更新合并进状态，保证用户手动展开的折叠块在
/// 后续 delta 重建时不会被意外收起。
class ChatViewController extends ChangeNotifier {
  ChatViewController({
    ConversationState initialState = const ConversationState(),
    Stream<ConversationState>? stateStream,
  }) : _rawState = initialState,
       _expandedIds = <String>{...initialState.ui.expandedIds},
       _showModelContextOnly = initialState.ui.showModelContextOnly,
       _stickyScrollBottom = initialState.ui.stickyScrollBottom {
    _state = _applyPrefs(_rawState);
    if (stateStream != null) {
      _subscription = stateStream.listen(_onStreamState);
    }
  }

  ConversationState _rawState;
  late ConversationState _state;
  Set<String> _expandedIds;
  bool _showModelContextOnly;
  bool _stickyScrollBottom;
  bool _userHalting = false;
  int _activeBackgroundTasks = 0;
  StreamSubscription<ConversationState>? _subscription;
  bool _disposed = false;

  /// 应用了本地 UI prefs（expandedIds / showModelContextOnly / sticky）的状态。
  ConversationState get state => _state;

  ConversationUiPrefs get uiPrefs => _state.ui;

  Set<String> get expandedIds => UnmodifiableSetView<String>(_expandedIds);

  bool get showModelContextOnly => _showModelContextOnly;

  bool get stickyScrollBottom => _stickyScrollBottom;

  bool get userHalting => _userHalting;

  int get activeBackgroundTasks => _activeBackgroundTasks;

  bool isExpanded(String key) => _expandedIds.contains(key);

  void attachStream(Stream<ConversationState>? stream) {
    _subscription?.cancel();
    _subscription = stream?.listen(_onStreamState);
  }

  void _onStreamState(ConversationState next) {
    if (_disposed) return;
    updateState(next);
  }

  void updateState(ConversationState next) {
    if (_disposed) return;
    if (identical(next, _rawState)) {
      if (_userHalting && !_isBusy(next)) {
        _userHalting = false;
        notifyListeners();
      }
      return;
    }
    _rawState = next;
    if (_userHalting && !_isBusy(next)) {
      _userHalting = false;
    }
    _state = _applyPrefs(_rawState);
    notifyListeners();
  }

  void toggleExpanded(String key) {
    if (_expandedIds.contains(key)) {
      _expandedIds = <String>{..._expandedIds}..remove(key);
    } else {
      _expandedIds = <String>{..._expandedIds, key};
    }
    _rebuildAfterPrefsChange();
  }

  void setExpanded(String key, bool expanded) {
    final has = _expandedIds.contains(key);
    if (has == expanded) return;
    final next = <String>{..._expandedIds};
    if (expanded) {
      next.add(key);
    } else {
      next.remove(key);
    }
    _expandedIds = next;
    _rebuildAfterPrefsChange();
  }

  void collapseAll() {
    if (_expandedIds.isEmpty) return;
    _expandedIds = <String>{};
    _rebuildAfterPrefsChange();
  }

  void setShowModelContextOnly(bool value) {
    if (_showModelContextOnly == value) return;
    _showModelContextOnly = value;
    _rebuildAfterPrefsChange();
  }

  void setStickyScrollBottom(bool value) {
    if (_stickyScrollBottom == value) return;
    _stickyScrollBottom = value;
    _rebuildAfterPrefsChange();
  }

  void setUserHalting(bool value) {
    if (_userHalting == value) return;
    _userHalting = value;
    if (!_disposed) notifyListeners();
  }

  void setActiveBackgroundTasks(int count) {
    final safe = count < 0 ? 0 : count;
    if (_activeBackgroundTasks == safe) return;
    _activeBackgroundTasks = safe;
    if (!_disposed) notifyListeners();
  }

  ConversationState _applyPrefs(ConversationState base) {
    return base.copyWith(
      ui: ConversationUiPrefs(
        expandedIds: Set<String>.unmodifiable(_expandedIds),
        showModelContextOnly: _showModelContextOnly,
        stickyScrollBottom: _stickyScrollBottom,
      ),
    );
  }

  void _rebuildAfterPrefsChange() {
    _state = _applyPrefs(_rawState);
    if (!_disposed) notifyListeners();
  }

  static bool _isBusy(ConversationState state) {
    return state.agentStatus == 'running' || state.activeRunningTurn != null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
