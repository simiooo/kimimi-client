import 'package:material_ui/material_ui.dart';

/// FLIP 位移动画容器：当自身在列表中的位置因顺序变化而改变时，从旧位置平滑滑到新位置。
///
/// 列表重排需为每个子项保持稳定的 [Key]，这样 State 得以保留。首次挂载只记录基线
/// 不播动画；[orderToken] 非空时只在顺序标识变化时播放位移动画，普通 rebuild
/// 不会把滚动引起的屏幕坐标变化误判为条目移动。
class AnimatedReorderItem extends StatefulWidget {
  const AnimatedReorderItem({
    super.key,
    required this.child,
    this.animateMovement = true,
    this.orderToken,
  });

  final Widget child;
  final bool animateMovement;
  final Object? orderToken;

  @override
  State<AnimatedReorderItem> createState() => _AnimatedReorderItemState();
}

class _AnimatedReorderItemState extends State<AnimatedReorderItem>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  double _startOffsetY = 0;
  double? _lastMeasuredY;
  bool _orderChanged = false;
  bool _measureScheduled = false;
  bool _disableAnimations = false;
  ScrollableState? _scrollable;
  RenderObject? _scrollAncestor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final scrollable = Scrollable.maybeOf(context);
    if (!identical(scrollable, _scrollable)) {
      _scrollable = scrollable;
      _scrollAncestor = _resolveScrollAncestor(scrollable);
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedReorderItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderToken != widget.orderToken) {
      _orderChanged = true;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  RenderObject? _resolveScrollAncestor(ScrollableState? scrollable) {
    if (scrollable == null) return null;
    final renderObject = scrollable.context.findRenderObject();
    return renderObject is RenderBox ? renderObject : null;
  }

  AnimationController _ensureController() {
    final existing = _controller;
    if (existing != null) return existing;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _controller = controller;
    if (mounted) {
      // 首次创建控制器后重建一次，把 AnimatedBuilder 挂载进树。
      setState(() {});
    }
    return controller;
  }

  void _scheduleMeasurement() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measureAndAnimate();
    });
  }

  void _measureAndAnimate() {
    if (!mounted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return;
    }
    var ancestor = _scrollAncestor;
    if (ancestor != null && !ancestor.attached) {
      ancestor = _scrollAncestor = _resolveScrollAncestor(_scrollable);
    }
    final measuredY = renderObject
        .localToGlobal(Offset.zero, ancestor: ancestor)
        .dy;
    final lastMeasuredY = _lastMeasuredY;
    _lastMeasuredY = measuredY;
    if (lastMeasuredY == null) {
      _orderChanged = false;
      return;
    }
    final shouldAnimate = widget.orderToken == null || _orderChanged;
    _orderChanged = false;
    final deltaY = lastMeasuredY - measuredY;
    if (deltaY.abs() <= 1.0 || !shouldAnimate || !widget.animateMovement) {
      return;
    }
    if (_disableAnimations) return;
    final controller = _ensureController();
    controller.stop();
    _startOffsetY = deltaY;
    controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    _scheduleMeasurement();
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
