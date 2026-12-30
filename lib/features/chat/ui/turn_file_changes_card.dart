import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../../preview/domain/preview_paths.dart';
import '../data/file_history_data_source.dart';
import 'chat_link_handler.dart';
import 'file_diff_preview_page.dart';

/// 回合结束后的文件变动总结卡。
///
/// 无变动 / 未记录 / 旧版服务端返回 404 时静默渲染 [SizedBox.shrink]，
/// 数据返回后平滑展开卡片，不占位也不闪骨架。
class TurnFileChangesCard extends ConsumerStatefulWidget {
  const TurnFileChangesCard({
    super.key,
    required this.hostId,
    required this.sessionId,
    required this.turnNumber,
    this.turnKey,
  });

  final String hostId;
  final String sessionId;
  final int turnNumber;
  final String? turnKey;

  @override
  ConsumerState<TurnFileChangesCard> createState() =>
      _TurnFileChangesCardState();
}

class _TurnFileChangesCardState extends ConsumerState<TurnFileChangesCard> {
  FileHistoryDataSource? _dataSource;
  Future<FileHistoryChangesResult>? _future;
  bool? _expandedOverride;

  @override
  void initState() {
    super.initState();
    _loadFromProvider();
  }

  @override
  void didUpdateWidget(covariant TurnFileChangesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hostId != oldWidget.hostId ||
        widget.sessionId != oldWidget.sessionId ||
        widget.turnNumber != oldWidget.turnNumber) {
      _expandedOverride = null;
      _loadFromProvider();
    }
  }

  void _loadFromProvider() {
    final hostId = widget.hostId.trim();
    if (hostId.isEmpty) return;
    try {
      final dataSource = ref.read(fileHistoryDataSourceForHostProvider(hostId));
      _dataSource = dataSource;
      _future = dataSource.fetchChanges(
        sessionId: widget.sessionId,
        turnNumber: widget.turnNumber,
      );
    } catch (_) {
      _dataSource = null;
      _future = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hostId = widget.hostId.trim();
    if (hostId.isEmpty) return const SizedBox.shrink();
    final FileHistoryDataSource dataSource;
    try {
      dataSource = ref.watch(fileHistoryDataSourceForHostProvider(hostId));
    } catch (_) {
      return const SizedBox.shrink();
    }
    if (!identical(dataSource, _dataSource)) {
      _dataSource = dataSource;
      _future = dataSource.fetchChanges(
        sessionId: widget.sessionId,
        turnNumber: widget.turnNumber,
      );
    }
    return FutureBuilder<FileHistoryChangesResult>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return const SizedBox.shrink();
        }
        final data = snapshot.data!;
        if (!data.recorded || data.changes.isEmpty) {
          return const SizedBox.shrink();
        }
        return AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _buildCard(context, data),
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, FileHistoryChangesResult data) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final changes = data.changes;
    final expanded = _expandedOverride ?? changes.length <= 4;
    final visibleCount = expanded
        ? changes.length
        : math.min(4, changes.length);
    var totalAdditions = 0;
    var totalDeletions = 0;
    for (final change in changes) {
      if (change.isBinary || change.isOversize) continue;
      totalAdditions += change.additions;
      totalDeletions += change.deletions;
    }
    return Container(
      key: ValueKey('turn-file-changes-${widget.turnNumber}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide.none,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: ShapeDecoration(
                  color: tokens.brandSoft,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide.none,
                  ),
                ),
                child: Icon(
                  Icons.edit_note_rounded,
                  size: 17,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.sessionChangesTitle,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.sessionChangesFileCount(changes.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              if (totalAdditions > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '+$totalAdditions',
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      fontWeight: FontWeight.w600,
                      color: tokens.success,
                    ),
                  ),
                ),
              if (totalDeletions > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '-$totalDeletions',
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      fontWeight: FontWeight.w600,
                      color: tokens.danger,
                    ),
                  ),
                ),
              InkWell(
                key: ValueKey('file-changes-toggle-${widget.turnNumber}'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _expandedOverride = !expanded),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (expanded || changes.length <= 4)
            const SizedBox(height: 4)
          else
            const SizedBox(height: 2),
          for (var i = 0; i < visibleCount; i++)
            _buildFileRow(context, tokens, l10n, changes[i], i),
          if (!expanded && changes.length > 4)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: ValueKey('file-changes-show-all-${widget.turnNumber}'),
                onPressed: () => setState(() => _expandedOverride = true),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n.sessionChangesExpandAll(changes.length),
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: tokens.brand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFileRow(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    FileHistoryChangeItem change,
    int index,
  ) {
    final fileName = _fileName(change.path);
    final dirName = _dirName(change.path);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('file-change-row-${widget.turnNumber}-$index'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => unawaited(_openPreview(change)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Row(
            children: [
              _StatusCapsule(status: change.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: fileName,
                        style: TextStyle(
                          fontSize: tokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      if (dirName.isNotEmpty)
                        TextSpan(
                          text: '  $dirName',
                          style: TextStyle(
                            fontSize: tokens.fontXs,
                            color: tokens.textTertiary,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamilyFallback: kimiFontFallback),
                ),
              ),
              const SizedBox(width: 8),
              if (change.isBinary)
                Text(
                  l10n.sessionChangesBinary,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                )
              else if (change.isOversize)
                Text(
                  l10n.sessionChangesOversize,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                )
              else ...[
                if (change.additions > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      '+${change.additions}',
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        fontWeight: FontWeight.w600,
                        color: tokens.success,
                      ),
                    ),
                  ),
                if (change.deletions > 0)
                  Text(
                    '-${change.deletions}',
                    style: TextStyle(
                      fontSize: tokens.fontXs,
                      fontWeight: FontWeight.w600,
                      color: tokens.danger,
                    ),
                  ),
              ],
              const SizedBox(width: 2),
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

  Future<void> _openPreview(FileHistoryChangeItem change) async {
    final dataSource = _dataSource;
    if (dataSource == null) return;
    final hostId = widget.hostId.trim();
    final opener = ref.read(chatPreviewTargetOpenerProvider);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FileDiffPreviewPage(
          dataSource: dataSource,
          sessionId: widget.sessionId,
          turnNumber: widget.turnNumber,
          change: change,
          hostId: widget.hostId,
          onPreviewCurrentFile: hostId.isEmpty
              ? null
              : () async {
                  final target = PreviewTargets.forSessionFile(
                    widget.sessionId,
                    change.path,
                  );
                  await opener(context, target, hostId);
                },
        ),
      ),
    );
  }

  String _fileName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isEmpty || parts.last.isEmpty ? path : parts.last;
  }

  String _dirName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final index = normalized.lastIndexOf('/');
    if (index <= 0) return '';
    return normalized.substring(0, index);
  }
}

class _StatusCapsule extends StatelessWidget {
  const _StatusCapsule({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final String label;
    final Color foreground;
    final Color background;
    switch (status) {
      case 'added':
        label = l10n.sessionChangesStatusAdded;
        foreground = tokens.success;
        background = const Color(0x1A2EA043);
      case 'deleted':
        label = l10n.sessionChangesStatusDeleted;
        foreground = tokens.danger;
        background = const Color(0x14F85149);
      case 'modified':
      default:
        label = l10n.sessionChangesStatusModified;
        foreground = tokens.brand;
        background = tokens.brandSoft;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: ShapeDecoration(
        color: background,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide.none,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: tokens.fontXs - 1,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
