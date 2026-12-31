import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../l10n/l10n.dart';
import '../domain/composer_models.dart';

/// 非图片附件点击详情弹层：完整名称、人类可读元信息与删除/重传管理操作。
Future<void> showAttachmentDetailSheet(
  BuildContext context, {
  required ComposerAttachment attachment,
  required Future<void> Function(String attId) onDelete,
  void Function(String attId)? onRetry,
}) {
  return showGentleSheet<void>(
    context,
    titleRow: Text(L10n.of(context).compAttDetailTitle),
    child: AttachmentDetailSheet(
      attachment: attachment,
      onDelete: onDelete,
      onRetry: onRetry,
    ),
  );
}

class AttachmentDetailSheet extends StatefulWidget {
  const AttachmentDetailSheet({
    super.key,
    required this.attachment,
    required this.onDelete,
    this.onRetry,
  });

  final ComposerAttachment attachment;
  final Future<void> Function(String attId) onDelete;
  final void Function(String attId)? onRetry;

  @override
  State<AttachmentDetailSheet> createState() => _AttachmentDetailSheetState();
}

class _AttachmentDetailSheetState extends State<AttachmentDetailSheet> {
  bool _deleting = false;
  bool _retried = false;

  String _kindLabel(AppLocalizations l10n) {
    final a = widget.attachment;
    if (a.isImage) return l10n.compAttKindImage;
    if (a.isVideo) return l10n.compAttKindVideo;
    final lower = a.name.toLowerCase();
    if (lower.endsWith('.zip') ||
        lower.endsWith('.tar') ||
        lower.endsWith('.gz') ||
        lower.endsWith('.7z') ||
        lower.endsWith('.rar')) {
      return l10n.compAttKindArchive;
    }
    final mime = a.mimeType.toLowerCase();
    if (mime.contains('pdf') ||
        mime.contains('text') ||
        mime.contains('markdown') ||
        lower.endsWith('.md') ||
        lower.endsWith('.txt') ||
        lower.endsWith('.doc') ||
        lower.endsWith('.docx')) {
      return l10n.compAttKindDocument;
    }
    return l10n.compAttKindFile;
  }

  String? _formatTag() {
    final name = widget.attachment.name;
    final dot = name.lastIndexOf('.');
    if (dot > 0 && dot < name.length - 1 && name.length - dot <= 7) {
      return name.substring(dot + 1).toUpperCase();
    }
    final mime = widget.attachment.mimeType;
    final slash = mime.indexOf('/');
    if (slash >= 0 && slash < mime.length - 1) {
      final sub = mime.substring(slash + 1);
      if (sub.length <= 6) return sub.toUpperCase();
    }
    return null;
  }

  String _statusLabel(AppLocalizations l10n) {
    final a = widget.attachment;
    if (a.isUploading) {
      final p = a.uploadProgress;
      final percent = p == null ? null : (p.clamp(0.0, 1.0) * 100).round();
      return percent == null
          ? l10n.compAttStatusUploading
          : '${l10n.compAttStatusUploading} $percent%';
    }
    if (a.hasUploadError) return l10n.compAttStatusFailed;
    if (a.isMissingLocal) return l10n.compAttStatusMissing;
    if (a.isReadyForSend) return l10n.compAttStatusReady;
    return l10n.compAttStatusLocal;
  }

  Color _statusColor(KimiTokens tokens) {
    final a = widget.attachment;
    if (a.hasUploadError) return tokens.danger;
    if (a.isMissingLocal) return tokens.warning;
    if (a.isUploading) return tokens.brand;
    if (a.isReadyForSend) return tokens.success;
    return tokens.textPrimary;
  }

  Future<void> _confirmDelete() async {
    if (_deleting) return;
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.compAttDeleteTitle),
        content: Text(l10n.compAttDeleteBody),
        actions: <Widget>[
          TextButton(
            key: const Key('attachment-detail-delete-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('attachment-detail-delete-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
      useRootNavigator: true,
    );
    if (confirmed != true || !mounted || _deleting) return;
    setState(() => _deleting = true);
    try {
      await widget.onDelete(widget.attachment.attId);
    } catch (_) {
      if (mounted) setState(() => _deleting = false);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final a = widget.attachment;
    final tag = _formatTag();
    final kindText = tag == null
        ? _kindLabel(l10n)
        : '${_kindLabel(l10n)} · $tag';
    final dimText = a.isImage && a.width != null && a.height != null
        ? '${a.width} × ${a.height}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: ShapeDecoration(
                color: tokens.bgMuted,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Icon(
                Icons.insert_drive_file_outlined,
                size: 24,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SelectableText(
                  key: const Key('attachment-detail-full-name'),
                  a.displayName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: ShapeDecoration(
            color: tokens.bgMuted,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _MetaRow(label: l10n.compAttMetaType, value: kindText),
              _MetaRow(
                label: l10n.compAttMetaSize,
                value: a.size > 0 ? formatFileSize(a.size) : '—',
              ),
              if (dimText != null)
                _MetaRow(label: l10n.compAttMetaDimensions, value: dimText),
              _MetaRow(
                label: l10n.compAttMetaStatus,
                value: _statusLabel(l10n),
                valueColor: _statusColor(tokens),
                valueKey: Key('attachment-detail-status-${a.attId}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (a.hasUploadError && widget.onRetry != null) ...<Widget>[
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: Key('attachment-detail-retry-${a.attId}'),
              onPressed: _retried
                  ? null
                  : () {
                      setState(() => _retried = true);
                      widget.onRetry!(a.attId);
                      if (mounted) Navigator.of(context).pop();
                    },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.compRetryUpload),
            ),
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: Key('attachment-detail-delete-${a.attId}'),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.danger.withValues(alpha: 0.10),
              foregroundColor: tokens.danger,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: _deleting ? null : _confirmDelete,
            icon: _deleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline, size: 20),
            label: Text(l10n.compAttDeleteAttachment),
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.valueKey,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              key: valueKey,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: valueColor ?? tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
