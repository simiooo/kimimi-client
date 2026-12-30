import 'dart:convert';

import '../../../core/db/daos.dart';
import '../../../l10n/l10n.dart';
import '../../composer/domain/draft_scope.dart';

/// `scope_key` 解析出的作用域类型。
enum DraftScopeKind { session, newSession, unknown }

/// `scope_key` 的结构化拆分结果。
///
/// 规范（tables.dart 注释）：
/// - 正式会话：`s:{session_id}:a:{agent_id}`（主 agent 为 `main`）
/// - 新建会话草稿：`n:{workspace_id}:{draft_ulid}`
/// 其它形态一律归为 [DraftScopeKind.unknown]。
class DraftScopeParts {
  const DraftScopeParts({
    required this.kind,
    this.sessionId,
    this.agentId = 'main',
    this.workspaceId,
    this.draftUlid,
  });

  final DraftScopeKind kind;
  final String? sessionId;
  final String agentId;
  final String? workspaceId;
  final String? draftUlid;

  bool get isSession => kind == DraftScopeKind.session;
  bool get isNewSession => kind == DraftScopeKind.newSession;
  bool get isSideChat => isSession && agentId != 'main';

  @override
  bool operator ==(Object other) {
    return other is DraftScopeParts &&
        other.kind == kind &&
        other.sessionId == sessionId &&
        other.agentId == agentId &&
        other.workspaceId == workspaceId &&
        other.draftUlid == draftUlid;
  }

  @override
  int get hashCode =>
      Object.hash(kind, sessionId, agentId, workspaceId, draftUlid);

  @override
  String toString() =>
      'DraftScopeParts(kind: $kind, sessionId: $sessionId, agentId: $agentId, '
      'workspaceId: $workspaceId, draftUlid: $draftUlid)';
}

/// 纯函数：解析 `scope_key`。畸形或未知前缀返回 [DraftScopeKind.unknown]。
DraftScopeParts parseDraftScopeKey(String scopeKey) {
  if (scopeKey.isEmpty) {
    return const DraftScopeParts(kind: DraftScopeKind.unknown);
  }
  if (scopeKey.startsWith('s:')) {
    final rest = scopeKey.substring(2);
    final marker = rest.indexOf(':a:');
    if (marker <= 0) {
      return const DraftScopeParts(kind: DraftScopeKind.unknown);
    }
    final sessionId = rest.substring(0, marker);
    final rawAgent = rest.substring(marker + 3);
    if (sessionId.contains(':')) {
      return const DraftScopeParts(kind: DraftScopeKind.unknown);
    }
    if (rawAgent.contains(':')) {
      return const DraftScopeParts(kind: DraftScopeKind.unknown);
    }
    final agentId = rawAgent.isEmpty ? 'main' : rawAgent;
    return DraftScopeParts(
      kind: DraftScopeKind.session,
      sessionId: sessionId,
      agentId: agentId,
    );
  }
  if (scopeKey.startsWith('n:')) {
    final rest = scopeKey.substring(2);
    final marker = rest.indexOf(':');
    if (marker <= 0) {
      return const DraftScopeParts(kind: DraftScopeKind.unknown);
    }
    final workspaceId = rest.substring(0, marker);
    final draftUlid = rest.substring(marker + 1);
    if (draftUlid.isEmpty ||
        workspaceId.contains(':') ||
        draftUlid.contains(':')) {
      return const DraftScopeParts(kind: DraftScopeKind.unknown);
    }
    return DraftScopeParts(
      kind: DraftScopeKind.newSession,
      workspaceId: workspaceId,
      draftUlid: draftUlid,
    );
  }
  return const DraftScopeParts(kind: DraftScopeKind.unknown);
}

/// 草稿条目来源：本机仓库或仅云端摘要。
enum DraftBoxOrigin { local, cloud }

/// 本地暂存附件的类型统计（来自 `staged_attachments_json` 冗余缓存）。
class DraftAttachmentSummary {
  const DraftAttachmentSummary({
    required this.count,
    this.imageCount = 0,
    this.fileCount = 0,
    this.videoCount = 0,
  });

  static const DraftAttachmentSummary empty = DraftAttachmentSummary(count: 0);

  final int count;
  final int imageCount;
  final int fileCount;
  final int videoCount;

  bool get hasAny => count > 0;

  @override
  bool operator ==(Object other) {
    return other is DraftAttachmentSummary &&
        other.count == count &&
        other.imageCount == imageCount &&
        other.fileCount == fileCount &&
        other.videoCount == videoCount;
  }

  @override
  int get hashCode => Object.hash(count, imageCount, fileCount, videoCount);
}

void _countAttachmentKind(
  String? rawKind,
  void Function() onImage,
  void Function() onVideo,
  void Function() onFile,
) {
  final kind = (rawKind ?? '').trim().toLowerCase();
  if (kind == 'image') {
    onImage();
  } else if (kind == 'video') {
    onVideo();
  } else {
    onFile();
  }
}

DraftAttachmentSummary _summarizeAttachmentList(List<dynamic> items) {
  var image = 0;
  var video = 0;
  var file = 0;
  for (final entry in items) {
    String? kind;
    if (entry is Map) {
      final raw = entry['kind'];
      if (raw is String) kind = raw;
    }
    _countAttachmentKind(kind, () => image++, () => video++, () => file++);
  }
  return DraftAttachmentSummary(
    count: image + video + file,
    imageCount: image,
    fileCount: file,
    videoCount: video,
  );
}

/// 容错解析 `stagedAttachmentsJson`，支持数组与 map 形式；解析失败返回空统计。
DraftAttachmentSummary parseStagedAttachmentSummary(String? rawJson) {
  final raw = (rawJson ?? '').trim();
  if (raw.isEmpty) return DraftAttachmentSummary.empty;
  dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return DraftAttachmentSummary.empty;
  }
  if (decoded is List) {
    return _summarizeAttachmentList(decoded);
  }
  if (decoded is Map) {
    for (final key in const <String>['attachments', 'items', 'list']) {
      final nested = decoded[key];
      if (nested is List) return _summarizeAttachmentList(nested);
    }
    if (decoded.containsKey('attId') || decoded.containsKey('kind')) {
      return _summarizeAttachmentList(<dynamic>[decoded]);
    }
    final values = <dynamic>[];
    for (final value in decoded.values) {
      if (value is Map) values.add(value);
    }
    return _summarizeAttachmentList(values);
  }
  return DraftAttachmentSummary.empty;
}

/// 容错解析 `stagedConfigJson` 里的模型/命令短标签；解析失败返回 null。
String? parseStagedConfigLabel(String? rawJson) {
  final raw = (rawJson ?? '').trim();
  if (raw.isEmpty) return null;
  dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  const labelKeys = <String>[
    'command_label',
    'commandLabel',
    'command',
    'command_name',
    'skill_label',
    'model_label',
    'modelLabel',
    'model',
  ];
  for (final key in labelKeys) {
    final value = decoded[key];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    if (value is Map) {
      final nestedLabel = value['label'];
      if (nestedLabel is String && nestedLabel.trim().isNotEmpty) {
        return nestedLabel.trim();
      }
      final nestedName = value['name'];
      if (nestedName is String && nestedName.trim().isNotEmpty) {
        return nestedName.trim();
      }
    }
  }
  return null;
}

/// 格式化草稿更新时间：今天显示「今天 HH:mm」，昨天显示「昨天 HH:mm」，
/// 同年显示 `MM-dd HH:mm`，跨年显示 `yyyy-MM-dd HH:mm`。
String formatDraftUpdatedTime(int updatedAtMs, {DateTime? now}) {
  if (updatedAtMs <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
  final current = now ?? DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');
  final time = '${two(date.hour)}:${two(date.minute)}';
  if (date.year == current.year &&
      date.month == current.month &&
      date.day == current.day) {
    return L10n.current.draftTimeToday(time);
  }
  final today = DateTime(current.year, current.month, current.day);
  final yesterday = today.subtract(const Duration(days: 1));
  if (date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day) {
    return L10n.current.draftTimeYesterday(time);
  }
  if (date.year == current.year) {
    return '${two(date.month)}-${two(date.day)} $time';
  }
  return '${date.year}-${two(date.month)}-${two(date.day)} $time';
}

/// 草稿箱条目（本地草稿与云端摘要合并后的统一视图）。
class DraftBoxItem {
  const DraftBoxItem({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.roomKey,
    required this.preview,
    required this.mode,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.pendingRemote = false,
    this.archivedBoundSessionId,
    this.attachmentSummary = DraftAttachmentSummary.empty,
    this.configLabel,
    this.origin = DraftBoxOrigin.local,
    this.cloudTitle,
  });

  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String roomKey;
  final String preview;
  final String mode;
  final int createdAtMs;
  final int updatedAtMs;
  final bool pendingRemote;
  final String? archivedBoundSessionId;
  final DraftAttachmentSummary attachmentSummary;
  final String? configLabel;
  final DraftBoxOrigin origin;
  final String? cloudTitle;

  DraftScopeParts get parts => parseDraftScopeKey(scopeKey);

  bool get isCloudOnly => origin == DraftBoxOrigin.cloud;
  bool get isShared => mode == DraftModes.shared;
  bool get isArchivedBound =>
      archivedBoundSessionId != null && archivedBoundSessionId!.isNotEmpty;
  bool get hasPreview => preview.trim().isNotEmpty;
  int get attachmentCount => attachmentSummary.count;

  DraftBoxItem copyWith({
    String? preview,
    String? mode,
    String? roomKey,
    int? updatedAtMs,
    DraftAttachmentSummary? attachmentSummary,
    String? configLabel,
    DraftBoxOrigin? origin,
    String? cloudTitle,
  }) {
    return DraftBoxItem(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
      roomKey: roomKey ?? this.roomKey,
      preview: preview ?? this.preview,
      mode: mode ?? this.mode,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      pendingRemote: pendingRemote,
      archivedBoundSessionId: archivedBoundSessionId,
      attachmentSummary: attachmentSummary ?? this.attachmentSummary,
      configLabel: configLabel ?? this.configLabel,
      origin: origin ?? this.origin,
      cloudTitle: cloudTitle ?? this.cloudTitle,
    );
  }

  /// 重建 Composer 的 [DraftScope]，供总装层点击「继续编辑」直接传给
  /// `ComposerWidget` / `ChatDetailPage`。
  ///
  /// `roomKey` 按 [DraftScope] 工厂自身逻辑由 `mode` / `ownerUserKey` /
  /// `scopeKey` 推导，保证与 Composer 内部房间键一致。
  DraftScope toDraftScope() {
    final parsed = parts;
    switch (parsed.kind) {
      case DraftScopeKind.session:
        return DraftScope.session(
          hostId: hostId,
          ownerUserKey: ownerUserKey,
          sessionId: parsed.sessionId!,
          agentId: parsed.agentId,
          workspaceId: parsed.workspaceId ?? '',
          mode: mode,
        );
      case DraftScopeKind.newSession:
        return DraftScope.newDraft(
          hostId: hostId,
          ownerUserKey: ownerUserKey,
          workspaceId: parsed.workspaceId!,
          draftUlid: parsed.draftUlid!,
          mode: mode,
        );
      case DraftScopeKind.unknown:
        // 畸形 scopeKey 仍允许展示；回退为保留原始 scopeKey 的安全构造，
        // 避免抛异常导致总装层无法响应点击。
        return DraftScope(
          hostId: hostId,
          ownerUserKey: ownerUserKey,
          scopeKey: scopeKey,
          draftUlid: parsed.draftUlid,
          sessionId: parsed.sessionId,
          agentId: parsed.agentId,
          workspaceId: parsed.workspaceId ?? '',
          mode: mode,
        );
    }
  }

  @override
  String toString() =>
      'DraftBoxItem(scope: $scopeKey, origin: $origin, updatedAtMs: '
      '$updatedAtMs)';
}

String _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

bool _asBool(Object? raw) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    return lower == 'true' || lower == '1';
  }
  return false;
}

/// 合并本地草稿与云端草稿摘要，按 `scopeKey` 去重：
/// - 本地存在的条目以本地预览/更新时间/模式为主；若云端 `updated_at_ms`
///   更大且本地预览为空，允许用云端 `preview_text` 补充显示；
/// - 本地没有但云端存在的条目合入并标记 [DraftBoxOrigin.cloud]。
List<DraftBoxItem> mergeDraftBoxItems({
  required List<DraftBoxItem> localItems,
  required List<Map<String, dynamic>> cloudDrafts,
  required String hostId,
  required String ownerUserKey,
}) {
  final merged = <String, DraftBoxItem>{
    for (final item in localItems) item.scopeKey: item,
  };
  for (final cloud in cloudDrafts) {
    final scopeKey = _asString(cloud['scope_key']).trim();
    if (scopeKey.isEmpty) continue;
    final cloudUpdatedAt = _asInt(cloud['updated_at_ms']);
    final cloudPreview = _asString(cloud['preview_text']);
    final cloudTitleRaw = _asString(cloud['title']).trim();
    final cloudTitle = cloudTitleRaw.isEmpty ? null : cloudTitleRaw;
    final existing = merged[scopeKey];
    if (existing != null) {
      if (existing.isCloudOnly) {
        if (cloudUpdatedAt >= existing.updatedAtMs) {
          merged[scopeKey] = _buildCloudItem(
            cloud: cloud,
            scopeKey: scopeKey,
            hostId: hostId,
            ownerUserKey: ownerUserKey,
            cloudTitle: cloudTitle,
          );
        }
        continue;
      }
      if (existing.preview.trim().isEmpty &&
          cloudPreview.trim().isNotEmpty &&
          cloudUpdatedAt > existing.updatedAtMs) {
        merged[scopeKey] = existing.copyWith(preview: cloudPreview);
      }
      continue;
    }
    merged[scopeKey] = _buildCloudItem(
      cloud: cloud,
      scopeKey: scopeKey,
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      cloudTitle: cloudTitle,
    );
  }
  final result = merged.values.toList(growable: false)
    ..sort((a, b) {
      final byTime = b.updatedAtMs.compareTo(a.updatedAtMs);
      if (byTime != 0) return byTime;
      return a.scopeKey.compareTo(b.scopeKey);
    });
  return result;
}

DraftBoxItem _buildCloudItem({
  required Map<String, dynamic> cloud,
  required String scopeKey,
  required String hostId,
  required String ownerUserKey,
  required String? cloudTitle,
}) {
  final updatedAt = _asInt(cloud['updated_at_ms']);
  final shared = _asBool(cloud['shared']);
  final mode = shared ? DraftModes.shared : DraftModes.personal;
  final draftKey = _asString(cloud['draft_key']).trim();
  final attachmentCount = _asInt(cloud['attachment_count']);
  return DraftBoxItem(
    hostId: hostId,
    ownerUserKey: ownerUserKey,
    scopeKey: scopeKey,
    roomKey: draftKey.isNotEmpty
        ? draftKey
        : DraftScopeKeys.roomKey(
            mode: mode,
            ownerUserKey: ownerUserKey,
            scopeKey: scopeKey,
          ),
    preview: _asString(cloud['preview_text']),
    mode: mode,
    createdAtMs: updatedAt,
    updatedAtMs: updatedAt,
    attachmentSummary: attachmentCount > 0
        ? DraftAttachmentSummary(
            count: attachmentCount,
            fileCount: attachmentCount,
          )
        : DraftAttachmentSummary.empty,
    origin: DraftBoxOrigin.cloud,
    cloudTitle: cloudTitle,
  );
}
