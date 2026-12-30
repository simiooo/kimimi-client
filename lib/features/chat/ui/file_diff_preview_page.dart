import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';
import '../data/file_history_data_source.dart';

/// 行级 diff 行的语义分类。
enum DiffLineKind { context, add, delete }

/// 单行 diff 结果。
class DiffLine {
  const DiffLine({
    required this.kind,
    required this.text,
    this.isMarker = false,
  });

  final DiffLineKind kind;
  final String text;

  /// 截断提示行（UI 用弱色小字展示）。
  final bool isMarker;
}

/// LCS 单元预算：中间行数乘积超过该值时退化为线性按序对齐，避免 O(n²) 卡死。
const int _lcsCellBudget = 80000;

List<String> _splitDiffLines(String text) {
  if (text.isEmpty) return const <String>[];
  final normalized = text.contains('\r\n')
      ? text.replaceAll('\r\n', '\n')
      : text;
  final parts = normalized.split('\n');
  if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();
  return parts;
}

/// 纯 Dart 行级 diff：先裁剪公共前后缀，再对中间部分做 LCS；超大输入退化为
/// 线性按序对齐并截断，末尾附带 [DiffLine.isMarker] 提示行。
List<DiffLine> computeLineDiff(
  String before,
  String after, {
  int maxLines = 2000,
}) {
  final safeMax = maxLines < 1 ? 1 : maxLines;
  final a = _splitDiffLines(before);
  final b = _splitDiffLines(after);
  final lines = <DiffLine>[];
  var truncated = false;

  bool emit(DiffLineKind kind, String text) {
    if (lines.length >= safeMax) {
      truncated = true;
      return false;
    }
    lines.add(DiffLine(kind: kind, text: text));
    return true;
  }

  var prefix = 0;
  while (prefix < a.length && prefix < b.length && a[prefix] == b[prefix]) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < a.length - prefix &&
      suffix < b.length - prefix &&
      a[a.length - 1 - suffix] == b[b.length - 1 - suffix]) {
    suffix++;
  }

  for (var i = 0; i < prefix; i++) {
    if (!emit(DiffLineKind.context, a[i])) break;
  }
  if (!truncated) {
    final aMid = a.sublist(prefix, a.length - suffix);
    final bMid = b.sublist(prefix, b.length - suffix);
    if (aMid.isEmpty && bMid.isEmpty) {
      // 完全一致。
    } else if (aMid.isEmpty) {
      for (final line in bMid) {
        if (!emit(DiffLineKind.add, line)) break;
      }
    } else if (bMid.isEmpty) {
      for (final line in aMid) {
        if (!emit(DiffLineKind.delete, line)) break;
      }
    } else if ((aMid.length + 1) * (bMid.length + 1) > _lcsCellBudget ||
        aMid.length > safeMax ||
        bMid.length > safeMax) {
      final maxLen = math.max(aMid.length, bMid.length);
      for (var i = 0; i < maxLen && !truncated; i++) {
        final hasA = i < aMid.length;
        final hasB = i < bMid.length;
        if (hasA && hasB && aMid[i] == bMid[i]) {
          emit(DiffLineKind.context, aMid[i]);
        } else {
          if (hasA) emit(DiffLineKind.delete, aMid[i]);
          if (!truncated && hasB) emit(DiffLineKind.add, bMid[i]);
        }
      }
    } else {
      _emitLcsDiff(aMid, bMid, emit);
    }
  }
  if (!truncated) {
    for (var i = a.length - suffix; i < a.length; i++) {
      if (!emit(DiffLineKind.context, a[i])) break;
    }
  }
  if (!truncated) return List<DiffLine>.unmodifiable(lines);
  final result = List<DiffLine>.from(lines);
  if (result.length >= safeMax) result.removeLast();
  result.add(
    const DiffLine(kind: DiffLineKind.context, text: '…', isMarker: true),
  );
  return List<DiffLine>.unmodifiable(result);
}

void _emitLcsDiff(
  List<String> a,
  List<String> b,
  bool Function(DiffLineKind kind, String text) emit,
) {
  final n = a.length;
  final m = b.length;
  final width = m + 1;
  final dp = List<int>.filled((n + 1) * width, 0);
  for (var i = n - 1; i >= 0; i--) {
    final row = i * width;
    final nextRow = (i + 1) * width;
    for (var j = m - 1; j >= 0; j--) {
      if (a[i] == b[j]) {
        dp[row + j] = dp[nextRow + j + 1] + 1;
      } else {
        final down = dp[nextRow + j];
        final right = dp[row + j + 1];
        dp[row + j] = down >= right ? down : right;
      }
    }
  }
  var i = 0;
  var j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && a[i] == b[j]) {
      if (!emit(DiffLineKind.context, a[i])) return;
      i++;
      j++;
    } else if (i < n &&
        (j >= m || dp[(i + 1) * width + j] >= dp[i * width + j + 1])) {
      if (!emit(DiffLineKind.delete, a[i])) return;
      i++;
    } else {
      if (!emit(DiffLineKind.add, b[j])) return;
      j++;
    }
  }
}

enum _PreviewView { diff, before, after }

/// 文件差异预览页：差异 / 修改前 / 修改后三视图 + 当前文件入口。
class FileDiffPreviewPage extends StatefulWidget {
  const FileDiffPreviewPage({
    super.key,
    required this.dataSource,
    required this.sessionId,
    required this.turnNumber,
    required this.change,
    this.hostId,
    this.onPreviewCurrentFile,
  });

  final FileHistoryDataSource dataSource;
  final String sessionId;
  final int turnNumber;
  final FileHistoryChangeItem change;
  final String? hostId;
  final Future<void> Function()? onPreviewCurrentFile;

  @override
  State<FileDiffPreviewPage> createState() => _FileDiffPreviewPageState();
}

class _FileDiffPreviewPageState extends State<FileDiffPreviewPage> {
  bool _loading = true;
  Object? _error;
  FileHistoryContent? _startContent;
  FileHistoryContent? _endContent;
  _PreviewView _view = _PreviewView.diff;

  bool get _nonTextChange =>
      widget.change.isBinary ||
      widget.change.isOversize ||
      (_startContent?.isBinary ?? false) ||
      (_endContent?.isBinary ?? false);

  @override
  void initState() {
    super.initState();
    if (widget.change.isBinary || widget.change.isOversize) {
      _loading = false;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait<FileHistoryContent?>(
        <Future<FileHistoryContent?>>[
          widget.dataSource.fetchContent(
            sessionId: widget.sessionId,
            turnNumber: widget.turnNumber,
            path: widget.change.path,
            phase: 'start',
          ),
          widget.dataSource.fetchContent(
            sessionId: widget.sessionId,
            turnNumber: widget.turnNumber,
            path: widget.change.path,
            phase: 'end',
          ),
        ],
      );
      if (!mounted) return;
      setState(() {
        _startContent = results[0];
        _endContent = results[1];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  String _fileName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isEmpty || parts.last.isEmpty ? path : parts.last;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 4),
                  child: Row(
                    children: [
                      MuseBackButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _fileName(widget.change.path),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: tokens.fontLg,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildInfoRow(context, tokens, l10n),
                Expanded(child: _buildBody(context, tokens, l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final change = widget.change;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 12, 8),
      child: Row(
        children: [
          _StatusCapsule(status: change.status),
          const SizedBox(width: 8),
          if (!change.isBinary && !change.isOversize) ...[
            if (change.additions > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  '+${change.additions}',
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: tokens.success,
                  ),
                ),
              ),
            if (change.deletions > 0)
              Text(
                '-${change.deletions}',
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: FontWeight.w600,
                  color: tokens.danger,
                ),
              ),
          ],
          const Spacer(),
          if (widget.onPreviewCurrentFile != null)
            TextButton(
              key: const Key('file-diff-view-current'),
              onPressed: () {
                final callback = widget.onPreviewCurrentFile;
                if (callback != null) unawaited(callback());
              },
              child: Text(
                l10n.sessionDiffViewCurrent,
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

  Widget _buildBody(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    if (_loading) {
      return Center(
        key: const Key('file-diff-loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: tokens.brand,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.sessionDiffLoading,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        key: const Key('file-diff-error'),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(
            color: tokens.bgElevated,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide.none,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 28,
                color: tokens.textSecondary,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.sessionDiffLoadFailed,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('file-diff-retry'),
                onPressed: () => unawaited(_load()),
                child: Text(l10n.commonRetry),
              ),
            ],
          ),
        ),
      );
    }
    if (_nonTextChange) {
      final oversizeOnly = !widget.change.isBinary && widget.change.isOversize;
      return Center(
        key: const Key('file-diff-unsupported'),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(18),
          decoration: ShapeDecoration(
            color: tokens.bgElevated,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide.none,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.insert_drive_file_outlined,
                size: 28,
                color: tokens.textSecondary,
              ),
              const SizedBox(height: 10),
              Text(
                oversizeOnly
                    ? l10n.sessionDiffOversizeNotice
                    : l10n.sessionDiffBinaryNotice,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  color: tokens.textPrimary,
                ),
              ),
              if (widget.onPreviewCurrentFile != null) ...[
                const SizedBox(height: 10),
                TextButton(
                  key: const Key('file-diff-unsupported-current'),
                  onPressed: () {
                    final callback = widget.onPreviewCurrentFile;
                    if (callback != null) unawaited(callback());
                  },
                  child: Text(
                    l10n.sessionDiffViewCurrent,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w600,
                      color: tokens.brand,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: [
          _buildSegmented(tokens, l10n),
          const SizedBox(height: 10),
          Expanded(child: _buildActiveView(context, tokens, l10n)),
        ],
      ),
    );
  }

  Widget _buildSegmented(KimiTokens tokens, AppLocalizations l10n) {
    Widget segment(Key key, String label, _PreviewView view) {
      final selected = _view == view;
      return Expanded(
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _view = view),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: ShapeDecoration(
              color: selected ? tokens.bgElevated : Colors.transparent,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide.none,
              ),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? tokens.textPrimary : tokens.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: tokens.bgSurface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide.none,
        ),
      ),
      child: Row(
        children: [
          segment(
            const Key('file-diff-tab-diff'),
            l10n.sessionDiffTitle,
            _PreviewView.diff,
          ),
          segment(
            const Key('file-diff-tab-before'),
            l10n.sessionDiffBefore,
            _PreviewView.before,
          ),
          segment(
            const Key('file-diff-tab-after'),
            l10n.sessionDiffAfter,
            _PreviewView.after,
          ),
        ],
      ),
    );
  }

  Widget _buildActiveView(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    switch (_view) {
      case _PreviewView.diff:
        return _buildDiffView(tokens, l10n);
      case _PreviewView.before:
        return _buildSourceView(
          tokens,
          l10n,
          content: _startContent?.content ?? '',
          emptyKey: const Key('file-diff-before-empty'),
          textKey: const Key('file-diff-before-content'),
        );
      case _PreviewView.after:
        return _buildSourceView(
          tokens,
          l10n,
          content: _endContent?.content ?? '',
          emptyKey: const Key('file-diff-after-empty'),
          textKey: const Key('file-diff-after-content'),
        );
    }
  }

  Widget _buildDiffView(KimiTokens tokens, AppLocalizations l10n) {
    final lines = computeLineDiff(
      _startContent?.content ?? '',
      _endContent?.content ?? '',
    );
    if (lines.isEmpty) {
      return Center(
        child: Text(
          l10n.sessionChangesNoContent,
          style: TextStyle(fontSize: tokens.fontSm, color: tokens.textTertiary),
        ),
      );
    }
    return Container(
      key: const Key('file-diff-lines'),
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide.none,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minWidth = constraints.maxWidth;
          return SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: minWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < lines.length; i++)
                      _buildDiffLine(
                        tokens,
                        l10n,
                        lines[i],
                        i,
                        lines.length,
                        minWidth,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDiffLine(
    KimiTokens tokens,
    AppLocalizations l10n,
    DiffLine line,
    int index,
    int totalLines,
    double minWidth,
  ) {
    if (line.isMarker) {
      return ConstrainedBox(
        key: ValueKey('diff-line-$index'),
        constraints: BoxConstraints(minWidth: minWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            l10n.sessionDiffTruncated(totalLines - 1),
            style: TextStyle(
              fontSize: tokens.fontXs,
              color: tokens.textTertiary,
              fontFamilyFallback: kimiFontFallback,
            ),
          ),
        ),
      );
    }
    final Color background;
    final String prefix;
    switch (line.kind) {
      case DiffLineKind.add:
        background = const Color(0x142EA043);
        prefix = '+';
      case DiffLineKind.delete:
        background = const Color(0x14F85149);
        prefix = '-';
      case DiffLineKind.context:
        background = Colors.transparent;
        prefix = ' ';
    }
    return ConstrainedBox(
      key: ValueKey('diff-line-$index'),
      constraints: BoxConstraints(minWidth: minWidth),
      child: Container(
        color: background,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Text(
          '$prefix${line.text}',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: kimiMonoFontFallback,
            fontSize: tokens.fontSm,
            height: 1.5,
            color: tokens.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildSourceView(
    KimiTokens tokens,
    AppLocalizations l10n, {
    required String content,
    required Key emptyKey,
    required Key textKey,
  }) {
    if (content.isEmpty) {
      return Center(
        key: emptyKey,
        child: Text(
          l10n.sessionChangesNoContent,
          style: TextStyle(fontSize: tokens.fontSm, color: tokens.textTertiary),
        ),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide.none,
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            content,
            key: textKey,
            softWrap: false,
            style: TextStyle(
              fontFamily: 'monospace',
              fontFamilyFallback: kimiMonoFontFallback,
              fontSize: tokens.fontSm,
              height: 1.5,
              color: tokens.textPrimary,
            ),
          ),
        ),
      ),
    );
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
          fontSize: tokens.fontXs,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
