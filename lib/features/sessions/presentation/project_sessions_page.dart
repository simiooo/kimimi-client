import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'kimi_lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../../../app/ui/muse_ui.dart';
import '../application/sessions_providers.dart';
import '../domain/session_ids.dart';
import '../domain/session_models.dart';
import 'session_options_sheet.dart';
import 'session_row.dart';

/// 某项目下的会话列表页（`workspaceId` 为空串时可作为「全部会话」聚合页）。
class ProjectSessionsPage extends ConsumerStatefulWidget {
  const ProjectSessionsPage({
    super.key,
    required this.workspaceId,
    this.projectName,
    this.projectRoot,
    required this.onOpenSession,
    required this.onCreateDraftSession,
    this.onOpenSideChat,
    this.onForkRequested,
    this.onForkCreated,
  });

  final String workspaceId;

  /// AppBar 主标题（项目名）；为空时显示「会话」。
  final String? projectName;

  /// AppBar 副标题（项目 root 小字）。
  final String? projectRoot;

  /// 点击会话行进入会话详情。
  final ValueChanged<String> onOpenSession;

  /// 点击「新建会话」：只把本地生成的 `draft_ulid` 交给路由层进入草稿详情，
  /// 绝不在此时调用 `POST /sessions`。
  final void Function(String draftUlid, String workspaceId)
  onCreateDraftSession;

  /// 点击 Options 的 Side Chat 回调（为空时回退为打开会话详情）。
  final ValueChanged<SessionListItem>? onOpenSideChat;

  /// 上层接管 Fork 请求（优先于内置 `SessionCommandPort.forkSession`）。
  final void Function(SessionListItem session, ForkMode mode)? onForkRequested;

  /// 内置 Fork 成功后跳转新会话回调。
  final ValueChanged<ForkResult>? onForkCreated;

  @override
  ConsumerState<ProjectSessionsPage> createState() =>
      _ProjectSessionsPageState();
}

class _ProjectSessionsPageState extends ConsumerState<ProjectSessionsPage> {
  final TextEditingController _searchController = TextEditingController();
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(sessionListProvider(widget.workspaceId).notifier).ensureLoaded();
    });
  }

  @override
  void didUpdateWidget(covariant ProjectSessionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(sessionListProvider(widget.workspaceId).notifier)
            .ensureLoaded();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  SessionListItem _lookup(SessionListItem fallback) {
    final items = ref.read(sessionListProvider(widget.workspaceId)).items;
    for (final item in items) {
      if (item.id == fallback.id) return item;
    }
    return fallback;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showSnackWithAction(
    String message, {
    required String actionLabel,
    required Future<void> Function() onAction,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: actionLabel,
            onPressed: () {
              unawaited(onAction());
            },
          ),
        ),
      );
  }

  void _startNewDraft() {
    final draftUlid = generateDraftUlid();
    widget.onCreateDraftSession(draftUlid, widget.workspaceId);
  }

  void _handleOpenSession(SessionListItem session) {
    ref
        .read(sessionListProvider(widget.workspaceId).notifier)
        .markRead(session.id);
    widget.onOpenSession(session.id);
  }

  Future<void> _openOptions(SessionListItem session) async {
    final current = _lookup(session);
    await showSessionOptionsSheet(
      context,
      session: current,
      callbacks: SessionOptionsCallbacks(
        onPin: () => unawaited(_togglePin(current)),
        onRename: () => unawaited(_renameSession(current)),
        onFork: () => unawaited(_forkSession(current)),
        onSideChat: () => _openSideChat(current),
        onArchive: () => unawaited(_archiveOrRestore(current)),
        onRestore: () => unawaited(_archiveOrRestore(current)),
        onDelete: () => unawaited(_confirmAndDelete(current)),
      ),
    );
  }

  Future<void> _togglePin(SessionListItem session) async {
    final current = _lookup(session);
    final notifier = ref.read(sessionListProvider(widget.workspaceId).notifier);
    final newPinned = !current.pinned;
    notifier.replaceItem(current.copyWith(pinned: newPinned));
    try {
      await ref
          .read(sessionCommandPortProvider)
          .setPin(sessionId: current.id, pinned: newPinned);
    } catch (error) {
      if (!mounted) return;
      notifier.replaceItem(current);
      _showSnack(L10n.of(context).sessPinFailed(sessionErrorText(error)));
    }
  }

  Future<void> _renameSession(SessionListItem session) async {
    final current = _lookup(session);
    final port = ref.read(sessionCommandPortProvider);
    final newTitle = await showRenameSessionDialog(
      context,
      session: current,
      commandPort: port,
    );
    if (!mounted || newTitle == null) return;
    final latest = _lookup(current);
    ref
        .read(sessionListProvider(widget.workspaceId).notifier)
        .replaceItem(latest.copyWith(title: newTitle));
  }

  Future<void> _forkSession(SessionListItem session) async {
    final current = _lookup(session);
    final onForkRequested = widget.onForkRequested;
    final result = await showForkSessionDialog(
      context,
      session: current,
      commandPort: onForkRequested == null
          ? ref.read(sessionCommandPortProvider)
          : null,
      onForkRequested: onForkRequested == null
          ? null
          : (mode) async => onForkRequested(current, mode),
    );
    if (!mounted || result == null) return;
    widget.onForkCreated?.call(result);
    unawaited(
      ref.read(sessionListProvider(widget.workspaceId).notifier).refresh(),
    );
  }

  void _openSideChat(SessionListItem session) {
    final current = _lookup(session);
    final callback = widget.onOpenSideChat;
    if (callback != null) {
      callback(current);
      return;
    }
    widget.onOpenSession(current.id);
  }

  Future<void> _archiveOrRestore(SessionListItem session) async {
    final current = _lookup(session);
    final port = ref.read(sessionCommandPortProvider);
    final provider = sessionListProvider(widget.workspaceId);
    final notifier = ref.read(provider.notifier);
    if (current.isArchived) {
      try {
        await port.restoreSession(current.id);
      } catch (error) {
        if (mounted) {
          _showSnack(
            L10n.of(context).sessRestoreFailed(sessionErrorText(error)),
          );
        }
        return;
      }
      if (!mounted) return;
      notifier.replaceItem(current.copyWith(isArchived: false));
      _showSnack(L10n.of(context).sessRestored);
      return;
    }
    try {
      await port.archiveSession(current.id);
    } catch (error) {
      if (mounted) {
        _showSnack(L10n.of(context).sessArchiveFailed(sessionErrorText(error)));
      }
      return;
    }
    if (!mounted) return;
    notifier.replaceItem(current.copyWith(isArchived: true));
    _showSnackWithAction(
      L10n.of(context).sessArchived,
      actionLabel: L10n.of(context).sessUndo,
      onAction: () async {
        try {
          await port.restoreSession(current.id);
          if (!mounted) return;
          ref
              .read(provider.notifier)
              .replaceItem(current.copyWith(isArchived: false));
          _showSnack(L10n.of(context).sessRestored);
        } catch (error) {
          if (mounted) {
            _showSnack(
              L10n.of(context).sessRestoreFailed(sessionErrorText(error)),
            );
          }
        }
      },
    );
  }

  Future<void> _confirmAndDelete(SessionListItem session) async {
    final current = _lookup(session);
    final confirmed = await showDeleteSessionConfirmDialog(
      context,
      sessionTitle: current.displayTitle,
    );
    if (!mounted || confirmed != true) return;
    final notifier = ref.read(sessionListProvider(widget.workspaceId).notifier);
    try {
      await ref.read(sessionCommandPortProvider).deleteSession(current.id);
      if (!mounted) return;
      notifier.removeItem(current.id);
      _showSnack(L10n.of(context).sessDeleted);
    } catch (error) {
      if (mounted) {
        _showSnack(L10n.of(context).sessDeleteFailed(sessionErrorText(error)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = sessionListProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final l10n = L10n.of(context);
    return MuseScaffold(
      headerActions: [
        MusePlainIconButton(
          key: const Key('toggle-search-button'),
          tooltip: _searchOpen ? l10n.sessCloseSearch : l10n.sessSearchSessions,
          icon: _searchOpen ? KimiLucideIcons.x : KimiLucideIcons.search,
          onPressed: () {
            setState(() => _searchOpen = !_searchOpen);
            if (!_searchOpen) {
              _searchController.clear();
              notifier.applySearchImmediately('');
            }
          },
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-session-draft-button'),
        onPressed: _startNewDraft,
        icon: const Icon(KimiLucideIcons.plus, size: 20),
        label: Text(l10n.sessNewSession),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                shape: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.projectName?.trim().isNotEmpty == true
                            ? widget.projectName!.trim()
                            : l10n.sessPageTitle,
                        key: const Key('project-sessions-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      if ((widget.projectRoot ?? '').trim().isNotEmpty)
                        Text(
                          widget.projectRoot!.trim(),
                          key: const Key('project-sessions-root'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                key: const Key('session-search-field'),
                controller: _searchController,
                autofocus: true,
                onChanged: notifier.setSearchQuery,
                decoration: InputDecoration(
                  hintText: l10n.sessSearchHint,
                  prefixIcon: const Icon(KimiLucideIcons.search, size: 18),
                  isDense: true,
                ),
              ),
            ),
          _buildFilterChips(state.filter, notifier),
          if (state.isRefreshing)
            const LinearProgressIndicator(
              key: Key('sessions-refresh-indicator'),
              minHeight: 2,
            ),
          if (state.errorMessage != null && state.items.isNotEmpty)
            Container(
              key: const Key('sessions-stale-banner'),
              width: double.infinity,
              color: const Color(0xFFFFF4CE),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.sessRefreshFailed(state.errorMessage ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    key: const Key('sessions-stale-retry-button'),
                    onPressed: () => notifier.refresh(silent: false),
                    child: Text(l10n.commonRetry),
                  ),
                ],
              ),
            ),
          Expanded(child: _buildContent(state, notifier)),
        ],
      ),
    );
  }

  Widget _buildFilterChips(SessionFilter active, SessionListNotifier notifier) {
    final l10n = L10n.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          for (final filter in SessionFilter.values) ...[
            ChoiceChip(
              key: ValueKey('session-filter-${filter.name}'),
              label: Text(filter.label(l10n)),
              selected: active == filter,
              onSelected: (_) => notifier.setFilter(filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(SessionListState state, SessionListNotifier notifier) {
    final l10n = L10n.of(context);
    if (!state.hasLoadedOnce || (state.isLoading && state.items.isEmpty)) {
      return const _SessionsSkeleton();
    }
    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: TextButton(
          key: const Key('sessions-retry-button'),
          onPressed: () => notifier.refresh(silent: false),
          child: Text(l10n.sessLoadFailedRetry),
        ),
      );
    }
    final visible = state.visibleItems;
    if (visible.isEmpty) {
      final filtered =
          state.items.isNotEmpty ||
          state.searchQuery.trim().isNotEmpty ||
          state.filter != SessionFilter.all;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            filtered ? l10n.sessNoMatch : l10n.sessEmpty,
            key: Key(filtered ? 'sessions-no-match' : 'sessions-empty'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    final itemCount = visible.length + (state.hasMore ? 1 : 0);
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 200 &&
            state.hasMore &&
            !state.isLoadingMore) {
          Future<void>.microtask(notifier.loadMore);
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        child: ListView.builder(
          key: const Key('sessions-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 96),
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (index >= visible.length) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: state.isLoadingMore
                      ? Text(l10n.commonLoading)
                      : TextButton(
                          key: const Key('load-more-button'),
                          onPressed: notifier.loadMore,
                          child: Text(l10n.sessLoadMore),
                        ),
                ),
              );
            }
            final session = visible[index];
            return SessionRow(
              key: ValueKey('session-${session.id}'),
              session: session,
              onTap: () => _handleOpenSession(session),
              onOptions: () => _openOptions(session),
              onToggleArchive: () => _archiveOrRestore(session),
              onDelete: () => _confirmAndDelete(session),
            );
          },
        ),
      ),
    );
  }
}

class _SessionsSkeleton extends StatelessWidget {
  const _SessionsSkeleton();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface
        .withValues(alpha: 0.08);
    return ListView(
      key: const Key('sessions-skeleton'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      children: [
        for (var i = 0; i < 7; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: i.isEven ? 0.55 : 0.4,
                        child: Container(
                          height: 14,
                          decoration: BoxDecoration(
                            color: base,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: 0.8,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: base,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: base,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
