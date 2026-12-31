import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';

Widget kimiKAvatar({double size = 40, double radius = 12}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xFF161616),
      borderRadius: BorderRadius.circular(radius),
    ),
    alignment: Alignment.center,
    child: Text(
      'K',
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.56,
        fontWeight: FontWeight.w800,
        height: 1,
      ),
    ),
  );
}

Widget adminTag(BuildContext context, String text, {Color? color, Color? bg}) {
  final tokens = KimiTokens.of(context);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: ShapeDecoration(
      color: bg ?? tokens.bgSurface,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: color ?? tokens.textSecondary,
      ),
    ),
  );
}

InputDecoration adminInputDecoration(
  BuildContext context, {
  String? hintText,
  Widget? suffixIcon,
  bool compact = false,
}) {
  final tokens = KimiTokens.of(context);
  final radius = BorderRadius.circular(compact ? 12 : 16);
  final border = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(
      color: tokens.textTertiary,
      fontSize: compact ? 13.5 : 14.5,
    ),
    filled: true,
    fillColor: tokens.bgSurface,
    border: border,
    enabledBorder: border,
    focusedBorder: border,
    disabledBorder: border,
    errorBorder: border,
    focusedErrorBorder: border,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(
      horizontal: compact ? 10 : 14,
      vertical: compact ? 9 : 12,
    ),
    suffixIcon: suffixIcon,
  );
}

Widget adminFieldLabel(
  BuildContext context,
  String label, {
  bool required = false,
  Widget? trailing,
}) {
  final tokens = KimiTokens.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (required)
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: tokens.danger),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
        ),
        if (trailing != null) ...[const Spacer(), trailing],
      ],
    ),
  );
}

ButtonStyle adminDarkButtonStyle(KimiTokens tokens) {
  return FilledButton.styleFrom(
    backgroundColor: tokens.textPrimary,
    foregroundColor: tokens.bgElevated,
    disabledBackgroundColor: tokens.bgSurface,
    disabledForegroundColor: tokens.textTertiary,
    minimumSize: const Size(0, 46),
    elevation: 0,
    side: BorderSide.none,
    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
  );
}

void showAdminSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String? extraWarning,
  bool danger = false,
}) async {
  final tokens = KimiTokens.of(context);
  final l10n = L10n.of(context);
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body,
              style: TextStyle(color: tokens.textSecondary, height: 1.45),
            ),
            if (extraWarning != null && extraWarning.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                extraWarning,
                style: TextStyle(
                  color: tokens.warning,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('admin-confirm-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('admin-confirm-accept'),
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: tokens.danger,
                    foregroundColor: Colors.white,
                  )
                : adminDarkButtonStyle(tokens),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return ok == true;
}

class AdminLockState extends StatelessWidget {
  const AdminLockState({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return MuseGroupCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 28,
            color: tokens.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          if (message != null && message!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              message!,
              style: TextStyle(
                fontSize: 13.5,
                color: tokens.textSecondary,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            key: const Key('admin-lock-retry'),
            onPressed: onAction,
            style: adminDarkButtonStyle(tokens),
            child: Text(actionLabel ?? l10n.commonRetry),
          ),
        ],
      ),
    );
  }
}

class AdminInlineError extends StatelessWidget {
  const AdminInlineError({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: const Key('admin-inline-error'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: ShapeDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                color: tokens.danger,
                height: 1.4,
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            TextButton(
              key: const Key('admin-inline-error-retry'),
              onPressed: onRetry,
              child: Text(l10n.commonRetry),
            ),
          ],
        ],
      ),
    );
  }
}

/// 页面顶部 Muse 大标题（配合 MuseScaffold 悬浮返回键）。
Widget adminPageTitle(BuildContext context, String title, {String? subtitle}) {
  final tokens = KimiTokens.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: tokens.textPrimary,
          ),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
          ),
        ],
      ],
    ),
  );
}
