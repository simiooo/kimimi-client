/// 会话列表行 UI 模型（兼容上游 `kap-server` 与 Gateway 聚合字段）。
library;

import '../../../l10n/l10n.dart';

int _asInt(Object? raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

bool _asBool(Object? raw, {bool fallback = false}) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

String _asString(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

Map<String, dynamic>? _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

int _parseTimestampMs(Object? raw) {
  if (raw == null) return 0;
  if (raw is int) return raw < 100000000000 ? raw * 1000 : raw;
  if (raw is num && raw.isFinite) {
    final value = raw.toInt();
    return value < 100000000000 ? value * 1000 : value;
  }
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final asInt = int.tryParse(trimmed);
    if (asInt != null) return _parseTimestampMs(asInt);
    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) return parsed.millisecondsSinceEpoch;
  }
  return 0;
}

/// 会话列表行不可变模型。
class SessionListItem {
  const SessionListItem({
    required this.id,
    required this.workspaceId,
    this.title = '',
    this.updatedAtMs = 0,
    this.isBusy = false,
    this.isArchived = false,
    this.hasPendingApproval = false,
    this.pendingApprovalCount = 0,
    this.hasPendingQuestion = false,
    this.pendingQuestionCount = 0,
    this.unreadCount = 0,
    this.hasDraft = false,
    this.draftPreview = '',
    this.isOtherTyping = false,
    this.otherTypingUserName,
    this.pinned = false,
    this.hasError = false,
    this.isSideChat = false,
    this.lastTurnId,
    this.lastMessagePreview = '',
    this.draftUlid,
  });

  factory SessionListItem.fromJson(
    Map<String, dynamic> json, {
    String? fallbackWorkspaceId,
  }) {
    final metadata = _asMap(json['metadata']) ?? const <String, dynamic>{};
    final labels = _asMap(metadata['labels']) ?? const <String, dynamic>{};
    final activity = _asString(json['activity']);
    final busy = _asBool(json['busy'] ?? json['is_busy']) || activity == 'turn';

    final pendingInteraction = _asString(json['pending_interaction']);
    final approvalCountRaw = _asInt(
      json['pending_approval_count'] ?? json['pendingApprovalCount'],
    );
    final hasPendingApproval =
        pendingInteraction == 'approval' ||
        approvalCountRaw > 0 ||
        _asBool(json['has_pending_approval']);
    final pendingApprovalCount = hasPendingApproval
        ? (approvalCountRaw > 0 ? approvalCountRaw : 1)
        : 0;

    final questionCountRaw = _asInt(
      json['pending_question_count'] ?? json['pendingQuestionCount'],
    );
    final hasPendingQuestion =
        pendingInteraction == 'question' ||
        questionCountRaw > 0 ||
        _asBool(json['has_pending_question']);
    final pendingQuestionCount = hasPendingQuestion
        ? (questionCountRaw > 0 ? questionCountRaw : 1)
        : 0;

    final unreadFlag = _asBool(json['unread']);
    final unreadCountRaw = _asInt(json['unread_count'] ?? json['unreadCount']);
    final unreadCount = unreadCountRaw > 0
        ? unreadCountRaw
        : (unreadFlag ? 1 : 0);

    final draftPreview = _asString(
      json['draft_preview'] ?? json['draftPreview'] ?? json['draft'] ?? '',
    ).trim();
    final hasDraft =
        _asBool(json['has_draft'] ?? json['hasDraft']) ||
        draftPreview.isNotEmpty;

    final archivedFlag =
        _asBool(json['archived']) ||
        (json['archived_at'] != null &&
            _asString(json['archived_at']).trim().isNotEmpty);

    final lastOutcome = _asString(json['last_turn_outcome']);
    final lastTurnReason = _asString(json['last_turn_reason']);
    final hasError =
        _asBool(json['has_error']) ||
        lastOutcome == 'failed' ||
        lastTurnReason == 'failed';

    final lastTurnMap = _asMap(json['last_turn']);
    final lastTurnIdRaw =
        json['last_turn_id'] ??
        metadata['last_turn_id'] ??
        lastTurnMap?['turn_id'];

    final sideChat =
        _asBool(json['is_side_chat']) ||
        _asString(labels['btw']).toLowerCase() == 'true' ||
        metadata['is_side_chat'] == true ||
        _asInt(json['side_chat_count']) > 0;

    final pinned =
        _asBool(json['pinned']) ||
        _asBool(metadata['pinned']) ||
        _asBool(metadata['sidebar_pinned']);

    final typingUserRaw =
        json['other_typing_user_name'] ??
        json['typing_user_name'] ??
        json['other_typing_user'];
    final otherTyping =
        _asBool(json['is_other_typing'] ?? json['other_typing']) ||
        (typingUserRaw is String && typingUserRaw.trim().isNotEmpty);

    final titleRaw = _asString(json['title']).trim();
    final previewRaw = _asString(
      json['last_message_preview'] ??
          json['last_prompt'] ??
          json['preview'] ??
          '',
    ).trim();

    return SessionListItem(
      id: _asString(json['id']),
      workspaceId: _asString(
        json['workspace_id'] ?? json['workspaceId'] ?? fallbackWorkspaceId,
      ),
      title: titleRaw,
      updatedAtMs: _parseTimestampMs(
        json['updated_at_ms'] ?? json['updated_at'] ?? json['updatedAt'],
      ),
      isBusy: busy,
      isArchived: archivedFlag,
      hasPendingApproval: hasPendingApproval,
      pendingApprovalCount: pendingApprovalCount,
      hasPendingQuestion: hasPendingQuestion,
      pendingQuestionCount: pendingQuestionCount,
      unreadCount: unreadCount,
      hasDraft: hasDraft,
      draftPreview: draftPreview,
      isOtherTyping: otherTyping,
      otherTypingUserName:
          typingUserRaw is String && typingUserRaw.trim().isNotEmpty
          ? typingUserRaw.trim()
          : null,
      pinned: pinned,
      hasError: hasError,
      isSideChat: sideChat,
      lastTurnId: lastTurnIdRaw is String && lastTurnIdRaw.trim().isNotEmpty
          ? lastTurnIdRaw.trim()
          : null,
      lastMessagePreview: previewRaw,
      draftUlid: _asString(json['draft_ulid']).isEmpty
          ? null
          : _asString(json['draft_ulid']),
    );
  }

  final String id;
  final String workspaceId;
  final String title;
  final int updatedAtMs;
  final bool isBusy;
  final bool isArchived;
  final bool hasPendingApproval;
  final int pendingApprovalCount;
  final bool hasPendingQuestion;
  final int pendingQuestionCount;
  final int unreadCount;
  final bool hasDraft;
  final String draftPreview;
  final bool isOtherTyping;
  final String? otherTypingUserName;
  final bool pinned;
  final bool hasError;
  final bool isSideChat;
  final String? lastTurnId;
  final String lastMessagePreview;
  final String? draftUlid;

  bool get isRunning => isBusy;

  String get displayTitle {
    final trimmed = title.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final preview = lastMessagePreview.trim();
    if (preview.isNotEmpty) return preview;
    return L10n.current.sessUntitledSession;
  }

  SessionListItem copyWith({
    String? id,
    String? workspaceId,
    String? title,
    int? updatedAtMs,
    bool? isBusy,
    bool? isArchived,
    bool? hasPendingApproval,
    int? pendingApprovalCount,
    bool? hasPendingQuestion,
    int? pendingQuestionCount,
    int? unreadCount,
    bool? hasDraft,
    String? draftPreview,
    bool? isOtherTyping,
    String? otherTypingUserName,
    bool? pinned,
    bool? hasError,
    bool? isSideChat,
    String? lastTurnId,
    String? lastMessagePreview,
    String? draftUlid,
  }) {
    return SessionListItem(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      title: title ?? this.title,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      isBusy: isBusy ?? this.isBusy,
      isArchived: isArchived ?? this.isArchived,
      hasPendingApproval: hasPendingApproval ?? this.hasPendingApproval,
      pendingApprovalCount: pendingApprovalCount ?? this.pendingApprovalCount,
      hasPendingQuestion: hasPendingQuestion ?? this.hasPendingQuestion,
      pendingQuestionCount: pendingQuestionCount ?? this.pendingQuestionCount,
      unreadCount: unreadCount ?? this.unreadCount,
      hasDraft: hasDraft ?? this.hasDraft,
      draftPreview: draftPreview ?? this.draftPreview,
      isOtherTyping: isOtherTyping ?? this.isOtherTyping,
      otherTypingUserName: otherTypingUserName ?? this.otherTypingUserName,
      pinned: pinned ?? this.pinned,
      hasError: hasError ?? this.hasError,
      isSideChat: isSideChat ?? this.isSideChat,
      lastTurnId: lastTurnId ?? this.lastTurnId,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      draftUlid: draftUlid ?? this.draftUlid,
    );
  }
}

/// 会话列表排序：置顶优先，其次最近活跃时间降序，同值保持原相对顺序。
List<SessionListItem> sortSessionsByActivity(List<SessionListItem> items) {
  if (items.length < 2) return List<SessionListItem>.unmodifiable(items);
  final indexed = <({int index, SessionListItem item})>[
    for (var i = 0; i < items.length; i++) (index: i, item: items[i]),
  ];
  indexed.sort((a, b) {
    if (a.item.pinned != b.item.pinned) return a.item.pinned ? -1 : 1;
    final byUpdated = b.item.updatedAtMs.compareTo(a.item.updatedAtMs);
    if (byUpdated != 0) return byUpdated;
    return a.index.compareTo(b.index);
  });
  return List<SessionListItem>.unmodifiable([
    for (final entry in indexed) entry.item,
  ]);
}
