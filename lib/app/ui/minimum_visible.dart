import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// 加载类状态防闪烁容器：出现立即显示，消失请求到来后延迟 [minVisible] 再隐藏。
///
/// 延迟窗口内若恢复 `visible == true`，取消隐藏计时并保持原子树持续挂载
/// （冻结为最后一次可见内容，不重建内部状态、不闪烁）。隐藏后渲染零尺寸
/// `SizedBox.shrink`，不占布局空间也不接收点击。
class MinimumVisible extends StatefulWidget {
  const MinimumVisible({
    super.key,
    required this.visible,
    required this.child,
    this.minVisible = const Duration(milliseconds: 300),
  });

  final bool visible;
  final Widget child;
  final Duration minVisible;

  @override
  State<MinimumVisible> createState() => _MinimumVisibleState();
}

class _MinimumVisibleState extends State<MinimumVisible> {
  late bool _effectiveVisible;
  Widget? _lastVisibleChild;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _effectiveVisible = widget.visible;
    if (widget.visible) _lastVisibleChild = widget.child;
  }

  @override
  void didUpdateWidget(covariant MinimumVisible oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) return;
    _hideTimer?.cancel();
    _hideTimer = null;
    if (widget.visible) {
      setState(() => _effectiveVisible = true);
      return;
    }
    if (widget.minVisible <= Duration.zero) {
      setState(() => _effectiveVisible = false);
      return;
    }
    _hideTimer = Timer(widget.minVisible, () {
      if (!mounted || widget.visible) return;
      setState(() => _effectiveVisible = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _hideTimer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectiveVisible) return const SizedBox.shrink();
    if (widget.visible) {
      _lastVisibleChild = widget.child;
      return widget.child;
    }
    return _lastVisibleChild ?? const SizedBox.shrink();
  }
}
