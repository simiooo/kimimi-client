import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/services/app_services.dart';
import '../../../core/db/daos.dart';
import '../../../l10n/l10n.dart';
import '../data/notifications_data_source.dart';
import '../domain/app_notification.dart';
import 'focused_session_provider.dart';

const String _readIdsSettingKey = 'notifications_read_ids_v1';
const String _cacheSettingKey = 'notifications_cache_v1';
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
  });

  final List<AppNotificationItem> items;
  final bool isLoading;
  final bool hasLoaded;
  final String? errorMessage;
  final bool isOfflineLikeStale;

  /// 计入底部铃铛角标的未读数量（运行中条目恒不计入）。
  int get unreadCount => items.where((item) => item.isUnread).length;

  NotificationsState copyWith({
    List<AppNotificationItem>? items,
    bool? isLoading,
    bool? hasLoaded,
    Object? errorMessage = _unset,
    bool? isOfflineLikeStale,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      isOfflineLikeStale: isOfflineLikeStale ?? this.isOfflineLikeStale,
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
    final updated = <AppNotificationItem>[];
    var changed = false;
    for (final item in state.items) {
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
    if (changed) {
      state = state.copyWith(items: updated);
    }
    await _persistAll();
  }

  /// 打开某会话时联动清除该会话全部通知的未读状态（同步更新，后台持久化）。
  void markSessionRead(String hostId, String sessionId) {
    _markSessionReadInMemory(hostId, sessionId);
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
      final shouldRead = item.isRead || readIds.contains(item.id) || viewing;
      if (viewing && item.id.isNotEmpty && !readIds.contains(item.id)) {
        readIds.remove(item.id);
        readIds.add(item.id);
      }
      applied.add(
        shouldRead && !item.isRead ? item.copyWith(isRead: true) : item,
      );
    }
    _trimReadIds(readIds);
    final deduped = _dedupeBySessionKind(applied);
    state = state.copyWith(
      items: deduped,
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

    if (!_isMounted) return;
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

  void _trimReadIds(Set<String> ids) {
    while (ids.length > _maxReadIds) {
      ids.remove(ids.first);
    }
  }

  String _sessionKey(String hostId, String sessionId) => '$hostId:$sessionId';
}
