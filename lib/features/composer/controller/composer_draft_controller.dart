// ignore_for_file: depend_on_referenced_packages, prefer_initializing_formals
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show TextEditingValue;
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:ulid/ulid.dart';
import 'package:yjs_dart/yjs_dart.dart';

import '../../../core/db/database.dart';
import '../data/attachment_pickers.dart';
import '../data/draft_file_store.dart';
import '../domain/composer_models.dart';
import '../domain/draft_scope.dart';

/// 单个输入框草稿的 CRDT 会话控制器。
///
/// 职责：
/// - 冷启动从 drift A 类表（快照 + 未压缩增量）恢复五类 Y.Doc 共享类型；
/// - 把 `TextEditingController` 的显示层编辑映射为 `Y.Text` wire 文本事务；
/// - 文档级 update 监听同步入队、串行落盘（200ms 节流 compact 快照）；
/// - 远端 update 合并与 IME composing 保护；
/// - 附件私有文件落盘/编辑另存/上传状态、command_state、发送方式、新建草稿绑定。
///
/// 生命周期：本类自己创建并拥有 [Doc]；[dispose] 幂等并负责销毁 doc。
/// 共享实例租约与 300ms 宽限由 `ComposerDraftRegistry` 管理。
class ComposerDraftController extends ChangeNotifier {
  ComposerDraftController({
    required DraftScope scope,
    required AppDatabase database,
    DraftFileStore? fileStore,
    Duration throttle = const Duration(milliseconds: 200),
    Duration selectionDebounce = const Duration(milliseconds: 120),
    DateTime Function()? now,
    String localOrigin = 'local-composer',
  }) : _scope = scope,
       _drafts = DraftRepository(database),
       _attachmentRepo = DraftAttachmentRepository(database),
       _settingsRepo = SettingsRepository(database),
       _fileStore = fileStore ?? DraftFileStore(),
       _throttle = throttle,
       _selectionDebounce = selectionDebounce,
       _now = now ?? DateTime.now,
       _localOrigin = localOrigin {
    _doc = createComposerDoc();
    _removeUpdateListener = attachComposerUpdateListener(_doc, _onDocUpdate);
  }

  final DraftRepository _drafts;
  final DraftAttachmentRepository _attachmentRepo;
  final SettingsRepository _settingsRepo;
  final DraftFileStore _fileStore;
  final Duration _throttle;
  final Duration _selectionDebounce;
  final DateTime Function() _now;
  final String _localOrigin;

  late final Doc _doc;
  late final void Function() _removeUpdateListener;

  DraftScope _scope;
  bool _loaded = false;
  bool _disposed = false;
  bool _applyingRemote = false;
  bool _suppressPersist = false;
  Future<void>? _loadFuture;

  ComposerSourceMap _sourceMap = ComposerSourceMap.parse('');
  String _wireText = '';
  String _displayText = '';
  int _selectionBase = 0;
  int _selectionExtent = 0;

  ComposerCommandState _commandState = ComposerCommandState.empty;
  List<ComposerAttachment> _attachments = const <ComposerAttachment>[];
  final Map<String, DraftAttachmentFileRow> _localRows =
      <String, DraftAttachmentFileRow>{};
  final Map<String, double> _attachmentProgress = <String, double>{};
  final Map<String, String> _attachmentErrors = <String, String>{};

  RunningSendMode _sendMode = RunningSendMode.queue;
  String? _selectedModel;
  String? _selectedThinking;

  bool _localComposing = false;
  final List<Uint8List> _deferredRemoteUpdates = <Uint8List>[];

  final List<Uint8List> _incomingUpdates = <Uint8List>[];
  bool _drainScheduled = false;
  bool _hasLocalChanges = false;
  Future<void> _persistChain = Future<void>.value();
  Object? _lastPersistError;
  Timer? _snapshotTimer;
  Timer? _selectionTimer;

  /// 草稿模式/房间键变化回调（切 personal/shared、草稿绑定正式会话）。
  RoomChangeCallback? onRoomChanged;

  /// 新建草稿绑定到正式会话后的通知回调。
  void Function(DraftScope newScope)? onDraftBound;

  /// 附件从草稿中移除时同步触发（供上层立即取消该附件的上传任务并清理调度键）。
  void Function(String attId)? onAttachmentRemoved;

  DraftScope get scope => _scope;
  bool get isLoaded => _loaded;
  bool get isDisposed => _disposed;
  Doc get doc => _doc;
  String get wireText => _wireText;
  String get displayText => _displayText;
  ComposerSourceMap get sourceMap => _sourceMap;
  List<ComposerSegment> get segments => _sourceMap.segments;
  List<ComposerAttachment> get attachments => _attachments;
  ComposerCommandState get commandState => _commandState;
  RunningSendMode get sendMode => _sendMode;
  String? get selectedModel => _selectedModel;
  String? get selectedThinking => _selectedThinking;
  int get displayLength => _sourceMap.displayLength;
  int get selectionBase => _selectionBase;
  int get selectionExtent => _selectionExtent;
  String get mode => _scope.mode;
  DraftFileStore get fileStore => _fileStore;
  Object? get lastPersistError => _lastPersistError;
  bool get hasDeferredRemoteUpdates => _deferredRemoteUpdates.isNotEmpty;
  Future<void> get pendingPersistence => _persistChain;

  /// 等待首次加载完成。
  Future<void> get ready => load();

  int _nowMs() => _now().millisecondsSinceEpoch;

  /// 从本地 A 类表恢复草稿（幂等，只执行一次）。
  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _doLoad();
  }

  Future<void> _doLoad() async {
    _suppressPersist = true;
    try {
      final target = _scope;
      final row = await _drafts.getDraftState(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
      );
      if (_disposed) return;
      if (row != null) {
        _scope = _scope.withMode(row.mode);
        if (row.snapshotBlob.isNotEmpty) {
          try {
            applyComposerUpdate(_doc, row.snapshotBlob, 'snapshot-load');
          } catch (_) {
            // 损坏的快照忽略，继续回放本地增量日志。
          }
        }
      }
      final updates = await _drafts.loadLocalUpdates(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
      );
      for (final entry in updates) {
        if (_disposed) return;
        if (entry.updateBlob.isEmpty) continue;
        try {
          applyComposerUpdate(_doc, entry.updateBlob, 'local-update-replay');
        } catch (_) {
          // 单条损坏增量跳过，保证其余内容可恢复。
        }
      }
      final rows = await _attachmentRepo.listForScope(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
      );
      _localRows
        ..clear()
        ..addAll(rows);
      final sendSetting = await _settingsRepo.getSetting(
        key: _sendModeSettingKey(_scope),
        ownerUserKey: target.ownerUserKey,
        hostId: target.hostId,
      );
      final parsedMode = RunningSendMode.fromWire(sendSetting);
      if (parsedMode != null) {
        _sendMode = parsedMode;
      } else if (row?.stagedConfigJson != null) {
        _restoreSendModeFromStagedConfig(row!.stagedConfigJson!);
      }
      _restoreModelFromStagedConfig(
        await _settingsRepo.getSetting(
          key: _modelSettingKey(_scope),
          ownerUserKey: target.ownerUserKey,
          hostId: target.hostId,
        ),
      );
      if (_selectedModel == null && row?.stagedConfigJson != null) {
        _restoreModelFromStagedConfig(row!.stagedConfigJson);
      }
      _refreshFromDocState();
      if (row != null) {
        _selectionBase = _clampAndSnap(
          row.selectionBase ?? 0,
          _sourceMap.displayLength,
        );
        _selectionExtent = _clampAndSnap(
          row.selectionExtent ?? _selectionBase,
          _sourceMap.displayLength,
        );
      }
      await _validateLocalFiles();
      _refreshFromDocState();
    } finally {
      _suppressPersist = false;
      _loaded = true;
    }
    if (!_disposed) notifyListeners();
  }

  void _restoreSendModeFromStagedConfig(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        final mode = RunningSendMode.fromWire(decoded['delivery']);
        if (mode != null) _sendMode = mode;
      }
    } catch (_) {
      // 忽略畸形 staged_config。
    }
  }

  void _restoreModelFromStagedConfig(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return;
      final model = decoded['model']?.toString().trim() ?? '';
      final thinking = decoded['thinking']?.toString().trim() ?? '';
      if (model.isNotEmpty) _selectedModel = model;
      if (thinking.isNotEmpty) _selectedThinking = thinking;
    } catch (_) {
      // 忽略畸形 staged_config。
    }
  }

  Future<void> _validateLocalFiles() async {
    if (_localRows.isEmpty) return;
    var changed = false;
    final entries = _localRows.entries.toList(growable: false);
    final sharedMap = composerAttachments(_doc);
    for (final entry in entries) {
      final row = entry.value;
      final rel =
          (row.editedLocalPath != null && row.editedLocalPath!.isNotEmpty)
          ? row.editedLocalPath!
          : row.originalLocalPath;
      final exists = rel.isNotEmpty && await _fileStore.exists(rel);
      String upstream = row.upstreamFileId?.trim() ?? '';
      final rawShared = sharedMap.get(row.attId);
      if (rawShared != null) {
        final sharedUpstream =
            _decodeSharedJson(
              row.attId,
              rawShared,
            )['upstream_file_id']?.toString().trim() ??
            '';
        if (sharedUpstream.isNotEmpty) upstream = sharedUpstream;
      }
      final String nextState;
      if (upstream.isNotEmpty) {
        nextState = AttachmentUploadStates.readyUpstream;
      } else if (exists) {
        if (row.uploadState == AttachmentUploadStates.failed) {
          nextState = AttachmentUploadStates.failed;
        } else {
          nextState = AttachmentUploadStates.localOnly;
        }
      } else {
        nextState = AttachmentUploadStates.missingLocal;
      }
      if (nextState != row.uploadState ||
          (nextState == AttachmentUploadStates.readyUpstream &&
              row.upstreamFileId != upstream)) {
        final updated = _copyRow(
          row,
          uploadState: nextState,
          upstreamFileId: upstream.isNotEmpty ? upstream : row.upstreamFileId,
          updatedAtMs: _nowMs(),
        );
        _localRows[row.attId] = updated;
        try {
          await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
        } catch (_) {
          // 忽略磁盘校验写库失败，内存中状态已归一化。
        }
        changed = true;
      }
      if (nextState != AttachmentUploadStates.uploading) {
        _attachmentProgress.remove(row.attId);
      }
    }
    if (changed) _refreshFromDocState();
  }

  // ---------------------------------------------------------------------------
  // 持久化：doc update 监听同步入队，串行写库，200ms 节流 compact 快照
  // ---------------------------------------------------------------------------

  void _onDocUpdate(Uint8List update, Object? origin) {
    try {
      if (_disposed || _suppressPersist || _applyingRemote) return;
      if (update.isEmpty) return;
      _incomingUpdates.add(Uint8List.fromList(update));
      _hasLocalChanges = true;
      _scheduleDrain();
      _scheduleSnapshotTimer();
    } catch (_) {
      // 监听器内部异常不能外抛（Observable 会吞掉并影响后续派发）。
    }
  }

  void _scheduleDrain() {
    if (_drainScheduled) return;
    _drainScheduled = true;
    Future<void>.microtask(() {
      _drainScheduled = false;
      _drainUpdatesNow();
    });
  }

  void _drainUpdatesNow() {
    if (_incomingUpdates.isEmpty) return;
    final batch = List<Uint8List>.from(_incomingUpdates);
    _incomingUpdates.clear();
    final target = _scope;
    final now = _nowMs();
    _enqueueWrite(() async {
      await _drafts.appendLocalUpdates(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
        updates: batch,
        nowMs: now,
      );
    });
  }

  Future<void> _enqueueWrite(Future<void> Function() task) {
    final next = _persistChain.then((_) async {
      try {
        await task();
      } catch (error) {
        _lastPersistError = error;
      }
    });
    _persistChain = next;
    return next;
  }

  void _scheduleSnapshotTimer() {
    if (_disposed) return;
    _snapshotTimer?.cancel();
    _snapshotTimer = Timer(_throttle, () {
      _snapshotTimer = null;
      if (!_disposed) unawaited(flush());
    });
  }

  void _scheduleSelectionPersist() {
    if (_disposed) return;
    _selectionTimer?.cancel();
    _selectionTimer = Timer(_selectionDebounce, () {
      _selectionTimer = null;
      if (!_disposed) unawaited(flush());
    });
  }

  /// 强制刷盘：同步捕获快照字节，按串行链追加增量并 compact 到当前 scope。
  Future<void> flush() async {
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _selectionTimer?.cancel();
    _selectionTimer = null;
    if (_disposed) {
      await _persistChain;
      return;
    }
    if (!_loaded && !_hasLocalChanges) {
      await _persistChain;
      return;
    }
    if (_incomingUpdates.isNotEmpty) {
      _drainScheduled = false;
      _drainUpdatesNow();
    }
    final snapshot = encodeComposerFullUpdate(_doc);
    _enqueueSnapshotWrite(
      target: _scope,
      snapshot: snapshot,
      selectionBase: _selectionBase,
      selectionExtent: _selectionExtent,
      preview: _buildPreview(),
      stagedAttachmentsJson: _stagedAttachmentsJson(),
      stagedConfigJson: _stagedConfigJson(),
    );
    await _persistChain;
  }

  void _enqueueSnapshotWrite({
    required DraftScope target,
    required Uint8List snapshot,
    required int selectionBase,
    required int selectionExtent,
    required String preview,
    required String stagedAttachmentsJson,
    required String stagedConfigJson,
  }) {
    final now = _nowMs();
    _enqueueWrite(() async {
      await _drafts.compactDraftWithSnapshot(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
        exportSnapshot: () => snapshot,
        plainTextPreview: preview,
        nowMs: now,
        roomKey: target.roomKey,
        selectionBase: selectionBase,
        selectionExtent: selectionExtent,
        stagedAttachmentsJson: stagedAttachmentsJson,
        stagedConfigJson: stagedConfigJson,
        mode: target.mode,
      );
    });
  }

  String _buildPreview() {
    final text = _displayText.trim();
    if (text.length <= 200) return text;
    return text.substring(0, 200);
  }

  String _stagedAttachmentsJson() {
    return jsonEncode(<Map<String, dynamic>>[
      for (final attachment in _attachments)
        <String, dynamic>{
          'attId': attachment.attId,
          'kind': attachment.kind,
          'name': attachment.name,
          'size': attachment.size,
          'upload_state': attachment.uploadState,
        },
    ]);
  }

  String _stagedConfigJson() {
    return jsonEncode(<String, dynamic>{
      'delivery': _sendMode.wireValue,
      if (_selectedModel != null && _selectedModel!.isNotEmpty)
        'model': _selectedModel,
      if (_selectedThinking != null && _selectedThinking!.isNotEmpty)
        'thinking': _selectedThinking,
    });
  }

  String _sendModeSettingKey(DraftScope scope) =>
      'composer_send_mode:${scope.scopeKey}';

  String _modelSettingKey(DraftScope scope) =>
      'composer_model_thinking:${scope.scopeKey}';

  // ---------------------------------------------------------------------------
  // 文档状态刷新
  // ---------------------------------------------------------------------------

  void _refreshFromDocState() {
    _wireText = composerText(_doc).toString();
    _sourceMap = ComposerSourceMap.parse(_wireText);
    _displayText = _sourceMap.displayText;

    final cmd = composerCommandState(_doc);
    final cmdMap = <String, String>{};
    for (final key in cmd.keys) {
      final value = cmd.get(key);
      if (value != null) cmdMap[key] = value;
    }
    _commandState = ComposerCommandState.fromYMapValues(cmdMap);
    _refreshAttachmentsFromDoc();
  }

  void _refreshAttachmentsFromDoc() {
    final order = composerAttachmentOrder(_doc).toArray();
    final map = composerAttachments(_doc);
    final ids = <String>[];
    final seen = <String>{};
    for (final id in order) {
      if (id.isEmpty || !seen.add(id)) continue;
      ids.add(id);
    }
    try {
      for (final id in orderedUniqueAttachmentIds(_wireText)) {
        if (seen.add(id) && map.has(id)) ids.add(id);
      }
    } catch (_) {
      // 扫描行内附件异常忽略。
    }
    final list = <ComposerAttachment>[];
    for (final id in ids) {
      final raw = map.get(id);
      if (raw == null) continue;
      final shared = _decodeSharedJson(id, raw);
      final row = _localRows[id];
      if (row != null) {
        list.add(
          ComposerAttachment.fromRow(
            row,
            sharedJson: shared,
            uploadProgress: _attachmentProgress[id],
            errorMessage: _attachmentErrors[id],
          ),
        );
      } else {
        list.add(ComposerAttachment.fromSharedJson(id, shared));
      }
    }
    _attachments = List<ComposerAttachment>.unmodifiable(list);
  }

  Map<String, dynamic> _decodeSharedJson(String id, String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // 畸形共享元数据降级为最小卡片。
    }
    return <String, dynamic>{
      'attId': id,
      'kind': ComposerAttachmentKinds.file,
      'name': id,
    };
  }

  int _clampAndSnap(int offset, int length) {
    final clamped = offset.clamp(0, length);
    return _sourceMap.snapCursorToTokenBoundary(clamped);
  }

  // ---------------------------------------------------------------------------
  // 本地文本编辑（显示层 → wire 层）
  // ---------------------------------------------------------------------------

  /// 处理 `TextEditingController` 的一次值变化（本地打字/删除/选区）。
  void handleEditingValueChanged(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_disposed) return;
    final composing =
        newValue.composing.isValid && !newValue.composing.isCollapsed;
    _localComposing = composing;
    final textChanged = oldValue.text != newValue.text;
    if (textChanged) {
      final base = newValue.selection.isValid
          ? newValue.selection.baseOffset
          : newValue.text.length;
      final extent = newValue.selection.isValid
          ? newValue.selection.extentOffset
          : newValue.text.length;
      applyDisplayEdit(
        newValue.text,
        baseOffset: base,
        extentOffset: extent,
        notify: true,
      );
    } else if (newValue.selection != oldValue.selection) {
      recordSelection(
        newValue.selection.baseOffset,
        newValue.selection.extentOffset,
      );
    }
    if (!composing && _deferredRemoteUpdates.isNotEmpty) {
      flushDeferredRemoteUpdates();
    }
  }

  /// 把新的显示文本 diff 映射成 wire 区间并应用到 Y.Text。
  ///
  /// 删除碰到 mention/附件 token 时通过 `expandDeletionToTokens` 扩展到整颗 token；
  /// 多轮收敛处理 token 扩展导致的残余差异。
  bool applyDisplayEdit(
    String newDisplayText, {
    int? baseOffset,
    int? extentOffset,
    bool notify = true,
  }) {
    if (_disposed) return false;
    var changed = false;
    var target = newDisplayText;
    for (var i = 0; i < 8; i++) {
      final oldDisplay = _sourceMap.displayText;
      if (oldDisplay == target) break;
      final diff = computeTextDiff(oldDisplay, target);
      if (diff.oldStart == diff.oldEnd && diff.insertText.isEmpty) break;
      final map = _sourceMap;
      final expanded = map.expandDeletionToTokens(diff.oldStart, diff.oldEnd);
      final expandedBeyond =
          expanded.displayStart < diff.oldStart ||
          expanded.displayEnd > diff.oldEnd;
      final wireStart = expanded.wireStart;
      final wireEnd = expanded.wireEnd;
      if (wireEnd <= wireStart && diff.insertText.isEmpty) break;
      applyLocalWireTextDiff(
        _doc,
        wireStart: wireStart,
        deleteLength: wireEnd - wireStart,
        insertText: diff.insertText,
        origin: _localOrigin,
      );
      changed = true;
      _refreshFromDocState();
      if (expandedBeyond) {
        // 删除/替换碰到 mention/附件 token 时整颗 token 移除，
        // 目标显示文本同步剔除被扩展覆盖的 token 残余片段。
        target =
            oldDisplay.substring(0, expanded.displayStart) +
            diff.insertText +
            oldDisplay.substring(expanded.displayEnd);
      }
    }
    if (_sourceMap.displayText != target) {
      // 极端情况下（token 边界反复扩展）兜底整段替换，保证显示文本一致。
      applyLocalWireTextDiff(
        _doc,
        wireStart: 0,
        deleteLength: composerText(_doc).length,
        insertText: target,
        origin: _localOrigin,
      );
      changed = true;
      _refreshFromDocState();
    }
    if (changed) {
      final length = _sourceMap.displayLength;
      if (baseOffset != null || extentOffset != null) {
        final baseRaw = baseOffset ?? _selectionBase;
        final extentRaw = extentOffset ?? baseRaw;
        _selectionBase = _clampAndSnap(baseRaw, length);
        _selectionExtent = _clampAndSnap(extentRaw, length);
      } else {
        _selectionBase = _clampAndSnap(_selectionBase, length);
        _selectionExtent = _clampAndSnap(_selectionExtent, length);
      }
      _scheduleSelectionPersist();
      _scheduleSnapshotTimer();
      if (notify) notifyListeners();
    }
    return changed;
  }

  /// 记录显示层选区（store 为 display offset），防抖落盘。
  void recordSelection(int base, int extent) {
    if (_disposed) return;
    final length = _sourceMap.displayLength;
    final normalizedBase = _clampAndSnap(base < 0 ? length : base, length);
    final normalizedExtent = _clampAndSnap(
      extent < 0 ? length : extent,
      length,
    );
    if (normalizedBase == _selectionBase &&
        normalizedExtent == _selectionExtent) {
      return;
    }
    _selectionBase = normalizedBase;
    _selectionExtent = normalizedExtent;
    _scheduleSelectionPersist();
  }

  // ---------------------------------------------------------------------------
  // 远端合并与 IME composing 保护
  // ---------------------------------------------------------------------------

  void setLocalComposing(bool composing) {
    _localComposing = composing;
  }

  /// 应用远端/服务端返回的 Yjs update。
  ///
  /// IME composing 期间暂存到 `_deferredRemoteUpdates`，composing 结束后批量合并。
  void applyRemoteUpdate(Uint8List updateBytes) {
    if (_disposed || updateBytes.isEmpty) return;
    if (_localComposing) {
      _deferredRemoteUpdates.add(Uint8List.fromList(updateBytes));
      return;
    }
    _applyRemoteBytes(updateBytes);
  }

  /// composing 结束后批量应用暂存的远端 update。
  void flushDeferredRemoteUpdates() {
    if (_disposed || _deferredRemoteUpdates.isEmpty) return;
    _localComposing = false;
    final pending = List<Uint8List>.from(_deferredRemoteUpdates);
    _deferredRemoteUpdates.clear();
    final oldDisplay = _sourceMap.displayText;
    final oldBase = _selectionBase;
    final oldExtent = _selectionExtent;
    _applyingRemote = true;
    try {
      for (final bytes in pending) {
        try {
          applyComposerUpdate(_doc, bytes, 'remote');
        } catch (_) {
          // 损坏的远端 update 忽略。
        }
      }
    } finally {
      _applyingRemote = false;
    }
    _hasLocalChanges = true;
    _refreshFromDocState();
    _restoreSelectionThroughDiff(oldDisplay, oldBase, oldExtent);
    _scheduleSnapshotTimer();
    notifyListeners();
  }

  void _applyRemoteBytes(Uint8List bytes) {
    final oldDisplay = _sourceMap.displayText;
    final oldBase = _selectionBase;
    final oldExtent = _selectionExtent;
    _applyingRemote = true;
    try {
      applyComposerUpdate(_doc, bytes, 'remote');
    } catch (_) {
      // 忽略异常 update，保持本地文档可用。
    } finally {
      _applyingRemote = false;
    }
    _hasLocalChanges = true;
    _refreshFromDocState();
    _restoreSelectionThroughDiff(oldDisplay, oldBase, oldExtent);
    _scheduleSnapshotTimer();
    notifyListeners();
  }

  void _restoreSelectionThroughDiff(
    String oldDisplay,
    int oldBase,
    int oldExtent,
  ) {
    final newDisplay = _sourceMap.displayText;
    final length = newDisplay.length;
    _selectionBase = _clampAndSnap(
      _translateOffsetThroughDiff(oldDisplay, newDisplay, oldBase),
      length,
    );
    _selectionExtent = _clampAndSnap(
      _translateOffsetThroughDiff(oldDisplay, newDisplay, oldExtent),
      length,
    );
  }

  int _translateOffsetThroughDiff(String oldText, String newText, int offset) {
    if (oldText == newText) return offset;
    final diff = computeTextDiff(oldText, newText);
    if (offset <= diff.oldStart) return offset;
    if (offset >= diff.oldEnd) return offset + (diff.newEnd - diff.oldEnd);
    return diff.newEnd;
  }

  // ---------------------------------------------------------------------------
  // Mention / Command 状态
  // ---------------------------------------------------------------------------

  /// 在光标处插入一个 mention 胶囊 token（使用 kimi_protocol wire codec）。
  ///
  /// 返回插入后的显示层光标偏移。
  int insertMention(MentionCandidate candidate, {int? displayOffset}) {
    return insertMentionToken(
      kind: candidate.resolvedMentionKind,
      name: candidate.name,
      path: candidate.path,
      pathForLink: candidate.pathForLink,
      displayOffset: displayOffset,
    );
  }

  int insertMentionToken({
    required MentionKind kind,
    required String name,
    required String path,
    String? pathForLink,
    int? displayOffset,
  }) {
    if (_disposed) return _selectionBase;
    final wireLink = serializeMention(
      MentionAttrs(kind: kind, name: name, path: pathForLink ?? path),
    );
    final map = _sourceMap;
    final cursor = map.snapCursorToTokenBoundary(
      (displayOffset ?? _selectionBase).clamp(0, map.displayLength),
    );
    final wirePos = map.displayToWire(cursor);
    applyLocalWireTextDiff(
      _doc,
      wireStart: wirePos,
      deleteLength: 0,
      insertText: wireLink,
      origin: _localOrigin,
    );
    _refreshFromDocState();
    final afterWire = wirePos + wireLink.length;
    final afterDisplay = _clampAndSnap(
      _sourceMap.wireToDisplay(afterWire),
      _sourceMap.displayLength,
    );
    _selectionBase = afterDisplay;
    _selectionExtent = afterDisplay;
    _scheduleSelectionPersist();
    _scheduleSnapshotTimer();
    notifyListeners();
    return afterDisplay;
  }

  void _mutateCommandState(void Function(YMap<String> cmd) mutate) {
    if (_disposed) return;
    final cmd = composerCommandState(_doc);
    _doc.transact((tr) {
      mutate(cmd);
    }, _localOrigin);
    _refreshFromDocState();
    _scheduleSnapshotTimer();
    notifyListeners();
  }

  /// 当前状态下选择内置命令 [action] 的互斥结果（null 表示可添加）。
  ComposerCommandRejection? rejectionForBuiltinAction(String action) {
    return builtinCommandRejection(current: _commandState, action: action);
  }

  /// 当前状态下选择技能 [name]/[path] 的互斥结果（null 表示可添加）。
  ComposerCommandRejection? rejectionForSkill({
    required String name,
    String? path,
  }) {
    return skillSelectionRejection(
      current: _commandState,
      name: name,
      path: path,
    );
  }

  /// 带互斥校验地选中技能：与内置命令互斥或重复添加时返回 false 且不修改状态。
  bool trySelectSkill({
    required String name,
    String? path,
    String? sourceKind,
    String? args,
    String? skillPathRef,
  }) {
    if (name.trim().isEmpty) return false;
    if (skillSelectionRejection(
          current: _commandState,
          name: name,
          path: path,
        ) !=
        null) {
      return false;
    }
    final skill = ComposerSkillItem(
      name: name,
      path: path,
      sourceKind: sourceKind,
      args: args,
      skillPathRef: skillPathRef,
    );
    final skills = <ComposerSkillItem>[
      for (final existing in _commandState.selectedSkills)
        if (!(existing.name == skill.name && existing.path == skill.path))
          existing,
      skill,
    ];
    final state = ComposerCommandState(
      mode: ComposerCommandModes.skill,
      selectedSkills: skills,
      commandDisplayLabel: '/skill:$name',
    );
    _mutateCommandState((cmd) {
      cmd.set(ComposerCommandStateKeys.mode, state.mode);
      cmd.set(
        ComposerCommandStateKeys.selectedSkills,
        state.selectedSkillsJson ?? '[]',
      );
      cmd.set(ComposerCommandStateKeys.commandDisplayLabel, state.displayLabel);
      cmd.delete(ComposerCommandStateKeys.activeBuiltinAction);
    });
    return true;
  }

  /// 选中技能命令（支持多技能并存；与内置命令互斥）。
  ///
  /// 兼容旧调用：冲突时不做任何修改，需要知道结果请用 [trySelectSkill]。
  void selectSkill({
    required String name,
    String? path,
    String? sourceKind,
    String? args,
    String? skillPathRef,
  }) {
    trySelectSkill(
      name: name,
      path: path,
      sourceKind: sourceKind,
      args: args,
      skillPathRef: skillPathRef,
    );
  }

  /// 移除某个已选技能；清空后 command_state 回归 normal。
  void removeSkill(String name, {String? path}) {
    final remaining = <ComposerSkillItem>[
      for (final skill in _commandState.selectedSkills)
        if (!(skill.name == name && (path == null || skill.path == path)))
          skill,
    ];
    _mutateCommandState((cmd) {
      if (remaining.isEmpty) {
        cmd.set(ComposerCommandStateKeys.mode, ComposerCommandModes.normal);
        cmd.set(ComposerCommandStateKeys.selectedSkills, '[]');
        cmd.delete(ComposerCommandStateKeys.commandDisplayLabel);
        cmd.delete(ComposerCommandStateKeys.activeBuiltinAction);
      } else {
        cmd.set(ComposerCommandStateKeys.mode, ComposerCommandModes.skill);
        cmd.set(
          ComposerCommandStateKeys.selectedSkills,
          jsonEncode(remaining.map((s) => s.toJson()).toList()),
        );
        cmd.set(
          ComposerCommandStateKeys.commandDisplayLabel,
          '/skill:${remaining.first.name}',
        );
      }
    });
  }

  /// 带互斥校验地选中内置命令：与已选技能或另一个内置命令冲突时返回 false
  /// 且不改动 `command_state`（绝不静默覆盖）。
  bool trySelectBuiltinAction(
    String action, {
    String? displayLabel,
    String? draftArg,
  }) {
    if (action.trim().isEmpty) return false;
    if (builtinCommandRejection(current: _commandState, action: action) !=
        null) {
      return false;
    }
    final sameAction =
        _commandState.isBuiltinActionMode &&
        _commandState.builtinAction == action;
    final arg = sameAction && (draftArg == null || draftArg.isEmpty)
        ? (_commandState.builtinActionDraftArg ?? '')
        : (draftArg ?? '');
    _writeBuiltinAction(action, displayLabel: displayLabel, arg: arg);
    return true;
  }

  /// 选中内置命令（写入 `active_builtin_action`，发送时走专用回调）。
  ///
  /// 兼容旧调用：冲突时不做任何修改，需要知道结果请用 [trySelectBuiltinAction]。
  void selectBuiltinAction(
    String action, {
    String? displayLabel,
    String? draftArg,
  }) {
    trySelectBuiltinAction(
      action,
      displayLabel: displayLabel,
      draftArg: draftArg,
    );
  }

  void _writeBuiltinAction(
    String action, {
    String? displayLabel,
    required String arg,
  }) {
    _mutateCommandState((cmd) {
      cmd.set(
        ComposerCommandStateKeys.mode,
        ComposerCommandModes.builtinAction,
      );
      cmd.set(ComposerCommandStateKeys.selectedSkills, '[]');
      cmd.set(
        ComposerCommandStateKeys.activeBuiltinAction,
        jsonEncode(<String, dynamic>{
          'action': action,
          if (arg.isNotEmpty) 'draft_arg': arg,
        }),
      );
      cmd.set(
        ComposerCommandStateKeys.commandDisplayLabel,
        displayLabel ?? '/$action',
      );
    });
  }

  /// 更新内置命令的参数（`active_builtin_action.draft_arg`）。
  void setBuiltinActionArg(String arg) {
    final action = _commandState.builtinAction;
    if (action == null || action.trim().isEmpty) return;
    _mutateCommandState((cmd) {
      cmd.set(
        ComposerCommandStateKeys.activeBuiltinAction,
        jsonEncode(<String, dynamic>{
          'action': action,
          if (arg.isNotEmpty) 'draft_arg': arg,
        }),
      );
    });
  }

  /// 清除命令/技能 chip 状态。
  void clearCommandState() {
    if (!_commandState.isActive &&
        _commandState.mode == ComposerCommandModes.normal) {
      return;
    }
    _mutateCommandState((cmd) {
      _writeClearCommandStateToMap(cmd);
    });
  }

  void _writeClearCommandStateToMap(YMap<String> cmd) {
    cmd.set(ComposerCommandStateKeys.mode, ComposerCommandModes.normal);
    cmd.set(ComposerCommandStateKeys.selectedSkills, '[]');
    cmd.delete(ComposerCommandStateKeys.activeBuiltinAction);
    cmd.delete(ComposerCommandStateKeys.commandDisplayLabel);
  }

  /// 切换运行中发送方式并持久化到 SettingsRepository（跨进程恢复）。
  Future<void> setSendMode(RunningSendMode mode) async {
    if (_disposed) return;
    if (_sendMode == mode) return;
    _sendMode = mode;
    notifyListeners();
    await _settingsRepo.upsertSetting(
      key: _sendModeSettingKey(_scope),
      ownerUserKey: _scope.ownerUserKey,
      hostId: _scope.hostId,
      value: mode.wireValue,
      nowMs: _nowMs(),
    );
    _scheduleSnapshotTimer();
  }

  /// 记录输入框内选择的模型与思考等级并持久化（跨会话切换与重启恢复）。
  Future<void> setModelThinking({String? modelId, String? thinking}) async {
    await load();
    if (_disposed) return;
    final nextModel = (modelId?.trim().isEmpty ?? true)
        ? null
        : modelId!.trim();
    final nextThinking = (thinking?.trim().isEmpty ?? true)
        ? null
        : thinking!.trim();
    if (_selectedModel == nextModel && _selectedThinking == nextThinking) {
      return;
    }
    _selectedModel = nextModel;
    _selectedThinking = nextThinking;
    notifyListeners();
    final key = _modelSettingKey(_scope);
    if (nextModel == null && nextThinking == null) {
      await _settingsRepo.deleteSetting(
        key: key,
        ownerUserKey: _scope.ownerUserKey,
        hostId: _scope.hostId,
      );
    } else {
      await _settingsRepo.upsertSetting(
        key: key,
        ownerUserKey: _scope.ownerUserKey,
        hostId: _scope.hostId,
        value: jsonEncode(<String, dynamic>{
          'model': ?nextModel,
          'thinking': ?nextThinking,
        }),
        nowMs: _nowMs(),
      );
    }
    _scheduleSnapshotTimer();
  }

  /// 切换个人/共享草稿模式：更新 roomKey 并落盘，通知云端 transport。
  Future<void> setDraftMode(String newMode) async {
    if (_disposed) return;
    if (newMode != DraftModes.personal && newMode != DraftModes.shared) {
      throw ArgumentError.value(newMode, 'mode', 'must be personal or shared');
    }
    if (_scope.mode == newMode) return;
    _scope = _scope.withMode(newMode);
    await flush();
    notifyListeners();
    onRoomChanged?.call(_scope.roomKey, _scope.mode, _scope);
  }

  // ---------------------------------------------------------------------------
  // 附件 / 图片
  // ---------------------------------------------------------------------------

  /// 把选中文件立即复制到私有目录并写入 Y.Doc + 本地附件表。
  Future<ComposerAttachment?> addAttachmentFromPath(
    String sourcePath, {
    String? kind,
    String? mimeType,
    String? name,
    String? sourcePathOnHost,
    int? width,
    int? height,
    bool compressed = false,
  }) async {
    await load();
    if (_disposed) return null;
    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) return null;
    final fileName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : p.basename(sourcePath);
    final mime = (mimeType != null && mimeType.trim().isNotEmpty)
        ? mimeType.trim()
        : inferMimeType(fileName);
    final attKind = (kind != null && kind.trim().isNotEmpty)
        ? kind.trim()
        : inferAttachmentKind(mimeType: mime, fileName: fileName);
    final attId = Ulid().toString();
    final clientFileId = 'cf_$attId';
    final size = sourceFile.lengthSync();
    final target = _scope;
    final relPath = await _fileStore.importFile(
      source: sourceFile,
      hostId: target.hostId,
      ownerUserKey: target.ownerUserKey,
      scopeKey: target.scopeKey,
      attId: attId,
      originalName: fileName,
    );
    final now = _nowMs();
    final attachment = ComposerAttachment(
      attId: attId,
      kind: attKind,
      name: fileName,
      mimeType: mime,
      size: size,
      width: width,
      height: height,
      sourcePathOnHost: sourcePathOnHost,
      originalLocalPath: relPath,
      clientFileId: clientFileId,
      uploadState: AttachmentUploadStates.localOnly,
      hasLocalRow: true,
    );
    final sharedJson = attachment.toSharedMetadataString();
    final order = composerAttachmentOrder(_doc);
    final attachmentsMap = composerAttachments(_doc);
    _doc.transact((tr) {
      attachmentsMap.set(attId, sharedJson);
      order.insert(order.length, <String>[attId]);
      _writeMetaUpdatedNow();
    }, _localOrigin);
    final row = DraftAttachmentFileRow(
      hostId: target.hostId,
      ownerUserKey: target.ownerUserKey,
      scopeKey: target.scopeKey,
      attId: attId,
      originalLocalPath: relPath,
      kind: attKind,
      name: fileName,
      mimeType: mime,
      size: size,
      width: width,
      height: height,
      exifOriented: false,
      compressed: compressed,
      clientFileId: clientFileId,
      uploadState: AttachmentUploadStates.localOnly,
      upstreamFileId: null,
      updatedAtMs: now,
    );
    _localRows[attId] = row;
    await _attachmentRepo.upsertAttachment(row.toCompanion(false));
    _refreshFromDocState();
    notifyListeners();
    await flush();
    return _attachments.firstWhere(
      (a) => a.attId == attId,
      orElse: () => attachment,
    );
  }

  /// 批量添加选中的附件/图片。
  Future<List<ComposerAttachment>> addPickedAttachments(
    Iterable<PickedAttachment> picked,
  ) async {
    final added = <ComposerAttachment>[];
    for (final item in picked) {
      final attachment = await addAttachmentFromPath(
        item.path,
        mimeType: item.mimeType,
        name: item.name,
        compressed: item.compressed,
      );
      if (attachment != null) added.add(attachment);
    }
    return added;
  }

  void _writeMetaUpdatedNow() {
    try {
      final meta = composerMeta(_doc);
      meta.set('updated_at_ms', '${_nowMs()}');
      if (!meta.has('schema_version')) meta.set('schema_version', '1');
    } catch (_) {
      // meta 写入失败不影响主状态。
    }
  }

  /// 从 Y.Doc 与 A 类表同时移除附件。
  Future<void> removeAttachment(String attId) async {
    await load();
    if (_disposed) return;
    final removedRow = _localRows[attId];
    final scopeBefore = _scope;
    final order = composerAttachmentOrder(_doc);
    final attachmentsMap = composerAttachments(_doc);
    _doc.transact((tr) {
      final ids = order.toArray();
      final index = ids.indexOf(attId);
      if (index >= 0) order.delete(index, 1);
      if (attachmentsMap.has(attId)) attachmentsMap.delete(attId);
      _writeMetaUpdatedNow();
    }, _localOrigin);
    _localRows.remove(attId);
    _attachmentProgress.remove(attId);
    _attachmentErrors.remove(attId);
    // 同步刷新公开视图与通知，避免 DB 删除 await 窗口内出现已删附件脏读。
    _refreshFromDocState();
    notifyListeners();
    try {
      onAttachmentRemoved?.call(attId);
    } catch (_) {
      // 取消回调异常不阻塞草稿清理。
    }
    final target = _scope;
    try {
      await _attachmentRepo.deleteAttachment(
        hostId: target.hostId,
        ownerUserKey: target.ownerUserKey,
        scopeKey: target.scopeKey,
        attId: attId,
      );
    } catch (_) {
      // 本地行已不存在时忽略。
    }
    await flush();
    await _cleanupAttachmentFiles(scopeBefore, attId, removedRow);
  }

  Future<void> _cleanupAttachmentFiles(
    DraftScope scope,
    String attId,
    DraftAttachmentFileRow? row,
  ) async {
    final protectedPaths = <String>{};
    for (final live in _localRows.values) {
      for (final rel in <String?>[
        live.originalLocalPath,
        live.editedLocalPath,
        live.thumbLocalPath,
      ]) {
        if (rel != null && rel.isNotEmpty) protectedPaths.add(rel);
      }
    }
    final stillRemoved =
        !_localRows.containsKey(attId) &&
        !_attachments.any((a) => a.attId == attId);
    if (!stillRemoved) return;
    try {
      await _fileStore.deleteAttachmentFiles(
        hostId: scope.hostId,
        ownerUserKey: scope.ownerUserKey,
        scopeKey: scope.scopeKey,
        attId: attId,
        candidateRelativePaths: <String>[
          if (row != null && row.originalLocalPath.isNotEmpty)
            row.originalLocalPath,
          if (row?.editedLocalPath != null) row!.editedLocalPath!,
          if (row?.thumbLocalPath != null) row!.thumbLocalPath!,
        ],
        protectedRelativePaths: protectedPaths,
      );
    } catch (_) {
      // 文件清理失败不影响已完成的逻辑删除。
    }
  }

  /// 外部上传服务回调：更新上传状态/进度/上游 file_id/错误信息。
  Future<void> updateAttachmentUploadState({
    required String attId,
    required String state,
    double? progress,
    String? upstreamFileId,
    String? errorMessage,
  }) async {
    await load();
    if (_disposed) return;
    if (!_localRows.containsKey(attId) &&
        !composerAttachments(_doc).has(attId)) {
      // 已删除附件的迟到上传回调直接丢弃，防止幽灵进度/错误或复活远端元数据。
      return;
    }
    final canonical = _canonicalUploadState(state);
    final now = _nowMs();
    final row = _localRows[attId];
    if (row != null) {
      final updated = _copyRow(
        row,
        uploadState: canonical,
        upstreamFileId: upstreamFileId ?? row.upstreamFileId,
        updatedAtMs: now,
      );
      _localRows[attId] = updated;
      await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
    } else {
      // 远端共享附件也可能被上层回写 ready：仅更新共享 JSON。
      await _patchSharedAttachmentMeta(attId, upstreamFileId: upstreamFileId);
    }
    if (progress != null) {
      _attachmentProgress[attId] = progress.clamp(0.0, 1.0).toDouble();
    } else if (canonical != AttachmentUploadStates.uploading) {
      _attachmentProgress.remove(attId);
    }
    if (errorMessage != null && errorMessage.isNotEmpty) {
      _attachmentErrors[attId] = errorMessage;
    } else if (canonical != AttachmentUploadStates.failed) {
      _attachmentErrors.remove(attId);
    }
    if (upstreamFileId != null && upstreamFileId.isNotEmpty && row != null) {
      await _patchSharedAttachmentMeta(attId, upstreamFileId: upstreamFileId);
    }
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  String _canonicalUploadState(String raw) {
    switch (raw) {
      case 'ready':
        return AttachmentUploadStates.readyUpstream;
      case 'error':
        return AttachmentUploadStates.failed;
      default:
        return raw;
    }
  }

  Future<void> _patchSharedAttachmentMeta(
    String attId, {
    String? upstreamFileId,
  }) async {
    if (upstreamFileId == null || upstreamFileId.isEmpty) return;
    final map = composerAttachments(_doc);
    final raw = map.get(attId);
    if (raw == null) return;
    final shared = _decodeSharedJson(attId, raw);
    if (shared['upstream_file_id'] == upstreamFileId) return;
    shared['upstream_file_id'] = upstreamFileId;
    _doc.transact((tr) {
      map.set(attId, jsonEncode(shared));
      _writeMetaUpdatedNow();
    }, _localOrigin);
  }

  /// 重传按钮：把附件状态置回 local_only 并清掉错误/进度，由上传扫描重新调度。
  Future<void> retryAttachmentUpload(String attId) async {
    await updateAttachmentUploadState(
      attId: attId,
      state: AttachmentUploadStates.localOnly,
      progress: null,
      errorMessage: '',
    );
  }

  /// 应用图片编辑结果：另存私有目录新文件写入 `edited_local_path`，原母本不变。
  Future<void> applyEditedImage({
    required String attId,
    required String editedFilePath,
  }) async {
    await load();
    if (_disposed) return;
    final row = _localRows[attId];
    if (row == null) return;
    final source = File(editedFilePath);
    if (!source.existsSync()) return;
    final target = _scope;
    final editId = Ulid().toString();
    final relPath = await _fileStore.importEditedFile(
      source: source,
      hostId: target.hostId,
      ownerUserKey: target.ownerUserKey,
      scopeKey: target.scopeKey,
      attId: attId,
      editId: editId,
    );
    final updated = _rowWithFreshUploadIdentity(
      _copyRow(row, editedLocalPath: relPath, updatedAtMs: _nowMs()),
      editId,
    );
    await _clearSharedUpstreamFileId(attId);
    _localRows[attId] = updated;
    _attachmentProgress.remove(attId);
    _attachmentErrors.remove(attId);
    await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  /// 使用编辑器导出的 PNG 字节另存新文件并写入 `edited_local_path`。
  Future<void> applyEditedImageBytes({
    required String attId,
    required Uint8List pngBytes,
  }) async {
    await load();
    if (_disposed) return;
    final row = _localRows[attId];
    if (row == null) return;
    final target = _scope;
    final editId = Ulid().toString();
    final relPath = await _fileStore.saveEditedBytes(
      bytes: pngBytes,
      hostId: target.hostId,
      ownerUserKey: target.ownerUserKey,
      scopeKey: target.scopeKey,
      attId: attId,
      editId: editId,
    );
    final updated = _rowWithFreshUploadIdentity(
      _copyRow(row, editedLocalPath: relPath, updatedAtMs: _nowMs()),
      editId,
    );
    await _clearSharedUpstreamFileId(attId);
    _localRows[attId] = updated;
    _attachmentProgress.remove(attId);
    _attachmentErrors.remove(attId);
    await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  /// 还原原图：清掉 `edited_local_path`（母本保留）。
  Future<void> restoreOriginalImage(String attId) async {
    await load();
    if (_disposed) return;
    final row = _localRows[attId];
    if (row == null) return;
    final nonce = Ulid().toString();
    final updated = _rowWithFreshUploadIdentity(
      _copyRow(row, clearEditedLocalPath: true, updatedAtMs: _nowMs()),
      nonce,
    );
    await _clearSharedUpstreamFileId(attId);
    _localRows[attId] = updated;
    _attachmentProgress.remove(attId);
    _attachmentErrors.remove(attId);
    await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  /// 修改附件自定义显示名（写入共享 JSON `custom_name` 与本地表）。
  Future<void> setAttachmentCustomName(String attId, String? name) async {
    await load();
    if (_disposed) return;
    final trimmed = name?.trim();
    final row = _localRows[attId];
    if (row != null) {
      final updated = _copyRow(
        row,
        customName: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
        clearCustomName: trimmed == null || trimmed.isEmpty,
        updatedAtMs: _nowMs(),
      );
      _localRows[attId] = updated;
      await _attachmentRepo.upsertAttachment(updated.toCompanion(false));
    }
    final map = composerAttachments(_doc);
    final raw = map.get(attId);
    if (raw != null) {
      final shared = _decodeSharedJson(attId, raw);
      if (trimmed == null || trimmed.isEmpty) {
        shared.remove('custom_name');
      } else {
        shared['custom_name'] = trimmed;
      }
      _doc.transact((tr) {
        map.set(attId, jsonEncode(shared));
        _writeMetaUpdatedNow();
      }, _localOrigin);
    }
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  DraftAttachmentFileRow _rowWithFreshUploadIdentity(
    DraftAttachmentFileRow row,
    String nonce,
  ) {
    return row.copyWith(
      clientFileId: 'cf_${row.attId}_$nonce',
      uploadState: AttachmentUploadStates.localOnly,
      upstreamFileId: Value<String?>(null),
      updatedAtMs: _nowMs(),
    );
  }

  Future<void> _clearSharedUpstreamFileId(String attId) async {
    final map = composerAttachments(_doc);
    final raw = map.get(attId);
    if (raw == null) return;
    final shared = _decodeSharedJson(attId, raw);
    if (shared['upstream_file_id'] == null) return;
    shared.remove('upstream_file_id');
    _doc.transact((tr) {
      map.set(attId, jsonEncode(shared));
    }, _localOrigin);
  }

  DraftAttachmentFileRow _copyRow(
    DraftAttachmentFileRow row, {
    String? uploadState,
    String? upstreamFileId,
    String? editedLocalPath,
    bool clearEditedLocalPath = false,
    String? customName,
    bool clearCustomName = false,
    required int updatedAtMs,
  }) {
    return DraftAttachmentFileRow(
      hostId: row.hostId,
      ownerUserKey: row.ownerUserKey,
      scopeKey: row.scopeKey,
      attId: row.attId,
      originalLocalPath: row.originalLocalPath,
      editedLocalPath: clearEditedLocalPath
          ? null
          : (editedLocalPath ?? row.editedLocalPath),
      thumbLocalPath: row.thumbLocalPath,
      kind: row.kind,
      name: row.name,
      customName: clearCustomName ? null : (customName ?? row.customName),
      mimeType: row.mimeType,
      size: row.size,
      width: row.width,
      height: row.height,
      exifOriented: row.exifOriented,
      compressed: row.compressed,
      clientFileId: row.clientFileId,
      uploadState: uploadState ?? row.uploadState,
      upstreamFileId: upstreamFileId ?? row.upstreamFileId,
      expiresAtMs: row.expiresAtMs,
      updatedAtMs: updatedAtMs,
    );
  }

  DraftAttachmentFileRow _copyRowForScope(
    DraftAttachmentFileRow row,
    DraftScope newScope,
  ) {
    return DraftAttachmentFileRow(
      hostId: newScope.hostId,
      ownerUserKey: newScope.ownerUserKey,
      scopeKey: newScope.scopeKey,
      attId: row.attId,
      originalLocalPath: row.originalLocalPath,
      editedLocalPath: row.editedLocalPath,
      thumbLocalPath: row.thumbLocalPath,
      kind: row.kind,
      name: row.name,
      customName: row.customName,
      mimeType: row.mimeType,
      size: row.size,
      width: row.width,
      height: row.height,
      exifOriented: row.exifOriented,
      compressed: row.compressed,
      clientFileId: row.clientFileId,
      uploadState: row.uploadState,
      upstreamFileId: row.upstreamFileId,
      expiresAtMs: row.expiresAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  // ---------------------------------------------------------------------------
  // 发送快照与消费
  // ---------------------------------------------------------------------------

  /// 构造发送前快照（供 UI 构造 `ComposerSubmitRequest`）。
  ComposerSnapshotForSend snapshotForSend({String? promptId}) {
    if (promptId != null && promptId.isNotEmpty) {
      _rememberPromptId(promptId);
    }
    final attachmentMap = composerAttachments(_doc);
    final sendAttachments = <ComposerSendAttachment>[];
    for (final attachment in _attachments) {
      final raw = attachmentMap.get(attachment.attId);
      final shared = raw != null
          ? _decodeSharedJson(attachment.attId, raw)
          : attachment.toSharedMetadataJson();
      sendAttachments.add(
        ComposerSendAttachment(
          attId: attachment.attId,
          kind: attachment.kind,
          name: attachment.displayName,
          mimeType: attachment.mimeType,
          size: attachment.size,
          width: attachment.width,
          height: attachment.height,
          sourcePathOnHost: attachment.sourcePathOnHost,
          upstreamFileId: attachment.upstreamFileId,
          uploadState: attachment.uploadState,
          effectiveLocalRelPath: attachment.effectiveLocalRelPath,
          sharedMetadata: shared,
        ),
      );
    }
    final skills = _commandState.selectedSkills;
    final skillsJson = <Map<String, dynamic>>[
      for (final skill in skills) skill.toUpstreamSkillJson(),
    ];
    final content = <Map<String, dynamic>>[];
    if (_wireText.trim().isNotEmpty) {
      content.add(<String, dynamic>{'type': 'text', 'text': _wireText});
    }
    for (final attachment in sendAttachments) {
      final block = attachment.toContentBlock();
      if (block != null) content.add(block);
    }
    final hasPending = sendAttachments.any((a) => !a.isReadyForSend);
    final buildAction = _commandState.isBuiltinActionMode
        ? ComposerBuiltinAction(
            action: _commandState.builtinAction!,
            arg: _commandState.builtinActionDraftArg ?? '',
          )
        : null;
    final fullUpdate = encodeComposerFullUpdate(_doc);
    return ComposerSnapshotForSend(
      wireText: _wireText,
      displayText: _displayText,
      attachments: sendAttachments,
      skills: skills,
      commandState: _commandState,
      delivery: _sendMode,
      draftMode: _scope.mode,
      content: content,
      skillsJson: skillsJson,
      builtinAction: buildAction?.action,
      builtinActionArg: buildAction?.arg,
      fullUpdateBytes: fullUpdate,
      fullUpdateBase64: base64Encode(fullUpdate),
      hasPendingAttachments: hasPending,
    );
  }

  void _rememberPromptId(String promptId) {
    try {
      final meta = composerMeta(_doc);
      if (meta.get('last_prompt_id') == promptId) return;
      _doc.transact((tr) {
        meta.set('last_prompt_id', promptId);
        _writeMetaUpdatedNow();
      }, _localOrigin);
    } catch (_) {
      // meta 持久化失败不影响发送。
    }
  }

  /// 发送成功后的草稿消费配合。
  ///
  /// 有 `updatedDocStateBase64`（Gateway consume_room）时只做 CRDT 增量合并，
  /// 保留发送在途期间他人/本人新写的内容；纯本地/Direct 模式才乐观清空已发送内容。
  Future<void> applySendSuccess({
    required ComposerSubmitRequest request,
    String? updatedDocStateBase64,
  }) async {
    if (_disposed) return;
    if (updatedDocStateBase64 != null && updatedDocStateBase64.isNotEmpty) {
      Uint8List? bytes;
      try {
        bytes = base64Decode(updatedDocStateBase64);
      } catch (_) {
        bytes = null;
      }
      if (bytes != null && bytes.isNotEmpty) {
        _applyRemoteBytes(bytes);
        await _deleteConsumedLocalRowsIfGone(request);
        await flush();
        return;
      }
    }
    final consumedIds = request.attachments.map((a) => a.attId).toList();
    final sentWire = request.wireText;
    final text = composerText(_doc);
    _doc.transact((tr) {
      final current = text.toString();
      if (current.startsWith(sentWire) && sentWire.isNotEmpty) {
        text.delete(0, sentWire.length);
      } else if (sentWire.isNotEmpty) {
        final length = sentWire.length.clamp(0, current.length);
        if (length > 0) text.delete(0, length);
      }
      final order = composerAttachmentOrder(_doc);
      final ids = order.toArray();
      for (var i = ids.length - 1; i >= 0; i--) {
        if (consumedIds.contains(ids[i])) order.delete(i, 1);
      }
      final map = composerAttachments(_doc);
      for (final id in consumedIds) {
        if (map.has(id)) map.delete(id);
      }
      if (request.commandAction != null ||
          (request.skills != null && request.skills!.isNotEmpty) ||
          request.commandState.isBuiltinActionMode ||
          request.commandState.isSkillMode) {
        _writeClearCommandStateToMap(composerCommandState(_doc));
      }
      _writeMetaUpdatedNow();
    }, _localOrigin);
    final target = _scope;
    for (final id in consumedIds) {
      _localRows.remove(id);
      _attachmentProgress.remove(id);
      _attachmentErrors.remove(id);
      try {
        await _attachmentRepo.deleteAttachment(
          hostId: target.hostId,
          ownerUserKey: target.ownerUserKey,
          scopeKey: target.scopeKey,
          attId: id,
        );
      } catch (_) {
        // 忽略删除不存在行。
      }
    }
    _selectionBase = 0;
    _selectionExtent = 0;
    _refreshFromDocState();
    notifyListeners();
    await flush();
  }

  Future<void> _deleteConsumedLocalRowsIfGone(
    ComposerSubmitRequest request,
  ) async {
    final target = _scope;
    final map = composerAttachments(_doc);
    for (final attachment in request.attachments) {
      if (map.has(attachment.attId)) continue;
      _localRows.remove(attachment.attId);
      _attachmentProgress.remove(attachment.attId);
      _attachmentErrors.remove(attachment.attId);
      try {
        await _attachmentRepo.deleteAttachment(
          hostId: target.hostId,
          ownerUserKey: target.ownerUserKey,
          scopeKey: target.scopeKey,
          attId: attachment.attId,
        );
      } catch (_) {
        // 忽略。
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 新建会话草稿绑定迁移
  // ---------------------------------------------------------------------------

  /// 新建草稿绑定到正式会话（对应 Gateway `draft.bound` / 首次发送创建会话）。
  ///
  /// 先 flush 当前草稿；若目标 `s:{sessionId}:a:{agentId}` 已有草稿，
  /// 通过 Yjs `applyUpdate` 合并文本/附件而非覆盖；随后写入新 scope 快照、
  /// 标记旧草稿行为 archived_bound_session_id 并切换后续写入目标。
  Future<void> migrateToSession(String newSessionId) async {
    await load();
    if (_disposed) return;
    final oldScope = _scope;
    if (newSessionId.trim().isEmpty) return;
    final newScope = oldScope.withBoundSession(newSessionId);
    if (newScope.scopeKey == oldScope.scopeKey) return;
    await flush();

    _suppressPersist = true;
    try {
      final targetRow = await _drafts.getDraftState(
        hostId: newScope.hostId,
        ownerUserKey: newScope.ownerUserKey,
        scopeKey: newScope.scopeKey,
      );
      if (targetRow != null && targetRow.snapshotBlob.isNotEmpty) {
        try {
          applyComposerUpdate(_doc, targetRow.snapshotBlob, 'migrate-target');
        } catch (_) {
          // 目标草稿快照损坏时忽略，仅迁移当前草稿。
        }
      }
      final targetUpdates = await _drafts.loadLocalUpdates(
        hostId: newScope.hostId,
        ownerUserKey: newScope.ownerUserKey,
        scopeKey: newScope.scopeKey,
      );
      for (final entry in targetUpdates) {
        if (entry.updateBlob.isEmpty) continue;
        try {
          applyComposerUpdate(_doc, entry.updateBlob, 'migrate-target');
        } catch (_) {
          // 跳过损坏增量。
        }
      }
    } finally {
      _suppressPersist = false;
    }
    _refreshFromDocState();

    final oldRows = _localRows.values.toList(growable: false);
    for (final row in oldRows) {
      final migrated = _copyRowForScope(row, newScope);
      await _attachmentRepo.upsertAttachment(migrated.toCompanion(false));
      try {
        await _attachmentRepo.deleteAttachment(
          hostId: oldScope.hostId,
          ownerUserKey: oldScope.ownerUserKey,
          scopeKey: oldScope.scopeKey,
          attId: row.attId,
        );
      } catch (_) {
        // 忽略。
      }
      _localRows[row.attId] = migrated;
    }

    final oldSendKey = _sendModeSettingKey(oldScope);
    final newSendKey = _sendModeSettingKey(newScope);
    final existingSend = await _settingsRepo.getSetting(
      key: oldSendKey,
      ownerUserKey: oldScope.ownerUserKey,
      hostId: oldScope.hostId,
    );
    if (existingSend != null && existingSend.isNotEmpty) {
      await _settingsRepo.upsertSetting(
        key: newSendKey,
        ownerUserKey: newScope.ownerUserKey,
        hostId: newScope.hostId,
        value: existingSend,
        nowMs: _nowMs(),
      );
    }

    final existingModel = await _settingsRepo.getSetting(
      key: _modelSettingKey(oldScope),
      ownerUserKey: oldScope.ownerUserKey,
      hostId: oldScope.hostId,
    );
    if (existingModel != null && existingModel.isNotEmpty) {
      await _settingsRepo.upsertSetting(
        key: _modelSettingKey(newScope),
        ownerUserKey: newScope.ownerUserKey,
        hostId: newScope.hostId,
        value: existingModel,
        nowMs: _nowMs(),
      );
    }

    final snapshot = encodeComposerFullUpdate(_doc);
    final now = _nowMs();
    await _drafts.compactDraftWithSnapshot(
      hostId: newScope.hostId,
      ownerUserKey: newScope.ownerUserKey,
      scopeKey: newScope.scopeKey,
      exportSnapshot: () => snapshot,
      plainTextPreview: _buildPreview(),
      nowMs: now,
      roomKey: newScope.roomKey,
      selectionBase: _selectionBase,
      selectionExtent: _selectionExtent,
      stagedAttachmentsJson: _stagedAttachmentsJson(),
      stagedConfigJson: _stagedConfigJson(),
      mode: newScope.mode,
    );
    await _drafts.markDraftBound(
      hostId: oldScope.hostId,
      ownerUserKey: oldScope.ownerUserKey,
      scopeKey: oldScope.scopeKey,
      sessionId: newSessionId,
      nowMs: now,
    );
    _scope = newScope;
    _refreshFromDocState();
    notifyListeners();
    onDraftBound?.call(newScope);
    onRoomChanged?.call(newScope.roomKey, newScope.mode, newScope);
  }

  /// 收到 Gateway `draft.bound` 事件时调用（等价于 [migrateToSession]）。
  Future<void> handleDraftBound(String sessionId) =>
      migrateToSession(sessionId);

  /// 显式删除当前草稿（草稿箱左滑删除/发送后清理）。
  Future<void> deleteDraft() async {
    if (_disposed) return;
    final target = _scope;
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _selectionTimer?.cancel();
    _selectionTimer = null;
    _incomingUpdates.clear();
    await _persistChain;
    await _drafts.deleteDraft(
      hostId: target.hostId,
      ownerUserKey: target.ownerUserKey,
      scopeKey: target.scopeKey,
    );
    final removedRows = _localRows.values.toList(growable: false);
    _localRows.clear();
    _attachmentProgress.clear();
    _attachmentErrors.clear();
    _suppressPersist = true;
    try {
      _doc.transact((tr) {
        final text = composerText(_doc);
        if (text.length > 0) text.delete(0, text.length);
        final order = composerAttachmentOrder(_doc);
        if (order.length > 0) order.delete(0, order.length);
        final map = composerAttachments(_doc);
        for (final key in map.keys.toList(growable: false)) {
          map.delete(key);
        }
        _writeClearCommandStateToMap(composerCommandState(_doc));
      }, _localOrigin);
    } finally {
      _suppressPersist = false;
    }
    _selectionBase = 0;
    _selectionExtent = 0;
    _refreshFromDocState();
    notifyListeners();
    for (final row in removedRows) {
      try {
        onAttachmentRemoved?.call(row.attId);
      } catch (_) {}
      await _cleanupAttachmentFiles(target, row.attId, row);
    }
  }

  // ---------------------------------------------------------------------------
  // 生命周期
  // ---------------------------------------------------------------------------

  /// 幂等释放：同步捕获最终快照并入串行写库队列，随后摘除监听器并销毁 doc。
  @override
  void dispose() {
    if (_disposed) return;
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _selectionTimer?.cancel();
    _selectionTimer = null;
    if (_loaded || _hasLocalChanges) {
      final snapshot = encodeComposerFullUpdate(_doc);
      final pending = List<Uint8List>.from(_incomingUpdates);
      _incomingUpdates.clear();
      _drainScheduled = false;
      final target = _scope;
      if (pending.isNotEmpty) {
        final now = _nowMs();
        _enqueueWrite(() async {
          await _drafts.appendLocalUpdates(
            hostId: target.hostId,
            ownerUserKey: target.ownerUserKey,
            scopeKey: target.scopeKey,
            updates: pending,
            nowMs: now,
          );
        });
      }
      _enqueueSnapshotWrite(
        target: target,
        snapshot: snapshot,
        selectionBase: _selectionBase,
        selectionExtent: _selectionExtent,
        preview: _buildPreview(),
        stagedAttachmentsJson: _stagedAttachmentsJson(),
        stagedConfigJson: _stagedConfigJson(),
      );
    }
    try {
      _removeUpdateListener();
    } catch (_) {
      // 忽略重复移除。
    }
    try {
      if (!_doc.isDestroyed) _doc.destroy();
    } catch (_) {
      // doc 已销毁时忽略。
    }
    _disposed = true;
    super.dispose();
  }

  /// 等待所有挂起写库任务完成（dispose 后仍可 await）。
  Future<void> awaitPersistence() => _persistChain;
}

/// 旧文本 → 新文本的最小公共前后缀 diff（UTF-16 code unit 偏移）。
class ComposerTextDiff {
  const ComposerTextDiff({
    required this.oldStart,
    required this.oldEnd,
    required this.newStart,
    required this.newEnd,
    required this.insertText,
  });

  final int oldStart;
  final int oldEnd;
  final int newStart;
  final int newEnd;
  final String insertText;
}

ComposerTextDiff computeTextDiff(String oldText, String newText) {
  var prefix = 0;
  final minLength = oldText.length < newText.length
      ? oldText.length
      : newText.length;
  while (prefix < minLength &&
      oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < oldText.length - prefix &&
      suffix < newText.length - prefix &&
      oldText.codeUnitAt(oldText.length - 1 - suffix) ==
          newText.codeUnitAt(newText.length - 1 - suffix)) {
    suffix++;
  }
  final oldEnd = oldText.length - suffix;
  final newEnd = newText.length - suffix;
  return ComposerTextDiff(
    oldStart: prefix,
    oldEnd: oldEnd,
    newStart: prefix,
    newEnd: newEnd,
    insertText: newText.substring(prefix, newEnd),
  );
}
