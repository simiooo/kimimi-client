import 'package:material_ui/material_ui.dart';

import '../theme/kimi_theme.dart';

/// 状态呼吸点：仅 `animate` 且未开启减少动态时创建 repeat 控制器，dispose 释放。
class StatusBreathDot extends StatefulWidget {
  const StatusBreathDot({
    super.key,
    this.size = 8,
    this.color,
    this.animate = true,
  });

  final double size;
  final Color? color;
  final bool animate;

  @override
  State<StatusBreathDot> createState() => _StatusBreathDotState();
}

class _StatusBreathDotState extends State<StatusBreathDot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduceMotion = false;
  bool _initialized = false;

  bool get _shouldAnimate => widget.animate && !_reduceMotion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_initialized) return;
    _initialized = true;
    if (_shouldAnimate) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1600),
      )..repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant StatusBreathDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate == widget.animate) return;
    if (_shouldAnimate) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1600),
      );
      _controller!.repeat(reverse: true);
    } else {
      _controller?.stop();
      _controller?.value = 0;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final dotColor = widget.color ?? tokens.success;
    final side = widget.size * 2;
    final dot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
    );
    final controller = _controller;
    if (controller == null) {
      return SizedBox(
        width: side,
        height: side,
        child: Center(child: dot),
      );
    }
    return SizedBox(
      width: side,
      height: side,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(controller.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 0.6 + 0.4 * t,
                child: Opacity(
                  opacity: 0.38 - 0.24 * t,
                  child: Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: dot,
      ),
    );
  }
}
