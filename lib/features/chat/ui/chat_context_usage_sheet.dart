import 'dart:math' as math;

import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';
import '../domain/conversation_domain.dart';
import 'chat_models.dart';

/// 由 [ConversationState] 的实时 `context` 帧指标构造 [ContextUsage]。
ContextUsage contextUsageFromState(ConversationState state) {
  return ContextUsage.fromWsContext(<String, dynamic>{
    'context_tokens': state.contextTokens ?? 0,
    'max_context_tokens': state.maxContextTokens ?? 0,
  });
}

/// 上下文占用颜色分档：<60% 主色、60–85% 琥珀、>85% 危险红。
Color contextUsageColorForPercentage(int percentage, KimiTokens tokens) {
  if (percentage > 85) return tokens.danger;
  if (percentage >= 60) return tokens.warning;
  return tokens.brand;
}

/// 顶栏/状态区常驻小型上下文占用圆环 + 百分比。
class ContextUsageRing extends StatelessWidget {
  const ContextUsageRing({
    super.key,
    required this.usage,
    this.onTap,
    this.size = 24,
    this.strokeWidth = 2.5,
    this.showLabel = true,
  });

  final ContextUsage usage;
  final VoidCallback? onTap;
  final double size;
  final double strokeWidth;
  final bool showLabel;

  Color resolveColor(KimiTokens tokens) {
    if (!usage.hasMax) return tokens.textTertiary;
    return contextUsageColorForPercentage(usage.percentage, tokens);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final color = resolveColor(tokens);
    final progress = usage.hasMax
        ? (usage.percentage / 100).clamp(0.0, 1.0)
        : 0.0;
    return InkWell(
      key: const Key('context-usage-ring'),
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                key: const Key('context-usage-ring-arc'),
                painter: _ContextRingPainter(
                  progress: progress,
                  color: color,
                  trackColor: tokens.borderSubtle,
                  strokeWidth: strokeWidth,
                ),
              ),
            ),
            if (showLabel) ...[
              const SizedBox(width: 4),
              Text(
                usage.hasMax ? '${usage.percentage}%' : '--',
                key: const Key('context-usage-ring-label'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContextRingPainter extends CustomPainter {
  const _ContextRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);
    if (progress <= 0) return;
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ContextRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 弹出上下文占用 BottomSheet。
Future<void> showContextUsageSheet(
  BuildContext context, {
  required ContextUsage usage,
  Future<List<Map<String, dynamic>>> Function()? loadContextItems,
  bool initialShowModelContextOnly = false,
  ValueChanged<bool>? onShowModelContextOnlyChanged,
  Future<CompactAck> Function(String? instruction)? onCompact,
  VoidCallback? onRefreshUsage,
  bool compacting = false,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: KimiTokens.of(context).bgElevated,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * 0.88),
          child: ContextUsageSheet(
            usage: usage,
            loadContextItems: loadContextItems,
            initialShowModelContextOnly: initialShowModelContextOnly,
            onShowModelContextOnlyChanged: onShowModelContextOnlyChanged,
            onCompact: onCompact,
            onRefreshUsage: onRefreshUsage,
            compacting: compacting,
          ),
        ),
      );
    },
  );
}

/// 上下文占用面板：占用摘要 + 条目明细 + 只看模型可见上下文 + 压缩/刷新操作。
class ContextUsageSheet extends StatefulWidget {
  const ContextUsageSheet({
    super.key,
    required this.usage,
    this.loadContextItems,
    this.initialShowModelContextOnly = false,
    this.onShowModelContextOnlyChanged,
    this.onCompact,
    this.onRefreshUsage,
    this.compacting = false,
  });

  final ContextUsage usage;
  final Future<List<Map<String, dynamic>>> Function()? loadContextItems;
  final bool initialShowModelContextOnly;
  final ValueChanged<bool>? onShowModelContextOnlyChanged;
  final Future<CompactAck> Function(String? instruction)? onCompact;
  final VoidCallback? onRefreshUsage;
  final bool compacting;

  @override
  State<ContextUsageSheet> createState() => _ContextUsageSheetState();
}

class _ContextUsageSheetState extends State<ContextUsageSheet> {
  late bool _showModelOnly;
  List<Map<String, dynamic>> _items = const <Map<String, dynamic>>[];
  bool _loadingItems = false;
  String? _itemsError;
  bool _submittingCompact = false;
  bool _dialogOpen = false;
  String? _compactResultMessage;
  String? _compactError;
  String? _lastCompactInstruction;

  @override
  void initState() {
    super.initState();
    _showModelOnly = widget.initialShowModelContextOnly;
    if (widget.loadContextItems != null) {
      _loadingItems = true;
      _runLoadItems();
    }
  }

  Future<void> _runLoadItems() async {
    final loader = widget.loadContextItems;
    if (loader == null) return;
    try {
      final result = await loader();
      if (!mounted) return;
      setState(() {
        _items = List<Map<String, dynamic>>.unmodifiable(result);
        _itemsError = null;
        _loadingItems = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _itemsError = error.toString();
        _loadingItems = false;
      });
    }
  }

  void _retryLoadItems() {
    if (_loadingItems || widget.loadContextItems == null) return;
    setState(() {
      _loadingItems = true;
      _itemsError = null;
    });
    _runLoadItems();
  }

  void _toggleModelOnly(bool value) {
    setState(() => _showModelOnly = value);
    widget.onShowModelContextOnlyChanged?.call(value);
  }

  Future<void> _handleCompactTap() async {
    if (_submittingCompact || _dialogOpen || widget.compacting) return;
    _dialogOpen = true;
    final instruction = await showDialog<String?>(
      context: context,
      builder: (_) => const _CompactConfirmDialog(),
      useRootNavigator: true,
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (instruction == null) return;
    await _submitCompact(
      instruction.trim().isEmpty ? null : instruction.trim(),
    );
  }

  Future<void> _submitCompact(String? instruction) async {
    if (_submittingCompact) return;
    _lastCompactInstruction = instruction;
    setState(() {
      _submittingCompact = true;
      _compactResultMessage = null;
      _compactError = null;
    });
    try {
      final ack = widget.onCompact != null
          ? await widget.onCompact!(instruction)
          : const CompactAck(acceptedAs: 'compact', promptId: '');
      if (!mounted) return;
      final l10n = L10n.of(context);
      setState(() {
        _submittingCompact = false;
        _compactResultMessage = ack.acceptedAs == 'queue'
            ? l10n.chatCompactQueued
            : l10n.chatCompactStarted;
      });
    } catch (error) {
      if (!mounted) return;
      final l10n = L10n.of(context);
      setState(() {
        _submittingCompact = false;
        _compactError = l10n.chatCompactFailed('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final usage = widget.usage;
    final progressColor = usage.hasMax
        ? contextUsageColorForPercentage(usage.percentage, tokens)
        : tokens.textTertiary;
    final fraction = usage.hasMax
        ? (usage.percentage / 100).clamp(0.0, 1.0)
        : 0.0;
    final compactDisabled =
        _submittingCompact || widget.compacting || _dialogOpen;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.chatContextUsageTitle,
                    key: const Key('context-sheet-title'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (usage.model != null && usage.model!.isNotEmpty)
                  Flexible(
                    child: Text(
                      usage.model!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                IconButton(
                  key: const Key('context-usage-close'),
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MuseGroupCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    usage.hasMax
                                        ? '${usage.usedTokens} / ${usage.maxTokens} tokens'
                                        : '${usage.usedTokens} / -- tokens',
                                    key: const Key('context-usage-tokens-text'),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    usage.hasMax
                                        ? l10n.chatContextRemainingTokens(
                                            usage.remainingTokens,
                                          )
                                        : l10n.chatContextMaxUnknown,
                                    key: const Key(
                                      'context-usage-remaining-text',
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              usage.hasMax ? '${usage.percentage}%' : '--',
                              key: const Key('context-usage-percentage-text'),
                              style: TextStyle(
                                fontSize: 34,
                                height: 1,
                                color: progressColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            key: const Key('context-usage-progress-bar'),
                            height: 8,
                            color: tokens.bgCanvas,
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: fraction,
                              heightFactor: 1,
                              child: ColoredBox(color: progressColor),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (usage.segments.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    MuseGroupCard(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                            child: Text(
                              l10n.chatContextBreakdown,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: tokens.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          for (var i = 0; i < usage.segments.length; i++) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: _segmentColor(
                                        usage.segments[i],
                                        tokens,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      usage.segments[i].count == null
                                          ? usage.segments[i].label
                                          : l10n.chatContextSegmentCount(
                                              usage.segments[i].count!,
                                              usage.segments[i].label,
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: tokens.textPrimary),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatTokenCount(usage.segments[i].tokens),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < usage.segments.length - 1)
                              const MuseRowDivider(indent: 20),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  MuseGroupCard(
                    child: SwitchListTile(
                      key: const Key('context-model-only-switch'),
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 2,
                      ),
                      title: Text(
                        l10n.chatContextModelOnly,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        l10n.chatContextModelOnlyHint,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                      value: _showModelOnly,
                      onChanged: _toggleModelOnly,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      l10n.chatContextItemsTitle,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: tokens.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _buildItemsSection(theme, tokens),
                  if (_compactResultMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _compactResultMessage!,
                        key: const Key('compact-result-message'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (_compactError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _compactError!,
                              key: const Key('compact-error-message'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: tokens.danger,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('compact-retry-button'),
                            onPressed: _submittingCompact
                                ? null
                                : () => _submitCompact(_lastCompactInstruction),
                            child: Text(l10n.commonRetry),
                          ),
                        ],
                      ),
                    ),
                  if (_submittingCompact)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l10n.chatContextSubmittingCompact,
                        key: const Key('compact-submitting-text'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('context-refresh-usage-button'),
                    onPressed: () {
                      widget.onRefreshUsage?.call();
                      if (widget.loadContextItems != null) _retryLoadItems();
                    },
                    child: Text(l10n.chatContextRefreshUsage),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: const Key('compact-button'),
                    onPressed: compactDisabled ? null : _handleCompactTap,
                    child: Text(
                      widget.compacting
                          ? l10n.chatContextCompacting
                          : _submittingCompact
                          ? l10n.chatContextCompactingShort
                          : l10n.chatContextCompactAction,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsSection(ThemeData theme, KimiTokens tokens) {
    final l10n = L10n.of(context);
    if (widget.loadContextItems == null) {
      return MuseGroupCard(
        key: const Key('context-items-unavailable'),
        padding: const EdgeInsets.all(16),
        radius: 28,
        child: Text(
          l10n.chatContextItemsUnavailable,
          style: theme.textTheme.bodySmall?.copyWith(
            color: tokens.textTertiary,
          ),
        ),
      );
    }
    if (_loadingItems) {
      return Padding(
        key: const Key('context-items-loading'),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.chatContextItemsLoading,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    if (_itemsError != null) {
      return Container(
        key: const Key('context-items-error'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.danger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.chatContextItemsLoadFailed('$_itemsError'),
              style: theme.textTheme.bodySmall?.copyWith(color: tokens.danger),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                key: const Key('context-items-retry-button'),
                onPressed: _retryLoadItems,
                child: Text(l10n.commonRetry),
              ),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return MuseGroupCard(
        key: const Key('context-items-empty'),
        padding: const EdgeInsets.all(16),
        radius: 28,
        child: Text(
          l10n.chatContextItemsEmpty,
          style: theme.textTheme.bodySmall?.copyWith(
            color: tokens.textTertiary,
          ),
        ),
      );
    }
    return MuseGroupCard(
      key: const Key('context-items-list'),
      radius: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            _buildItemRow(theme, tokens, i, _items[i]),
            if (i < _items.length - 1) const MuseRowDivider(indent: 20),
          ],
        ],
      ),
    );
  }

  Widget _buildItemRow(
    ThemeData theme,
    KimiTokens tokens,
    int index,
    Map<String, dynamic> raw,
  ) {
    final l10n = L10n.of(context);
    final role =
        _readItemString(raw, const ['role', 'type', 'kind']) ?? 'other';
    final descriptor = contextRoleDescriptorOf(role);
    final tokensValue =
        _readInt(raw['tokens']) ??
        _readInt(raw['token_estimate']) ??
        _readInt(raw['token_estimate_tokens']) ??
        0;
    final preview =
        _readItemString(raw, const [
          'preview',
          'text',
          'summary',
          'content',
          'name',
        ]) ??
        '';
    final segment = _readItemString(raw, const ['segment']);
    return Container(
      key: ValueKey('context-item-$index'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                descriptor.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (segment != null && segment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    segment,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              preview.isEmpty ? l10n.chatContextNoPreview : preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatTokenCount(tokensValue),
            style: theme.textTheme.labelSmall?.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

Color _segmentColor(ContextSegment segment, KimiTokens tokens) {
  switch (segment.colorTag) {
    case 'system':
      return tokens.textSecondary;
    case 'definition':
      return const Color(0xFF84649A);
    case 'user':
      return const Color(0xFF0A5AD0);
    case 'reminder':
      return const Color(0xFF8A6D00);
    case 'skill':
      return const Color(0xFF1A7F37);
    case 'assistant':
      return const Color(0xFF087F8C);
    case 'tool':
      return const Color(0xFFBC4C00);
    case 'compaction':
      return const Color(0xFFB3407A);
    default:
      return tokens.textTertiary;
  }
}

String? _readItemString(Map<String, dynamic> raw, List<String> keys) {
  for (final key in keys) {
    final value = raw[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

class _CompactConfirmDialog extends StatefulWidget {
  const _CompactConfirmDialog();

  @override
  State<_CompactConfirmDialog> createState() => _CompactConfirmDialogState();
}

class _CompactConfirmDialogState extends State<_CompactConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AlertDialog(
      key: const Key('compact-confirm-dialog'),
      title: Text(l10n.chatCompactDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.chatCompactDialogBody),
          const SizedBox(height: 10),
          TextField(
            key: const Key('compact-instruction-field'),
            controller: _controller,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: l10n.chatCompactInstructionHint,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('compact-cancel-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('compact-confirm-button'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.chatCompactConfirm),
        ),
      ],
    );
  }
}
