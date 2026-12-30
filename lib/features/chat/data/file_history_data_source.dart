import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di/host_scoped_providers.dart';
import '../../../core/api/host_api_client.dart';
import '../../hosts/state/hosts_providers.dart';
import '../domain/json_read.dart';

/// 单文件在某一轮次中的变更摘要（对应 `file-history/changes` 的 change 项）。
class FileHistoryChangeItem {
  const FileHistoryChangeItem({
    required this.path,
    required this.status,
    this.additions = 0,
    this.deletions = 0,
    this.isBinary = false,
    this.isOversize = false,
  });

  final String path;

  /// `added` | `modified` | `deleted`（未知值原样保留）。
  final String status;
  final int additions;
  final int deletions;
  final bool isBinary;
  final bool isOversize;

  bool get isAdded => status == 'added';
  bool get isModified => status == 'modified';
  bool get isDeleted => status == 'deleted';

  factory FileHistoryChangeItem.fromJson(Map<String, dynamic> json) {
    return FileHistoryChangeItem(
      path: readString(json['path']) ?? '',
      status: readString(json['status']) ?? 'modified',
      additions: readInt(json['additions']) ?? 0,
      deletions: readInt(json['deletions']) ?? 0,
      isBinary: readBool(json['binary']) ?? false,
      isOversize: readBool(json['oversize']) ?? false,
    );
  }
}

/// 某轮次的文件变动列表。
class FileHistoryChangesResult {
  const FileHistoryChangesResult({
    this.changes = const <FileHistoryChangeItem>[],
    this.recorded = false,
  });

  final List<FileHistoryChangeItem> changes;
  final bool recorded;

  bool get isEmpty => changes.isEmpty;
}

/// 某阶段（回合开始前 / 结束后）的文件快照内容。
class FileHistoryContent {
  const FileHistoryContent({
    this.version = 0,
    this.content,
    this.isBinary = false,
  });

  final int version;
  final String? content;
  final bool isBinary;

  factory FileHistoryContent.fromJson(Map<String, dynamic> json) {
    return FileHistoryContent(
      version: readInt(json['version']) ?? 0,
      content: readString(json['content']),
      isBinary: readBool(json['binary']) ?? false,
    );
  }
}

/// 回合文件历史数据源接口（测试用 fake 替换，绝不发真实网络请求）。
abstract interface class FileHistoryDataSource {
  Future<FileHistoryChangesResult> fetchChanges({
    required String sessionId,
    required int turnNumber,
  });

  /// [phase] 为 `start` / `end`（可省略）；返回 null 表示该阶段文件不存在。
  Future<FileHistoryContent?> fetchContent({
    required String sessionId,
    required int turnNumber,
    required String path,
    String? phase,
  });
}

class _LruCache<T> {
  _LruCache(this.maxEntries);

  final int maxEntries;
  final LinkedHashMap<String, T> _entries = LinkedHashMap<String, T>();

  T? get(String key) {
    final value = _entries.remove(key);
    if (value == null) return null;
    _entries[key] = value;
    return value;
  }

  void put(String key, T value) {
    _entries.remove(key);
    if (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = value;
  }
}

class _CachedContent {
  const _CachedContent(this.content);

  final FileHistoryContent? content;
}

/// 通过 `HostApiClient` 访问 Gateway / 直连上游的文件历史端点。
///
/// 已完成轮次的文件历史是稳定快照，成功的读取结果做有界 LRU 缓存；
/// 失败结果绝不缓存，保证 UI 重试能真正重新请求。
class HttpFileHistoryDataSource implements FileHistoryDataSource {
  HttpFileHistoryDataSource({
    required this.client,
    this.maxCachedTurns = 128,
    this.maxCachedContents = 64,
  }) : _changesCache = _LruCache<FileHistoryChangesResult>(maxCachedTurns),
       _contentCache = _LruCache<_CachedContent>(maxCachedContents);

  final HostApiClient client;
  final int maxCachedTurns;
  final int maxCachedContents;
  final _LruCache<FileHistoryChangesResult> _changesCache;
  final _LruCache<_CachedContent> _contentCache;

  String _changesKey(String sessionId, int turnNumber) =>
      '$sessionId|$turnNumber';

  String _contentKey(
    String sessionId,
    int turnNumber,
    String path,
    String? phase,
  ) => '$sessionId|$turnNumber|$path|${phase ?? ''}';

  @override
  Future<FileHistoryChangesResult> fetchChanges({
    required String sessionId,
    required int turnNumber,
  }) async {
    final key = _changesKey(sessionId, turnNumber);
    final cached = _changesCache.get(key);
    if (cached != null) return cached;
    final response = await client.get(
      '/api/v1/sessions/${Uri.encodeComponent(sessionId)}/file-history/changes',
      queryParameters: <String, dynamic>{'turn_number': turnNumber},
    );
    final result = _parseChanges(response.dataMap);
    _changesCache.put(key, result);
    return result;
  }

  @override
  Future<FileHistoryContent?> fetchContent({
    required String sessionId,
    required int turnNumber,
    required String path,
    String? phase,
  }) async {
    final key = _contentKey(sessionId, turnNumber, path, phase);
    final cached = _contentCache.get(key);
    if (cached != null) return cached.content;
    final query = <String, dynamic>{
      'turn_number': turnNumber,
      'path': path,
      if (phase != null && phase.isNotEmpty) 'phase': phase,
    };
    final response = await client.get(
      '/api/v1/sessions/${Uri.encodeComponent(sessionId)}/file-history/content',
      queryParameters: query,
    );
    final data = response.dataMap;
    final rawContent = data == null ? null : data['content'];
    final content = rawContent is Map
        ? FileHistoryContent.fromJson(Map<String, dynamic>.from(rawContent))
        : null;
    _contentCache.put(key, _CachedContent(content));
    return content;
  }

  FileHistoryChangesResult _parseChanges(Map<String, dynamic>? data) {
    if (data == null) return const FileHistoryChangesResult();
    final changes = <FileHistoryChangeItem>[];
    for (final raw in readList(data['changes'])) {
      final map = readMap(raw);
      if (map == null) continue;
      final item = FileHistoryChangeItem.fromJson(map);
      if (item.path.isEmpty) continue;
      changes.add(item);
    }
    return FileHistoryChangesResult(
      changes: List<FileHistoryChangeItem>.unmodifiable(changes),
      recorded: readBool(data['recorded']) ?? false,
    );
  }
}

/// 按电脑实例隔离的文件历史数据源。
final fileHistoryDataSourceForHostProvider =
    Provider.family<FileHistoryDataSource, String>((ref, hostId) {
      final client = ref.watch(hostApiClientForHostProvider(hostId));
      return HttpFileHistoryDataSource(client: client);
    });

/// 默认电脑实例的文件历史数据源（取电脑列表第一台）。
final fileHistoryDataSourceProvider = Provider<FileHistoryDataSource>((ref) {
  final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
  if (hosts.isEmpty) {
    throw StateError('No host available for file history');
  }
  return ref.watch(fileHistoryDataSourceForHostProvider(hosts.first.hostId));
});
