import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_read.dart';
import 'chat_models.dart';

/// 审批/问答回复回调（页面层把 sessionId 绑定后注入）。
typedef InteractionResponder = Future<InteractionReplyOutcome> Function(
  String interactionId,
  InteractionReplyInput reply,
);

mixin _InteractionSubmitMixin<T extends StatefulWidget> on State<T> {
  bool _submitting = false;
  bool _locked = false;
  String? _resultMessage;
  String? _warningMessage;
  String? _refreshHint;

  String get interactionId;
  String get interactionKind;
  InteractionResponder? get responder;
  VoidCallback? get refreshRequested;

  bool get isSubmitting => _submitting;
  bool get isLocked => _locked;
  bool get hasWarning => _warningMessage != null;
  String get resultMessage => _resultMessage ?? '';
  String get warningMessage => _warningMessage ?? '';
  String get refreshHint => _refreshHint ?? '';

  bool get canInteract => !_submitting && !_locked;

  String _endedMessage(int? code, AppLocalizations l10n) {
    if (code == 41001) return l10n.chatInteractionExpiredApproval;
    if (code == 41002) return l10n.chatInteractionExpiredQuestion;
    if (interactionKind == 'question') return l10n.chatInteractionQuestionEnded;
    return l10n.chatInteractionApprovalEnded;
  }

  Future<void> submitReply(
    InteractionReplyInput reply, {
    String? expectedOutcome,
  }) async {
    if (_submitting || _locked) return;
    setState(() {
      _submitting = true;
      _warningMessage = null;
      _refreshHint = null;
    });
    InteractionReplyOutcome outcome;
    try {
      final fn = responder;
      outcome = fn == null
          ? const InteractionReplyOutcome.success()
          : await fn(interactionId, reply);
    } catch (error) {
      outcome = InteractionReplyOutcome.fromError(
        error,
        expectedOutcome: expectedOutcome,
      );
    }
    if (!mounted) return;
    final l10n = L10n.of(context);
    setState(() {
      _submitting = false;
      switch (outcome.kind) {
        case InteractionReplyOutcomeKind.success:
        case InteractionReplyOutcomeKind.alreadySame:
          _locked = true;
          _resultMessage = l10n.chatInteractionSubmitted;
          break;
        case InteractionReplyOutcomeKind.alreadyDecidedDifferent:
          _locked = true;
          final by = outcome.decidedBy ?? l10n.chatInteractionOtherMember;
          final label = formatInteractionOutcomeLabel(outcome.outcome, l10n);
          _resultMessage = l10n.chatInteractionDecidedBy(by, label);
          break;
        case InteractionReplyOutcomeKind.conflictEnded:
          _locked = true;
          _resultMessage = _endedMessage(outcome.code, l10n);
          break;
        case InteractionReplyOutcomeKind.networkError:
          _warningMessage = l10n.chatInteractionUnknownWarning;
          _refreshHint = l10n.chatInteractionRefreshHint;
          break;
      }
    });
    if (outcome.kind == InteractionReplyOutcomeKind.alreadyDecidedDifferent) {
      refreshRequested?.call();
    }
  }

  Widget buildFeedback(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_submitting)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: tokens.brand,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.chatInteractionSubmitting,
                  key: ValueKey('interaction-submitting-$interactionId'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        if (_resultMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _resultMessage!,
              key: ValueKey('interaction-result-$interactionId'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (_warningMessage != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: tokens.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _warningMessage!,
                  key: ValueKey('interaction-unknown-warning-$interactionId'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_refreshHint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _refreshHint!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: ValueKey('interaction-refresh-$interactionId'),
                    onPressed: () => refreshRequested?.call(),
                    child: Text(l10n.chatInteractionRefreshStatus),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 审批卡（`kind == 'approval'`）。
class ApprovalCard extends StatefulWidget {
  const ApprovalCard({
    super.key,
    required this.interactionId,
    required this.request,
    this.responder,
    this.onRefreshRequested,
    this.clock,
  });

  final String interactionId;
  final Map<String, dynamic> request;
  final InteractionResponder? responder;
  final VoidCallback? onRefreshRequested;
  final DateTime Function()? clock;

  @override
  State<ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<ApprovalCard>
    with _InteractionSubmitMixin<ApprovalCard> {
  Timer? _countdownTimer;
  bool _paramsExpanded = false;
  DateTime? _expiresAt;

  @override
  String get interactionId => widget.interactionId;
  @override
  String get interactionKind => 'approval';
  @override
  InteractionResponder? get responder => widget.responder;
  @override
  VoidCallback? get refreshRequested => widget.onRefreshRequested;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _expiresAt = parseIsoTimestamp(widget.request['expires_at']);
    if (_expiresAt != null) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_remaining <= Duration.zero) {
          _countdownTimer?.cancel();
          _countdownTimer = null;
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    super.dispose();
  }

  Duration get _remaining {
    final expires = _expiresAt;
    if (expires == null) return Duration.zero;
    return expires.difference(_now());
  }

  String _paramsText() {
    final raw =
        widget.request['tool_input_display'] ??
        widget.request['input'] ??
        widget.request['tool_input'] ??
        widget.request['arguments'];
    if (raw == null) return '';
    if (raw is String) return raw.trim();
    try {
      return const JsonEncoder.withIndent('  ').convert(raw);
    } catch (_) {
      return raw.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final request = widget.request;
    final toolName =
        readString(request['tool_name']) ?? l10n.chatApprovalToolFallback;
    final action = readString(request['action']) ?? '';
    final detail = readMap(request['approval_detail']);
    final reason = readString(detail?['reason']);
    final risk = readString(detail?['risk']);
    final params = _paramsText();
    final expiresAt = _expiresAt;
    final remaining = _remaining;
    final expired = expiresAt != null && remaining <= Duration.zero;
    final enabled = canInteract && !expired;

    return Container(
      key: ValueKey('approval-card-${widget.interactionId}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.warning.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 16, color: tokens.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.chatApprovalNeedsConfirm,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: tokens.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (expiresAt != null)
                Text(
                  expired
                      ? l10n.chatApprovalExpired
                      : l10n.chatApprovalRemaining(
                          formatRemainingCountdown(remaining),
                        ),
                  key: ValueKey('approval-countdown-${widget.interactionId}'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: expired ? tokens.danger : tokens.textTertiary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            toolName,
            key: ValueKey('approval-tool-name-${widget.interactionId}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (action.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                action,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
            ),
          if (reason != null || risk != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [
                  if (risk != null) l10n.chatApprovalRisk(risk),
                  ?reason,
                ].join(' · '),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.warning,
                ),
              ),
            ),
          if (params.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _paramsExpanded || params.length <= 180
                        ? params
                        : '${params.substring(0, 180)}…',
                    key: ValueKey('approval-params-${widget.interactionId}'),
                    maxLines: _paramsExpanded ? null : 4,
                    overflow: _paramsExpanded ? null : TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      fontFamily: 'monospace',
                      fontSize: tokens.fontXs,
                    ),
                  ),
                  if (params.length > 180)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        key: ValueKey(
                          'approval-params-toggle-${widget.interactionId}',
                        ),
                        onTap: () =>
                            setState(() => _paramsExpanded = !_paramsExpanded),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _paramsExpanded
                                ? l10n.chatShowLess
                                : l10n.chatApprovalExpandParams,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tokens.brand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                key: ValueKey('approval-allow-once-${widget.interactionId}'),
                onPressed: enabled
                    ? () => submitReply(
                        const InteractionReplyInput.approval(
                          decision: 'approved',
                        ),
                        expectedOutcome: 'approved',
                      )
                    : null,
                child: Text(l10n.chatApprovalAllowOnce),
              ),
              OutlinedButton(
                key: ValueKey('approval-allow-session-${widget.interactionId}'),
                onPressed: enabled
                    ? () => submitReply(
                        const InteractionReplyInput.approval(
                          decision: 'approved',
                          scope: 'session',
                        ),
                        expectedOutcome: 'approved',
                      )
                    : null,
                child: Text(l10n.chatApprovalAllowSession),
              ),
              OutlinedButton(
                key: ValueKey('approval-reject-${widget.interactionId}'),
                onPressed: enabled
                    ? () => submitReply(
                        const InteractionReplyInput.approval(
                          decision: 'rejected',
                        ),
                        expectedOutcome: 'rejected',
                      )
                    : null,
                child: Text(l10n.chatApprovalReject),
              ),
              TextButton(
                key: ValueKey('approval-cancel-${widget.interactionId}'),
                onPressed: enabled
                    ? () => submitReply(
                        const InteractionReplyInput.approval(
                          decision: 'cancelled',
                        ),
                        expectedOutcome: 'cancelled',
                      )
                    : null,
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
          if (expired)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.chatInteractionExpiredApproval,
                key: ValueKey('approval-expired-${widget.interactionId}'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.danger,
                ),
              ),
            ),
          buildFeedback(context),
        ],
      ),
    );
  }
}

class _QuestionOption {
  const _QuestionOption({
    required this.id,
    required this.label,
    this.description,
  });

  final String id;
  final String label;
  final String? description;
}

class _QuestionData {
  _QuestionData({
    required this.id,
    required this.question,
    required this.options,
    required this.multiSelect,
    this.header,
    this.body,
    this.otherLabel,
  });

  final String id;
  final String question;
  final String? header;
  final String? body;
  final List<_QuestionOption> options;
  final bool multiSelect;
  final String? otherLabel;
}

/// 问答卡（`kind == 'question'`）。
class QuestionCard extends StatefulWidget {
  const QuestionCard({
    super.key,
    required this.interactionId,
    required this.request,
    this.responder,
    this.onRefreshRequested,
  });

  final String interactionId;
  final Map<String, dynamic> request;
  final InteractionResponder? responder;
  final VoidCallback? onRefreshRequested;

  @override
  State<QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<QuestionCard>
    with _InteractionSubmitMixin<QuestionCard> {
  final Map<String, Set<String>> _selected = <String, Set<String>>{};
  final Map<String, TextEditingController> _otherControllers =
      <String, TextEditingController>{};
  final List<_QuestionData> _questions = <_QuestionData>[];

  @override
  String get interactionId => widget.interactionId;
  @override
  String get interactionKind => 'question';
  @override
  InteractionResponder? get responder => widget.responder;
  @override
  VoidCallback? get refreshRequested => widget.onRefreshRequested;

  @override
  void initState() {
    super.initState();
    _parseQuestions();
  }

  void _parseQuestions() {
    final l10n = L10n.current;
    final rawQuestions = readMapList(widget.request['questions']);
    for (var i = 0; i < rawQuestions.length; i++) {
      final raw = rawQuestions[i];
      final id =
          readString(raw['id']) ??
          readString(raw['question_id']) ??
          'q${i + 1}';
      final text =
          readString(raw['question']) ??
          readString(raw['header']) ??
          readString(raw['prompt']) ??
          l10n.chatQuestionFallback(i + 1);
      final options = <_QuestionOption>[];
      for (final optionRaw in readMapList(raw['options'])) {
        final optionId = readString(optionRaw['id']) ?? '';
        final label =
            readString(optionRaw['label']) ??
            readString(optionRaw['text']) ??
            optionId;
        if (optionId.isEmpty && label.isEmpty) continue;
        options.add(
          _QuestionOption(
            id: optionId.isEmpty ? label : optionId,
            label: label,
            description: readString(optionRaw['description']),
          ),
        );
      }
      _questions.add(
        _QuestionData(
          id: id,
          question: text,
          header: readString(raw['header']),
          body: readString(raw['body']),
          options: options,
          multiSelect: readBool(raw['multi_select']) ?? false,
          otherLabel: readString(raw['other_label']),
        ),
      );
      _selected[id] = <String>{};
      _otherControllers[id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final controller in _otherControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _buildAnswers() {
    final answers = <String, dynamic>{};
    for (final question in _questions) {
      final selected = _selected[question.id] ?? const <String>{};
      final otherText = _otherControllers[question.id]?.text.trim() ?? '';
      if (question.multiSelect) {
        final ids = question.options
            .where((option) => selected.contains(option.id))
            .map((option) => option.id)
            .toList(growable: false);
        if (ids.isNotEmpty && otherText.isNotEmpty) {
          answers[question.id] = <String, dynamic>{
            'kind': 'multi_with_other',
            'option_ids': ids,
            'other_text': otherText,
          };
        } else if (ids.isNotEmpty) {
          answers[question.id] = <String, dynamic>{
            'kind': 'multi',
            'option_ids': ids,
          };
        } else if (otherText.isNotEmpty) {
          answers[question.id] = <String, dynamic>{
            'kind': 'other',
            'text': otherText,
          };
        }
      } else {
        if (selected.isNotEmpty) {
          answers[question.id] = <String, dynamic>{
            'kind': 'single',
            'option_id': selected.first,
          };
        } else if (otherText.isNotEmpty) {
          answers[question.id] = <String, dynamic>{
            'kind': 'other',
            'text': otherText,
          };
        }
      }
    }
    return answers;
  }

  void _toggleOption(_QuestionData question, String optionId) {
    if (!canInteract) return;
    final current = _selected[question.id] ?? <String>{};
    setState(() {
      if (question.multiSelect) {
        if (current.contains(optionId)) {
          current.remove(optionId);
        } else {
          current.add(optionId);
        }
      } else {
        current
          ..clear()
          ..add(optionId);
        _otherControllers[question.id]?.clear();
      }
    });
  }

  void _onOtherChanged(_QuestionData question, String value) {
    setState(() {
      if (value.trim().isNotEmpty && !question.multiSelect) {
        _selected[question.id]?.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final answers = _buildAnswers();
    final canSubmit = canInteract && answers.isNotEmpty;
    final enabled = canInteract;

    return Container(
      key: ValueKey('question-card-${widget.interactionId}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.brand.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline, size: 16, color: tokens.brand),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.chatQuestionAwaiting,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: tokens.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                l10n.chatQuestionCount(_questions.length),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          for (final question in _questions) ...[
            const SizedBox(height: 10),
            Text(
              question.header != null && question.header!.isNotEmpty
                  ? '${question.header} · ${question.question}'
                  : question.question,
              key: ValueKey(
                'question-title-${widget.interactionId}-${question.id}',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (question.body != null && question.body!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  question.body!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            if (question.multiSelect)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  l10n.chatQuestionMultiSelect,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.textTertiary,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            for (final option in question.options)
              _buildOptionRow(theme, tokens, question, option),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextField(
                key: ValueKey(
                  'question-other-${widget.interactionId}-${question.id}',
                ),
                controller: _otherControllers[question.id],
                enabled: enabled,
                style: theme.textTheme.bodySmall,
                decoration: InputDecoration(
                  hintText: question.otherLabel ?? l10n.chatQuestionOtherHint,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onChanged: (value) => _onOtherChanged(question, value),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                key: ValueKey('question-submit-${widget.interactionId}'),
                onPressed: canSubmit
                    ? () => submitReply(
                        InteractionReplyInput.question(answers: answers),
                        expectedOutcome: 'answered',
                      )
                    : null,
                child: Text(l10n.chatQuestionSubmit),
              ),
              OutlinedButton(
                key: ValueKey('question-dismiss-${widget.interactionId}'),
                onPressed: enabled
                    ? () => submitReply(
                        const InteractionReplyInput.question(dismissed: true),
                        expectedOutcome: 'dismissed',
                      )
                    : null,
                child: Text(l10n.chatQuestionSkip),
              ),
            ],
          ),
          buildFeedback(context),
        ],
      ),
    );
  }

  Widget _buildOptionRow(
    ThemeData theme,
    KimiTokens tokens,
    _QuestionData question,
    _QuestionOption option,
  ) {
    final selected = _selected[question.id]?.contains(option.id) ?? false;
    final enabled = canInteract;
    final icon = question.multiSelect
        ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
        : (selected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked);
    return InkWell(
      key: ValueKey(
        'question-option-${widget.interactionId}-${question.id}-${option.id}',
      ),
      borderRadius: BorderRadius.circular(tokens.radiusMd),
      onTap: enabled ? () => _toggleOption(question, option.id) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? tokens.brand : tokens.textTertiary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (option.description != null &&
                      option.description!.isNotEmpty)
                    Text(
                      option.description!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
