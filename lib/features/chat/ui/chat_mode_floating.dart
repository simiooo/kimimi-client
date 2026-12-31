import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// Swarm / Tower 模式悬浮胶囊：遵循统一规范——无外描边、无阴影、
/// 图标与文字同色（无蓝色）、左侧按内容收缩不占整行。
/// 默认收缩态一行显示模式名与「已开启」；点击展开详情查看子代理数与关闭操作。
class ChatModeFloatingPill extends StatefulWidget {
  const ChatModeFloatingPill({
    super.key,
    required this.modeKey,
    required this.icon,
    required this.label,
    required this.statusLabel,
    required this.onTurnOff,
    this.extraInfo,
    this.secondaryLabel,
    this.onSecondaryAction,
  });

  final String modeKey;
  final IconData icon;
  final String label;
  final String statusLabel;
  final VoidCallback onTurnOff;
  final String? extraInfo;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;

  @override
  State<ChatModeFloatingPill> createState() => _ChatModeFloatingPillState();
}

class _ChatModeFloatingPillState extends State<ChatModeFloatingPill> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        key: ValueKey('chat-mode-floating-${widget.modeKey}'),
        color: tokens.bgElevated,
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(_expanded ? 20 : 999),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('chat-mode-floating-toggle-${widget.modeKey}'),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: _expanded
                ? _buildDetail(tokens, l10n)
                : _buildCompact(tokens),
          ),
        ),
      ),
    );
  }

  Widget _buildCompact(KimiTokens tokens) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(widget.icon, size: 15, color: tokens.textPrimary),
        const SizedBox(width: 6),
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          widget.statusLabel,
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
        const SizedBox(width: 2),
        Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 16,
          color: tokens.textSecondary,
        ),
      ],
    );
  }

  Widget _buildDetail(KimiTokens tokens, AppLocalizations l10n) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 210, maxWidth: 264),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(widget.icon, size: 15, color: tokens.textPrimary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Text(
                widget.statusLabel,
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: 16,
                color: tokens.textSecondary,
              ),
            ],
          ),
          if (widget.extraInfo != null &&
              widget.extraInfo!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              widget.extraInfo!,
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              FilledButton.tonalIcon(
                key: Key('chat-mode-turn-off-${widget.modeKey}'),
                onPressed: () {
                  setState(() => _expanded = false);
                  widget.onTurnOff();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.bgSurface,
                  foregroundColor: tokens.textPrimary,
                  iconColor: tokens.textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                ),
                icon: const Icon(Icons.close_rounded, size: 16),
                label: Text(
                  l10n.modeTurnOff,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              if (widget.secondaryLabel != null &&
                  widget.onSecondaryAction != null)
                OutlinedButton.icon(
                  key: Key('chat-mode-secondary-${widget.modeKey}'),
                  onPressed: () {
                    setState(() => _expanded = false);
                    widget.onSecondaryAction!();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                    side: BorderSide.none,
                    backgroundColor: tokens.bgSurface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                  ),
                  icon: const Icon(Icons.account_tree_outlined, size: 16),
                  label: Text(
                    widget.secondaryLabel!,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
