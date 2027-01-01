import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';

/// 右侧浮动快滚拖拽块：悬浮覆盖在正文之上，不占用正文宽度。
///
/// 连续滚动超过 [showDelay] 后才淡入（短促轻滑不闪出）；停止滚动经短暂空闲确认后
/// 再保留 [hideDelay] 才淡出。手指按住拖拽块本身时立即显示并可上下拖动快速定位。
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

class _ChatFloatingScrollThumbState extends State<ChatFloatingScrollThumb> {
  static const double _minThumbExtent = 36;
  static const double _maxThumbExtent = 96;
  static const double _touchWidth = 32;

  bool _visible = false;
  bool _dragging = false;
  Timer? _showTimer;
  Timer? _idleTimer;
  Timer? _hideTimer;
  double? _lastPixels;
  double _dragStartGlobalY = 0;
  double _dragStartPixels = 0;
  double _lastTrackExtent = 0;
  double _lastThumbExtent = 0;

  bool get _interactive => _visible || _dragging;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onPositionChanged);
  }

  @override
  void didUpdateWidget(covariant ChatFloatingScrollThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onPositionChanged);
      widget.controller.addListener(_onPositionChanged);
      _cancelTimers();
      _visible = false;
      _dragging = false;
    }
    if (oldWidget.enabled && !widget.enabled) {
      _cancelTimers();
      _visible = false;
      _dragging = false;
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    widget.controller.removeListener(_onPositionChanged);
    super.dispose();
  }

  void _cancelTimers() {
    _showTimer?.cancel();
    _idleTimer?.cancel();
    _hideTimer?.cancel();
    _showTimer = null;
    _idleTimer = null;
    _hideTimer = null;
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
    final px = pos.pixels;
    final changed = _lastPixels == null || (px - _lastPixels!).abs() > 0.01;
    _lastPixels = px;
    if (!changed) return;
    if (_dragging) return;
    _noteScrollActivity();
  }

  void _noteScrollActivity() {
    _hideTimer?.cancel();
    _hideTimer = null;
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.idleGrace, _onScrollIdle);
    if (!_visible && _showTimer == null) {
      _showTimer = Timer(widget.showDelay, () {
        _showTimer = null;
        if (!mounted || !widget.enabled || _dragging) return;
        setState(() => _visible = true);
      });
    }
  }

  void _onScrollIdle() {
    _idleTimer = null;
    if (!mounted) return;
    if (!_visible) {
      // 连续滚动不足 showDelay 就停了：直接取消未触发的显示，避免停下来才闪一下。
      _showTimer?.cancel();
      _showTimer = null;
      return;
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(widget.hideDelay, () {
      _hideTimer = null;
      if (!mounted || _dragging) return;
      setState(() => _visible = false);
    });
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
    }
  }

  void _updateThumbDrag(DragUpdateDetails details, ScrollPosition pos) {
    if (!_dragging) return;
    final travel = _lastTrackExtent - _lastThumbExtent;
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
  }

  void _endThumbDrag() {
    if (!_dragging) return;
    if (mounted) setState(() => _dragging = false);
    _hideTimer?.cancel();
    _hideTimer = Timer(widget.hideDelay, () {
      _hideTimer = null;
      if (!mounted || _dragging) return;
      setState(() => _visible = false);
    });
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
        final trackExtent = constraints.maxHeight;
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final pos = _positionOrNull;
            if (pos == null || !_isScrollable(pos) || trackExtent <= 0) {
              return const SizedBox.shrink();
            }
            final range = pos.maxScrollExtent - pos.minScrollExtent;
            final rawThumb = trackExtent * trackExtent / (trackExtent + range);
            final thumbExtent = rawThumb
                .clamp(_minThumbExtent, _maxThumbExtent)
                .toDouble()
                .clamp(0.0, trackExtent)
                .toDouble();
            final progress = ((pos.pixels - pos.minScrollExtent) / range).clamp(
              0.0,
              1.0,
            );
            final top = (trackExtent - thumbExtent) * progress;
            _lastTrackExtent = trackExtent;
            _lastThumbExtent = thumbExtent;

            final interactive = _interactive;
            return IgnorePointer(
              ignoring: !interactive,
              child: ExcludeSemantics(
                excluding: !interactive,
                child: AnimatedOpacity(
                  opacity: interactive ? 1.0 : 0.0,
                  duration: reduceMotion ? Duration.zero : widget.fadeDuration,
                  curve: Curves.easeOutCubic,
                  child: Stack(
                    children: [
                      Positioned(
                        top: top,
                        right: 2,
                        width: _touchWidth,
                        height: thumbExtent,
                        child: GestureDetector(
                          key: const Key('chat-scroll-thumb'),
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragDown: (details) =>
                              _beginThumbDrag(details, pos),
                          onVerticalDragUpdate: (details) =>
                              _updateThumbDrag(details, pos),
                          onVerticalDragEnd: (_) => _endThumbDrag(),
                          onVerticalDragCancel: _endThumbDrag,
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              width: _dragging ? 10 : 6,
                              height: thumbExtent,
                              decoration: BoxDecoration(
                                color: tokens.textTertiary.withValues(
                                  alpha: _dragging ? 0.9 : 0.55,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
