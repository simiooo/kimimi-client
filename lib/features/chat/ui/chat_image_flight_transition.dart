import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// 显式缩略图→大图飞行动画：不依赖跨 Navigator 的 HeroController 配对，
/// 直接监听当前路由转场 Animation（push 0→1、pop 1→0）驱动图片矩形插值。
/// 外层路由需设 `opaque: false` 且 transitionsBuilder 原样返回 child。
class ChatImageFlightTransition extends StatelessWidget {
  const ChatImageFlightTransition({
    super.key,
    required this.bytes,
    required this.isSvg,
    this.sourceRect,
    required this.child,
  });

  final Uint8List bytes;
  final bool isSvg;
  final Rect? sourceRect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final raw = animation.value.clamp(0.0, 1.0);
        final source = sourceRect;
        if (source == null) {
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: ColoredBox(color: Colors.black.withValues(alpha: raw)),
              ),
              Opacity(opacity: raw, child: child),
            ],
          );
        }
        if (raw >= 0.999) return child;
        final t = Curves.easeOutCubic.transform(raw);
        return LayoutBuilder(
          builder: (context, constraints) {
            final fullRect =
                Offset.zero & Size(constraints.maxWidth, constraints.maxHeight);
            final rect = Rect.lerp(source, fullRect, t)!;
            final viewerOpacity = Interval(
              0.55,
              1.0,
              curve: Curves.easeIn,
            ).transform(raw);
            final radius = (14.0 * (1 - t)).clamp(0.0, 14.0);
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Positioned.fill(
                  child: ColoredBox(color: Colors.black.withValues(alpha: t)),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: viewerOpacity,
                    child: IgnorePointer(ignoring: raw < 0.98, child: child),
                  ),
                ),
                Positioned.fromRect(
                  rect: rect,
                  child: IgnorePointer(
                    child: Material(
                      type: MaterialType.transparency,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: ColoredBox(
                          color: Colors.black,
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              Opacity(
                                opacity: (1 - t).clamp(0.0, 1.0),
                                child: _flyingImage(BoxFit.cover),
                              ),
                              Opacity(
                                opacity: t.clamp(0.0, 1.0),
                                child: _flyingImage(BoxFit.contain),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _flyingImage(BoxFit fit) {
    if (isSvg) return SvgPicture.memory(bytes, fit: fit);
    return Image.memory(bytes, fit: fit, gaplessPlayback: true);
  }
}

/// 计算 RenderBox 在全局坐标系中的矩形（用于点击时抓取缩略图原位）。
Rect? globalRectOfRenderObject(RenderObject? renderObject) {
  if (renderObject is! RenderBox ||
      !renderObject.attached ||
      !renderObject.hasSize) {
    return null;
  }
  final transform = renderObject.getTransformTo(null);
  return MatrixUtils.transformRect(transform, Offset.zero & renderObject.size);
}
