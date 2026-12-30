import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// 内置轻量后备输入区（正式 Composer 由装配层通过 `ChatDetailPage.composer`
/// 注入；本组件仅作占位与独立测试用）。
class FallbackComposer extends StatefulWidget {
  const FallbackComposer({
    super.key,
    this.isRunning = false,
    this.onSend,
    this.onStop,
    this.hintText,
  });

  final bool isRunning;
  final ValueChanged<String>? onSend;
  final VoidCallback? onStop;
  final String? hintText;

  @override
  State<FallbackComposer> createState() => _FallbackComposerState();
}

class _FallbackComposerState extends State<FallbackComposer> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend?.call(text);
    _controller.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final canSend = _controller.text.trim().isNotEmpty;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('fallback-composer-field'),
              controller: _controller,
              minLines: 1,
              maxLines: 4,
              style: theme.textTheme.bodyMedium,
              decoration: InputDecoration(
                hintText: widget.hintText ?? l10n.chatInputHint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_controller.value.composing.isValid) return;
                if (canSend) _send();
              },
            ),
          ),
          const SizedBox(width: 4),
          if (widget.isRunning)
            IconButton(
              key: const Key('fallback-composer-stop-button'),
              tooltip: l10n.chatStopTooltip,
              style: IconButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.stop, size: 18),
              onPressed: widget.onStop,
            )
          else
            IconButton(
              key: const Key('fallback-composer-send-button'),
              tooltip: l10n.chatSendTooltip,
              style: IconButton.styleFrom(
                backgroundColor: canSend ? tokens.brand : tokens.bgSurface,
                foregroundColor: canSend ? Colors.white : tokens.textTertiary,
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.arrow_upward, size: 18),
              onPressed: canSend ? _send : null,
            ),
        ],
      ),
    );
  }
}
