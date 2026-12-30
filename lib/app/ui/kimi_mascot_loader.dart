import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/kimi_theme.dart';

const Color _mascotBlueDeep = Color(0xFF117DFB);
const Color _mascotBlueMid = Color(0xFF449BFF);
const Color _mascotBlueLight = Color(0xFF77B6FF);
const Color _headphoneNavy = Color(0xFF0B2545);
const Color _earPadBlue = Color(0xFF7FB8FF);

/// Kimi 蓝方块吉祥物（头戴耳机）：纯矢量 [CustomPainter] 绘制。
///
/// 眼睛周期眨眼并偶发左右扫视，整体做极轻微上下呼吸浮动。
/// `animate` 或系统「减少动态」任一关闭时显示静态睁眼帧且不创建 repeat 控制器。
class KimiLogoMascot extends StatefulWidget {
  const KimiLogoMascot({
    super.key,
    this.size = 32,
    this.animate = true,
    this.progress,
  });

  final double size;
  final bool animate;

  /// 可选确定性进度（0–1）；提供时不重复眨眼，眼睛随进度小幅左右扫视。
  final double? progress;

  @override
  State<KimiLogoMascot> createState() => _KimiLogoMascotState();
}

class _KimiLogoMascotState extends State<KimiLogoMascot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduceMotion = false;
  bool _initialized = false;

  bool get _shouldAnimate =>
      widget.animate && !_reduceMotion && widget.progress == null;

  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  void _syncController() {
    if (_shouldAnimate) {
      _ensureController().repeat();
    } else {
      _controller?.stop();
      _controller?.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_initialized) return;
    _initialized = true;
    _syncController();
  }

  @override
  void didUpdateWidget(covariant KimiLogoMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate == widget.animate &&
        (oldWidget.progress == null) == (widget.progress == null)) {
      return;
    }
    _syncController();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final side = widget.size;
    if (controller == null) {
      return SizedBox(
        key: const ValueKey('kimi-logo-mascot-paint'),
        width: side,
        height: side,
        child: CustomPaint(painter: _buildPainter(0)),
      );
    }
    return RepaintBoundary(
      key: const ValueKey('kimi-logo-mascot-paint'),
      child: SizedBox(
        width: side,
        height: side,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) =>
              CustomPaint(painter: _buildPainter(controller.value)),
        ),
      ),
    );
  }

  _KimiMascotPainter _buildPainter(double t) {
    final progress = widget.progress;
    if (progress != null) {
      final p = progress.clamp(0.0, 1.0);
      return _KimiMascotPainter(
        eyeOpenness: 1,
        eyeShift: math.sin(p * math.pi * 2) * 0.8,
        floatOffset: 0,
      );
    }
    if (!_shouldAnimate) {
      return const _KimiMascotPainter(eyeOpenness: 1, eyeShift: 0);
    }
    return _KimiMascotPainter(
      eyeOpenness: _blinkOpenness(t),
      eyeShift: _eyeShift(t),
      floatOffset: _floatOffset(t),
    );
  }
}

/// 每周期末段快速闭眼再睁开一次；窗口外保持睁眼。
double _blinkOpenness(double t) {
  const start = 0.78;
  const end = 0.9;
  if (t < start || t > end) return 1;
  final u = (t - start) / (end - start);
  return 1 - 0.94 * math.sin(math.pi * u);
}

/// 偶发左右小幅度扫视：先向左看再向右看，其余时间居中。
double _eyeShift(double t) {
  double pulse(double from, double to, double sign) {
    if (t < from || t > to) return 0;
    final u = (t - from) / (to - from);
    return sign * math.sin(math.pi * u);
  }

  return pulse(0.18, 0.34, -1) + pulse(0.38, 0.54, 1);
}

/// 极轻微上下浮动（0–1.5px，向上）。
double _floatOffset(double t) {
  return -0.75 + 0.75 * math.cos(t * math.pi * 2);
}

class _KimiMascotPainter extends CustomPainter {
  const _KimiMascotPainter({
    required this.eyeOpenness,
    required this.eyeShift,
    this.floatOffset = 0,
  });

  final double eyeOpenness;
  final double eyeShift;
  final double floatOffset;

  static const double _viewBox = 1024;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    final scale = side / _viewBox;
    canvas.save();
    canvas.translate(0, floatOffset);
    canvas.scale(scale, scale);

    // 后景：完整头梁弧线，两端连续接入左右耳罩中心（画在头与耳罩之后）。
    final bandCurve = Path()
      ..moveTo(186, 620)
      ..cubicTo(186, 122, 838, 122, 838, 620);
    final outerBandPaint = Paint()
      ..color = _headphoneNavy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 68
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(bandCurve, outerBandPaint);
    final innerBandPaint = Paint()
      ..color = const Color(0xFF21446B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(bandCurve, innerBandPaint);

    // 中景：蓝方块头盖在头梁内侧之上，头梁绕在头部外轮廓周围。
    final squareRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(232, 292, 560, 560),
      const Radius.circular(118),
    );
    final bluePaint = Paint()
      ..shader = const RadialGradient(
        colors: <Color>[_mascotBlueDeep, _mascotBlueMid, _mascotBlueLight],
        stops: <double>[0, 0.72, 1],
      ).createShader(const Rect.fromLTWH(232, 292, 560, 560));
    canvas.drawRRect(squareRect, bluePaint);

    final eyePaint = Paint()..color = Colors.white;
    final openness = eyeOpenness.clamp(0.08, 1.0);
    final shiftX = eyeShift * 12;
    for (final entry in const <(double, double)>[(436, -3), (588, 3)]) {
      final centerX = entry.$1 + shiftX;
      const centerY = 588.0;
      const eyeWidth = 62.0;
      const eyeHeight = 156.0;
      canvas.save();
      canvas.translate(centerX, centerY);
      canvas.rotate(entry.$2 * math.pi / 180);
      final height = eyeHeight * openness;
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: eyeWidth,
        height: height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(eyeWidth / 2)),
        eyePaint,
      );
      canvas.restore();
    }

    // 前景：左右耳罩外壳夹在头部两侧轮廓上，装饰条在耳罩外壳中心。
    final cupPaint = Paint()..color = _headphoneNavy;
    final accentPaint = Paint()..color = _earPadBlue;
    for (final left in const <bool>[true, false]) {
      final cupX = left ? 116.0 : 768.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cupX, 478, 140, 224),
          const Radius.circular(60),
        ),
        cupPaint,
      );
      final accentX = left ? 172.0 : 824.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(accentX, 528, 28, 124),
          const Radius.circular(14),
        ),
        accentPaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KimiMascotPainter oldDelegate) {
    return oldDelegate.eyeOpenness != eyeOpenness ||
        oldDelegate.eyeShift != eyeShift ||
        oldDelegate.floatOffset != floatOffset;
  }
}

/// 消息流内联加载指示：吉祥物 + 文案，无背景卡片。
class KimiLogoLoadingIndicator extends StatelessWidget {
  const KimiLogoLoadingIndicator({
    super.key,
    required this.text,
    this.mascotSize = 26,
    this.animate = true,
  });

  final String text;
  final double mascotSize;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Row(
      key: const ValueKey('kimi-logo-loading-indicator'),
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        KimiLogoMascot(
          key: const ValueKey('kimi-logo-mascot'),
          size: mascotSize,
          animate: animate,
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: TextStyle(
            fontSize: tokens.fontSm,
            color: tokens.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
