import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/app_providers.dart';
import '../../../core/db/daos.dart';
import '../../hosts/state/hosts_providers.dart';

/// 单个会话的滚动位置快照（不可变、可序列化）。
///
/// - [followBottom]：离开时是否处于底部跟随最新消息；
/// - [anchorKey]：首个可见条目的稳定 key（恢复阅读位置的主锚点）；
/// - [offsetWithinItem]：锚点条目顶部相对列表视口顶部的像素距离
///   （条目部分滚出顶部时为负数）；
/// - [pixels]：原始滚动像素，作为锚点缺失或测量失败时的兜底；
/// - [updatedAtMs]：采集时间（毫秒时间戳）。
class ChatScrollPosition {
  const ChatScrollPosition({
    this.version = currentVersion,
    required this.followBottom,
    this.anchorKey,
    this.offsetWithinItem = 0,
    required this.pixels,
    required this.updatedAtMs,
  });

  static const int currentVersion = 1;

  /// 容错解析：非 Map、坏 JSON、版本不兼容或非有限数值均返回 null。
  static ChatScrollPosition? fromJson(Object? json) {
    Object? decoded = json;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final version = decoded['version'];
    if (version is! int || version != currentVersion) return null;
    final followBottom = decoded['followBottom'];
    if (followBottom is! bool) return null;
    final rawAnchor = decoded['anchorKey'];
    if (rawAnchor != null && rawAnchor is! String) return null;
    final String? anchorKey = rawAnchor as String?;
    final rawOffset = decoded['offsetWithinItem'];
    final rawPixels = decoded['pixels'];
    if (rawOffset is! num || !rawOffset.isFinite) return null;
    if (rawPixels is! num || !rawPixels.isFinite) return null;
    final rawUpdated = decoded['updatedAtMs'];
    if (rawUpdated is! num || !rawUpdated.isFinite) return null;
    return ChatScrollPosition(
      version: version,
      followBottom: followBottom,
      anchorKey: anchorKey,
      offsetWithinItem: rawOffset.toDouble(),
      pixels: rawPixels.toDouble(),
      updatedAtMs: rawUpdated.toInt(),
    );
  }

  final int version;
  final bool followBottom;
  final String? anchorKey;
  final double offsetWithinItem;
  final double pixels;
  final int updatedAtMs;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version,
    'followBottom': followBottom,
    'anchorKey': anchorKey,
    'offsetWithinItem': offsetWithinItem,
    'pixels': pixels,
    'updatedAtMs': updatedAtMs,
  };

  ChatScrollPosition copyWith({
    bool? followBottom,
    Object? anchorKey = _unset,
    double? offsetWithinItem,
    double? pixels,
    int? updatedAtMs,
  }) {
    return ChatScrollPosition(
      version: version,
      followBottom: followBottom ?? this.followBottom,
      anchorKey: anchorKey == _unset ? this.anchorKey : anchorKey as String?,
      offsetWithinItem: offsetWithinItem ?? this.offsetWithinItem,
      pixels: pixels ?? this.pixels,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  static const Object _unset = Object();
}

/// 会话滚动位置持久化接口。
abstract class ChatScrollPositionStore {
  /// 读取某个 scope 的滚动位置（内存命中优先，未命中回落磁盘）。
  Future<ChatScrollPosition?> read(String scopeKey);

  /// 写入某个 scope 的滚动位置（同步更新内存缓存，异步按 scope 保序落盘）。
  Future<void> write(String scopeKey, ChatScrollPosition value);

  /// 清除某个 scope 的滚动位置。
  Future<void> remove(String scopeKey);

  /// 把 [fromScopeKey] 的位置迁移到 [toScopeKey]（草稿会话 → 正式会话）。
  ///
  /// 目标已有记录时不覆盖；内存迁移同步生效，方便紧随其后的恢复立即读到。
  Future<void> migrate(String fromScopeKey, String toScopeKey);
}

/// 基于本地设置表 `user_local_settings` 的滚动位置存储实现。
///
/// 每个 scope 单独一条 KV 记录，避免多会话并发写时互相覆盖。
class SettingsChatScrollPositionStore implements ChatScrollPositionStore {
  SettingsChatScrollPositionStore({
    required this.repository,
    required this.ownerUserKey,
    this.hostId = '',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final SettingsRepository repository;
  final String ownerUserKey;
  final String hostId;
  final DateTime Function() _clock;

  final Map<String, ChatScrollPosition?> _memory =
      <String, ChatScrollPosition?>{};
  final Map<String, Future<void>> _pendingByScope = <String, Future<void>>{};

  static const String _keyPrefix = 'chat_scroll_pos_v1:';

  static String storageKeyFor(String scopeKey) {
    final encoded = base64Url.encode(utf8.encode(scopeKey)).replaceAll('=', '');
    return '$_keyPrefix$encoded';
  }

  @override
  Future<ChatScrollPosition?> read(String scopeKey) async {
    if (_memory.containsKey(scopeKey)) return _memory[scopeKey];
    String? raw;
    try {
      raw = await repository.getSetting(
        key: storageKeyFor(scopeKey),
        ownerUserKey: ownerUserKey,
        hostId: hostId,
      );
    } catch (_) {
      return null;
    }
    if (_memory.containsKey(scopeKey)) return _memory[scopeKey];
    final parsed = raw == null ? null : ChatScrollPosition.fromJson(raw);
    _memory[scopeKey] = parsed;
    return parsed;
  }

  @override
  Future<void> write(String scopeKey, ChatScrollPosition value) {
    _memory[scopeKey] = value;
    return _enqueue(scopeKey, () async {
      if (!identical(_memory[scopeKey], value)) return;
      await _persist(scopeKey, value);
    });
  }

  @override
  Future<void> remove(String scopeKey) {
    _memory[scopeKey] = null;
    return _enqueue(scopeKey, () async {
      if (_memory[scopeKey] != null) return;
      try {
        await repository.deleteSetting(
          key: storageKeyFor(scopeKey),
          ownerUserKey: ownerUserKey,
          hostId: hostId,
        );
      } catch (_) {}
    });
  }

  @override
  Future<void> migrate(String fromScopeKey, String toScopeKey) {
    if (fromScopeKey == toScopeKey) return Future<void>.value();
    final fromValue = _memory[fromScopeKey];
    if (_memory[toScopeKey] == null && fromValue != null) {
      _memory[toScopeKey] = fromValue;
    }
    return _enqueue(toScopeKey, () async {
      try {
        final existingRaw = await repository.getSetting(
          key: storageKeyFor(toScopeKey),
          ownerUserKey: ownerUserKey,
          hostId: hostId,
        );
        if (existingRaw != null) {
          if (identical(_memory[toScopeKey], fromValue)) {
            final parsed = ChatScrollPosition.fromJson(existingRaw);
            _memory[toScopeKey] = parsed;
          }
          return;
        }
        final source = _memory[fromScopeKey] ?? fromValue;
        if (source == null) return;
        final targetValue = _memory[toScopeKey];
        if (targetValue != null && !identical(targetValue, fromValue)) {
          return;
        }
        await _persist(toScopeKey, source);
        if (_memory[toScopeKey] == null) {
          _memory[toScopeKey] = source;
        }
      } catch (_) {}
    });
  }

  Future<void> _persist(String scopeKey, ChatScrollPosition value) async {
    final nowMs = value.updatedAtMs > 0
        ? value.updatedAtMs
        : _clock().millisecondsSinceEpoch;
    try {
      await repository.upsertSetting(
        key: storageKeyFor(scopeKey),
        ownerUserKey: ownerUserKey,
        hostId: hostId,
        value: jsonEncode(value.toJson()),
        nowMs: nowMs,
      );
    } catch (_) {}
  }

  Future<void> _enqueue(String scopeKey, Future<void> Function() task) {
    final previous = _pendingByScope[scopeKey] ?? Future<void>.value();
    late final Future<void> current;
    current = previous
        .then((_) async {
          try {
            await task();
          } catch (_) {}
        })
        .whenComplete(() {
          if (identical(_pendingByScope[scopeKey], current)) {
            _pendingByScope.remove(scopeKey);
          }
        });
    _pendingByScope[scopeKey] = current;
    return current;
  }
}

/// 按显式 `hostId` 隔离的会话滚动位置存储 provider（多电脑互不串位）。
final chatScrollPositionStoreForHostProvider =
    Provider.family<ChatScrollPositionStore, String>((ref, hostId) {
      final services = ref.watch(appServicesProvider);
      final owner = services.ownerUserKeyFor(hostId);
      return SettingsChatScrollPositionStore(
        repository: SettingsRepository(services.db),
        ownerUserKey: owner,
        hostId: hostId,
      );
    });

/// 兼容旧调用方的滚动位置存储：取电脑列表第一台（不读取全局激活态）。
final chatScrollPositionStoreProvider = Provider<ChatScrollPositionStore>((
  ref,
) {
  final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
  final hostId = hosts.isEmpty ? '' : hosts.first.hostId;
  return ref.watch(chatScrollPositionStoreForHostProvider(hostId));
});
