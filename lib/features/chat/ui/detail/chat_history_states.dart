import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/kimi_theme.dart';
import '../../../../l10n/l10n.dart';

/// 会话历史加载中的占位骨架（保持 `chat-history-skeleton` key）。
class ChatHistorySkeleton extends StatelessWidget {
  const ChatHistorySkeleton({super.key, this.topPadding = 12});

  final double topPadding;

  static const List<(bool right, double widthFactor, double height)> _specs =
      <(bool, double, double)>[
        (false, 0.62, 64),
        (true, 0.48, 60),
        (false, 0.78, 84),
        (true, 0.56, 64),
        (false, 0.70, 72),
        (true, 0.44, 60),
      ];

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth > 860
            ? 860.0
            : constraints.maxWidth;
        final bubbleMax = available - 32;
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, topPadding, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final spec in _specs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: spec.$1
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: bubbleMax * spec.$2,
                      height: spec.$3,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.bgElevated,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            height: 10,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: tokens.borderSubtle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FractionallySizedBox(
                            widthFactor: 0.62,
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                color: tokens.borderSubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 初次加载失败的全屏错误态（保持 `chat-history-error-view` 等 key）。
Widget buildChatHistoryErrorView(
  BuildContext context, {
  required String message,
  VoidCallback? onRetry,
  VoidCallback? onOpenLogin,
}) {
  final tokens = KimiTokens.of(context);
  final l10n = L10n.of(context);
  return Center(
    key: const ValueKey('chat-history-error-view'),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 96, 32, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 36, color: tokens.textSecondary),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: tokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              FilledButton(
                key: const ValueKey('chat-history-retry-button'),
                style: FilledButton.styleFrom(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(23),
                  ),
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
                onPressed: onRetry,
                child: Text(l10n.commonRetry),
              ),
              if (onOpenLogin != null)
                TextButton(
                  key: const ValueKey('chat-error-login-button'),
                  onPressed: onOpenLogin,
                  child: Text(l10n.sessionLoadLoginAction),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// 更早历史分页失败的内联卡片（保持 `history-error-card` / `history-retry-button` key）。
Widget buildChatHistoryErrorCard(
  BuildContext context, {
  required String error,
  VoidCallback? onRetry,
}) {
  final tokens = KimiTokens.of(context);
  final theme = Theme.of(context);
  final l10n = L10n.of(context);
  return Container(
    key: const Key('history-error-card'),
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: tokens.danger.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(tokens.radiusMd),
    ),
    child: Row(
      children: [
        Icon(Icons.error_outline, size: 16, color: tokens.danger),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.chatHistoryLoadFailed(error),
            style: theme.textTheme.bodySmall?.copyWith(color: tokens.danger),
          ),
        ),
        if (onRetry != null)
          TextButton(
            key: const Key('history-retry-button'),
            onPressed: onRetry,
            child: Text(l10n.commonRetry),
          ),
      ],
    ),
  );
}

/// 空态提示（保持 `chat-empty-state` key）。
Widget buildChatEmptyState(BuildContext context, {required bool isDraftNew}) {
  final tokens = KimiTokens.of(context);
  final theme = Theme.of(context);
  final l10n = L10n.of(context);
  return Padding(
    key: const Key('chat-empty-state'),
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        Icon(Icons.chat_bubble_outline, size: 32, color: tokens.textTertiary),
        const SizedBox(height: 10),
        Text(
          isDraftNew ? l10n.chatStartNewChat : l10n.chatNoMessages,
          style: theme.textTheme.titleSmall?.copyWith(
            color: tokens.textSecondary,
          ),
        ),
        if (isDraftNew)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.chatFirstMessageHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.textTertiary,
              ),
            ),
          ),
      ],
    ),
  );
}

/// 历史列表顶部「正在加载更早历史」占位行。
Widget buildChatLoadingOlderRow(BuildContext context) {
  final tokens = KimiTokens.of(context);
  final l10n = L10n.of(context);
  return Padding(
    key: const Key('chat-loading-older'),
    padding: const EdgeInsets.only(bottom: 10),
    child: Center(
      child: Text(
        l10n.chatLoadingOlderHistory,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: tokens.textTertiary),
      ),
    ),
  );
}

/// 历史列表顶部「加载更早历史」手动入口（保持 `chat-load-older-button` key）。
Widget buildChatLoadOlderAction(
  BuildContext context, {
  required VoidCallback onTap,
}) {
  final tokens = KimiTokens.of(context);
  final l10n = L10n.of(context);
  return Align(
    alignment: Alignment.center,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: const Key('chat-load-older-button'),
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            l10n.chatLoadEarlierHistory,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.textTertiary, fontSize: tokens.fontSm),
          ),
        ),
      ),
    ),
  );
}
