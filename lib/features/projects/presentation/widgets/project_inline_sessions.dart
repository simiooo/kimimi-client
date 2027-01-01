import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/app_providers.dart';
import '../../../../app/theme/kimi_theme.dart';
import '../../../../app/ui/kimimi_ui_kit.dart';
import '../../../../l10n/l10n.dart';
import '../../../sessions/application/sessions_providers.dart';
import '../../../sessions/domain/session_models.dart';
import '../../../sessions/presentation/kimi_lucide_icons.dart';
import '../../../sessions/presentation/session_options_sheet.dart';
import '../../domain/project_models.dart';
import '../animated_reorder_item.dart';
import 'projects_feedback.dart';

/// 项目卡片内联会话区默认展示的最大条数（按最近活跃排序后取前 N 条）。
const int kProjectInlinePreviewLimit = 10;

/// 展开面板内的内联会话列表（取最近活跃前 [kProjectInlinePreviewLimit] 条、
/// 过滤已归档、容错未注入数据源）。
class ProjectInlineSessions extends ConsumerStatefulWidget {
  const ProjectInlineSessions({
    super.key,
    this.refreshTick = 0,
    required this.workspaceId,
    required this.project,
    required this.onOpenSession,
    required this.onOpenProject,
  });

  final int refreshTick;
  final String workspaceId;
  final ProjectItem project;
  final void Function(String sessionId, ProjectItem project, String? title)?
  onOpenSession;
  final ValueChanged<ProjectItem> onOpenProject;

  @override
  ConsumerState<ProjectInlineSessions> createState() =>
      _ProjectInlineSessionsState();
}

class _ProjectInlineSessionsState extends ConsumerState<ProjectInlineSessions>
    with AutomaticKeepAliveClientMixin {
  bool _started = false;
  bool _unavailable = false;
  List<SessionListItem>? _previewSource;
  List<SessionListItem>? _previewItems;

  @override
  bool get wantKeepAlive => true;

  String get _hostId => widget.project.hostId.trim();

  bool get _hasHost => _hostId.isNotEmpty;

  SessionListState _watchState() {
    if (_hasHost) {
      return ref.watch(
        sessionListForHostProvider((
          hostId: _hostId,
          workspaceId: widget.workspaceId,
        )),
      );
    }
    return ref.watch(sessionListProvider(widget.workspaceId));
  }

  SessionListState _readState() {
    if (_hasHost) {
      return ref.read(
        sessionListForHostProvider((
          hostId: _hostId,
          workspaceId: widget.workspaceId,
        )),
      );
    }
    return ref.read(sessionListProvider(widget.workspaceId));
  }

  SessionListController _controller() {
    if (_hasHost) {
      return ref.read(
        sessionListForHostProvider((
          hostId: _hostId,
          workspaceId: widget.workspaceId,
        )).notifier,
      );
    }
    return ref.read(sessionListProvider(widget.workspaceId).notifier);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      unawaited(_ensureLoaded());
    });
  }

  @override
  void didUpdateWidget(covariant ProjectInlineSessions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshTick != oldWidget.refreshTick && _started) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_started) return;
        unawaited(_refreshInlineSessions());
      });
    }
  }

  Future<void> _refreshInlineSessions() async {
    try {
      await _controller().refresh(silent: true);
    } catch (_) {}
  }

  Future<void> _ensureLoaded() async {
    try {
      await _controller().ensureLoaded();
    } catch (_) {
      if (!mounted) return;
      setState(() => _unavailable = true);
    }
  }

  Future<void> _retry() async {
    if (!mounted) return;
    setState(() => _unavailable = false);
    try {
      await _controller().refresh(silent: false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _unavailable = true);
    }
  }

  /// 按输入列表身份缓存预排序的前 N 条，无关 rebuild 不重复排序。
  List<SessionListItem> _previewSessions(List<SessionListItem> source) {
    if (identical(source, _previewSource)) return _previewItems!;
    final sorted = sortSessionsByActivity(
      source.where((item) => !item.isArchived).toList(growable: false),
    ).take(kProjectInlinePreviewLimit).toList(growable: false);
    _previewSource = source;
    _previewItems = sorted;
    return sorted;
  }

  SessionListItem _lookup(SessionListItem fallback) {
    final items = _readState().items;
    for (final item in items) {
      if (item.id == fallback.id) return item;
    }
    return fallback;
  }

  void _openRow(SessionListItem session) {
    try {
      _controller().markRead(session.id);
    } catch (_) {
      // 未注入数据源时忽略已读上报失败。
    }
    final onOpenSession = widget.onOpenSession;
    if (onOpenSession != null) {
      onOpenSession(session.id, widget.project, session.displayTitle);
    } else {
      widget.onOpenProject(widget.project);
    }
  }

  SessionCommandPort? _portOrNull() {
    try {
      if (_hasHost) return ref.read(commandPortForHostProvider(_hostId));
      return ref.read(sessionCommandPortProvider);
    } catch (_) {
      return null;
    }
  }

  Future<void> _openSessionOptions(SessionListItem session) async {
    final current = _lookup(session);
    await showSessionOptionsSheet(
      context,
      session: current,
      callbacks: SessionOptionsCallbacks(
        onPin: () => unawaited(_togglePin(current)),
        onRename: () => unawaited(_renameSession(current)),
        onFork: () => unawaited(_forkSession(current)),
        onSideChat: () => _openRow(current),
        onArchive: () => unawaited(_setArchived(current, archived: true)),
        onRestore: () => unawaited(_setArchived(current, archived: false)),
        onDelete: () => unawaited(_deleteSession(current)),
      ),
    );
  }

  Future<void> _togglePin(SessionListItem session) async {
    final l10n = L10n.of(context);
    final port = _portOrNull();
    if (port == null) {
      showProjectsSnack(context, l10n.museProjectsSessionsLoadFailed);
      return;
    }
    final notifier = _controller();
    final nextPinned = !session.pinned;
    notifier.replaceItem(session.copyWith(pinned: nextPinned));
    try {
      await port.setPin(sessionId: session.id, pinned: nextPinned);
    } catch (error) {
      if (!mounted) return;
      notifier.replaceItem(session);
      showProjectsSnack(context, l10n.sessPinFailed(sessionErrorText(error)));
    }
  }

  Future<void> _renameSession(SessionListItem session) async {
    final l10n = L10n.of(context);
    final port = _portOrNull();
    if (port == null) {
      showProjectsSnack(context, l10n.museProjectsSessionsLoadFailed);
      return;
    }
    final newTitle = await showRenameSessionDialog(
      context,
      session: session,
      commandPort: port,
    );
    if (!mounted || newTitle == null) return;
    final latest = _lookup(session);
    _controller().replaceItem(latest.copyWith(title: newTitle));
  }

  Future<void> _forkSession(SessionListItem session) async {
    final l10n = L10n.of(context);
    final port = _portOrNull();
    if (port == null) {
      showProjectsSnack(context, l10n.museProjectsSessionsLoadFailed);
      return;
    }
    final result = await showForkSessionDialog(
      context,
      session: session,
      commandPort: port,
    );
    if (!mounted || result == null) return;
    try {
      await _controller().refresh();
    } catch (_) {
      // 刷新失败时保留当前列表。
    }
  }

  Future<void> _setArchived(
    SessionListItem session, {
    required bool archived,
  }) async {
    final l10n = L10n.of(context);
    final port = _portOrNull();
    if (port == null) {
      showProjectsSnack(context, l10n.museProjectsSessionsLoadFailed);
      return;
    }
    try {
      if (archived) {
        await port.archiveSession(session.id);
      } else {
        await port.restoreSession(session.id);
      }
    } catch (error) {
      if (!mounted) return;
      showProjectsSnack(
        context,
        archived
            ? l10n.sessArchiveFailed(sessionErrorText(error))
            : l10n.sessRestoreFailed(sessionErrorText(error)),
      );
      return;
    }
    if (!mounted) return;
    _controller().replaceItem(session.copyWith(isArchived: archived));
    showProjectsSnack(
      context,
      archived ? l10n.sessArchived : l10n.sessRestored,
    );
  }

  Future<void> _deleteSession(SessionListItem session) async {
    final l10n = L10n.of(context);
    final confirmed = await showDeleteSessionConfirmDialog(
      context,
      sessionTitle: session.displayTitle,
    );
    if (!mounted || confirmed != true) return;
    final port = _portOrNull();
    if (port == null) {
      showProjectsSnack(context, l10n.museProjectsSessionsLoadFailed);
      return;
    }
    try {
      await port.deleteSession(session.id);
    } catch (error) {
      if (!mounted) return;
      showProjectsSnack(
        context,
        l10n.sessDeleteFailed(sessionErrorText(error)),
      );
      return;
    }
    if (!mounted) return;
    _controller().removeItem(session.id);
    showProjectsSnack(context, l10n.sessDeleted);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = _watchState();
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final visible = _previewSessions(state.items);
    final animateSessions =
        state.hasLoadedOnce && (ModalRoute.of(context)?.isCurrent ?? true);
    final sessionOrderToken = visible.map((s) => s.id).join('|');

    final hasError = state.errorMessage != null || _unavailable;
    if (visible.isEmpty && hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.museProjectsSessionsLoadFailed,
                key: ValueKey('project-sessions-error-${widget.workspaceId}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
            ),
            TextButton(
              key: ValueKey('project-sessions-retry-${widget.workspaceId}'),
              onPressed: _retry,
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }
    if (visible.isEmpty && state.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              key: ValueKey('project-sessions-loading-${widget.workspaceId}'),
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }
    if (visible.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Text(
          l10n.sessEmpty,
          key: ValueKey('project-sessions-empty-${widget.workspaceId}'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: tokens.fontSm, color: tokens.textTertiary),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final session in visible)
          KeyedSubtree(
            key: ValueKey('reorder-session-${session.id}'),
            child: AnimatedReorderItem(
              animateMovement: animateSessions,
              orderToken: sessionOrderToken,
              child: _buildSessionRow(context, session, tokens, l10n),
            ),
          ),
      ],
    );
  }

  Widget _buildSessionRow(
    BuildContext context,
    SessionListItem session,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final elapsed = formatRelativeElapsed(session.updatedAtMs, l10n);
    return InkWell(
      key: ValueKey('project-session-row-${session.id}'),
      onTap: () => _openRow(session),
      onLongPress: () => _openSessionOptions(session),
      child: Padding(
        padding: const EdgeInsets.only(left: 34, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  session.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
            if (session.isRunning)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    key: ValueKey('project-session-loading-${session.id}'),
                    strokeWidth: 2,
                  ),
                ),
              ),
            if (elapsed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  elapsed,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
              ),
            IconButton(
              key: ValueKey('project-session-options-${session.id}'),
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(KimiLucideIcons.moreHorizontal, size: 20),
              onPressed: () => _openSessionOptions(session),
            ),
          ],
        ),
      ),
    );
  }
}
