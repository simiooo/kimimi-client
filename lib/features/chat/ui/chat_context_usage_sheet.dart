import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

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

/// 弹出上下文占用 BottomSheet（对齐官方 PC `ContextSummaryBody` 新版样式）。
Future<void> showContextUsageSheet(
  BuildContext context, {
  required ContextUsage usage,
  Future<ContextUsage> Function()? loadContextUsage,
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
            loadContextUsage: loadContextUsage,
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

/// 上下文占用面板：分段构成条 + 角色构成图例 + 可用空间/自动压缩缓冲 +
/// 压缩操作 + 只看模型可见上下文与上下文条目明细。
class ContextUsageSheet extends StatefulWidget {
  const ContextUsageSheet({
    super.key,
    required this.usage,
    this.loadContextUsage,
    this.loadContextItems,
    this.initialShowModelContextOnly = false,
    this.onShowModelContextOnlyChanged,
    this.onCompact,
    this.onRefreshUsage,
    this.compacting = false,
  });

  final ContextUsage usage;
  final Future<ContextUsage> Function()? loadContextUsage;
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
  late ContextUsage _usage;
  late bool _showModelOnly;
  List<Map<String, dynamic>> _items = const <Map<String, dynamic>>[];
  bool _loadingItems = false;
  String? _itemsError;
  bool _loadingSummary = false;
  bool _submittingCompact = false;
  bool _dialogOpen = false;
  String? _compactResultMessage;
  String? _compactError;
  String? _lastCompactInstruction;
  Timer? _summaryTimer;

  @override
  void initState() {
    super.initState();
    _usage = widget.usage;
    _showModelOnly = widget.initialShowModelContextOnly;
    if (widget.loadContextItems != null) {
      _loadingItems = true;
      _runLoadItems();
    }
    if (widget.loadContextUsage != null) {
      unawaited(_loadSummary());
      _summaryTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _loadSummary(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant ContextUsageSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loadContextUsage == null && widget.usage != oldWidget.usage) {
      _usage = widget.usage;
    }
  }

  @override
  void dispose() {
    _summaryTimer?.cancel();
    super.dispose();
  }

  /// 后台静默拉取，失败时保留旧数据，避免加载态切换闪烁。
  Future<void> _loadSummary() async {
    final loader = widget.loadContextUsage;
    if (loader == null || _loadingSummary) return;
    _loadingSummary = true;
    try {
      final fetched = await loader();
      if (!mounted) return;
      setState(() => _usage = fetched);
    } catch (_) {
      // 保留已有快照；手动刷新按钮不弹错。
    } finally {
      _loadingSummary = false;
    }
  }

  void _manualRefresh() {
    widget.onRefreshUsage?.call();
    unawaited(_loadSummary());
    if (widget.loadContextItems != null) _retryLoadItems();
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
      unawaited(_loadSummary());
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
    final usage = _usage;
    final compactDisabled =
        _submittingCompact || widget.compacting || _dialogOpen;

    final headerSummary = usage.hasMax
        ? '${l10n.chatContextUsedShare('${usage.percentage}%')}'
              '${l10n.chatContextTotalAmount(formatContextTokensCompact(usage.maxTokens))}'
        : l10n.chatContextUsedShare(
            formatContextTokensCompact(usage.usedTokens),
          );

    final roleSegments = usage.segments
        .where((segment) => segment.tokens > 0)
        .toList(growable: false);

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
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    headerSummary,
                    key: const Key('context-usage-header-summary'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      color: tokens.textSecondary,
                      fontFeatures: const <ui.FontFeature>[
                        ui.FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('context-refresh-usage-button'),
                  tooltip: l10n.chatContextRefreshUsage,
                  visualDensity: VisualDensity.compact,
                  onPressed: _manualRefresh,
                  icon: Icon(
                    Icons.refresh,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
                IconButton(
                  key: const Key('context-usage-close'),
                  tooltip: l10n.commonClose,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ContextCompositionBar(usage: usage, tokens: tokens),
                  if (roleSegments.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (final segment in roleSegments)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: _ContextLegendRow(
                          marker: ColoredBox(
                            color: _segmentColor(segment, tokens),
                          ),
                          label: segment.label,
                          tooltip: segment.count == null
                              ? segment.label
                              : l10n.chatContextSegmentCount(
                                  segment.count!,
                                  segment.label,
                                ),
                          tokensText: formatContextTokenEstimate(
                            segment.tokens,
                          ),
                          shareText: usage.hasMax
                              ? formatContextTokenShare(
                                  segment.tokens,
                                  usage.maxTokens,
                                )
                              : '',
                          labelColor: tokens.textPrimary,
                          valueColor: tokens.textSecondary,
                          shareColor: tokens.textPrimary,
                        ),
                      ),
                  ] else if (usage.usedTokens <= 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.chatContextEmpty,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ],
                  if (usage.hasMax) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: tokens.borderSubtle,
                      ),
                    ),
                    _ContextLegendRow(
                      marker: Container(
                        decoration: BoxDecoration(
                          color: tokens.bgSurface,
                          border: Border.all(
                            color: tokens.borderStrong,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      label: l10n.chatContextFreeSpace,
                      tooltip: l10n.chatContextFreeSpaceHint,
                      tokensText: formatContextTokenEstimate(usage.freeTokens),
                      shareText: formatContextTokenShare(
                        usage.freeTokens,
                        usage.maxTokens,
                      ),
                      labelColor: tokens.textSecondary,
                      valueColor: tokens.textSecondary,
                      shareColor: tokens.textSecondary,
                    ),
                    if (usage.autoCompactBufferTokens > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _ContextLegendRow(
                          marker: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: tokens.borderStrong,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: CustomPaint(
                                painter: _DiagonalStripesPainter(
                                  backgroundColor: tokens.bgSurface,
                                  stripeColor: tokens.textSecondary.withValues(
                                    alpha: 0.35,
                                  ),
                                  spacing: 3.75,
                                  stripeWidth: 1.75,
                                ),
                              ),
                            ),
                          ),
                          label: l10n.chatContextAutoCompactBuffer,
                          tooltip: l10n.chatContextAutoCompactBufferHint,
                          tokensText: formatContextTokenEstimate(
                            usage.autoCompactBufferTokens,
                          ),
                          shareText: formatContextTokenShare(
                            usage.autoCompactBufferTokens,
                            usage.maxTokens,
                          ),
                          labelColor: tokens.textSecondary,
                          valueColor: tokens.textSecondary,
                          shareColor: tokens.textSecondary,
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const Key('compact-button'),
                    onPressed: compactDisabled ? null : _handleCompactTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.bgSurface,
                      foregroundColor: tokens.textPrimary,
                      disabledBackgroundColor: tokens.bgSurface,
                      disabledForegroundColor: tokens.textTertiary,
                      minimumSize: const Size.fromHeight(44),
                      elevation: 0,
                      side: BorderSide.none,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: (_submittingCompact || widget.compacting)
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                l10n.chatContextCompactingShort,
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            l10n.chatContextCompactAction,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                  ),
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
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: tokens.borderSubtle,
                    ),
                  ),
                  MuseGroupCard(
                    child: SwitchListTile(
                      key: const Key('context-model-only-switch'),
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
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
                  const SizedBox(height: 16),
                  Text(
                    l10n.chatContextItemsTitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildItemsSection(theme, tokens),
                ],
              ),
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

class _ContextCompositionBar extends StatelessWidget {
  const _ContextCompositionBar({required this.usage, required this.tokens});

  final ContextUsage usage;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 2.0;
        final parts = resolveContextBarParts(
          usage,
          maxWidth: constraints.maxWidth,
          gap: gap,
        );
        final children = <Widget>[];
        for (var i = 0; i < parts.length; i++) {
          if (i > 0) children.add(const SizedBox(width: gap));
          final part = parts[i];
          final color = switch (part.kind) {
            ContextBarPartKind.group =>
              part.segment != null
                  ? _segmentColor(part.segment!, tokens)
                  : tokens.textTertiary,
            ContextBarPartKind.free => tokens.bgSurface,
            ContextBarPartKind.buffer => tokens.bgSurface,
          };
          children.add(
            SizedBox(
              width: part.width,
              height: 12,
              child: part.kind == ContextBarPartKind.buffer
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: CustomPaint(
                        painter: _DiagonalStripesPainter(
                          backgroundColor: tokens.bgSurface,
                          stripeColor: tokens.textSecondary.withValues(
                            alpha: 0.3,
                          ),
                        ),
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
            ),
          );
        }
        return SizedBox(
          key: const Key('context-usage-progress-bar'),
          height: 12,
          width: constraints.maxWidth,
          child: Row(children: children),
        );
      },
    );
  }
}

class _ContextLegendRow extends StatelessWidget {
  const _ContextLegendRow({
    required this.marker,
    required this.label,
    required this.tooltip,
    required this.tokensText,
    required this.shareText,
    required this.labelColor,
    required this.valueColor,
    required this.shareColor,
  });

  final Widget marker;
  final String label;
  final String tooltip;
  final String tokensText;
  final String shareText;
  final Color labelColor;
  final Color valueColor;
  final Color shareColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 12, height: 12, child: marker),
        const SizedBox(width: 10),
        Expanded(
          child: Tooltip(
            message: tooltip,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: labelColor, height: 1.3),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          tokensText,
          key: const Key('context-row-tokens'),
          style: TextStyle(fontSize: 13, color: valueColor, height: 1.3),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 54,
          child: Text(
            shareText,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              color: shareColor,
              height: 1.3,
              fontFeatures: const <ui.FontFeature>[
                ui.FontFeature.tabularFigures(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DiagonalStripesPainter extends CustomPainter {
  const _DiagonalStripesPainter({
    required this.backgroundColor,
    required this.stripeColor,
    this.spacing = 4.5,
    this.stripeWidth = 2,
  });

  final Color backgroundColor;
  final Color stripeColor;
  final double spacing;
  final double stripeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = backgroundColor);
    canvas.save();
    canvas.clipRect(rect);
    final paint = Paint()
      ..color = stripeColor
      ..strokeWidth = stripeWidth;
    for (double x = -size.height; x < size.width + size.height; x += spacing) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripesPainter oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.stripeColor != stripeColor ||
        oldDelegate.spacing != spacing ||
        oldDelegate.stripeWidth != stripeWidth;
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
