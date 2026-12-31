import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

Widget permRadioRow(
  BuildContext context, {
  required String label,
  String? subtitle,
  required bool selected,
  required VoidCallback? onTap,
  Key? rowKey,
  Widget? trailing,
}) {
  final tokens = KimiTokens.of(context);
  return InkWell(
    key: rowKey,
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 21,
              color: selected ? tokens.textPrimary : tokens.textTertiary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing],
          ],
        ),
      ),
    ),
  );
}

Widget permTag(BuildContext context, String text, {Color? color, Color? bg}) {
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
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: color ?? tokens.textSecondary,
      ),
    ),
  );
}

Future<Map<String, String>?> showGroupEditDialog(
  BuildContext context, {
  String initialName = '',
  String initialDescription = '',
}) {
  return showDialog<Map<String, String>>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _GroupEditDialog(
      initialName: initialName,
      initialDescription: initialDescription,
    ),
  );
}

class _GroupEditDialog extends StatefulWidget {
  const _GroupEditDialog({
    required this.initialName,
    required this.initialDescription,
  });

  final String initialName;
  final String initialDescription;

  @override
  State<_GroupEditDialog> createState() => _GroupEditDialogState();
}

class _GroupEditDialogState extends State<_GroupEditDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController descCtrl;
  String? errorText;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.initialName);
    descCtrl = TextEditingController(text: widget.initialDescription);
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return AlertDialog(
      backgroundColor: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(
        widget.initialName.isEmpty
            ? l10n.permGroupCreate
            : l10n.permGroupEditTitle,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('group-name-input'),
            controller: nameCtrl,
            maxLength: 64,
            decoration: InputDecoration(
              labelText: l10n.permGroupNameLabel,
              filled: true,
              fillColor: tokens.bgSurface,
              border: InputBorder.none,
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('group-desc-input'),
            controller: descCtrl,
            decoration: InputDecoration(
              labelText: l10n.permGroupDescLabel,
              filled: true,
              fillColor: tokens.bgSurface,
              border: InputBorder.none,
            ),
          ),
          if (errorText != null) ...[
            const SizedBox(height: 8),
            Text(
              errorText!,
              style: TextStyle(color: tokens.danger, fontSize: 12.5),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('group-edit-confirm'),
          onPressed: () {
            final name = nameCtrl.text.trim();
            if (name.isEmpty) {
              setState(() => errorText = l10n.providerErrorNameRequired);
              return;
            }
            Navigator.of(context).pop(<String, String>{
              'name': name,
              'description': descCtrl.text.trim(),
            });
          },
          child: Text(l10n.providerSaveAction),
        ),
      ],
    );
  }
}
