import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../ui/muse_ui.dart';

/// 主页面顶栏的草稿箱入口：无边框、无背景色、无误导性未读数字角标。
class ShellDraftsEntryButton extends StatelessWidget {
  const ShellDraftsEntryButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MusePlainIconButton(
      key: key ?? const ValueKey('shell-drafts-action'),
      icon: Icons.drafts_outlined,
      tooltip: L10n.of(context).navDrafts,
      onPressed: onPressed ?? () => context.push('/drafts'),
    );
  }
}
