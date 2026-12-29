import 'package:material_ui/material_ui.dart';

/// 平滑展开/收起过渡容器：收起时高度归零且屏蔽点击与语义；纯隐式动画无控制器。
class FluidExpand extends StatelessWidget {
  const FluidExpand({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.axis = Axis.vertical,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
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
