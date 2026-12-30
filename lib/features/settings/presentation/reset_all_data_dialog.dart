import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// 「重置本机全部数据」强确认对话框。
///
/// 必须由用户手动输入确认短语（精确匹配 trim 后字符串）才启用
/// 「永久删除」按钮；确认结果通过 `Navigator.pop(true)` 返回。
class ResetAllDataDialog extends StatefulWidget {
  const ResetAllDataDialog({
    super.key,
    required this.unsyncedDrafts,
    required this.pendingOutbox,
  });

  final int unsyncedDrafts;
  final int pendingOutbox;

  @override
  State<ResetAllDataDialog> createState() => _ResetAllDataDialogState();
}

class _ResetAllDataDialogState extends State<ResetAllDataDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _matches(AppLocalizations l10n) =>
      _controller.text.trim() == l10n.settingsResetConfirmPhrase;

  void _confirm() {
    if (_submitting || !_matches(L10n.of(context))) return;
    _submitting = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final confirmPhrase = l10n.settingsResetConfirmPhrase;
    final hasUnsynced = widget.unsyncedDrafts > 0 || widget.pendingOutbox > 0;
    final warningText = hasUnsynced
        ? l10n.settingsResetWarningWithUnsynced(
            widget.unsyncedDrafts,
            widget.pendingOutbox,
          )
        : l10n.settingsResetWarningNoUnsynced;
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: tokens.danger),
          SizedBox(width: tokens.space2),
          Expanded(child: Text(l10n.settingsResetDialogTitle)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(tokens.space3),
              decoration: BoxDecoration(
                color: tokens.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(tokens.radiusMd),
                border: Border.all(
                  color: tokens.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                warningText,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  fontWeight: FontWeight.w600,
                  color: tokens.danger,
                ),
              ),
            ),
            SizedBox(height: tokens.space3),
            Text(
              l10n.settingsResetPrompt(confirmPhrase),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
            SizedBox(height: tokens.space2),
            TextField(
              key: const ValueKey('reset-confirm-input'),
              controller: _controller,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _confirm(),
              decoration: InputDecoration(
                hintText: confirmPhrase,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            SizedBox(height: tokens.space2),
            Text(
              l10n.settingsResetDialogFootnote,
              style: TextStyle(
                fontSize: tokens.fontXs,
                color: tokens.textTertiary,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('reset-cancel-button'),
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('reset-confirm-button'),
          style: FilledButton.styleFrom(
            backgroundColor: tokens.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: (_matches(l10n) && !_submitting) ? _confirm : null,
          child: Text(l10n.settingsResetConfirmDelete),
        ),
      ],
    );
  }
}
