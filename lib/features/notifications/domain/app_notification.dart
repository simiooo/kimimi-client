/// 通知中心条目模型与种类常量。
library;

/// 通知种类：驱动列表图标、底色与未读计数规则。
abstract final class AppNotificationKinds {
  static const String approval = 'approval';
  static const String question = 'question';
  static const String running = 'running';
  static const String completed = 'completed';
  static const String error = 'error';
  static const String update = 'update';
}

/// 一条跨设备聚合的通知实例。
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.hostId,
    required this.sessionId,
    this.workspaceId = '',
    this.projectName,
    required this.title,
    required this.body,
    required this.kind,
    required this.updatedAtMs,
    this.isRead = false,
  });

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: _string(json['id']),
      hostId: _string(json['host_id'] ?? json['hostId']),
      sessionId: _string(json['session_id'] ?? json['sessionId']),
      workspaceId: _string(json['workspace_id'] ?? json['workspaceId']),
      projectName: _nullableString(json['project_name'] ?? json['projectName']),
      title: _string(json['title']),
      body: _string(json['body']),
      kind: _string(json['kind']).isEmpty
          ? AppNotificationKinds.update
          : _string(json['kind']),
      updatedAtMs: _int(json['updated_at_ms'] ?? json['updatedAtMs']),
      isRead: json['is_read'] == true || json['isRead'] == true,
    );
  }

  /// 本条通知实例唯一 ID（由设备、会话、种类与更新时间组成）。
  final String id;
  final String hostId;
  final String sessionId;
  final String workspaceId;
  final String? projectName;

  /// 非空主标题。
  final String title;

  /// 人话摘要正文。
  final String body;

  /// 见 [AppNotificationKinds]。
  final String kind;
  final int updatedAtMs;
  final bool isRead;

  /// 是否计入底部铃铛角标：运行中的任务不需要用户处理，恒不计入。
  bool get isUnread => !isRead && kind != AppNotificationKinds.running;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      hostId: hostId,
      sessionId: sessionId,
      workspaceId: workspaceId,
      projectName: projectName,
      title: title,
      body: body,
      kind: kind,
      updatedAtMs: updatedAtMs,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'host_id': hostId,
      'session_id': sessionId,
      'workspace_id': workspaceId,
      'project_name': projectName,
      'title': title,
      'body': body,
      'kind': kind,
      'updated_at_ms': updatedAtMs,
      'is_read': isRead,
    };
  }
}

/// 通知的逻辑归组键：`hostId + sessionId + kind`，不含会随会话活动变化的
/// updatedAtMs，也不带 `live-` 前缀差异，用于已读消隐去重。
String notificationLogicalKey(AppNotificationItem item) =>
    '${item.hostId}\u0001${item.sessionId}\u0001${item.kind}';

/// 通知条目是否属于指定电脑的未读变化（电脑维度蓝点）。
///
/// 空 `hostId` 不匹配任何电脑，通知的 `hostId` 也必须非空且相等。
bool hasUnreadNotificationForHost(
  List<AppNotificationItem> items,
  String hostId,
) {
  final target = hostId.trim();
  if (target.isEmpty) return false;
  for (final item in items) {
    if (item.isUnread && item.hostId.trim() == target) return true;
  }
  return false;
}

/// 通知条目是否属于指定电脑上的指定项目未读变化（项目维度蓝点）。
bool hasUnreadNotificationForProject(
  List<AppNotificationItem> items,
  String hostId,
  String workspaceId,
) {
  final targetHost = hostId.trim();
  final targetWorkspace = workspaceId.trim();
  if (targetHost.isEmpty || targetWorkspace.isEmpty) return false;
  for (final item in items) {
    if (item.isUnread &&
        item.hostId.trim() == targetHost &&
        item.workspaceId.trim() == targetWorkspace) {
      return true;
    }
  }
  return false;
}

String _string(Object? raw) {
  if (raw is String) return raw;
  if (raw == null) return '';
  return raw.toString();
}

String? _nullableString(Object? raw) {
  final value = _string(raw).trim();
  return value.isEmpty ? null : value;
}

int _int(Object? raw) {
  if (raw is int) return raw;
  if (raw is num && raw.isFinite) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}
