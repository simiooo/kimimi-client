import 'package:material_ui/material_ui.dart';

/// FLIP 位移动画容器：当自身在父布局中的位置变化时，从旧位置平滑滑到新位置。
///
/// 列表重排需为每个子项保持稳定的 [Key]，这样 State 得以保留、`_lastGlobalY`
/// 记录上一次布局位置供下一次 build 计算位移差。首次挂载只记录基线不播动画。
/// `animateMovement` 为 false 时只更新基线，不创建 [AnimationController]。
class AnimatedReorderItem extends StatefulWidget {
  const AnimatedReorderItem({
    super.key,
    required this.child,
    this.animateMovement = true,
  });

  final Widget child;
  final bool animateMovement;

  @override
  State<AnimatedReorderItem> createState() => _AnimatedReorderItemState();
}

class _AnimatedReorderItemState extends State<AnimatedReorderItem>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  double _startOffsetY = 0;
  double? _lastGlobalY;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  AnimationController _ensureController() {
    final existing = _controller;
    if (existing != null) return existing;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _controller = controller;
    return controller;
  }

  void _measureAndAnimate() {
    if (!mounted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return;
    }
    final globalY = renderObject.localToGlobal(Offset.zero).dy;
    final lastGlobalY = _lastGlobalY;
    if (lastGlobalY == null) {
      _lastGlobalY = globalY;
      return;
    }
    final deltaY = lastGlobalY - globalY;
    _lastGlobalY = globalY;
    if (deltaY.abs() <= 1.0) return;
    if (!widget.animateMovement) return;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) return;
    final controller = _ensureController();
    controller.stop();
    setState(() => _startOffsetY = deltaY);
    controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndAnimate());
    final controller = _controller;
    if (controller == null) return widget.child;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(controller.value);
        final dy = _startOffsetY * (1 - progress);
        if (dy.abs() < 0.01) return child!;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: widget.child,
    );
  }
}
