import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/kimi_theme.dart';

/// 单个分段选项：[label] 建议 2–6 字短词。
@immutable
class SegmentOption<T> {
  const SegmentOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// 滑动胶囊分段选择器：单个 `AnimatedAlign` 指示器柔和滑动，无控制器需释放。
class SpringSegmented<T> extends StatelessWidget {
  const SpringSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 42,
    this.compact = false,
  });

  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final bool compact;

  void _fireHaptic() {
    try {
      unawaited(HapticFeedback.lightImpact().catchError((Object _) {}));
    } catch (_) {
      // 无平台实现时静默忽略。
    }
  }

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return SizedBox(height: height);
    final tokens = KimiTokens.of(context);
    final count = options.length;
    final rawIndex = options.indexWhere((option) => option.value == selected);
    final selectedIndex = rawIndex < 0 ? 0 : rawIndex;
    final alignmentX = count == 1 ? 0.0 : -1 + 2 * selectedIndex / (count - 1);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final radius = BorderRadius.circular(tokens.radiusPill);

    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          borderRadius: radius,
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                key: const ValueKey('spring_segmented_indicator'),
                alignment: Alignment(alignmentX, 0),
                duration: duration,
                curve: Curves.easeInOutCubic,
                child: FractionallySizedBox(
                  widthFactor: count == 0 ? 1 : 1 / count,
                  heightFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tokens.bgElevated,
                        borderRadius: radius,
                        border: Border.all(color: tokens.borderSubtle),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: _SegmentButton<T>(
                      option: options[i],
                      selected: i == selectedIndex,
                      compact: compact,
                      onTap: () {
                        if (options[i].value == selected) return;
                        _fireHaptic();
                        onChanged(options[i].value);
                      },
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  const _SegmentButton({
    required this.option,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final SegmentOption<T> option;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final Color color = selected
        ? Theme.of(context).colorScheme.primary
        : tokens.textSecondary;
    final iconSize = compact ? 15.0 : 17.0;
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (option.icon != null) ...[
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: color),
                    duration: const Duration(milliseconds: 200),
                    builder: (context, animated, _) => Icon(
                      option.icon,
                      size: iconSize,
                      color: animated ?? color,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(
                      fontSize: compact ? tokens.fontSm : tokens.fontBase,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                      fontFamilyFallback: kimiFontFallback,
                    ),
                    child: Text(
                      option.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
