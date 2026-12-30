import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_icons.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../data/account_admin_api.dart';

/// 自助修改密码底部弹层：纯 widget，直接接收 [AccountAdminApi]。
class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key, required this.api, this.onSuccess});

  final AccountAdminApi api;
  final VoidCallback? onSuccess;

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final TextEditingController _oldController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = L10n.of(context);
    final oldPassword = _oldController.text;
    final newPassword = _newController.text;
    final confirmPassword = _confirmController.text;

    String? validationError;
    if (oldPassword.isEmpty) {
      validationError = l10n.changePasswordOldRequired;
    } else if (newPassword.length < 8) {
      validationError = l10n.accountPasswordTooShort;
    } else if (newPassword != confirmPassword) {
      validationError = l10n.changePasswordMismatch;
    }
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.api.changeOwnPassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
      );
      if (!mounted) return;
      widget.onSuccess?.call();
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _submitting = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = accountAdminErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final fieldFill = tokens.bgCanvas;

    InputDecoration decoration(
      String hint,
      bool obscure,
      VoidCallback toggle,
      Key toggleKey,
    ) {
      return InputDecoration(
        hintText: hint,
        fillColor: fieldFill,
        suffixIcon: IconButton(
          key: toggleKey,
          tooltip: obscure ? l10n.authShowPassword : l10n.authHidePassword,
          onPressed: toggle,
          icon: Icon(obscure ? KimiIcons.eyeOff : KimiIcons.eye, size: 18),
        ),
      );
    }

    Widget fieldLabel(String text) {
      return Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: tokens.fontSm,
            fontWeight: FontWeight.w500,
            color: tokens.textSecondary,
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fieldLabel(l10n.changePasswordOldLabel),
        TextField(
          key: const ValueKey('change-password-old'),
          controller: _oldController,
          obscureText: _obscureOld,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: decoration(
            l10n.changePasswordOldLabel,
            _obscureOld,
            () => setState(() => _obscureOld = !_obscureOld),
            const ValueKey('change-password-old-visibility'),
          ),
        ),
        const SizedBox(height: 12),
        fieldLabel(l10n.changePasswordNewLabel),
        TextField(
          key: const ValueKey('change-password-new'),
          controller: _newController,
          obscureText: _obscureNew,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: decoration(
            l10n.changePasswordNewHint,
            _obscureNew,
            () => setState(() => _obscureNew = !_obscureNew),
            const ValueKey('change-password-new-visibility'),
          ),
        ),
        const SizedBox(height: 12),
        fieldLabel(l10n.changePasswordConfirmLabel),
        TextField(
          key: const ValueKey('change-password-confirm'),
          controller: _confirmController,
          obscureText: _obscureConfirm,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: decoration(
            l10n.changePasswordConfirmLabel,
            _obscureConfirm,
            () => setState(() => _obscureConfirm = !_obscureConfirm),
            const ValueKey('change-password-confirm-visibility'),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              _error!,
              key: const ValueKey('change-password-error'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('change-password-submit'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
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
                    Text(l10n.changePasswordSubmitting),
                  ],
                )
              : Text(l10n.changePasswordSubmit),
        ),
      ],
    );
  }
}

/// 以 Muse 底部弹层展示 [ChangePasswordSheet]，成功关闭时返回 `true`。
Future<bool?> showChangePasswordSheet(
  BuildContext context, {
  required AccountAdminApi api,
}) {
  return showGentleSheet<bool>(
    context,
    titleRow: Text(L10n.of(context).changePasswordTitle),
    child: ChangePasswordSheet(api: api),
  );
}
