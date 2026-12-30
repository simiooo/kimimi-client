/// 聚合收件箱领域模型（纯 Dart，不依赖 UI 或网络实现）。
library;

import 'package:flutter/foundation.dart';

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

String? _firstNonEmpty(List<String> values) {
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return null;
}

String? _parseInteractionId(Object? raw) {
  if (raw == null) return null;
  if (raw is String) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  final map = _asMap(raw);
  if (map != null) {
    return _parseInteractionId(
      map['id'] ??
          map['interaction_id'] ??
          map['interactionId'] ??
          map['request_id'],
    );
  }
  return null;
}

/// 聚合收件箱主机的轻量描述（与 hosts feature 解耦）。
@immutable
class InboxHostDescriptor {
  const InboxHostDescriptor({
    required this.hostId,
    required this.name,
    required this.baseUrl,
    this.isAdmin = false,
    this.online = true,
  });

  final String hostId;
  final String name;
  final String baseUrl;
  final bool isAdmin;
  final bool online;

  InboxHostDescriptor copyWith({
    String? hostId,
    String? name,
    String? baseUrl,
    bool? isAdmin,
    bool? online,
  }) {
    return InboxHostDescriptor(
      hostId: hostId ?? this.hostId,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      isAdmin: isAdmin ?? this.isAdmin,
      online: online ?? this.online,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InboxHostDescriptor &&
        other.hostId == hostId &&
        other.name == name &&
        other.baseUrl == baseUrl &&
        other.isAdmin == isAdmin &&
        other.online == online;
  }

  @override
  int get hashCode => Object.hash(hostId, name, baseUrl, isAdmin, online);

  @override
  String toString() => 'InboxHostDescriptor(hostId: $hostId, name: $name)';
}

/// 聚合收件箱条目（跨主机聚合的最小会话投影）。
@immutable
class InboxItem {
  const InboxItem({
    required this.hostId,
    required this.hostName,
    required this.sessionId,
    this.workspaceId = '',
    this.projectName = '',
    this.title = '',
    this.isPendingApproval = false,
    this.isPendingQuestion = false,
    this.pendingApprovalCount = 0,
    this.pendingQuestionCount = 0,
    this.busy = false,
    this.activity = '',
    this.runningSubagentCount = 0,
    this.unread = false,
    this.updatedAtMs = 0,
    this.interactionId,
  });

  /// 解析上游直连 / Gateway `GET /api/v1/sessions` 返回的会话 map。
  factory InboxItem.fromSessionJson(
    Map<String, dynamic> json, {
    required InboxHostDescriptor host,
  }) {
    final activity = _asString(json['activity']).trim().toLowerCase();
    final busyFlag =
        _asBool(json['busy'] ?? json['is_busy']) ||
        activity == 'turn' ||
        activity == 'background';

    final pendingInteraction = _asString(json['pending_interaction'])
        .trim()
        .toLowerCase();
    final approvalCountRaw = _asInt(
      json['pending_approval_count'] ?? json['pendingApprovalCount'],
    );
    final isPendingApproval =
        pendingInteraction == 'approval' ||
        approvalCountRaw > 0 ||
        _asBool(json['has_pending_approval']);
    final pendingApprovalCount = isPendingApproval
        ? (approvalCountRaw > 0 ? approvalCountRaw : 1)
        : 0;

    final questionCountRaw = _asInt(
      json['pending_question_count'] ?? json['pendingQuestionCount'],
    );
    final isPendingQuestion =
        pendingInteraction == 'question' ||
        questionCountRaw > 0 ||
        _asBool(json['has_pending_question']);
    final pendingQuestionCount = isPendingQuestion
        ? (questionCountRaw > 0 ? questionCountRaw : 1)
        : 0;

    final subagentRaw = _asInt(
      json['running_subagent_count'] ??
          json['runningSubagentCount'] ??
          json['active_subagent_count'],
    );
    final runningSubagentCount = subagentRaw < 0 ? 0 : subagentRaw;

    final unread = _asBool(json['unread']) || _asInt(json['unread_count']) > 0;

    final title = _asString(json['title']).trim();
    final sessionId = _asString(
      json['id'] ?? json['session_id'] ?? json['sessionId'],
    ).trim();
    final workspaceId = _asString(json['workspace_id'] ?? json['workspaceId'])
        .trim();
    final projectName =
        _firstNonEmpty(<String>[
          _asString(json['workspace_name']),
          _asString(json['project_name']),
          _asString(json['projectName']),
          _asString(json['workspaceName']),
          title,
        ]) ??
        '';
    final updatedAtMs = _parseTimestampMs(
      json['updated_at_ms'] ??
          json['updated_at'] ??
          json['updatedAt'] ??
          json['last_activity_at'],
    );
    final interactionId = _parseInteractionId(
      json['pending_interaction_id'] ??
          json['interaction_id'] ??
          json['interactionId'] ??
          json['request'],
    );

    return InboxItem(
      hostId: host.hostId,
      hostName: host.name,
      sessionId: sessionId,
      workspaceId: workspaceId,
      projectName: projectName,
      title: title,
      isPendingApproval: isPendingApproval,
      isPendingQuestion: isPendingQuestion,
      pendingApprovalCount: pendingApprovalCount,
      pendingQuestionCount: pendingQuestionCount,
      busy: busyFlag,
      activity: activity,
      runningSubagentCount: runningSubagentCount,
      unread: unread,
      updatedAtMs: updatedAtMs,
      interactionId: interactionId,
    );
  }

  final String hostId;
  final String hostName;
  final String sessionId;
  final String workspaceId;
  final String projectName;
  final String title;
  final bool isPendingApproval;
  final bool isPendingQuestion;
  final int pendingApprovalCount;
  final int pendingQuestionCount;
  final bool busy;
  final String activity;
  final int runningSubagentCount;
  final bool unread;
  final int updatedAtMs;
  final String? interactionId;

  /// 多主机去重键：不同主机上同名 sessionId 绝不混淆。
  String get dedupeKey => '$hostId:$sessionId';

  bool get isPending => isPendingApproval || isPendingQuestion;

  bool get isRunning => isPending
      ? false
      : (busy ||
            activity == 'turn' ||
            activity == 'background' ||
            runningSubagentCount > 0);

  /// 分类优先级：待审批 0、待回答 1、运行中 2、其他 3（不入选）。
  int get priorityRank {
    if (isPendingApproval) return 0;
    if (isPendingQuestion) return 1;
    if (busy ||
        activity == 'turn' ||
        activity == 'background' ||
        runningSubagentCount > 0) {
      return 2;
    }
    return 3;
  }

  /// 只有待处理或运行中的会话进入聚合收件箱。
  bool get isInboxCandidate => priorityRank < 3;

  int get totalPendingCount => pendingApprovalCount + pendingQuestionCount;

  String get pendingKind {
    if (isPendingApproval && isPendingQuestion) return 'approval+question';
    if (isPendingApproval) return 'approval';
    if (isPendingQuestion) return 'question';
    return '';
  }

  /// 通知去重键：优先精确到 interactionId，其次按待办类型。
  String get notificationKey {
    final interaction = interactionId;
    final suffix = interaction != null && interaction.isNotEmpty
        ? interaction
        : pendingKind;
    return '$hostId:$sessionId:$suffix';
  }

  String displayTitleFor(AppLocalizations l10n) {
    final trimmed = title.trim();
    return trimmed.isEmpty ? l10n.inboxUntitledSession : trimmed;
  }

  String get displayTitle => displayTitleFor(L10n.current);

  InboxItem copyWith({
    String? hostId,
    String? hostName,
    String? sessionId,
    String? workspaceId,
    String? projectName,
    String? title,
    bool? isPendingApproval,
    bool? isPendingQuestion,
    int? pendingApprovalCount,
    int? pendingQuestionCount,
    bool? busy,
    String? activity,
    int? runningSubagentCount,
    bool? unread,
    int? updatedAtMs,
    String? interactionId,
  }) {
    return InboxItem(
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      sessionId: sessionId ?? this.sessionId,
      workspaceId: workspaceId ?? this.workspaceId,
      projectName: projectName ?? this.projectName,
      title: title ?? this.title,
      isPendingApproval: isPendingApproval ?? this.isPendingApproval,
      isPendingQuestion: isPendingQuestion ?? this.isPendingQuestion,
      pendingApprovalCount: pendingApprovalCount ?? this.pendingApprovalCount,
      pendingQuestionCount: pendingQuestionCount ?? this.pendingQuestionCount,
      busy: busy ?? this.busy,
      activity: activity ?? this.activity,
      runningSubagentCount: runningSubagentCount ?? this.runningSubagentCount,
      unread: unread ?? this.unread,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      interactionId: interactionId ?? this.interactionId,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InboxItem &&
        other.hostId == hostId &&
        other.hostName == hostName &&
        other.sessionId == sessionId &&
        other.workspaceId == workspaceId &&
        other.projectName == projectName &&
        other.title == title &&
        other.isPendingApproval == isPendingApproval &&
        other.isPendingQuestion == isPendingQuestion &&
        other.pendingApprovalCount == pendingApprovalCount &&
        other.pendingQuestionCount == pendingQuestionCount &&
        other.busy == busy &&
        other.activity == activity &&
        other.runningSubagentCount == runningSubagentCount &&
        other.unread == unread &&
        other.updatedAtMs == updatedAtMs &&
        other.interactionId == interactionId;
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    hostName,
    sessionId,
    workspaceId,
    projectName,
    title,
    isPendingApproval,
    isPendingQuestion,
    pendingApprovalCount,
    pendingQuestionCount,
    busy,
    activity,
    runningSubagentCount,
    unread,
    updatedAtMs,
    interactionId,
  );

  @override
  String toString() =>
      'InboxItem(hostId: $hostId, sessionId: $sessionId, rank: $priorityRank)';
}

/// 收件箱筛选维度。
enum InboxFilter { all, pending, running }

/// 条目排序：分类优先级升序，同级按更新时间倒序，再按主机/会话 ID 稳定排序。
int compareInboxItems(InboxItem a, InboxItem b) {
  final rank = a.priorityRank.compareTo(b.priorityRank);
  if (rank != 0) return rank;
  final time = b.updatedAtMs.compareTo(a.updatedAtMs);
  if (time != 0) return time;
  final host = a.hostId.compareTo(b.hostId);
  if (host != 0) return host;
  return a.sessionId.compareTo(b.sessionId);
}

/// 相对时间文案（如「3 分钟前」），无有效时间戳返回空串。
String formatInboxRelativeTime(
  int updatedAtMs, {
  DateTime? now,
  AppLocalizations? l10n,
}) {
  if (updatedAtMs <= 0) return '';
  final l10nResolved = l10n ?? L10n.current;
  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final diff = nowMs - updatedAtMs;
  if (diff < 60 * 1000) return l10nResolved.inboxRelativeJustNow;
  if (diff < 60 * 60 * 1000) {
    return l10nResolved.inboxRelativeMinutesAgo(diff ~/ (60 * 1000));
  }
  if (diff < 24 * 60 * 60 * 1000) {
    return l10nResolved.inboxRelativeHoursAgo(diff ~/ (60 * 60 * 1000));
  }
  if (diff < 7 * 24 * 60 * 60 * 1000) {
    return l10nResolved.inboxRelativeDaysAgo(diff ~/ (24 * 60 * 60 * 1000));
  }
  final date = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
  return l10nResolved.inboxRelativeDate(date.day, date.month);
}
