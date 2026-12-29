import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 交错入场动效：单一控制器配合 `Interval` 实现零 Timer 延迟，dispose 释放控制器。
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 320),
    this.step = const Duration(milliseconds: 32),
    this.maxStaggerSteps = 8,
    this.beginOffset = const Offset(0, 0.04),
  });

  final Widget child;
  final int index;
  final Duration duration;
  final Duration step;
  final int maxStaggerSteps;
  final Offset beginOffset;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Animation<double>? _animation;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final totalUs = widget.duration.inMicroseconds;
    if (reduceMotion || totalUs <= 0) {
      _controller.value = 1;
      return;
    }
    final delayUs =
        math.min(widget.index, widget.maxStaggerSteps) *
        widget.step.inMicroseconds;
    final startFraction = (delayUs / totalUs).clamp(0.0, 0.92);
    _animation = _controller.drive(
      CurveTween(
        curve: Interval(startFraction, 1.0, curve: Curves.easeOutCubic),
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = _animation ?? const AlwaysStoppedAnimation<double>(1.0);
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: widget.beginOffset,
          end: Offset.zero,
        ).animate(animation),
        child: widget.child,
      ),
    );
  }
}
