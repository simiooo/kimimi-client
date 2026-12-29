import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 按压弹性反馈容器：按下轻缩、松手回弹并触发轻触觉；纯隐式动画，无控制器需释放。
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
    this.duration = const Duration(milliseconds: 140),
    this.enableHaptics = true,
    this.enabled = true,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final Duration duration;
  final bool enableHaptics;
  final bool enabled;
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  static const Curve _springCurve = Cubic(0.34, 1.56, 0.64, 1);

  bool _pressed = false;

  bool get _interactive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _fireHaptic() {
    if (!widget.enableHaptics) return;
    try {
      unawaited(HapticFeedback.selectionClick().catchError((Object _) {}));
    } catch (_) {
      // 无平台实现时静默忽略。
    }
  }

  void _handleTap() {
    if (!widget.enabled) return;
    _fireHaptic();
    widget.onTap?.call();
  }

  void _handleLongPress() {
    if (!widget.enabled) return;
    _fireHaptic();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = reduceMotion ? Duration.zero : widget.duration;
    Widget result = AnimatedOpacity(
      opacity: widget.enabled ? 1 : 0.5,
      duration: duration,
      child: AnimatedScale(
        scale: _pressed && _interactive ? widget.pressedScale : 1,
        duration: duration,
        curve: _springCurve,
        child: widget.child,
      ),
    );
    if (widget.borderRadius != null) {
      result = ClipRRect(borderRadius: widget.borderRadius!, child: result);
    }
    return Semantics(
      button: _interactive,
      enabled: widget.enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _interactive ? (_) => _setPressed(true) : null,
        onTapUp: _interactive ? (_) => _setPressed(false) : null,
        onTapCancel: _interactive ? () => _setPressed(false) : null,
        onTap: _interactive ? _handleTap : null,
        onLongPress: _interactive && widget.onLongPress != null
            ? _handleLongPress
            : null,
        child: result,
      ),
    );
  }
}
