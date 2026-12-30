import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/settings_formatters.dart';

/// 管理页统一分区卡片（官方简洁风）。
class AdminSectionCard extends StatelessWidget {
  const AdminSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });

  final String title;
  final Widget child;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: tokens.bgElevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        side: BorderSide(color: tokens.borderSubtle),
      ),
      child: Padding(
        padding: EdgeInsets.all(tokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: tokens.textSecondary),
                  SizedBox(width: tokens.space2),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: tokens.fontLg,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ?trailing,
              ],
            ),
            SizedBox(height: tokens.space3),
            child,
          ],
        ),
      ),
    );
  }
}

/// 403 权限不足 / 通用加载失败的友好占位卡（不展示崩溃红屏或原始 JSON）。
class AdminErrorCard extends StatelessWidget {
  const AdminErrorCard({
    super.key,
    required this.message,
    required this.onRetry,
    this.forbidden = false,
  });

  final String message;
  final VoidCallback onRetry;
  final bool forbidden;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: EdgeInsets.all(tokens.space4),
        padding: EdgeInsets.all(tokens.space5),
        decoration: BoxDecoration(
          color: tokens.bgElevated,
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              forbidden ? Icons.lock_outline : Icons.error_outline,
              size: 40,
              color: forbidden ? tokens.warning : tokens.danger,
            ),
            SizedBox(height: tokens.space3),
            Text(
              forbidden ? l10n.adminForbiddenTitle : l10n.adminLoadFailed,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: tokens.fontLg,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            SizedBox(height: tokens.space2),
            Text(
              forbidden ? l10n.adminForbiddenDescription : message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
            SizedBox(height: tokens.space4),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// 概览指标卡（自适应 2 列 / 4 列网格，避免固定宽高比造成溢出）。
class AdminStatsGrid extends StatelessWidget {
  const AdminStatsGrid({super.key, required this.entries});

  final List<AdminStatEntry> entries;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 720 ? 4 : 2;
        const spacing = 12.0;
        final itemWidth = (width - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final entry in entries)
              SizedBox(
                width: itemWidth > 0 ? itemWidth : null,
                child: _AdminStatCard(entry: entry),
              ),
          ],
        );
      },
    );
  }
}

class AdminStatEntry {
  const AdminStatEntry({
    required this.label,
    required this.value,
    this.danger = false,
  });

  final String label;
  final String value;
  final bool danger;
}

class _AdminStatCard extends StatelessWidget {
  const _AdminStatCard({required this.entry});

  final AdminStatEntry entry;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final valueColor = entry.danger ? tokens.danger : tokens.textPrimary;
    return Container(
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(
          color: entry.danger
              ? tokens.danger.withValues(alpha: 0.4)
              : tokens.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            entry.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontXs,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space1),
          Text(
            entry.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// 探针状态胶囊：绿 / 红 / 灰圆点 + passing / failing / unknown 文案。
class AdminProbeBadge extends StatelessWidget {
  const AdminProbeBadge({super.key, required this.name, required this.state});

  final String name;
  final String? state;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final normalized = state == 'passing'
        ? 'passing'
        : (state == 'failing' ? 'failing' : 'unknown');
    final color = switch (normalized) {
      'passing' => tokens.success,
      'failing' => tokens.danger,
      _ => tokens.textTertiary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            '$name ${probeStateLabel(state, l10n: L10n.of(context))}',
            style: TextStyle(
              fontSize: tokens.fontXs,
              color: tokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 管理页子 Tab 通用滚动容器：手机全宽、平板内容最大 960 居中。
class AdminTabScrollBody extends StatelessWidget {
  const AdminTabScrollBody({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: SingleChildScrollView(
          padding: padding ?? EdgeInsets.all(tokens.space4),
          child: child,
        ),
      ),
    );
  }
}

Map<String, dynamic> asJsonMap(dynamic raw) {
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return <String, dynamic>{};
}

num? asJsonNum(dynamic raw) {
  if (raw is num) return raw;
  if (raw is String) return num.tryParse(raw.trim());
  return null;
}

int? asJsonInt(dynamic raw) {
  final value = asJsonNum(raw);
  if (value == null || !value.isFinite) return null;
  return value.round();
}

List<Map<String, dynamic>> asJsonMapList(dynamic raw) {
  if (raw is! List) return const <Map<String, dynamic>>[];
  return raw
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList(growable: false);
}
