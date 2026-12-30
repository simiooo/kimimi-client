import 'package:flutter/foundation.dart';

import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../../composer/domain/draft_scope.dart';
import '../data/draft_cloud_loader.dart';
import '../domain/draft_box_models.dart';

/// 草稿箱状态控制器：本地 [DraftRepository] 为第一权威来源，云端摘要可选合并。
class DraftBoxController extends ChangeNotifier {
  DraftBoxController({
    required this.draftsRepo,
    required this.hostId,
    required this.ownerUserKey,
    this.cloudDraftsLoader,
    this.onCloudRoomCleanup,
    DateTime Function()? clock,
    this.includeArchived = false,
  }) : _clock = clock ?? DateTime.now;

  final DraftRepository draftsRepo;
  final String hostId;
  final String ownerUserKey;
  final DraftCloudLoader? cloudDraftsLoader;
  final Future<void> Function(String scopeKey)? onCloudRoomCleanup;
  final DateTime Function() _clock;

  bool includeArchived;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _disposed = false;
  int _loadGeneration = 0;
  String? _loadError;
  String? _cloudError;
  String? _lastDeleteError;
  List<DraftBoxItem> _allItems = const <DraftBoxItem>[];
  final Set<String> _deletingScopeKeys = <String>{};

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isDisposed => _disposed;

  /// 本地读取失败的展示文案（云端失败不会进入此字段）。
  String? get loadError => _loadError;

  /// 云端摘要加载失败提示（不阻塞本地草稿显示）。
  String? get cloudError => _cloudError;

  String? get lastDeleteError => _lastDeleteError;

  DateTime now() => _clock();

  /// 当前可见草稿列表：默认过滤已绑定归档的新建草稿行。
  List<DraftBoxItem> get items {
    if (includeArchived) return List<DraftBoxItem>.unmodifiable(_allItems);
    return List<DraftBoxItem>.unmodifiable(
      _allItems.where((item) => !item.isArchivedBound),
    );
  }

  bool isDeleting(String scopeKey) => _deletingScopeKeys.contains(scopeKey);

  /// 加载草稿列表。
  ///
  /// [showLoading] 为 false 时保留当前列表不闪烁（[refresh] 使用）。
  /// 云端 loader 失败只记录 [cloudError]，本地草稿仍完整显示。
  Future<void> load({bool showLoading = true}) async {
    if (_disposed) return;
    final generation = ++_loadGeneration;
    if (showLoading) {
      _isLoading = true;
      _loadError = null;
      _notifyIfAlive();
    }
    try {
      final rows = await draftsRepo.listDraftsForUser(
        hostId: hostId,
        ownerUserKey: ownerUserKey,
        includeArchived: true,
      );
      if (_disposed || generation != _loadGeneration) return;
      final locals = <DraftBoxItem>[
        for (final row in rows) _fromStoredMeta(row),
      ];
      var cloudDrafts = const <Map<String, dynamic>>[];
      String? cloudError;
      final loader = cloudDraftsLoader;
      if (loader != null) {
        try {
          cloudDrafts = await loader();
        } catch (_) {
          cloudError = L10n.current.draftCloudUnavailable;
        }
        if (_disposed || generation != _loadGeneration) return;
      }
      _allItems = mergeDraftBoxItems(
        localItems: locals,
        cloudDrafts: cloudDrafts,
        hostId: hostId,
        ownerUserKey: ownerUserKey,
      );
      _cloudError = cloudError;
      _loadError = null;
      _hasLoaded = true;
    } catch (error) {
      if (_disposed || generation != _loadGeneration) return;
      _loadError = _localErrorText(error);
    } finally {
      if (!_disposed && generation == _loadGeneration) {
        _isLoading = false;
        _notifyIfAlive();
      }
    }
  }

  /// 静默刷新：保留当前列表，不展示整页 loading。
  Future<void> refresh() => load(showLoading: false);

  /// 切换是否显示已绑定归档记录（已加载数据内即时过滤）。
  void setIncludeArchived(bool value) {
    if (_disposed || includeArchived == value) return;
    includeArchived = value;
    _notifyIfAlive();
  }

  /// 显式删除草稿（仅在用户确认后由 UI 调用）。
  ///
  /// - 本地草稿：只调用 [DraftRepository.deleteDraft] 删本机记录；
  /// - 云端独有条目：不物理删除服务器内容，仅移除本机列表项并通知可选
  ///   `onCloudRoomCleanup` 清理本地关联；
  /// - 防并发连点同一条：进行中的 `scopeKey` 再次调用直接返回 false。
  Future<bool> deleteDraft(DraftBoxItem item) async {
    if (_disposed) return false;
    if (!_deletingScopeKeys.add(item.scopeKey)) return false;
    try {
      if (item.isCloudOnly) {
        final cleanup = onCloudRoomCleanup;
        if (cleanup != null) {
          await cleanup(item.scopeKey);
        }
      } else {
        await draftsRepo.deleteDraft(
          hostId: hostId,
          ownerUserKey: ownerUserKey,
          scopeKey: item.scopeKey,
        );
      }
      if (_disposed) return false;
      _allItems = _allItems
          .where((existing) => existing.scopeKey != item.scopeKey)
          .toList(growable: false);
      _lastDeleteError = null;
      _notifyIfAlive();
      return true;
    } catch (error) {
      if (_disposed) return false;
      _lastDeleteError = L10n.current.draftDeleteFailedWith(_plainError(error));
      _notifyIfAlive();
      return false;
    } finally {
      _deletingScopeKeys.remove(item.scopeKey);
    }
  }

  DraftBoxItem _fromStoredMeta(StoredDraftMeta row) {
    final attachmentSummary = parseStagedAttachmentSummary(
      row.stagedAttachmentsJson,
    );
    final configLabel = parseStagedConfigLabel(row.stagedConfigJson);
    final roomKey = row.roomKey.trim().isNotEmpty
        ? row.roomKey
        : DraftScopeKeys.roomKey(
            mode: row.mode,
            ownerUserKey: ownerUserKey,
            scopeKey: row.scopeKey,
          );
    return DraftBoxItem(
      hostId: row.hostId,
      ownerUserKey: row.ownerUserKey,
      scopeKey: row.scopeKey,
      roomKey: roomKey,
      preview: row.plainTextPreview,
      mode: row.mode,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
      pendingRemote: row.pendingRemote,
      archivedBoundSessionId: row.archivedBoundSessionId,
      attachmentSummary: attachmentSummary,
      configLabel: configLabel,
      origin: DraftBoxOrigin.local,
    );
  }

  String _localErrorText(Object error) {
    final text = _plainError(error);
    return text.isEmpty
        ? L10n.current.draftLoadFailed
        : L10n.current.draftLoadFailedWith(text);
  }

  String _plainError(Object error) {
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    return text;
  }

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
