import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimi_mascot_loader.dart';

/// 顶栏左上角的运行中/思考状态指示器。
///
/// 按所在插槽实际可用宽度自适应三档：
/// - `< 76`：仅显示吉祥物呼吸眨眼动画，不带文字；
/// - `76–139`：吉祥物 + 短文案（如「思考中」），单行省略；
/// - `>= 140`：吉祥物 + 完整阶段文案（如「思考中…」），最大宽度 220。
class ChatHeaderThinkingIndicator extends StatelessWidget {
  const ChatHeaderThinkingIndicator({
    super.key,
    required this.label,
    required this.shortLabel,
    this.compactBreakpoint = 76,
    this.fullBreakpoint = 140,
  });

  final String label;
  final String shortLabel;
  final double compactBreakpoint;
  final double fullBreakpoint;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final animate = !MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : double.infinity;
        final mascot = KimiLogoMascot(size: 18, animate: animate);
        if (width < compactBreakpoint) {
          return KeyedSubtree(
            key: const Key('chat-header-thinking'),
            child: _pill(
              tokens,
              key: const Key('chat-header-thinking-compact'),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              child: mascot,
            ),
          );
        }

        final isFull = width >= fullBreakpoint;
        final text = isFull ? label : shortLabel;
        final content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              mascot,
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  key: const Key('chat-header-thinking-label'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
        return KeyedSubtree(
          key: const Key('chat-header-thinking'),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isFull ? 220 : 132),
            child: _pill(
              tokens,
              key: Key(
                isFull
                    ? 'chat-header-thinking-full'
                    : 'chat-header-thinking-medium',
              ),
              child: content,
            ),
          ),
        );
      },
    );
  }

  Widget _pill(
    KimiTokens tokens, {
    Key? key,
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Material(
      key: key,
      color: tokens.bgElevated,
      elevation: 0,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: padding != null ? Padding(padding: padding, child: child) : child,
    );
  }
}
