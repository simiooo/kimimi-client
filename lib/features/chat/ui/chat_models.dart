import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';

/// 在线成员/协同光标信息（AppBar 叠放头像与成员面板数据源）。
class PresenceMember {
  const PresenceMember({
    required this.userId,
    required this.name,
    this.color,
    this.isTyping = false,
    this.cursorLabel,
  });

  final String userId;
  final String name;
  final Color? color;
  final bool isTyping;
  final String? cursorLabel;
}

/// 弱网/离线横幅状态。
enum ConnectionBannerKind { online, reconnecting, offline, stale }

/// 底部弱网/离线横幅数据（`kind == online` 时不显示）。
class ConnectionBannerData {
  const ConnectionBannerData({
    this.kind = ConnectionBannerKind.online,
    this.outboxPendingCount = 0,
    this.message,
  });

  const ConnectionBannerData.reconnecting({this.message})
    : kind = ConnectionBannerKind.reconnecting,
      outboxPendingCount = 0;

  const ConnectionBannerData.offline({
    this.outboxPendingCount = 0,
    this.message,
  }) : kind = ConnectionBannerKind.offline;

  const ConnectionBannerData.stale({this.message})
    : kind = ConnectionBannerKind.stale,
      outboxPendingCount = 0;

  final ConnectionBannerKind kind;

  /// 本地 Outbox 中尚未投递的消息数；> 0 时展示离线暂存提示。
  final int outboxPendingCount;
  final String? message;
}

/// 审批/问答卡片回复输入（轻量 value class，不依赖命令层 DTO）。
class InteractionReplyInput {
  const InteractionReplyInput.approval({
    required this.decision,
    this.scope,
    this.feedback,
    this.selectedLabel,
  }) : kind = 'approval',
       answers = null,
       dismissed = false;

  const InteractionReplyInput.question({this.answers, this.dismissed = false})
    : kind = 'question',
      decision = null,
      scope = null,
      feedback = null,
      selectedLabel = null;

  final String kind;

  /// `approved` | `rejected` | `cancelled`（仅 approval）。
  final String? decision;

  /// `session`（仅 approval）。
  final String? scope;
  final String? feedback;
  final String? selectedLabel;

  /// `question_id -> questionAnswer`（仅 question）。
  final Map<String, dynamic>? answers;
  final bool dismissed;

  Map<String, dynamic> toJson() {
    if (kind == 'approval') {
      return <String, dynamic>{
        'kind': 'approval',
        if (decision != null) 'decision': decision,
        if (scope != null) 'scope': scope,
        if (feedback != null) 'feedback': feedback,
        if (selectedLabel != null) 'selected_label': selectedLabel,
      };
    }
    return <String, dynamic>{
      'kind': 'question',
      if (answers != null) 'answers': answers,
      if (dismissed) 'dismissed': true,
    };
  }
}

/// 审批/问答回复结果归类（用于幂等收敛）。
enum InteractionReplyOutcomeKind {
  success,
  alreadySame,
  alreadyDecidedDifferent,
  conflictEnded,
  networkError,
}

/// 审批/问答回复回调返回结果。
class InteractionReplyOutcome {
  const InteractionReplyOutcome({
    required this.kind,
    this.outcome,
    this.decidedBy,
    this.message,
    this.code,
  });

  const InteractionReplyOutcome.success({this.outcome, this.message})
    : kind = InteractionReplyOutcomeKind.success,
      decidedBy = null,
      code = null;

  const InteractionReplyOutcome.alreadySame({this.outcome, this.message})
    : kind = InteractionReplyOutcomeKind.alreadySame,
      decidedBy = null,
      code = null;

  const InteractionReplyOutcome.alreadyDecidedDifferent({
    this.decidedBy,
    this.outcome,
    this.message,
  }) : kind = InteractionReplyOutcomeKind.alreadyDecidedDifferent,
       code = null;

  const InteractionReplyOutcome.conflictEnded({this.code, this.message})
    : kind = InteractionReplyOutcomeKind.conflictEnded,
      outcome = null,
      decidedBy = null;

  const InteractionReplyOutcome.networkError({this.message})
    : kind = InteractionReplyOutcomeKind.networkError,
      outcome = null,
      decidedBy = null,
      code = null;

  final InteractionReplyOutcomeKind kind;
  final String? outcome;
  final String? decidedBy;
  final String? message;
  final int? code;

  /// 把回调抛出的业务异常按错误码归类（40902/41001/41002/42006）。
  factory InteractionReplyOutcome.fromError(
    Object error, {
    String? expectedOutcome,
  }) {
    int? code;
    Map<String, dynamic>? details;
    if (error is CommandException) {
      code = error.code;
      details = error.details;
    } else if (error is Exception) {
      final dynamic dynamicError = error;
      try {
        final dynamic rawCode = dynamicError.code;
        if (rawCode is int) code = rawCode;
      } catch (_) {
        code = null;
      }
      try {
        final dynamic rawDetails = dynamicError.details;
        if (rawDetails is Map) {
          details = rawDetails.map(
            (key, value) => MapEntry(key.toString(), value),
          );
        }
      } catch (_) {
        details = null;
      }
    }
    final message = error.toString();
    if (code == 40902 || code == 41001 || code == 41002) {
      return InteractionReplyOutcome.conflictEnded(
        code: code,
        message: message,
      );
    }
    if (code == 42006) {
      final decidedBy =
          _stringOf(details?['decided_by']) ?? _stringOf(details?['decidedBy']);
      final outcome =
          _stringOf(details?['outcome']) ?? _stringOf(details?['decision']);
      if (expectedOutcome != null &&
          outcome != null &&
          outcome == expectedOutcome) {
        return InteractionReplyOutcome.alreadySame(
          outcome: outcome,
          message: message,
        );
      }
      return InteractionReplyOutcome.alreadyDecidedDifferent(
        decidedBy: decidedBy,
        outcome: outcome,
        message: message,
      );
    }
    return InteractionReplyOutcome.networkError(message: message);
  }
}

String? _stringOf(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  return null;
}

/// 模型选项（来自模型目录 `support_efforts` / `default_effort`）。
class ModelOption {
  const ModelOption({
    required this.id,
    required this.label,
    this.provider,
    this.supportEfforts = defaultEfforts,
    this.defaultEffort = 'medium',
  });

  static const List<String> defaultEfforts = <String>[
    'off',
    'on',
    'low',
    'medium',
    'high',
  ];

  final String id;
  final String label;
  final String? provider;
  final List<String> supportEfforts;
  final String defaultEffort;

  String get providerLabel {
    final explicit = provider?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final slash = id.indexOf('/');
    if (slash <= 0) return '';
    return id.substring(0, slash).trim();
  }
}

/// 模型/thinking 选择结果。
class ModelThinkingSelection {
  const ModelThinkingSelection({required this.modelId, required this.thinking});

  final String modelId;
  final String thinking;

  @override
  bool operator ==(Object other) =>
      other is ModelThinkingSelection &&
      other.modelId == modelId &&
      other.thinking == thinking;

  @override
  int get hashCode => Object.hash(modelId, thinking);

  @override
  String toString() =>
      'ModelThinkingSelection(modelId: $modelId, thinking: $thinking)';
}

String resolveChatLocale(BuildContext context, String fallback) {
  final found = Localizations.of<AppLocalizations>(context, AppLocalizations);
  if (found == null) return fallback;
  return found.localeName.toLowerCase().startsWith('zh') ? 'zh' : 'en';
}

/// 格式化 token 数（`12.3k` / `1.2M`）。
String formatTokenCount(int tokens) {
  if (tokens < 0) return '0';
  if (tokens < 1000) return '$tokens';
  if (tokens < 1000000) {
    final k = tokens / 1000;
    return '${k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
  }
  final m = tokens / 1000000;
  return '${m.toStringAsFixed(1)}M';
}

/// 审批决策/问答结果的本地化描述。
String formatInteractionOutcomeLabel(
  String? outcome, [
  AppLocalizations? l10n,
]) {
  final strings = l10n ?? L10n.current;
  switch (outcome) {
    case 'approved':
      return strings.chatOutcomeApproved;
    case 'rejected':
      return strings.chatOutcomeRejected;
    case 'cancelled':
      return strings.chatOutcomeCancelled;
    case 'answered':
      return strings.chatOutcomeAnswered;
    case 'dismissed':
      return strings.chatOutcomeDismissed;
    case null:
    case '':
      return strings.chatOutcomeHandled;
    default:
      return outcome;
  }
}

/// 把剩余时间格式化为 `mm:ss`（总分钟数不截断到 60 分钟以内）。
String formatRemainingCountdown(Duration remaining) {
  if (remaining.isNegative) return '00:00';
  final totalSeconds = remaining.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

/// 解析 ISO-8601 过期时间戳；解析失败返回 null。
DateTime? parseIsoTimestamp(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}
