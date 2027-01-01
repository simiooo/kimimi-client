import 'dart:async';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';

/// 右侧浮动快滚拖拽胶囊：大尺寸超椭圆浮块，覆盖在正文之上不占正文宽度。
///
/// 固定胶囊尺寸避免懒列表 `maxScrollExtent` 估算波动引起长度抖动；位置按实际滚动
/// 像素增量积分并在每帧 Ticker（build 前）同步，避免分母估算突变引起回跳抖动。
/// 连续滚动超过 [showDelay] 后淡入，停止滚动后再保留 [hideDelay] 淡出。
class ChatFloatingScrollThumb extends StatefulWidget {
  const ChatFloatingScrollThumb({
    super.key,
    required this.controller,
    this.enabled = true,
    this.showDelay = const Duration(milliseconds: 260),
    this.hideDelay = const Duration(milliseconds: 650),
    this.idleGrace = const Duration(milliseconds: 100),
    this.fadeDuration = const Duration(milliseconds: 180),
  });

  final ScrollController controller;
  final bool enabled;
  final Duration showDelay;
  final Duration hideDelay;
  final Duration idleGrace;
  final Duration fadeDuration;

  @override
  State<ChatFloatingScrollThumb> createState() =>
      _ChatFloatingScrollThumbState();
}

class _ChatFloatingScrollThumbState extends State<ChatFloatingScrollThumb>
    with SingleTickerProviderStateMixin {
  static const double _pillWidth = 46;
  static const double _pillHeight = 48;
  static const double _touchSize = 54;

  final ValueNotifier<double> _topNotifier = ValueNotifier<double>(0);
  late final Ticker _ticker;

  bool _visible = false;
  bool _dragging = false;
  Timer? _showTimer;
  Timer? _idleTimer;
  Timer? _hideTimer;
  Timer? _tickerStopTimer;
  double? _lastPixels;
  double _effectiveRange = 0;
  double _currentTop = 0;
  double _lastSyncedPixels = 0;
  bool _topInitialized = false;
  double _dragStartGlobalY = 0;
  double _dragStartPixels = 0;
  double _lastTrackExtent = 0;

  bool get _interactive => _visible || _dragging;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.controller.addListener(_onPositionChanged);
  }

  @override
  void didUpdateWidget(covariant ChatFloatingScrollThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onPositionChanged);
      widget.controller.addListener(_onPositionChanged);
      _lastPixels = null;
      _topInitialized = false;
    }
    if (!widget.enabled && (oldWidget.enabled || _interactive)) {
      _cancelTimers();
      _ticker.stop();
      _tickerStopTimer?.cancel();
      _visible = false;
      _dragging = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    _ticker.dispose();
    _topNotifier.dispose();
    widget.controller.removeListener(_onPositionChanged);
    super.dispose();
  }

  void _cancelTimers() {
    _showTimer?.cancel();
    _idleTimer?.cancel();
    _hideTimer?.cancel();
    _tickerStopTimer?.cancel();
    _showTimer = null;
    _idleTimer = null;
    _hideTimer = null;
    _tickerStopTimer = null;
  }

  void _ensureTickerRunning() {
    _tickerStopTimer?.cancel();
    _tickerStopTimer = null;
    if (!_ticker.isActive) _ticker.start();
  }

  void _scheduleTickerStop() {
    _tickerStopTimer?.cancel();
    if (_ticker.isActive) {
      _tickerStopTimer = Timer(
        widget.fadeDuration + const Duration(milliseconds: 60),
        () {
          if (mounted && !_interactive) _ticker.stop();
        },
      );
    }
  }

  void _onTick(Duration _) {
    _syncThumbPosition();
  }

  ScrollPosition? get _positionOrNull {
    if (!widget.controller.hasClients) return null;
    final pos = widget.controller.position;
    return pos.hasContentDimensions ? pos : null;
  }

  bool _isScrollable(ScrollPosition pos) =>
      pos.axis == Axis.vertical &&
      pos.maxScrollExtent - pos.minScrollExtent > 8;

  void _onPositionChanged() {
    if (!widget.enabled) return;
    final pos = _positionOrNull;
    if (pos == null || !_isScrollable(pos)) return;
    _syncThumbPosition(immediate: _dragging);
    final px = pos.pixels;
    final changed = _lastPixels == null || (px - _lastPixels!).abs() > 0.01;
    _lastPixels = px;
    if (!changed || _dragging) return;
    _noteScrollActivity();
  }

  void _syncThumbPosition({bool immediate = false}) {
    final pos = _positionOrNull;
    if (pos == null || !_isScrollable(pos)) return;
    final trackExtent = _lastTrackExtent;
    final travel = trackExtent - _pillHeight;
    if (travel <= 0) return;
    final rawRange = pos.maxScrollExtent - pos.minScrollExtent;
    final px = pos.pixels;

    final double targetTop;
    if (!_topInitialized || immediate || _dragging) {
      final progress = ((px - pos.minScrollExtent) / rawRange).clamp(0.0, 1.0);
      targetTop = travel * progress;
      _currentTop = targetTop;
      _topInitialized = true;
      _effectiveRange = rawRange;
    } else {
      // 按实际滚动像素增量积分：maxScrollExtent 估算突变不会直接搬动位置。
      final scale = travel / _effectiveRange.clamp(1.0, double.infinity);
      final integrated = (_currentTop + (px - _lastSyncedPixels) * scale).clamp(
        0.0,
        travel,
      );
      _currentTop += (integrated - _currentTop) * 0.55;
      targetTop = _currentTop;
      _effectiveRange += (rawRange - _effectiveRange) * 0.05;
    }
    _lastSyncedPixels = px;
    if ((_topNotifier.value - targetTop).abs() > 0.01) {
      _topNotifier.value = targetTop;
    }
  }

  void _noteScrollActivity() {
    _ensureTickerRunning();
    _hideTimer?.cancel();
    _hideTimer = null;
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.idleGrace, _onScrollIdle);
    if (!_visible && _showTimer == null) {
      _showTimer = Timer(widget.showDelay, () {
        _showTimer = null;
        if (!mounted || !widget.enabled || _dragging) return;
        _syncThumbPosition(immediate: true);
        setState(() => _visible = true);
        _ensureTickerRunning();
      });
    }
  }

  void _onScrollIdle() {
    _idleTimer = null;
    if (!mounted) return;
    if (!_visible) {
      _showTimer?.cancel();
      _showTimer = null;
      if (!_dragging) _scheduleTickerStop();
      return;
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(widget.hideDelay, _hideNow);
  }

  void _hideNow() {
    _hideTimer = null;
    if (!mounted || _dragging) return;
    setState(() => _visible = false);
    _scheduleTickerStop();
  }

  void _beginThumbDrag(DragDownDetails details, ScrollPosition pos) {
    _cancelTimers();
    if (pos is ScrollPositionWithSingleContext) pos.goBallistic(0);
    _dragStartGlobalY = details.globalPosition.dy;
    _dragStartPixels = pos.pixels;
    if (mounted) {
      setState(() {
        _dragging = true;
        _visible = true;
      });
      _ensureTickerRunning();
      _syncThumbPosition(immediate: true);
    }
  }

  void _updateThumbDrag(DragUpdateDetails details, ScrollPosition pos) {
    if (!_dragging) return;
    final trackExtent = _lastTrackExtent;
    final travel = trackExtent - _pillHeight;
    final range = pos.maxScrollExtent - pos.minScrollExtent;
    if (travel <= 0 || range <= 0) return;
    final deltaY = details.globalPosition.dy - _dragStartGlobalY;
    final target = (_dragStartPixels + deltaY * range / travel).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if ((target - pos.pixels).abs() > 0.05) {
      pos.jumpTo(target.toDouble());
    }
    _syncThumbPosition(immediate: true);
  }

  void _endThumbDrag() {
    if (!_dragging) return;
    if (mounted) setState(() => _dragging = false);
    _syncThumbPosition(immediate: true);
    _hideTimer?.cancel();
    _hideTimer = Timer(widget.hideDelay, _hideNow);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    final tokens = KimiTokens.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return LayoutBuilder(
      key: const Key('chat-scroll-thumb-track'),
      builder: (context, constraints) {
        _lastTrackExtent = constraints.maxHeight;
        return IgnorePointer(
          ignoring: !_interactive,
          child: ExcludeSemantics(
            excluding: !_interactive,
            child: AnimatedOpacity(
              opacity: _interactive ? 1.0 : 0.0,
              duration: reduceMotion ? Duration.zero : widget.fadeDuration,
              curve: Curves.easeOutCubic,
              child: ValueListenableBuilder<double>(
                valueListenable: _topNotifier,
                child: _buildPill(tokens),
                builder: (context, top, child) {
                  return Stack(
                    children: [
                      Positioned(
                        top: top,
                        right: 8,
                        width: _touchSize,
                        height: _touchSize,
                        child: GestureDetector(
                          key: const Key('chat-scroll-thumb'),
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragDown: (details) {
                            final pos = _positionOrNull;
                            if (pos != null) _beginThumbDrag(details, pos);
                          },
                          onVerticalDragUpdate: (details) {
                            final pos = _positionOrNull;
                            if (pos != null) _updateThumbDrag(details, pos);
                          },
                          onVerticalDragEnd: (_) => _endThumbDrag(),
                          onVerticalDragCancel: _endThumbDrag,
                          child: child,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPill(KimiTokens tokens) {
    return RepaintBoundary(
      child: Center(
        child: AnimatedScale(
          scale: _dragging ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            width: _pillWidth,
            height: _pillHeight,
            decoration: ShapeDecoration(
              color: tokens.bgElevated,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              shadows: <BoxShadow>[
                BoxShadow(
                  color: tokens.textPrimary.withValues(
                    alpha: _dragging ? 0.16 : 0.11,
                  ),
                  blurRadius: _dragging ? 18 : 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.unfold_more_rounded,
              key: const Key('chat-scroll-thumb-icon'),
              size: 24,
              color: _dragging ? tokens.brand : tokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
