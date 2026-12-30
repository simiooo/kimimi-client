import 'dart:async';

// ignore_for_file: prefer_initializing_formals

typedef SyncFrameSender = bool Function(Map<String, dynamic> frame);
typedef SyncCursorProvider = FutureOr<String?> Function(
  String sessionId,
  String agentId,
);

class _LeaseEntry {
  _LeaseEntry(this.sessionId, this.agentId);

  final String sessionId;
  final String agentId;
  int refCount = 0;
  Timer? unsubscribeTimer;
  bool removed = false;

  String get key => '$sessionId::$agentId';
}

/// 引用计数订阅租约句柄；[dispose] 幂等。
class SubscriptionLease {
  SubscriptionLease._(this._manager, this._entry)
    : sessionId = _entry.sessionId,
      agentId = _entry.agentId;

  final SubscriptionLeaseManager _manager;
  final _LeaseEntry _entry;
  final String sessionId;
  final String agentId;

  bool _disposed = false;

  bool get isDisposed => _disposed;

  int get refCount => _entry.refCount;

  String get key => _entry.key;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _manager._release(_entry);
  }
}

/// 订阅租约管理器（PLAN §4.1 / §17.2）：
/// - 同一 `(sessionId, agentId)` 引用计数，首次 acquire 才发 `sub.sync`；
/// - 计数归零后延迟 [unsubscribeGrace]（默认 2s）再发 `unsub`，
///   宽限期内重新 acquire 取消退订且不重发 `sub.sync`；
/// - 连接断开时清理待退订 Timer，仅保留活跃租约；重连后由
///   [handleConnectionRestored] 重放全部活跃 `sub.sync`（带最新 cursor）；
/// - `sync` 帧只发给已连接 transport，绝不给死连接硬塞。
class SubscriptionLeaseManager {
  SubscriptionLeaseManager({
    required bool Function() isConnected,
    required SyncFrameSender sendFrame,
    Duration unsubscribeGrace = const Duration(seconds: 2),
    SyncCursorProvider? cursorProvider,
  }) : _isConnected = isConnected,
       _sendFrame = sendFrame,
       _unsubscribeGrace = unsubscribeGrace,
       _cursorProvider = cursorProvider;

  final bool Function() _isConnected;
  final SyncFrameSender _sendFrame;
  final Duration _unsubscribeGrace;
  final SyncCursorProvider? _cursorProvider;

  final Map<String, _LeaseEntry> _entries = <String, _LeaseEntry>{};
  bool _disposed = false;

  static String _key(String sessionId, String agentId) =>
      '$sessionId::$agentId';

  bool get isDisposed => _disposed;

  int refCountFor(String sessionId, String agentId) {
    final entry = _entries[_key(sessionId, agentId)];
    if (entry == null || entry.removed) return 0;
    return entry.refCount;
  }

  bool hasActiveSubscription(String sessionId, String agentId) =>
      refCountFor(sessionId, agentId) > 0;

  /// 当前存活引用（refCount > 0）的订阅数。
  int get activeSubscriptionCount =>
      _entries.values.where((e) => !e.removed && e.refCount > 0).length;

  /// 归零后等待宽限期退订的条目数。
  int get pendingUnsubscribeCount =>
      _entries.values.where((e) => !e.removed && e.refCount <= 0).length;

  int get pendingTimerCount => _entries.values
      .where((e) => e.unsubscribeTimer?.isActive ?? false)
      .length;

  List<({String sessionId, String agentId})> get activeSubscriptions {
    return _entries.values
        .where((e) => !e.removed && e.refCount > 0)
        .map((e) => (sessionId: e.sessionId, agentId: e.agentId))
        .toList(growable: false);
  }

  SubscriptionLease acquireSubscription({
    required String sessionId,
    String agentId = 'main',
  }) {
    final key = _key(sessionId, agentId);
    var entry = _entries[key];
    if (entry == null || entry.removed) {
      entry = _LeaseEntry(sessionId, agentId);
      entry.refCount = 1;
      _entries[key] = entry;
      _sendSubscribe(entry);
    } else {
      entry.unsubscribeTimer?.cancel();
      entry.unsubscribeTimer = null;
      entry.refCount++;
    }
    return SubscriptionLease._(this, entry);
  }

  void _release(_LeaseEntry entry) {
    if (_disposed) return;
    if (entry.removed) return;
    if (!identical(_entries[entry.key], entry)) return;
    if (entry.refCount <= 0) return;
    entry.refCount--;
    if (entry.refCount > 0) return;
    entry.unsubscribeTimer?.cancel();
    entry.unsubscribeTimer = Timer(_unsubscribeGrace, () {
      entry.unsubscribeTimer = null;
      if (_disposed || entry.removed) return;
      if (!identical(_entries[entry.key], entry)) return;
      if (entry.refCount > 0) return;
      entry.removed = true;
      _entries.remove(entry.key);
      if (_isConnected()) {
        _sendFrame(<String, dynamic>{
          'type': 'unsub',
          'channel': 'sync',
          'payload': <String, dynamic>{
            'session_id': entry.sessionId,
            'agent_id': entry.agentId,
          },
        });
      }
    });
  }

  void _sendSubNow(_LeaseEntry entry, {String? cursor}) {
    if (_disposed || entry.removed) return;
    if (!_isConnected()) return;
    final payload = <String, dynamic>{
      'session_id': entry.sessionId,
      'agent_id': entry.agentId,
    };
    if (cursor != null && cursor.isNotEmpty) {
      payload['cursor'] = cursor;
    }
    _sendFrame(<String, dynamic>{
      'type': 'sub.sync',
      'channel': 'sync',
      'payload': payload,
    });
  }

  void _sendSubscribe(_LeaseEntry entry, {bool includeCursor = true}) {
    if (_disposed || entry.removed) return;
    if (!includeCursor || _cursorProvider == null) {
      _sendSubNow(entry);
      return;
    }
    final Object? result = _cursorProvider(entry.sessionId, entry.agentId);
    if (result is Future) {
      unawaited(
        result
            .then<String?>(
              (value) => value as String?,
              onError: (Object error, StackTrace stackTrace) => null,
            )
            .then((cursor) {
              if (identical(_entries[entry.key], entry) &&
                  !entry.removed &&
                  entry.refCount > 0) {
                _sendSubNow(entry, cursor: cursor);
              } else if (entry.removed == false &&
                  !_entries.containsKey(entry.key)) {
                // 瞬态条目（重订无租约）仍发送。
                _sendSubNow(entry, cursor: cursor);
              }
            }),
      );
      return;
    }
    final String? cursor = result as String?;
    _sendSubNow(entry, cursor: cursor);
  }

  /// 断开时清理待退订 Timer 与已归零条目，保留活跃租约等待重放。
  void handleConnectionLost() {
    if (_disposed) return;
    final entries = _entries.values.toList(growable: false);
    for (final entry in entries) {
      entry.unsubscribeTimer?.cancel();
      entry.unsubscribeTimer = null;
      if (entry.refCount <= 0) {
        entry.removed = true;
        _entries.remove(entry.key);
      }
    }
  }

  /// 重连成功后按活跃租约重放 `sub.sync`（携带各自最新 cursor）。
  Future<void> handleConnectionRestored() async {
    if (_disposed) return;
    final entries = _entries.values
        .where((e) => !e.removed && e.refCount > 0)
        .toList(growable: false);
    for (final entry in entries) {
      if (_disposed || !_isConnected()) return;
      if (entry.removed || entry.refCount <= 0) continue;
      String? cursor;
      final provider = _cursorProvider;
      if (provider != null) {
        try {
          cursor = await provider(entry.sessionId, entry.agentId);
        } catch (_) {
          cursor = null;
        }
      }
      if (_disposed || !_isConnected()) return;
      if (entry.removed || entry.refCount <= 0) continue;
      _sendSubNow(entry, cursor: cursor);
    }
  }

  /// 重新发送某 channel 的 `sub.sync`（reset_required / 缺口恢复用）。
  void resubscribe({
    required String sessionId,
    required String agentId,
    bool includeCursor = true,
  }) {
    if (_disposed) return;
    final existing = _entries[_key(sessionId, agentId)];
    if (existing != null && !existing.removed) {
      existing.unsubscribeTimer?.cancel();
      existing.unsubscribeTimer = null;
      if (includeCursor) {
        _sendSubscribe(existing);
      } else {
        _sendSubNow(existing);
      }
      return;
    }
    final transient = _LeaseEntry(sessionId, agentId)..refCount = 1;
    if (includeCursor) {
      _sendSubscribe(transient, includeCursor: true);
    } else {
      _sendSubNow(transient);
    }
  }

  /// 强制重新向服务端请求一次全量快照（不带 cursor 发送 `sub.sync`）。
  ///
  /// 供新页面控制器重建时主动拉取快照，绕过宽限期内重新 acquire 不重发
  /// `sub.sync` 的优化；无租约时以瞬态条目发送（连接未就绪时静默丢弃）。
  void forceResync(String sessionId, {String agentId = 'main'}) {
    if (_disposed) return;
    final entry = _entries[_key(sessionId, agentId)];
    if (entry != null && !entry.removed && entry.refCount > 0) {
      _sendSubscribe(entry, includeCursor: false);
      return;
    }
    final transient = _LeaseEntry(sessionId, agentId)..refCount = 1;
    _sendSubNow(transient);
  }

  /// 强制取消某会话（或某 session+agent）的活跃订阅（access.revoked）。
  void forceUnsubscribeSession(String sessionId, {String? agentId}) {
    if (_disposed) return;
    final victims = _entries.values
        .where(
          (e) =>
              !e.removed &&
              e.sessionId == sessionId &&
              (agentId == null || e.agentId == agentId),
        )
        .toList(growable: false);
    _removeEntries(victims, notify: true);
  }

  void forceUnsubscribeAll() {
    if (_disposed) return;
    final victims = _entries.values
        .where((e) => !e.removed)
        .toList(growable: false);
    _removeEntries(victims, notify: true);
  }

  void _removeEntries(List<_LeaseEntry> victims, {required bool notify}) {
    for (final entry in victims) {
      entry.unsubscribeTimer?.cancel();
      entry.unsubscribeTimer = null;
      final wasActive = entry.refCount > 0;
      entry.removed = true;
      _entries.remove(entry.key);
      if (notify && wasActive && _isConnected()) {
        _sendFrame(<String, dynamic>{
          'type': 'unsub',
          'channel': 'sync',
          'payload': <String, dynamic>{
            'session_id': entry.sessionId,
            'agent_id': entry.agentId,
          },
        });
      }
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _entries.values) {
      entry.unsubscribeTimer?.cancel();
      entry.unsubscribeTimer = null;
      entry.removed = true;
    }
    _entries.clear();
  }
}
