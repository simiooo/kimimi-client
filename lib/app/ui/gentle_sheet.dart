import 'package:material_ui/material_ui.dart';

import '../theme/kimi_theme.dart';
import '../../l10n/l10n.dart';

/// 统一质感底部弹层：24 顶部圆角、把手、紧凑标题行与固定操作区；无内部控制器。
class GentleSheet extends StatelessWidget {
  const GentleSheet({
    super.key,
    required this.child,
    this.titleRow,
    this.bottomBar,
    this.isScrollControlled = true,
    this.showHandle = true,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 12),
  });

  final Widget child;
  final Widget? titleRow;
  final Widget? bottomBar;
  final bool isScrollControlled;
  final bool showHandle;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    return Material(
      color: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(tokens.radiusXl + 8),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHandle)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Container(
                    key: const ValueKey('gentle_sheet_handle'),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tokens.borderStrong,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
            if (titleRow != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: DefaultTextStyle(
                        style: theme.textTheme.titleMedium!,
                        child: titleRow!,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('gentle_sheet_close'),
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: L10n.of(context).commonClose,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: SingleChildScrollView(padding: padding, child: child),
            ),
            if (bottomBar != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: bottomBar!,
              ),
          ],
        ),
      ),
    );
  }
}

/// 弹出 [GentleSheet] 的统一入口，返回弹层关闭结果。
Future<T?> showGentleSheet<T>(
  BuildContext context, {
  required Widget child,
  Widget? titleRow,
  Widget? bottomBar,
  bool isScrollControlled = true,
  bool showHandle = true,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 8, 20, 12),
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    builder: (_) => GentleSheet(
      titleRow: titleRow,
      bottomBar: bottomBar,
      isScrollControlled: isScrollControlled,
      showHandle: showHandle,
      padding: padding,
      child: child,
    ),
  );
}
