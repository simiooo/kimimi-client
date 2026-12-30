/// 多主机聚合收件箱控制器：跨主机并发拉取、单主机失败隔离与通知去重。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';

import '../data/inbox_session_fetcher.dart';
import '../domain/inbox_models.dart';

/// 单台主机加载状态。
enum InboxHostLoadStatus { loading, ready, error }

@immutable
class InboxHostLoadState {
  const InboxHostLoadState({
    required this.status,
    this.errorMessage,
    this.itemCount = 0,
  });

  const InboxHostLoadState.loading({this.itemCount = 0})
    : status = InboxHostLoadStatus.loading,
      errorMessage = null;

  const InboxHostLoadState.ready({this.itemCount = 0})
    : status = InboxHostLoadStatus.ready,
      errorMessage = null;

  const InboxHostLoadState.error(String this.errorMessage, {this.itemCount = 0})
    : status = InboxHostLoadStatus.error;

  final InboxHostLoadStatus status;
  final String? errorMessage;
  final int itemCount;

  bool get isLoading => status == InboxHostLoadStatus.loading;
  bool get isReady => status == InboxHostLoadStatus.ready;
  bool get isError => status == InboxHostLoadStatus.error;

  @override
  bool operator ==(Object other) {
    return other is InboxHostLoadState &&
        other.status == status &&
        other.errorMessage == errorMessage &&
        other.itemCount == itemCount;
  }

  @override
  int get hashCode => Object.hash(status, errorMessage, itemCount);
}

class _Semaphore {
  _Semaphore(int max) : _max = max < 1 ? 1 : max;

  final int _max;
  int _inUse = 0;
  final List<Completer<void>> _waiters = <Completer<void>>[];

  Future<T> run<T>(Future<T> Function() action) async {
    await _acquire();
    try {
      return await action();
    } finally {
      _release();
    }
  }

  Future<void> _acquire() {
    if (_inUse < _max) {
      _inUse++;
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    return completer.future;
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeAt(0);
      if (!next.isCompleted) next.complete();
      return;
    }
    if (_inUse > 0) _inUse--;
  }
}

/// 多主机聚合收件箱状态控制器。
class InboxController extends ChangeNotifier {
  InboxController({
    List<InboxHostDescriptor> hosts = const <InboxHostDescriptor>[],
    required this.fetcher,
    int maxConcurrentHosts = 3,
    this.autoRefreshInterval = const Duration(seconds: 15),
    this.perHostTimeout = const Duration(seconds: 8),
    this.onNewPendingItem,
    DateTime Function()? clock,
  }) : _maxConcurrentHosts = maxConcurrentHosts < 1 ? 1 : maxConcurrentHosts,
       _clock = clock ?? DateTime.now,
       _semaphore = _Semaphore(
         maxConcurrentHosts < 1 ? 1 : maxConcurrentHosts,
       ) {
    for (final host in hosts) {
      _hostById[host.hostId] = host;
      _loadStates[host.hostId] = const InboxHostLoadState.loading();
    }
    _hosts = List<InboxHostDescriptor>.of(hosts);
  }

  final InboxFetchHost fetcher;
  final int _maxConcurrentHosts;
  int get maxConcurrentHosts => _maxConcurrentHosts;
  final Duration perHostTimeout;
  final DateTime Function() _clock;
  final _Semaphore _semaphore;

  /// 仅当 `startAutoRefresh()` 被显式调用时才创建 Timer；构造时不自动启动。
  final Duration? autoRefreshInterval;

  /// 检测到新增待审批/提问条目时回调（首次加载仅建立基线不回调）。
  void Function(InboxItem item)? onNewPendingItem;

  List<InboxHostDescriptor> _hosts = <InboxHostDescriptor>[];
  final Map<String, InboxHostDescriptor> _hostById =
      <String, InboxHostDescriptor>{};
  final Map<String, List<InboxItem>> _itemsByHost = <String, List<InboxItem>>{};
  final Map<String, String?> _errorByHost = <String, String?>{};
  final Map<String, InboxHostLoadState> _loadStates =
      <String, InboxHostLoadState>{};
  final Map<String, int> _hostGen = <String, int>{};
  final Map<String, Future<void>> _hostInFlight = <String, Future<void>>{};
  final Set<String> _knownPendingKeys = <String>{};

  InboxFilter _filter = InboxFilter.all;
  String? _filterHostId;
  bool _isLoading = false;
  bool _initialLoaded = false;
  bool _disposed = false;
  DateTime? _lastRefreshAt;
  Future<void>? _refreshInFlight;
  Timer? _autoRefreshTimer;

  // ---------------------------------------------------------------------------
  // 只读状态

  List<InboxHostDescriptor> get hosts =>
      List<InboxHostDescriptor>.unmodifiable(_hosts);

  InboxFilter get filter => _filter;
  String? get filterHostId => _filterHostId;

  bool get isLoading => _isLoading;
  bool get isRefreshing => _refreshInFlight != null;
  bool get isInitialLoading => _isLoading && !_initialLoaded && items.isEmpty;
  DateTime? get lastRefreshAt => _lastRefreshAt;

  Map<String, InboxHostLoadState> get hostLoadStates =>
      Map<String, InboxHostLoadState>.unmodifiable(_loadStates);

  InboxHostLoadState loadStateFor(String hostId) =>
      _loadStates[hostId] ?? const InboxHostLoadState.loading();

  String? errorMessageFor(String hostId) => _errorByHost[hostId];

  List<InboxHostDescriptor> get failedHosts => <InboxHostDescriptor>[
    for (final host in _hosts)
      if (loadStateFor(host.hostId).isError) host,
  ];

  bool get hasAnyHostError => failedHosts.isNotEmpty;

  /// 所有主机都处于错误状态，且没有任何可用条目。
  bool get allHostsFailed =>
      _hosts.isNotEmpty &&
      _hosts.every((host) => loadStateFor(host.hostId).isError) &&
      items.isEmpty;

  /// 按分类优先级与更新时间排序后的全部候选条目。
  List<InboxItem> get items {
    final result = <InboxItem>[];
    for (final host in _hosts) {
      final hostItems = _itemsByHost[host.hostId];
      if (hostItems == null) continue;
      result.addAll(hostItems);
    }
    result.sort(compareInboxItems);
    return List<InboxItem>.unmodifiable(result);
  }

  List<InboxItem> get pendingItems =>
      items.where((item) => item.isPending).toList(growable: false);

  List<InboxItem> get runningItems =>
      items.where((item) => item.isRunning).toList(growable: false);

  /// 有待处理（待审批/待回答）的会话数。
  int get pendingSessionCount => pendingItems.length;

  /// 正在运行的会话数。
  int get runningSessionCount => runningItems.length;

  /// 底部导航角标计数（等于 [pendingSessionCount]）。
  int get totalBadgeCount => pendingSessionCount;

  /// 应用当前筛选条件后的条目（不触发网络请求）。
  List<InboxItem> get filteredItems {
    final hostFilter = _filterHostId;
    final currentFilter = _filter;
    return items
        .where((item) {
          if (hostFilter != null && item.hostId != hostFilter) return false;
          switch (currentFilter) {
            case InboxFilter.all:
              return true;
            case InboxFilter.pending:
              return item.isPending;
            case InboxFilter.running:
              return item.isRunning;
          }
        })
        .toList(growable: false);
  }

  int get filteredPendingCount =>
      filteredItems.where((item) => item.isPending).length;

  int get filteredRunningCount =>
      filteredItems.where((item) => item.isRunning).length;

  bool get isAutoRefreshActive => _autoRefreshTimer != null;

  // ---------------------------------------------------------------------------
  // 筛选（纯本地）

  void setFilter(InboxFilter value) {
    if (_filter == value) return;
    _filter = value;
    _notify();
  }

  void setFilterHostId(String? hostId) {
    if (_filterHostId == hostId) return;
    _filterHostId = hostId;
    _notify();
  }

  // ---------------------------------------------------------------------------
  // 主机列表动态更新

  /// 动态更新主机列表：新增主机触发增量拉取，移除主机清理其条目与状态。
  Future<void> updateHosts(List<InboxHostDescriptor> hosts) async {
    if (_disposed) return;
    final incoming = List<InboxHostDescriptor>.of(hosts);
    final incomingById = <String, InboxHostDescriptor>{
      for (final host in incoming) host.hostId: host,
    };

    final removedIds = _hostById.keys
        .where((id) => !incomingById.containsKey(id))
        .toList(growable: false);
    for (final id in removedIds) {
      _hostById.remove(id);
      _itemsByHost.remove(id);
      _errorByHost.remove(id);
      _loadStates.remove(id);
      _hostInFlight.remove(id);
      _hostGen[id] = (_hostGen[id] ?? 0) + 1;
      _knownPendingKeys.removeWhere((key) => key.startsWith('$id:'));
    }

    final added = <InboxHostDescriptor>[];
    for (final host in incoming) {
      final previous = _hostById[host.hostId];
      if (previous == null) {
        added.add(host);
        _loadStates[host.hostId] = const InboxHostLoadState.loading();
      } else if (previous.name != host.name) {
        final existing = _itemsByHost[host.hostId];
        if (existing != null) {
          _itemsByHost[host.hostId] = <InboxItem>[
            for (final item in existing) item.copyWith(hostName: host.name),
          ];
        }
      }
      _hostById[host.hostId] = host;
    }
    _hosts = incoming;

    if (_filterHostId != null && !incomingById.containsKey(_filterHostId)) {
      _filterHostId = null;
    }

    _notify();
    if (added.isEmpty) return;

    await Future.wait(
      added.map((host) {
        final token = _nextHostToken(host.hostId);
        return _fetchHost(host, token);
      }),
    );
    if (_disposed) return;
    _reconcilePendingNotifications();
    _notify();
  }

  // ---------------------------------------------------------------------------
  // 拉取

  /// 全量刷新（单飞合并：同一时间多次调用共享同一个 in-flight Future）。
  Future<void> refresh({bool force = false}) {
    if (_disposed) return Future<void>.value();
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    late final Future<void> future;
    future = _runFullRefresh().whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
    _refreshInFlight = future;
    return future;
  }

  /// 仅刷新指定主机并重算聚合，保留其他主机数据与状态。
  Future<void> refreshHost(String hostId) {
    if (_disposed) return Future<void>.value();
    final host = _hostById[hostId];
    if (host == null) return Future<void>.value();
    final existing = _hostInFlight[hostId];
    if (existing != null) return existing;
    final future = _runHostRefresh(host);
    _hostInFlight[hostId] = future;
    return future.whenComplete(() {
      if (identical(_hostInFlight[hostId], future)) {
        _hostInFlight.remove(hostId);
      }
    });
  }

  Future<void> _runFullRefresh() async {
    final snapshotHosts = List<InboxHostDescriptor>.of(_hosts);
    _isLoading = true;
    for (final host in snapshotHosts) {
      final previous = _loadStates[host.hostId];
      if (previous == null || previous.isError) {
        _loadStates[host.hostId] = InboxHostLoadState.loading(
          itemCount: _itemsByHost[host.hostId]?.length ?? 0,
        );
      }
    }
    _notify();

    if (snapshotHosts.isEmpty) {
      _isLoading = false;
      _lastRefreshAt = _clock();
      _notify();
      return;
    }

    await Future.wait(
      snapshotHosts.map((host) {
        final token = _nextHostToken(host.hostId);
        return _fetchHost(host, token);
      }),
    );

    if (_disposed) return;
    _isLoading = false;
    _lastRefreshAt = _clock();
    _reconcilePendingNotifications();
    _notify();
  }

  Future<void> _runHostRefresh(InboxHostDescriptor host) async {
    final hostId = host.hostId;
    _loadStates[hostId] = InboxHostLoadState.loading(
      itemCount: _itemsByHost[hostId]?.length ?? 0,
    );
    _notify();
    final token = _nextHostToken(hostId);
    await _fetchHost(host, token);
    if (_disposed) return;
    if (!(_refreshInFlight != null && !_initialLoaded)) {
      _reconcilePendingNotifications();
      _notify();
    }
  }

  int _nextHostToken(String hostId) {
    final next = (_hostGen[hostId] ?? 0) + 1;
    _hostGen[hostId] = next;
    return next;
  }

  Future<void> _fetchHost(InboxHostDescriptor host, int token) async {
    final hostId = host.hostId;
    try {
      final rawSessions = await _semaphore.run(() {
        return Future<List<Map<String, dynamic>>>.sync(() => fetcher(host))
            .timeout(perHostTimeout);
      });
      if (_disposed ||
          token != _hostGen[hostId] ||
          !_hostById.containsKey(hostId)) {
        return;
      }
      final parsed = <InboxItem>[];
      final seen = <String>{};
      for (final raw in rawSessions) {
        final item = InboxItem.fromSessionJson(raw, host: host);
        if (!item.isInboxCandidate) continue;
        if (item.sessionId.isEmpty) continue;
        if (!seen.add(item.sessionId)) continue;
        parsed.add(item);
      }
      _itemsByHost[hostId] = parsed;
      _errorByHost[hostId] = null;
      _loadStates[hostId] = InboxHostLoadState.ready(itemCount: parsed.length);
    } catch (error) {
      if (_disposed ||
          token != _hostGen[hostId] ||
          !_hostById.containsKey(hostId)) {
        return;
      }
      final message = _describeError(error);
      _errorByHost[hostId] = message;
      _loadStates[hostId] = InboxHostLoadState.error(
        message,
        itemCount: _itemsByHost[hostId]?.length ?? 0,
      );
    }
    _notify();
  }

  String _describeError(Object error) {
    final l10n = L10n.current;
    if (error is TimeoutException) return l10n.inboxConnectionTimeout;
    final text = error.toString().trim();
    if (text.isEmpty) return l10n.inboxConnectionFailed;
    return text.length > 200 ? '${text.substring(0, 200)}…' : text;
  }

  void _reconcilePendingNotifications() {
    final pendingItems = <InboxItem>[];
    for (final host in _hosts) {
      final hostItems = _itemsByHost[host.hostId];
      if (hostItems == null) continue;
      for (final item in hostItems) {
        if (item.isPending) pendingItems.add(item);
      }
    }
    final currentKeys = <String>{
      for (final item in pendingItems) item.notificationKey,
    };
    if (!_initialLoaded) {
      _knownPendingKeys
        ..clear()
        ..addAll(currentKeys);
      _initialLoaded = true;
      return;
    }
    final newKeys = currentKeys.difference(_knownPendingKeys);
    _knownPendingKeys
      ..clear()
      ..addAll(currentKeys);
    final callback = onNewPendingItem;
    if (newKeys.isEmpty || callback == null) return;
    final newItems = pendingItems
        .where((item) => newKeys.contains(item.notificationKey))
        .toList();
    newItems.sort(compareInboxItems);
    for (final item in newItems) {
      try {
        callback(item);
      } catch (_) {
        // 通知回调失败不得影响聚合刷新。
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 自动刷新生命周期

  void startAutoRefresh() {
    if (_disposed) return;
    if (_autoRefreshTimer != null) return;
    final interval = autoRefreshInterval;
    if (interval == null || interval <= Duration.zero) return;
    _autoRefreshTimer = Timer.periodic(interval, (_) {
      if (_disposed) return;
      refresh();
    });
  }

  void stopAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopAutoRefresh();
    onNewPendingItem = null;
    _refreshInFlight = null;
    _hostInFlight.clear();
    super.dispose();
  }
}
