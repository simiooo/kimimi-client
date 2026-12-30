/// 会话深链构造 / 安全解析与跳转意图（严格 scheme 白名单 + 本地已知电脑校验）。
library;

import 'package:flutter/foundation.dart';

const String sessionDeepLinkScheme = 'kimiapp';
const int _maxIdLength = 256;

/// 跳转到指定电脑会话的意图（由总装层切换 activeHost 并导航到会话详情）。
@immutable
class SessionOpenIntent {
  const SessionOpenIntent({
    required this.hostId,
    required this.sessionId,
    this.workspaceId,
    this.interactionId,
    this.focusInteraction = false,
  });

  final String hostId;
  final String sessionId;
  final String? workspaceId;
  final String? interactionId;
  final bool focusInteraction;

  String get deepLink => buildSessionDeepLink(
    hostId: hostId,
    sessionId: sessionId,
    workspaceId: workspaceId,
    interactionId: interactionId,
    focusInteraction: focusInteraction,
  );

  @override
  bool operator ==(Object other) {
    return other is SessionOpenIntent &&
        other.hostId == hostId &&
        other.sessionId == sessionId &&
        other.workspaceId == workspaceId &&
        other.interactionId == interactionId &&
        other.focusInteraction == focusInteraction;
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    sessionId,
    workspaceId,
    interactionId,
    focusInteraction,
  );

  @override
  String toString() =>
      'SessionOpenIntent(hostId: $hostId, sessionId: $sessionId, '
      'focusInteraction: $focusInteraction)';
}

/// 解析成功的会话深链内容。
@immutable
class SessionDeepLink {
  const SessionDeepLink({
    required this.hostId,
    required this.sessionId,
    this.workspaceId,
    this.interactionId,
    this.focusInteraction = false,
  });

  final String hostId;
  final String sessionId;
  final String? workspaceId;
  final String? interactionId;
  final bool focusInteraction;

  SessionOpenIntent toIntent() {
    return SessionOpenIntent(
      hostId: hostId,
      sessionId: sessionId,
      workspaceId: workspaceId,
      interactionId: interactionId,
      focusInteraction: focusInteraction,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SessionDeepLink &&
        other.hostId == hostId &&
        other.sessionId == sessionId &&
        other.workspaceId == workspaceId &&
        other.interactionId == interactionId &&
        other.focusInteraction == focusInteraction;
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    sessionId,
    workspaceId,
    interactionId,
    focusInteraction,
  );
}

/// 深链解析三态结果：有效 / 未知电脑 / 非法。
enum DeepLinkParseStatus { ok, unknownHost, invalid }

@immutable
class DeepLinkParseResult {
  const DeepLinkParseResult._({
    required this.status,
    this.deepLink,
    this.unknownHostId,
    this.reason,
    this.raw,
  });

  factory DeepLinkParseResult.ok(SessionDeepLink deepLink, {String? raw}) {
    return DeepLinkParseResult._(
      status: DeepLinkParseStatus.ok,
      deepLink: deepLink,
      raw: raw,
    );
  }

  factory DeepLinkParseResult.unknownHost(String hostId, {String? raw}) {
    return DeepLinkParseResult._(
      status: DeepLinkParseStatus.unknownHost,
      unknownHostId: hostId,
      raw: raw,
    );
  }

  factory DeepLinkParseResult.invalid(String reason, {String? raw}) {
    return DeepLinkParseResult._(
      status: DeepLinkParseStatus.invalid,
      reason: reason,
      raw: raw,
    );
  }

  final DeepLinkParseStatus status;
  final SessionDeepLink? deepLink;
  final String? unknownHostId;
  final String? reason;
  final String? raw;

  bool get isOk => status == DeepLinkParseStatus.ok;
  bool get isUnknownHost => status == DeepLinkParseStatus.unknownHost;
  bool get isInvalid => status == DeepLinkParseStatus.invalid;

  SessionOpenIntent? get intent => isOk ? deepLink?.toIntent() : null;

  @override
  String toString() =>
      'DeepLinkParseResult(status: $status, unknownHostId: $unknownHostId, '
      'reason: $reason)';
}

/// 构造 `kimiapp://session/<sessionId>?host_id=...&workspace_id=...&interaction_id=...`。
String buildSessionDeepLink({
  required String hostId,
  required String sessionId,
  String? workspaceId,
  String? interactionId,
  bool focusInteraction = false,
}) {
  final query = <String, String>{
    'host_id': hostId,
    if (workspaceId != null && workspaceId.trim().isNotEmpty)
      'workspace_id': workspaceId.trim(),
    if (interactionId != null && interactionId.trim().isNotEmpty)
      'interaction_id': interactionId.trim(),
    if (focusInteraction) 'focus': 'interaction',
  };
  return Uri(
    scheme: sessionDeepLinkScheme,
    host: 'session',
    pathSegments: <String>[sessionId],
    queryParameters: query,
  ).toString();
}

bool _hasControlChar(String value) {
  for (final rune in value.runes) {
    if (rune < 0x20 || rune == 0x7f) return true;
  }
  return false;
}

bool _isSafeId(String value) {
  if (value.isEmpty || value.length > _maxIdLength) return false;
  if (value.trim().isEmpty) return false;
  if (_hasControlChar(value)) return false;
  if (value.contains('..') || value.contains('/') || value.contains('\\')) {
    return false;
  }
  return true;
}

String? _singleQueryValue(Map<String, List<String>> all, String key) {
  final values = all[key];
  if (values == null || values.isEmpty) return null;
  if (values.length > 1) return values.last;
  return values.first;
}

bool _hasDuplicateQueryKey(Map<String, List<String>> all, String key) {
  final values = all[key];
  return values != null && values.length > 1;
}

/// 详细解析深链并区分 `ok` / `unknownHost` / `invalid`。
///
/// 兼容两种路径形式：
/// - `kimiapp://session/<sessionId>?host_id=<hostId>&...`
/// - `kimiapp://host/<hostId>/session/<sessionId>`（以及
///   `kimiapp://h/<hostId>/s/<sessionId>` 简写）
DeepLinkParseResult parseSessionDeepLinkDetailed(
  String raw, {
  required Iterable<String> knownHostIds,
  Iterable<String> allowedSchemes = const <String>[sessionDeepLinkScheme],
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return DeepLinkParseResult.invalid('empty', raw: raw);

  final Uri uri;
  try {
    uri = Uri.parse(trimmed);
  } catch (_) {
    return DeepLinkParseResult.invalid('malformed', raw: raw);
  }

  if (uri.scheme.isEmpty) {
    return DeepLinkParseResult.invalid('missing_scheme', raw: raw);
  }
  final allowed = allowedSchemes.map((scheme) => scheme.toLowerCase()).toSet();
  if (!allowed.contains(uri.scheme.toLowerCase())) {
    return DeepLinkParseResult.invalid('scheme_not_allowed', raw: raw);
  }
  if (uri.userInfo.isNotEmpty) {
    return DeepLinkParseResult.invalid('userinfo_not_allowed', raw: raw);
  }
  if (uri.hasPort) {
    return DeepLinkParseResult.invalid('port_not_allowed', raw: raw);
  }

  final Map<String, List<String>> queryAll;
  try {
    queryAll = uri.queryParametersAll;
  } catch (_) {
    return DeepLinkParseResult.invalid('malformed_query', raw: raw);
  }
  for (final key in const <String>[
    'host_id',
    'workspace_id',
    'interaction_id',
    'focus',
  ]) {
    if (_hasDuplicateQueryKey(queryAll, key)) {
      return DeepLinkParseResult.invalid('duplicate_$key', raw: raw);
    }
  }

  final authority = uri.host.toLowerCase();
  String? pathHostId;
  String? sessionId;

  if (authority == 'session') {
    final segments = uri.pathSegments;
    if (segments.length != 1) {
      return DeepLinkParseResult.invalid('invalid_session_path', raw: raw);
    }
    sessionId = segments.single;
  } else if (authority == 'host' || authority == 'h') {
    final segments = uri.pathSegments;
    if (segments.length != 3) {
      return DeepLinkParseResult.invalid('invalid_host_path', raw: raw);
    }
    final marker = segments[1].toLowerCase();
    if (marker != 'session' && marker != 's') {
      return DeepLinkParseResult.invalid('invalid_host_path', raw: raw);
    }
    pathHostId = segments[0];
    sessionId = segments[2];
  } else {
    return DeepLinkParseResult.invalid('unknown_authority', raw: raw);
  }

  final queryHostId = _singleQueryValue(queryAll, 'host_id');
  String? hostId = pathHostId;
  if (queryHostId != null && queryHostId.isNotEmpty) {
    if (hostId != null && hostId != queryHostId) {
      return DeepLinkParseResult.invalid('host_id_conflict', raw: raw);
    }
    hostId = queryHostId;
  }
  if (hostId == null || hostId.isEmpty) {
    return DeepLinkParseResult.invalid('missing_host_id', raw: raw);
  }
  if (sessionId.isEmpty) {
    return DeepLinkParseResult.invalid('missing_session_id', raw: raw);
  }
  if (!_isSafeId(hostId)) {
    return DeepLinkParseResult.invalid('unsafe_host_id', raw: raw);
  }
  if (!_isSafeId(sessionId)) {
    return DeepLinkParseResult.invalid('unsafe_session_id', raw: raw);
  }

  final rawWorkspaceId = _singleQueryValue(queryAll, 'workspace_id');
  final workspaceId = rawWorkspaceId != null && rawWorkspaceId.trim().isNotEmpty
      ? rawWorkspaceId.trim()
      : null;
  if (workspaceId != null && !_isSafeId(workspaceId)) {
    return DeepLinkParseResult.invalid('unsafe_workspace_id', raw: raw);
  }

  final rawInteractionId = _singleQueryValue(queryAll, 'interaction_id');
  final interactionId =
      rawInteractionId != null && rawInteractionId.trim().isNotEmpty
      ? rawInteractionId.trim()
      : null;
  if (interactionId != null && !_isSafeId(interactionId)) {
    return DeepLinkParseResult.invalid('unsafe_interaction_id', raw: raw);
  }

  final focusRaw = _singleQueryValue(queryAll, 'focus');
  final focusInteraction = focusRaw == 'interaction';

  final known = knownHostIds.toSet();
  if (!known.contains(hostId)) {
    return DeepLinkParseResult.unknownHost(hostId, raw: raw);
  }

  return DeepLinkParseResult.ok(
    SessionDeepLink(
      hostId: hostId,
      sessionId: sessionId,
      workspaceId: workspaceId,
      interactionId: interactionId,
      focusInteraction: focusInteraction,
    ),
    raw: raw,
  );
}

/// 安全解析深链；仅返回已知电脑且格式合法的结果，其余返回 null。
SessionDeepLink? parseSessionDeepLink(
  String raw, {
  required Iterable<String> knownHostIds,
  Iterable<String> allowedSchemes = const <String>[sessionDeepLinkScheme],
}) {
  final result = parseSessionDeepLinkDetailed(
    raw,
    knownHostIds: knownHostIds,
    allowedSchemes: allowedSchemes,
  );
  return result.isOk ? result.deepLink : null;
}
