import 'package:material_ui/material_ui.dart';

/// 平滑展开/收起过渡容器。
///
/// 默认（[unmountOnCollapse] 为 `false`）保留子节点挂载，高度归零并屏蔽点击与语义，
/// 纯隐式动画无控制器；[unmountOnCollapse] 为 `true` 时收起立即从树移除子节点、
/// 释放动画控制器，展开时挂载并以 [duration] 从顶部展开高度与淡入。
class FluidExpand extends StatelessWidget {
  const FluidExpand({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.axis = Axis.vertical,
    this.unmountOnCollapse = false,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final Axis axis;
  final bool unmountOnCollapse;

  @override
  Widget build(BuildContext context) {
    if (unmountOnCollapse) {
      return _UnmountingExpand(
        expanded: expanded,
        duration: duration,
        child: child,
      );
    }
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final vertical = axis == Axis.vertical;
    if (reduceMotion) {
      return IgnorePointer(
        ignoring: !expanded,
        child: ExcludeSemantics(
          excluding: !expanded,
          child: expanded ? child : const SizedBox.shrink(),
        ),
      );
    }
    return IgnorePointer(
      ignoring: !expanded,
      child: ExcludeSemantics(
        excluding: !expanded,
        child: ClipRect(
          child: AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: vertical ? Alignment.topCenter : Alignment.centerLeft,
            child: AnimatedOpacity(
              opacity: expanded ? 1 : 0,
              duration: duration,
              curve: Curves.easeOutCubic,
              child: Align(
                alignment: Alignment.topLeft,
                heightFactor: vertical ? (expanded ? 1.0 : 0.0) : 1.0,
                widthFactor: vertical ? 1.0 : (expanded ? 1.0 : 0.0),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnmountingExpand extends StatefulWidget {
  const _UnmountingExpand({
    required this.expanded,
    required this.duration,
    required this.child,
  });

  final bool expanded;
  final Duration duration;
  final Widget child;

  @override
  State<_UnmountingExpand> createState() => _UnmountingExpandState();
}

class _UnmountingExpandState extends State<_UnmountingExpand>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _syncController(animate: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final changed = reduceMotion != _reduceMotion;
    _reduceMotion = reduceMotion;
    _syncController(animate: false);
    if (changed && reduceMotion) {
      _controller?.stop();
    }
  }

  @override
  void didUpdateWidget(covariant _UnmountingExpand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller?.duration = widget.duration;
    }
    _syncController(animate: !oldWidget.expanded && widget.expanded);
  }

  void _syncController({required bool animate}) {
    if (!widget.expanded || _reduceMotion) {
      final old = _controller;
      _controller = null;
      old?.dispose();
      return;
    }
    if (_controller != null) return;
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: animate ? 0.0 : 1.0,
    );
    _controller = controller;
    if (animate) {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.expanded) return const SizedBox.shrink();
    final controller = _controller;
    if (_reduceMotion || controller == null) {
      return Align(
        alignment: Alignment.topLeft,
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: widget.child,
      );
    }
    return ClipRect(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final progress = Curves.easeOutCubic
              .transform(controller.value)
              .clamp(0.0, 1.0);
          return Align(
            alignment: Alignment.topLeft,
            widthFactor: 1.0,
            heightFactor: progress,
            child: Opacity(opacity: progress, child: child),
          );
        },
        child: widget.child,
      ),
    );
  }
}
