import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';

/// 会话写锁接管回调：传 `graceful` / `cancel` / `kill_background`，返回是否成功。
typedef SessionTakeoverHandler = Future<bool> Function(String mode);

/// 会话被其他客户端占用时的紧凑提示横幅与接管引导。
class SessionAccessBanner extends StatefulWidget {
  const SessionAccessBanner({
    super.key,
    this.holderLabel,
    this.onTakeover,
    this.onRefresh,
    this.isTakingOver = false,
  });

  /// 友好持有者名称；为空时回退「其他客户端」文案。
  final String? holderLabel;
  final SessionTakeoverHandler? onTakeover;
  final VoidCallback? onRefresh;
  final bool isTakingOver;

  @override
  State<SessionAccessBanner> createState() => _SessionAccessBannerState();
}

class _SessionAccessBannerState extends State<SessionAccessBanner> {
  bool _busy = false;

  bool get _isBusy => _busy || widget.isTakingOver;

  Future<void> _runTakeover(String mode) async {
    final handler = widget.onTakeover;
    if (handler == null) return;
    var ok = false;
    try {
      ok = await handler(mode);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onRefresh?.call();
    }
  }

  Future<void> _handleTakeoverTap() async {
    if (_isBusy) return;
    final handler = widget.onTakeover;
    if (handler == null) return;
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await handler('graceful');
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      setState(() => _busy = false);
      widget.onRefresh?.call();
      return;
    }
    setState(() => _busy = false);
    final mode = await _showStrongerModeSheet();
    if (mode == null || !mounted) return;
    setState(() => _busy = true);
    await _runTakeover(mode);
  }

  Future<String?> _showStrongerModeSheet() {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: tokens.bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        side: BorderSide.none,
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 14),
                decoration: BoxDecoration(
                  color: tokens.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.sessionLockStrongerTitle,
                      style: TextStyle(
                        fontSize: tokens.fontLg,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.sessionLockStrongerBody,
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        height: 1.4,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _StrongerOption(
                      key: const Key('session-takeover-cancel-mode'),
                      icon: Icons.stop_circle_outlined,
                      label: l10n.sessionLockTakeoverCancelMode,
                      tokens: tokens,
                      onTap: () => Navigator.of(sheetContext).pop('cancel'),
                    ),
                    const SizedBox(height: 10),
                    _StrongerOption(
                      key: const Key('session-takeover-kill-background'),
                      icon: Icons.layers_clear_outlined,
                      label: l10n.sessionLockTakeoverKillBackgroundMode,
                      tokens: tokens,
                      onTap: () =>
                          Navigator.of(sheetContext).pop('kill_background'),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton(
                        key: const Key('session-takeover-dismiss'),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: Text(
                          l10n.sessionLockStrongerDismiss,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final holder = widget.holderLabel?.trim() ?? '';
    final text = holder.isEmpty
        ? l10n.sessionLockBannerNoHolder
        : l10n.sessionLockBannerWithHolder(holder);
    return Container(
      key: const Key('session-lock-banner'),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide.none,
        ),
        shadows: kFloatingSoftShadow,
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: tokens.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textPrimary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (_isBusy)
            Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: tokens.brand,
                ),
              ),
            )
          else
            TextButton(
              key: const Key('session-takeover-button'),
              onPressed: widget.onTakeover == null
                  ? null
                  : () => unawaited(_handleTakeoverTap()),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                l10n.sessionLockTakeoverAction,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: FontWeight.w600,
                  color: tokens.brand,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StrongerOption extends StatelessWidget {
  const _StrongerOption({
    super.key,
    required this.icon,
    required this.label,
    required this.tokens,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final KimiTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: ShapeDecoration(
            color: tokens.bgSurface,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide.none,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: tokens.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: tokens.fontBase,
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                    fontFamilyFallback: kimiFontFallback,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: tokens.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
