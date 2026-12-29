import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';

/// 「重置本机全部数据」强确认对话框。
///
/// 必须由用户手动输入 [confirmPhrase]（精确匹配 trim 后字符串）才启用
/// 「永久删除」按钮；确认结果通过 `Navigator.pop(true)` 返回。
class ResetAllDataDialog extends StatefulWidget {
  const ResetAllDataDialog({
    super.key,
    required this.unsyncedDrafts,
    required this.pendingOutbox,
  });

  final int unsyncedDrafts;
  final int pendingOutbox;

  static const String confirmPhrase = '确认重置';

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

  bool get _matches =>
      _controller.text.trim() == ResetAllDataDialog.confirmPhrase;

  void _confirm() {
    if (_submitting || !_matches) return;
    _submitting = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final hasUnsynced = widget.unsyncedDrafts > 0 || widget.pendingOutbox > 0;
    final warningText = hasUnsynced
        ? '本机还有 ${widget.unsyncedDrafts} 份未发送草稿、'
              '${widget.pendingOutbox} 条待发送消息。'
              '重置将永久删除这些数据且无法恢复！'
        : '当前没有未发送的草稿或消息；重置仍会永久清空本机所有草稿、'
              '附件、已添加的电脑与本地数据，且无法恢复！';
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: tokens.danger),
          SizedBox(width: tokens.space2),
          const Expanded(child: Text('重置本机全部数据？')),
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
              '此操作不可撤销。请输入「${ResetAllDataDialog.confirmPhrase}」以继续：',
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
              decoration: const InputDecoration(
                hintText: ResetAllDataDialog.confirmPhrase,
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            SizedBox(height: tokens.space2),
            Text(
              '重置后将清除本机全部草稿、附件、待发送消息与已添加的电脑。',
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
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('reset-confirm-button'),
          style: FilledButton.styleFrom(
            backgroundColor: tokens.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: (_matches && !_submitting) ? _confirm : null,
          child: const Text('永久删除'),
        ),
      ],
    );
  }
}
