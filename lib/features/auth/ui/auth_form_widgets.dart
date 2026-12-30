import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// 认证页品牌头部。
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = KimiIcons.sparkles,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: tokens.brandSoft,
            borderRadius: BorderRadius.circular(tokens.radiusXl),
          ),
          child: Icon(icon, size: 26, color: tokens.brand),
        ),
        SizedBox(height: tokens.space4),
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        SizedBox(height: tokens.space1 + 2),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: tokens.fontSm,
            color: tokens.textSecondary,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

/// 行内错误提示（不弹轰炸式红窗）。
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message, this.textKey});

  final String message;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(KimiIcons.alertCircle, size: 16, color: tokens.danger),
          ),
          SizedBox(width: tokens.space2),
          Expanded(
            child: Text(
              message,
              key: textKey,
              style: TextStyle(
                color: tokens.danger,
                fontSize: tokens.fontSm,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 认证页主提交按钮（带加载态，主题高度 ≥ 44dp）。
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    this.buttonKey,
    required this.label,
    required this.loadingLabel,
    required this.loading,
    required this.onPressed,
  });

  final Key? buttonKey;
  final String label;
  final String loadingLabel;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        child: loading
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(loadingLabel),
                ],
              )
            : Text(label),
      ),
    );
  }
}

/// 认证表单页统一外框（居中 + 可滚动 + 最大宽度）。
class AuthPageShell extends StatelessWidget {
  const AuthPageShell({super.key, required this.child, this.onBack});

  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.space5,
            vertical: tokens.space5,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        key: const ValueKey('auth-back-button'),
                        tooltip: L10n.of(context).commonBack,
                        onPressed: onBack,
                        icon: const Icon(KimiIcons.arrowLeft, size: 20),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 表单字段标签。
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: tokens.space1 + 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: tokens.fontSm,
          fontWeight: FontWeight.w600,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}
