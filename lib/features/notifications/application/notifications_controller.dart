import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/services/app_services.dart';
import '../../../core/db/daos.dart';
import '../../../l10n/l10n.dart';
import '../data/notifications_data_source.dart';
import '../data/system_notification_gateway.dart';
import '../domain/app_notification.dart';
import 'focused_session_provider.dart';

const String _readIdsSettingKey = 'notifications_read_ids_v1';
const String _cacheSettingKey = 'notifications_cache_v1';
const String _dismissedSettingKey = 'notifications_dismissed_keys_v1';
const int _maxDismissedKeys = 500;
const String _settingHostId = 'global';
const int _maxReadIds = 1000;
const int _maxCachedItems = 50;
const int _maxRetainedCompleted = 20;
const int _maxLiveItems = 80;

const Object _unset = Object();

/// 通知中心页面状态。
class NotificationsState {
  const NotificationsState({
    this.items = const <AppNotificationItem>[],
    this.isLoading = false,
    this.hasLoaded = false,
    this.errorMessage,
    this.isOfflineLikeStale = false,
    this.dismissedKeys = const <String>{},
  });

  final List<AppNotificationItem> items;
  final bool isLoading;
  final bool hasLoaded;
  final String? errorMessage;
  final bool isOfflineLikeStale;

  /// 已被消隐的逻辑归组键（`电脑+会话+类型`），跨刷新与重启持久化，
  /// 直到对应运行/待确认状态消失后自动清理，或由新的实时告警事件解除。
  final Set<String> dismissedKeys;

  /// 页面实际展示的通知：未读且未消隐的告警 + 仍在运行的任务行。
  /// 已读或被消隐的告警不再占行展示（用户确认“消掉”的语义）。
  List<AppNotificationItem> get visibleItems {
    return <AppNotificationItem>[
      for (final item in items)
        if (!dismissedKeys.contains(notificationLogicalKey(item)) &&
            (item.kind == AppNotificationKinds.running || item.isUnread))
          item,
    ];
  }

  /// 计入底部铃铛角标的未读数量（运行中条目恒不计入）。
  int get unreadCount => items
      .where(
        (item) =>
            item.isUnread &&
            !dismissedKeys.contains(notificationLogicalKey(item)),
      )
      .length;

  NotificationsState copyWith({
    List<AppNotificationItem>? items,
    bool? isLoading,
    bool? hasLoaded,
    Object? errorMessage = _unset,
    bool? isOfflineLikeStale,
    Set<String>? dismissedKeys,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      isOfflineLikeStale: isOfflineLikeStale ?? this.isOfflineLikeStale,
      dismissedKeys: dismissedKeys ?? this.dismissedKeys,
    );
  }
}

/// 通知中心控制器（非 autoDispose：内存状态跨 push/pop 常驻，角标当帧生效）。
final notificationsControllerProvider =
    NotifierProvider<NotificationsController, NotificationsState>(
      NotificationsController.new,
    );

/// 底部悬浮铃铛角标使用的同步未读数量。
final notificationsUnreadCountProvider = Provider<int>((ref) {
  return ref.watch(
    notificationsControllerProvider.select((state) => state.unreadCount),
  );
});

class NotificationsController extends Notifier<NotificationsState> {
  bool _started = false;
  bool _disposed = false;
  int _loadSeq = 0;
  Set<String>? _readIds;
  Future<void>? _persistenceFuture;

  /// 上次拉取时仍在运行的会话：`hostId:sessionId -> 通知条目`。
  Map<String, AppNotificationItem> _previousRunning =
      <String, AppNotificationItem>{};

  /// 控制器检测到的「刚完成」通知，跨刷新保留直到已读。
  List<AppNotificationItem> _retainedCompleted = <AppNotificationItem>[];

  bool get _isMounted => !_disposed && ref.mounted;

  @override
  NotificationsState build() {
    ref.onDispose(() {
      _disposed = true;
    });
    return const NotificationsState();
  }

  /// 页面进入时调用；仅首次执行一次，重复调用 no-op。
  Future<void> ensureLoaded() {
    if (_started || _disposed) return Future<void>.value();
    _started = true;
    return _bootstrap();
  }

  /// 主动刷新（下拉刷新 / 重试按钮）。
  Future<void> refresh() async {
    _started = true;
    await _ensurePersistenceLoaded();
    if (!_isMounted) return;
    await _fetch();
  }

  Future<void> _bootstrap() async {
    if (!_isMounted) return;
    await _ensurePersistenceLoaded();
    if (!_isMounted) return;
    await _fetch();
  }

  /// 先同步更新内存已读集合与列表状态，再异步持久化（已读即时生效）。
  Future<void> markRead(String id) async {
    if (id.isEmpty) return;
    final readIds = _readIds ??= <String>{};
    readIds.remove(id);
    readIds.add(id);
    _trimReadIds(readIds);
    var changed = false;
    final updated = <AppNotificationItem>[];
    for (final item in state.items) {
      if (item.id == id && !item.isRead) {
        updated.add(item.copyWith(isRead: true));
        changed = true;
      } else {
        updated.add(item);
      }
    }
    if (changed) {
      state = state.copyWith(items: updated);
    }
    await _persistAll();
  }

  /// 写入或更新一条由实时事件桥接产生的通知。
  ///
  /// 同步更新内存状态（角标当帧生效），随后持久化缓存与已读集合；同 ID 且内容
  /// 一致时幂等返回。非 `live-` 前缀的 ID 会自动加上前缀，便于 [refresh] 保留。
  Future<void> upsertLiveNotification(AppNotificationItem item) async {
    if (!_isMounted || item.id.isEmpty) return;
    final normalized = _normalizeLiveItem(item);
    if (_isFocusedViewing(normalized.hostId, normalized.sessionId)) {
      _markSessionReadInMemory(normalized.hostId, normalized.sessionId);
      final readIds = _readIds ??= <String>{};
      readIds.remove(normalized.id);
      readIds.add(normalized.id);
      _trimReadIds(readIds);
    }
    if (normalized.kind != AppNotificationKinds.running &&
        !normalized.isRead &&
        !_isFocusedViewing(normalized.hostId, normalized.sessionId)) {
      final lkey = notificationLogicalKey(normalized);
      if (state.dismissedKeys.contains(lkey)) {
        final nextDismissed = Set<String>.of(state.dismissedKeys)..remove(lkey);
        state = state.copyWith(dismissedKeys: nextDismissed);
      }
    }
    if (!_applyLiveItem(normalized)) return;
    await _ensurePersistenceLoaded();
    if (!_isMounted) return;
    final readIds = _readIds ?? <String>{};
    if (readIds.contains(normalized.id)) {
      _applyReadFlag(normalized.id);
    }
    await _persistAll();
  }

  AppNotificationItem _normalizeLiveItem(AppNotificationItem item) {
    if (item.id.startsWith('live-')) return item;
    return AppNotificationItem(
      id: 'live-${item.id}',
      hostId: item.hostId,
      sessionId: item.sessionId,
      workspaceId: item.workspaceId,
      projectName: item.projectName,
      title: item.title,
      body: item.body,
      kind: item.kind,
      updatedAtMs: item.updatedAtMs,
      isRead: item.isRead,
    );
  }

  /// 返回是否有内容变化需要持久化。
  bool _applyLiveItem(AppNotificationItem item) {
    final readIds = _readIds ?? <String>{};
    final resolved = item.copyWith(
      isRead: item.isRead || readIds.contains(item.id),
    );
    final items = state.items;
    final index = items.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) {
      final existing = items[index];
      final merged = resolved.copyWith(
        isRead: existing.isRead || resolved.isRead,
      );
      if (_sameNotificationContent(existing, merged)) return false;
      final next = List<AppNotificationItem>.of(items);
      next[index] = merged;
      final deduped = _dedupeBySessionKind(_sortByUpdatedAtDesc(next));
      state = state.copyWith(items: deduped, hasLoaded: true);
      return true;
    }
    final next = <AppNotificationItem>[resolved, ...items];
    final deduped = _dedupeBySessionKind(_sortByUpdatedAtDesc(next));
    final capped = deduped.length > _maxLiveItems
        ? deduped.sublist(0, _maxLiveItems)
        : deduped;
    state = state.copyWith(items: capped, hasLoaded: true);
    return true;
  }

  bool _isFocusedViewing(String hostId, String sessionId) {
    final targetHost = hostId.trim();
    final targetSession = sessionId.trim();
    if (targetHost.isEmpty || targetSession.isEmpty) return false;
    try {
      return ref
          .read(focusedSessionProvider)
          .isViewing(targetHost, targetSession);
    } catch (_) {
      return false;
    }
  }

  List<AppNotificationItem> _sortByUpdatedAtDesc(
    List<AppNotificationItem> items,
  ) {
    final sorted = List<AppNotificationItem>.of(items);
    sorted.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return sorted;
  }

  /// 同一 `(hostId, sessionId, kind)` 只保留最新一条（入参需按时间倒序）。
  List<AppNotificationItem> _dedupeBySessionKind(
    List<AppNotificationItem> items,
  ) {
    if (items.isEmpty) return items;
    final seen = <String>{};
    final result = <AppNotificationItem>[];
    for (final item in items) {
      if (item.hostId.isEmpty || item.sessionId.isEmpty) {
        result.add(item);
        continue;
      }
      final key = '${item.hostId}\u0001${item.sessionId}\u0001${item.kind}';
      if (seen.add(key)) result.add(item);
    }
    if (result.length == items.length) return items;
    return result;
  }

  void _applyReadFlag(String id) {
    var changed = false;
    final updated = <AppNotificationItem>[];
    for (final item in state.items) {
      if (item.id == id && !item.isRead) {
        updated.add(item.copyWith(isRead: true));
        changed = true;
      } else {
        updated.add(item);
      }
    }
    if (changed) {
      state = state.copyWith(items: updated);
    }
  }

  bool _sameNotificationContent(AppNotificationItem a, AppNotificationItem b) {
    return a.id == b.id &&
        a.hostId == b.hostId &&
        a.sessionId == b.sessionId &&
        a.workspaceId == b.workspaceId &&
        a.projectName == b.projectName &&
        a.title == b.title &&
        a.body == b.body &&
        a.kind == b.kind &&
        a.updatedAtMs == b.updatedAtMs &&
        a.isRead == b.isRead;
  }

  /// 全部标为已读：先同步清空未读数量，再异步持久化。
  Future<void> markAllRead() async {
    final readIds = _readIds ??= <String>{};
    final nextDismissed = Set<String>.of(state.dismissedKeys);
    final updated = <AppNotificationItem>[];
    var changed = false;
    for (final item in state.items) {
      if (item.kind != AppNotificationKinds.running) {
        nextDismissed.add(notificationLogicalKey(item));
      }
      if (item.isUnread) {
        readIds.remove(item.id);
        readIds.add(item.id);
        updated.add(item.copyWith(isRead: true));
        changed = true;
      } else {
        updated.add(item);
      }
    }
    _trimReadIds(readIds);
    if (nextDismissed.length > _maxDismissedKeys) {
      final overflow = nextDismissed.length - _maxDismissedKeys;
      for (final key in nextDismissed.take(overflow).toList()) {
        nextDismissed.remove(key);
      }
    }
    if (changed || nextDismissed.length != state.dismissedKeys.length) {
      state = state.copyWith(items: updated, dismissedKeys: nextDismissed);
    }
    unawaited(_cancelAllSystemAlerts());
    await _persistAll();
  }

  /// 左右滑消除单条通知：同步消未读与隐藏该行、加入消隐键防止刷新复活，并撤回对应系统推送。
  Future<void> dismiss(AppNotificationItem item) async {
    if (item.id.isEmpty && item.sessionId.isEmpty) return;
    final lkey = notificationLogicalKey(item);
    final nextDismissed = Set<String>.of(state.dismissedKeys)..add(lkey);
    final idsToMark = <String>{item.id};
    final updated = <AppNotificationItem>[];
    for (final existing in state.items) {
      final same =
          existing.id == item.id || notificationLogicalKey(existing) == lkey;
      if (same) {
        if (existing.id.isNotEmpty) idsToMark.add(existing.id);
        if (!existing.isRead) {
          updated.add(existing.copyWith(isRead: true));
          continue;
        }
      }
      updated.add(existing);
    }
    final readIds = _readIds ??= <String>{};
    for (final id in idsToMark) {
      if (id.isEmpty) continue;
      readIds.remove(id);
      readIds.add(id);
    }
    _trimReadIds(readIds);
    state = state.copyWith(items: updated, dismissedKeys: nextDismissed);
    unawaited(_cancelSystemForItemIds(idsToMark));
    await _persistAll();
  }

  SystemNotificationGateway? _systemGatewayOrNull() {
    try {
      return ref.read(systemNotificationGatewayProvider);
    } catch (_) {
      return null;
    }
  }

  Future<void> _cancelAllSystemAlerts() async {
    try {
      await _systemGatewayOrNull()?.cancelAllNotifications();
    } catch (_) {}
  }

  Future<void> _cancelSystemForItemIds(Iterable<String> ids) async {
    final gateway = _systemGatewayOrNull();
    if (gateway == null) return;
    final candidates = <String>{};
    for (final id in ids) {
      if (id.isEmpty) continue;
      candidates.add(id);
      if (id.startsWith('live-')) {
        candidates.add(id.substring('live-'.length));
      } else {
        candidates.add('live-$id');
      }
    }
    for (final candidate in candidates) {
      try {
        await gateway.cancelNotification(candidate);
      } catch (_) {}
    }
  }

  /// 打开某会话时联动清除该会话全部通知的未读状态（同步更新，后台持久化）。
  void markSessionRead(String hostId, String sessionId) {
    _markSessionReadInMemory(hostId, sessionId);
    final nextDismissed = Set<String>.of(state.dismissedKeys);
    final matchedIds = <String>{};
    var changed = false;
    for (final item in state.items) {
      if (item.hostId == hostId && item.sessionId == sessionId) {
        if (item.id.isNotEmpty) matchedIds.add(item.id);
        if (item.kind != AppNotificationKinds.running &&
            nextDismissed.add(notificationLogicalKey(item))) {
          changed = true;
        }
      }
    }
    if (changed) {
      state = state.copyWith(dismissedKeys: nextDismissed);
    }
    unawaited(_cancelSystemForItemIds(matchedIds));
    unawaited(_persistAll());
  }

  bool _markSessionReadInMemory(String hostId, String sessionId) {
    if (hostId.isEmpty || sessionId.isEmpty) return false;
    final readIds = _readIds ??= <String>{};
    var changed = false;
    final updated = <AppNotificationItem>[];
    for (final item in state.items) {
      if (item.hostId == hostId && item.sessionId == sessionId) {
        if (!item.isRead) {
          updated.add(item.copyWith(isRead: true));
          changed = true;
        } else {
          updated.add(item);
        }
        if (item.isUnread) {
          readIds.remove(item.id);
          readIds.add(item.id);
        }
      } else {
        updated.add(item);
      }
    }
    _trimReadIds(readIds);
    if (changed) {
      state = state.copyWith(items: updated);
    }
    return changed;
  }

  Future<void> _fetch() async {
    if (!_isMounted) return;
    final seq = ++_loadSeq;
    final hasItems = state.items.isNotEmpty;
    state = state.copyWith(
      isLoading: !hasItems,
      errorMessage: null,
      isOfflineLikeStale: false,
    );
    List<AppNotificationItem> fetched;
    try {
      fetched = await ref.read(notificationsDataSourceProvider).fetchItems();
    } catch (_) {
      if (!_isMounted || seq != _loadSeq) return;
      state = state.copyWith(
        isLoading: false,
        hasLoaded: true,
        errorMessage: L10n.current.notifLoadFailed,
        isOfflineLikeStale: state.items.isNotEmpty,
      );
      return;
    }
    if (!_isMounted || seq != _loadSeq) return;
    final merged = _mergeWithLiveItems(_mergeWithCompletions(fetched));
    final readIds = _readIds ??= <String>{};
    final applied = <AppNotificationItem>[];
    for (final item in merged) {
      final viewing = _isFocusedViewing(item.hostId, item.sessionId);
      final logicalDismissed = state.dismissedKeys.contains(
        notificationLogicalKey(item),
      );
      final shouldRead =
          item.isRead ||
          readIds.contains(item.id) ||
          viewing ||
          logicalDismissed;
      if (viewing && item.id.isNotEmpty && !readIds.contains(item.id)) {
        readIds.remove(item.id);
        readIds.add(item.id);
      }
      applied.add(
        shouldRead && !item.isRead ? item.copyWith(isRead: true) : item,
      );
    }
    _trimReadIds(readIds);
    final pendingKeys = <String>{};
    final runningKeys = <String>{};
    for (final item in fetched) {
      final key = notificationLogicalKey(item);
      if (item.kind == AppNotificationKinds.approval ||
          item.kind == AppNotificationKinds.question) {
        pendingKeys.add(key);
      } else if (item.kind == AppNotificationKinds.running) {
        runningKeys.add(key);
      }
    }
    final liveKeys = <String>{
      for (final item in state.items)
        if (item.id.startsWith('live-')) notificationLogicalKey(item),
    };
    final nextDismissed = <String>{
      for (final key in state.dismissedKeys)
        if (_keepDismissedKey(key, pendingKeys, runningKeys, liveKeys)) key,
    };
    for (final item in applied) {
      if (item.kind != AppNotificationKinds.running &&
          _isFocusedViewing(item.hostId, item.sessionId)) {
        nextDismissed.add(notificationLogicalKey(item));
      }
    }
    _trimDismissedKeys(nextDismissed);
    final deduped = _dedupeBySessionKind(applied);
    state = state.copyWith(
      items: deduped,
      dismissedKeys: nextDismissed,
      isLoading: false,
      hasLoaded: true,
      errorMessage: null,
      isOfflineLikeStale: false,
    );
    await _persistAll();
  }

  List<AppNotificationItem> _mergeWithCompletions(
    List<AppNotificationItem> fetched,
  ) {
    final readIds = _readIds ?? <String>{};
    final currentRunning = <String, AppNotificationItem>{};
    final pendingSessions = <String>{};
    for (final item in fetched) {
      final sessionKey = _sessionKey(item.hostId, item.sessionId);
      if (item.kind == AppNotificationKinds.running) {
        currentRunning[sessionKey] = item;
      } else if (item.kind == AppNotificationKinds.approval ||
          item.kind == AppNotificationKinds.question) {
        pendingSessions.add(sessionKey);
      }
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final generated = <AppNotificationItem>[];
    for (final entry in _previousRunning.entries) {
      if (currentRunning.containsKey(entry.key)) continue;
      if (pendingSessions.contains(entry.key)) continue;
      final previous = entry.value;
      final id = '${previous.hostId}:${previous.sessionId}:completed:$nowMs';
      if (readIds.contains(id)) continue;
      generated.add(
        AppNotificationItem(
          id: id,
          hostId: previous.hostId,
          sessionId: previous.sessionId,
          workspaceId: previous.workspaceId,
          projectName: previous.projectName,
          title: previous.title,
          body: L10n.current.notifCompletedBody,
          kind: AppNotificationKinds.completed,
          updatedAtMs: nowMs,
        ),
      );
    }
    _previousRunning = currentRunning;

    final retained = <AppNotificationItem>[...generated, ..._retainedCompleted];
    final seen = <String>{};
    final nextRetained = <AppNotificationItem>[];
    for (final item in retained) {
      if (item.id.isEmpty || !seen.add(item.id)) continue;
      if (readIds.contains(item.id)) continue;
      nextRetained.add(item);
      if (nextRetained.length >= _maxRetainedCompleted) break;
    }
    _retainedCompleted = nextRetained;

    final fetchedIds = <String>{for (final item in fetched) item.id};
    final merged = <AppNotificationItem>[
      ...fetched,
      for (final item in _retainedCompleted)
        if (!fetchedIds.contains(item.id)) item,
    ];
    merged.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return merged;
  }

  /// 保留当前列表中由实时事件产生的条目（`live-` 前缀），避免兜底刷新抹掉。
  List<AppNotificationItem> _mergeWithLiveItems(
    List<AppNotificationItem> merged,
  ) {
    final liveItems = <AppNotificationItem>[
      for (final item in state.items)
        if (item.id.startsWith('live-')) item,
    ];
    if (liveItems.isEmpty) return merged;
    final seen = <String>{for (final item in merged) item.id};
    final extras = <AppNotificationItem>[
      for (final item in liveItems)
        if (seen.add(item.id)) item,
    ];
    if (extras.isEmpty) return merged;
    final combined = <AppNotificationItem>[...merged, ...extras];
    combined.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return combined;
  }

  Future<void> _ensurePersistenceLoaded() {
    return _persistenceFuture ??= _loadPersistence();
  }

  Future<void> _loadPersistence() async {
    final readIds = _readIds ??= <String>{};
    final services = _servicesOrNull();
    if (services == null) return;
    final repo = SettingsRepository(services.db);
    final owner = services.ownerUserKeyFor(_settingHostId);

    final storedIds = <String>[];
    try {
      final raw = await repo.getSetting(
        key: _readIdsSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
      );
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is String && entry.isNotEmpty) storedIds.add(entry);
          }
        }
      }
    } catch (_) {}

    final loaded = <String>{};
    for (final id in storedIds) {
      loaded.remove(id);
      loaded.add(id);
    }
    // 合并加载前已在内存中同步标记的已读 ID，避免竞态丢已读。
    for (final id in readIds) {
      loaded.remove(id);
      loaded.add(id);
    }
    _trimReadIds(loaded);
    _readIds = loaded;

    final cachedItems = <AppNotificationItem>[];
    try {
      final rawCache = await repo.getSetting(
        key: _cacheSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
      );
      if (rawCache != null && rawCache.isNotEmpty) {
        final decoded = jsonDecode(rawCache);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is Map) {
              final item = AppNotificationItem.fromJson(
                Map<String, dynamic>.from(entry),
              );
              if (item.id.isNotEmpty) cachedItems.add(item);
            }
          }
        }
      }
    } catch (_) {}

    final loadedDismissed = <String>{};
    try {
      final rawDismissed = await repo.getSetting(
        key: _dismissedSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
      );
      if (rawDismissed != null && rawDismissed.isNotEmpty) {
        final decoded = jsonDecode(rawDismissed);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is String && entry.isNotEmpty) loadedDismissed.add(entry);
          }
        }
      }
    } catch (_) {}
    // 合并加载前已在内存中消隐的键，避免启动竞态丢消隐。
    for (final key in state.dismissedKeys) {
      loadedDismissed.remove(key);
      loadedDismissed.add(key);
    }
    while (loadedDismissed.length > _maxDismissedKeys) {
      loadedDismissed.remove(loadedDismissed.first);
    }

    if (!_isMounted) return;
    if (loadedDismissed.isNotEmpty) {
      state = state.copyWith(dismissedKeys: Set<String>.of(loadedDismissed));
    }
    if (cachedItems.isNotEmpty && state.items.isEmpty) {
      final applied = <AppNotificationItem>[
        for (final item in cachedItems)
          loaded.contains(item.id) && !item.isRead
              ? item.copyWith(isRead: true)
              : item,
      ];
      state = state.copyWith(items: applied);
      _previousRunning = <String, AppNotificationItem>{
        for (final item in applied)
          if (item.kind == AppNotificationKinds.running)
            _sessionKey(item.hostId, item.sessionId): item,
      };
      _retainedCompleted = <AppNotificationItem>[
        for (final item in applied)
          if (item.kind == AppNotificationKinds.completed && item.isUnread)
            item,
      ];
    }
  }

  Future<void> _persistAll() async {
    final services = _servicesOrNull();
    if (services == null) return;
    final repo = SettingsRepository(services.db);
    final owner = services.ownerUserKeyFor(_settingHostId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final readIds = (_readIds ??= <String>{});
    try {
      await repo.upsertSetting(
        key: _readIdsSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
        value: jsonEncode(readIds.toList(growable: false)),
        nowMs: nowMs,
      );
    } catch (_) {}
    try {
      await repo.upsertSetting(
        key: _dismissedSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
        value: jsonEncode(state.dismissedKeys.toList(growable: false)),
        nowMs: nowMs,
      );
    } catch (_) {}
    try {
      final cache = state.items
          .take(_maxCachedItems)
          .map((item) => item.toJson())
          .toList(growable: false);
      await repo.upsertSetting(
        key: _cacheSettingKey,
        ownerUserKey: owner,
        hostId: _settingHostId,
        value: jsonEncode(cache),
        nowMs: nowMs,
      );
    } catch (_) {}
  }

  AppServices? _servicesOrNull() {
    try {
      return ref.read(appServicesProvider);
    } catch (_) {
      return null;
    }
  }

  bool _keepDismissedKey(
    String key,
    Set<String> pendingKeys,
    Set<String> runningKeys,
    Set<String> liveKeys,
  ) {
    final parts = key.split('\u0001');
    final kind = parts.length >= 3 ? parts[2] : '';
    if (kind == AppNotificationKinds.approval ||
        kind == AppNotificationKinds.question) {
      return pendingKeys.contains(key) || liveKeys.contains(key);
    }
    if (kind == AppNotificationKinds.running) {
      return runningKeys.contains(key) || liveKeys.contains(key);
    }
    return true;
  }

  void _trimDismissedKeys(Set<String> keys) {
    while (keys.length > _maxDismissedKeys) {
      keys.remove(keys.first);
    }
  }

  void _trimReadIds(Set<String> ids) {
    while (ids.length > _maxReadIds) {
      ids.remove(ids.first);
    }
  }

  String _sessionKey(String hostId, String sessionId) => '$hostId:$sessionId';
}
