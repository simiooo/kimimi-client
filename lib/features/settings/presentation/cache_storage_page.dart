import 'package:drift/drift.dart' show Variable;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import '../data/cache_maintenance.dart';
import 'reset_all_data_dialog.dart';

/// 缓存与数据安全页（严格 A/B 类数据分离铁律，PLAN §22.7）。
///
/// - A 类用户资产（草稿、附件母本、待发送队列、主机配置、个人设置）永远
///   不会被缓存清理删除；
/// - 只允许清理 B 类可重建缓存表；
/// - 底部「重置本机全部数据」需要真实统计未同步资产并输入「确认重置」，
///   确认后仅通过注入的 [onResetAllData] 回调交由总装层执行彻底重置。
class CacheStoragePage extends StatefulWidget {
  const CacheStoragePage({
    super.key,
    required this.maintenance,
    required this.onResetAllData,
    this.database,
    this.hostId,
    this.hostName,
    this.userName,
  });

  /// 缓存维护与未同步资产统计接口（默认由
  /// `RepositoryCacheMaintenanceGateway(MaintenanceRepository(db))` 提供）。
  final CacheMaintenanceGateway maintenance;

  /// 「重置本机全部数据」底层执行回调（必传，由总装层负责删库/清表/关会话）。
  final ResetAllDataHandler onResetAllData;

  /// 可选本地 drift 库，用于展示附件数与 B 类缓存行数统计。
  final AppDatabase? database;

  /// 清理范围：为 null 表示清理全部主机，否则仅清理该主机缓存。
  final String? hostId;

  final String? hostName;
  final String? userName;

  @override
  State<CacheStoragePage> createState() => _CacheStoragePageState();
}

class _CacheStoragePageState extends State<CacheStoragePage> {
  bool _loadingStats = true;
  Object? _statsError;
  int? _unsyncedDrafts;
  int? _pendingOutbox;
  int? _attachmentCount;
  int? _cachedProjects;
  int? _cachedSessions;
  int? _cachedTurns;

  bool _clearing = false;
  bool _loadingCounts = false;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _refreshStats();
  }

  Future<int?> _countTable(String table, {String? hostColumn}) async {
    final db = widget.database;
    if (db == null) return null;
    final hostId = widget.hostId;
    final where = (hostColumn != null && hostId != null)
        ? ' WHERE $hostColumn = ?'
        : '';
    final variables = (hostColumn != null && hostId != null)
        ? <Variable<Object>>[Variable<String>(hostId)]
        : const <Variable<Object>>[];
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM $table$where',
          variables: variables,
        )
        .getSingle();
    final raw = row.data['c'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return 0;
  }

  Future<void> _refreshStats() async {
    try {
      final counts = await widget.maintenance.countUnsyncedAssets();
      final attachments = await _countTable(
        'draft_attachment_files',
        hostColumn: 'host_id',
      );
      final projects = await _countTable(
        'cached_projects',
        hostColumn: 'host_id',
      );
      final sessions = await _countTable(
        'cached_sessions',
        hostColumn: 'host_id',
      );
      final turns = await _countTable('cached_turns', hostColumn: 'host_id');
      if (!mounted) return;
      setState(() {
        _unsyncedDrafts = counts.unsyncedDrafts;
        _pendingOutbox = counts.pendingOutbox;
        _attachmentCount = attachments;
        _cachedProjects = projects;
        _cachedSessions = sessions;
        _cachedTurns = turns;
        _loadingStats = false;
        _statsError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingStats = false;
        _statsError = error;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _clearCache() async {
    if (_clearing || _resetting) return;
    setState(() => _clearing = true);
    try {
      await widget.maintenance.clearRebuildableCache(hostId: widget.hostId);
      if (!mounted) return;
      _showSnack(L10n.of(context).settingsCacheCleared);
      await _refreshStats();
    } catch (error) {
      if (!mounted) return;
      _showSnack(L10n.of(context).settingsCacheClearFailed);
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  Future<void> _handleResetTap() async {
    if (_loadingCounts || _resetting || _clearing) return;
    setState(() => _loadingCounts = true);
    final ({int unsyncedDrafts, int pendingOutbox}) counts;
    try {
      counts = await widget.maintenance.countUnsyncedAssets();
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingCounts = false);
      _showSnack(L10n.of(context).settingsResetCountFailed);
      return;
    }
    if (!mounted) return;
    setState(() => _loadingCounts = false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ResetAllDataDialog(
        unsyncedDrafts: counts.unsyncedDrafts,
        pendingOutbox: counts.pendingOutbox,
      ),
    );
    if (!mounted || confirmed != true) return;
    if (_resetting) return;
    setState(() => _resetting = true);
    try {
      await widget.onResetAllData();
      if (!mounted) return;
      _showSnack(L10n.of(context).settingsResetDone);
      await _refreshStats();
    } catch (error) {
      if (!mounted) return;
      _showSnack(L10n.of(context).settingsResetFailed);
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  String get _scopeLabel {
    final l10n = L10n.of(context);
    return widget.hostId == null
        ? l10n.settingsScopeAllHosts
        : l10n.settingsScopeCurrentHost;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final cacheSummary = widget.database == null
        ? null
        : l10n.settingsCacheSummary(
            '${_cachedProjects ?? '--'}',
            '${_cachedSessions ?? '--'}',
            '${_cachedTurns ?? '--'}',
          );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsStorageSection)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                tokens.space4,
                tokens.space4,
                tokens.space4,
                tokens.space6,
              ),
              children: [
                if (widget.hostName != null || widget.userName != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: tokens.space3),
                    child: Text(
                      [
                        if (widget.hostName != null) widget.hostName!,
                        if (widget.userName != null) widget.userName!,
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                _buildProtectedCard(tokens, l10n),
                SizedBox(height: tokens.space4),
                _buildCacheCard(tokens, theme, l10n, cacheSummary),
                SizedBox(height: tokens.space4),
                _buildDangerCard(tokens, l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProtectedCard(KimiTokens tokens, AppLocalizations l10n) {
    return Container(
      key: const ValueKey('protected-assets-card'),
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 20, color: tokens.success),
              SizedBox(width: tokens.space2),
              Expanded(
                child: Text(
                  l10n.settingsProtectedTitle,
                  style: TextStyle(
                    fontSize: tokens.fontLg,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.space2),
          Text(
            l10n.settingsProtectedSubtitle,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space3),
          if (_statsError != null)
            Text(
              l10n.settingsStatsLoadFailed,
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            )
          else ...[
            _StatRow(
              label: l10n.settingsUnsentDrafts,
              value: _loadingStats
                  ? l10n.settingsReading
                  : '${_unsyncedDrafts ?? '--'}',
              valueKey: const ValueKey('cache-unsynced-drafts-value'),
            ),
            _StatRow(
              label: l10n.settingsPendingMessages,
              value: _loadingStats
                  ? l10n.settingsReading
                  : '${_pendingOutbox ?? '--'}',
              valueKey: const ValueKey('cache-pending-outbox-value'),
            ),
            if (widget.database != null)
              _StatRow(
                label: l10n.settingsLocalAttachments,
                value: _loadingStats
                    ? l10n.settingsReading
                    : '${_attachmentCount ?? '--'}',
                valueKey: const ValueKey('cache-attachments-value'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCacheCard(
    KimiTokens tokens,
    ThemeData theme,
    AppLocalizations l10n,
    String? cacheSummary,
  ) {
    return Container(
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cached_outlined, size: 20, color: tokens.brand),
              SizedBox(width: tokens.space2),
              Expanded(
                child: Text(
                  l10n.settingsTempCacheTitle,
                  style: TextStyle(
                    fontSize: tokens.fontLg,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.space2),
          Text(
            l10n.settingsTempCacheSubtitle,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space2),
          Wrap(
            spacing: tokens.space2,
            runSpacing: tokens.space2,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(tokens.radiusPill),
                ),
                child: Text(
                  _scopeLabel,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.brand,
                  ),
                ),
              ),
              if (cacheSummary != null)
                Text(
                  cacheSummary,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
            ],
          ),
          SizedBox(height: tokens.space3),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('clear-cache-button'),
              onPressed: (_clearing || _resetting) ? null : _clearCache,
              icon: _clearing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.cleaning_services_outlined),
              label: Text(
                _clearing ? l10n.settingsClearing : l10n.settingsClearCache,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDangerCard(KimiTokens tokens, AppLocalizations l10n) {
    return Container(
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 20, color: tokens.danger),
              SizedBox(width: tokens.space2),
              Expanded(
                child: Text(
                  l10n.settingsResetAllData,
                  style: TextStyle(
                    fontSize: tokens.fontLg,
                    fontWeight: FontWeight.w600,
                    color: tokens.danger,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.space2),
          Text(
            l10n.settingsResetDangerBody,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space3),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('reset-all-data-button'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: (_loadingCounts || _resetting || _clearing)
                  ? null
                  : _handleResetTap,
              icon: (_loadingCounts || _resetting)
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_forever_outlined),
              label: Text(
                _resetting
                    ? l10n.settingsResetting
                    : (_loadingCounts
                          ? l10n.settingsReadingData
                          : l10n.settingsResetAllData),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: tokens.fontBase,
                color: tokens.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            key: valueKey,
            style: TextStyle(
              fontSize: tokens.fontBase,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
