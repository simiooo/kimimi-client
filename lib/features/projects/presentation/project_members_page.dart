import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/host_scoped_providers.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../app/ui/spring_segmented.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../domain/project_models.dart';

/// 成员页初始 Tab。
enum ProjectMembersTab { members, joinRequests }

String _memberErrorText(Object error) {
  if (error is ProjectsApiException && error.isLastOwner) {
    return L10n.current.projErrorLastOwner;
  }
  return projectsErrorText(error);
}

String _formatRequestTime(int createdAtMs) {
  if (createdAtMs <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} '
      '${two(date.hour)}:${two(date.minute)}';
}

/// 添加成员对话框：输入用户 ID 与角色。
class AddProjectMemberDialog extends StatefulWidget {
  const AddProjectMemberDialog({super.key});

  @override
  State<AddProjectMemberDialog> createState() => _AddProjectMemberDialogState();
}

class _AddProjectMemberDialogState extends State<AddProjectMemberDialog> {
  final TextEditingController _userIdController = TextEditingController();
  String _role = 'viewer';
  String? _errorText;

  @override
  void dispose() {
    _userIdController.dispose();
    super.dispose();
  }

  void _confirm() {
    final userId = _userIdController.text.trim();
    if (userId.isEmpty) {
      setState(() => _errorText = L10n.of(context).projAddMemberUserIdRequired);
      return;
    }
    Navigator.of(context).pop((userId: userId, role: _role));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AlertDialog(
      title: Text(l10n.projAddMember),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('add-member-userid-field'),
            controller: _userIdController,
            autofocus: true,
            decoration: InputDecoration(labelText: l10n.projUserIdLabel),
            onSubmitted: (_) => _confirm(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('add-member-role-field'),
            initialValue: _role,
            decoration: InputDecoration(labelText: l10n.projRoleLabel),
            items: [
              DropdownMenuItem(
                value: 'viewer',
                child: Text(l10n.projRoleViewer),
              ),
              DropdownMenuItem(
                value: 'editor',
                child: Text(l10n.projRoleEditor),
              ),
              DropdownMenuItem(value: 'owner', child: Text(l10n.projRoleOwner)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _role = value);
            },
          ),
          if (_errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _errorText!,
                key: const Key('add-member-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('add-member-cancel-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('add-member-confirm-button'),
          onPressed: _confirm,
          child: Text(l10n.projAdd),
        ),
      ],
    );
  }
}

/// 项目成员与加入申请页（两个 Tab）。
///
/// 成员角色调整与移除都先在本地暂存，底部出现「保存 N 项更改」浮动条后一次
/// 批量提交；本地先校验至少保留一位所有者，不满足时禁止保存并提示。
class ProjectMembersPage extends ConsumerStatefulWidget {
  const ProjectMembersPage({
    super.key,
    required this.project,
    this.initialTab = ProjectMembersTab.members,
    this.currentUserId,
    this.canManage,
    this.hostId,
  });

  final ProjectItem project;
  final ProjectMembersTab initialTab;
  final String? currentUserId;

  /// 目标电脑 hostId；为空时回退项目自身 hostId 或全局单数据源。
  final String? hostId;

  /// 是否可管理成员；默认仅项目 owner / admin 可管理。
  final bool? canManage;

  @override
  ConsumerState<ProjectMembersPage> createState() => _ProjectMembersPageState();
}

class _ProjectMembersPageState extends ConsumerState<ProjectMembersPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _tabIndex = 0;
  List<ProjectMemberItem> _serverMembers = const <ProjectMemberItem>[];
  List<JoinRequestItem> _requests = const <JoinRequestItem>[];
  final Map<String, String> _pendingRoles = <String, String>{};
  final Set<String> _pendingRemovals = <String>{};
  final Set<String> _decidingRequestIds = <String>{};

  bool _membersLoading = true;
  String? _membersError;
  bool _requestsLoading = false;
  String? _requestsError;
  bool _requestsLoaded = false;
  bool _saving = false;

  bool get _canManage => widget.canManage ?? widget.project.isOwnerOrAdmin;

  String get _workspaceId => widget.project.workspaceId;

  String get _hostId {
    final explicit = widget.hostId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    return widget.project.hostId.trim();
  }

  ProjectsDataSource _dataSource() {
    final hostId = _hostId;
    if (hostId.isEmpty) return ref.read(projectsDataSourceProvider);
    return ref.read(projectsDataSourceForHostProvider(hostId));
  }

  List<ProjectMemberItem> get _effectiveMembers {
    final result = <ProjectMemberItem>[];
    for (final member in _serverMembers) {
      if (_pendingRemovals.contains(member.userId)) continue;
      final pendingRole = _pendingRoles[member.userId];
      result.add(
        pendingRole == null ? member : member.copyWith(role: pendingRole),
      );
    }
    return result;
  }

  List<MapEntry<String, String>> get _changedRoles {
    final entries = <MapEntry<String, String>>[];
    for (final entry in _pendingRoles.entries) {
      if (_pendingRemovals.contains(entry.key)) continue;
      final index = _serverMembers.indexWhere((m) => m.userId == entry.key);
      if (index < 0) continue;
      if (_serverMembers[index].role != entry.value) {
        entries.add(entry);
      }
    }
    return entries;
  }

  List<String> get _effectiveRemovals {
    return [
      for (final userId in _pendingRemovals)
        if (_serverMembers.any((m) => m.userId == userId)) userId,
    ];
  }

  int get _pendingCount => _changedRoles.length + _effectiveRemovals.length;

  bool get _hasPending => _pendingCount > 0;

  bool get _hasOwnerRemaining {
    final all = _effectiveMembers;
    return all.any((m) => m.role == 'owner');
  }

  bool get _ownerMissing => _hasPending && !_hasOwnerRemaining;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.index,
    );
    _tabIndex = _tabController.index;
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadMembers();
      if (_canManage) _loadRequests();
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted) return;
    final next = _tabController.index;
    if (next == _tabIndex) return;
    setState(() => _tabIndex = next);
  }

  Future<void> _loadMembers({bool showLoading = true}) async {
    if (!mounted) return;
    if (showLoading) {
      setState(() {
        _membersLoading = true;
        _membersError = null;
      });
    }
    try {
      final members = await _dataSource().listMembers(_workspaceId);
      if (!mounted) return;
      setState(() {
        _serverMembers = members;
        _pendingRoles.clear();
        _pendingRemovals.clear();
        _membersLoading = false;
        _membersError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _membersLoading = false;
        _membersError = _memberErrorText(error);
      });
    }
  }

  Future<void> _loadRequests() async {
    if (!mounted || !_canManage) return;
    setState(() {
      _requestsLoading = true;
      _requestsError = null;
    });
    try {
      final requests = await _dataSource().listJoinRequests(
        _workspaceId,
        status: 'pending',
      );
      if (!mounted) return;
      setState(() {
        _requests = requests.where((r) => r.isPending).toList();
        _requestsLoading = false;
        _requestsError = null;
        _requestsLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _requestsLoading = false;
        _requestsError = _memberErrorText(error);
        _requestsLoaded = true;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _changeRole(ProjectMemberItem member, String newRole) {
    if (_saving) return;
    final index = _serverMembers.indexWhere((m) => m.userId == member.userId);
    if (index < 0) return;
    final serverRole = _serverMembers[index].role;
    setState(() {
      if (newRole == serverRole) {
        _pendingRoles.remove(member.userId);
      } else {
        _pendingRoles[member.userId] = newRole;
      }
    });
  }

  void _removeMember(ProjectMemberItem member) {
    if (_saving) return;
    setState(() {
      _pendingRemovals.add(member.userId);
      _pendingRoles.remove(member.userId);
    });
  }

  void _discardChanges() {
    if (_saving) return;
    setState(() {
      _pendingRoles.clear();
      _pendingRemovals.clear();
    });
  }

  Future<void> _saveChanges() async {
    if (_saving || !_hasPending || _ownerMissing) return;
    setState(() => _saving = true);
    final dataSource = _dataSource();
    final roleChanges = _changedRoles;
    final removals = _effectiveRemovals;
    final failures = <String>[];
    var successCount = 0;

    for (final entry in roleChanges) {
      final original = _serverMembers.firstWhere((m) => m.userId == entry.key);
      try {
        final updated = await dataSource.putMember(
          _workspaceId,
          entry.key,
          entry.value,
        );
        if (!mounted) return;
        final list = List<ProjectMemberItem>.of(_serverMembers);
        final idx = list.indexWhere((m) => m.userId == entry.key);
        if (idx >= 0) {
          list[idx] = updated.copyWith(
            username: updated.username.isEmpty
                ? original.username
                : updated.username,
            displayName: updated.displayName.isEmpty
                ? original.displayName
                : updated.displayName,
          );
          _serverMembers = list;
        }
        _pendingRoles.remove(entry.key);
        successCount++;
      } catch (error) {
        failures.add(_memberErrorText(error));
      }
    }

    for (final userId in removals) {
      try {
        await dataSource.removeMember(_workspaceId, userId);
        if (!mounted) return;
        _serverMembers = _serverMembers
            .where((m) => m.userId != userId)
            .toList(growable: false);
        _pendingRemovals.remove(userId);
        successCount++;
      } catch (error) {
        failures.add(_memberErrorText(error));
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);
    if (failures.isNotEmpty) {
      _showSnack(failures.first);
    } else if (successCount > 0) {
      _showSnack(L10n.of(context).projMembersSaved);
    }
  }

  Future<void> _handleLeaveWithPending() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = L10n.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.projUnsavedTitle),
          content: Text(l10n.projUnsavedBody),
          actions: [
            TextButton(
              key: const ValueKey('keep-editing-button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.projKeepEditing),
            ),
            FilledButton(
              key: const ValueKey('discard-and-leave-button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.projDiscardChanges),
            ),
          ],
        );
      },
      useRootNavigator: true,
    );
    if (!mounted || discard != true) return;
    _discardChanges();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop();
    });
  }

  Future<void> _addMember() async {
    final result = await showDialog<({String userId, String role})>(
      context: context,
      builder: (_) => const AddProjectMemberDialog(),
    );
    if (!mounted || result == null) return;
    final l10n = L10n.of(context);
    try {
      await _dataSource().putMember(_workspaceId, result.userId, result.role);
      if (!mounted) return;
      await _loadMembers(showLoading: false);
      _showSnack(l10n.projMemberAdded);
    } catch (error) {
      if (!mounted) return;
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _approveRequest(JoinRequestItem request) async {
    if (_decidingRequestIds.contains(request.id)) return;
    final l10n = L10n.of(context);
    setState(() => _decidingRequestIds.add(request.id));
    try {
      await _dataSource().approveJoinRequest(request.id);
      if (!mounted) return;
      setState(() {
        _decidingRequestIds.remove(request.id);
        _requests = _requests
            .where((r) => r.id != request.id)
            .toList(growable: false);
      });
      await _loadMembers(showLoading: false);
      _showSnack(l10n.projRequestApproved);
    } catch (error) {
      if (!mounted) return;
      setState(() => _decidingRequestIds.remove(request.id));
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _rejectRequest(JoinRequestItem request) async {
    if (_decidingRequestIds.contains(request.id)) return;
    final l10n = L10n.of(context);
    setState(() => _decidingRequestIds.add(request.id));
    try {
      await _dataSource().rejectJoinRequest(request.id);
      if (!mounted) return;
      setState(() {
        _decidingRequestIds.remove(request.id);
        _requests = _requests
            .where((r) => r.id != request.id)
            .toList(growable: false);
      });
      _showSnack(l10n.projRequestRejected);
    } catch (error) {
      if (!mounted) return;
      setState(() => _decidingRequestIds.remove(request.id));
      _showSnack(_memberErrorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return PopScope(
      canPop: !_hasPending,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleLeaveWithPending();
      },
      child: MuseScaffold(
        bottomNavigationBar: _hasPending
            ? SafeArea(
                top: false,
                child: Container(
                  key: const ValueKey('members-pending-bar'),
                  margin: EdgeInsets.fromLTRB(
                    tokens.space4,
                    tokens.space2,
                    tokens.space4,
                    tokens.space3,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.space4,
                    vertical: tokens.space3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgElevated,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Row(
                    children: [
                      TextButton(
                        key: const ValueKey('discard-members-button'),
                        onPressed: _saving ? null : _discardChanges,
                        child: Text(l10n.projUndo),
                      ),
                      SizedBox(width: tokens.space2),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('save-members-button'),
                          onPressed: (_saving || _ownerMissing)
                              ? null
                              : _saveChanges,
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(l10n.projSaveChanges(_pendingCount)),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    widget.project.displayName.isEmpty
                        ? l10n.projMembersTitle
                        : l10n.projProjectMembersTitle(
                            widget.project.displayName,
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SpringSegmented<int>(
                    height: 42,
                    options: <SegmentOption<int>>[
                      SegmentOption<int>(
                        value: 0,
                        key: const Key('members-tab'),
                        label: l10n.projMembersTitle,
                      ),
                      SegmentOption<int>(
                        value: 1,
                        key: const Key('join-requests-tab'),
                        label: l10n.projMenuJoinRequests,
                      ),
                    ],
                    selected: _tabIndex,
                    onChanged: (index) {
                      if (_tabController.index != index) {
                        _tabController.animateTo(index);
                      }
                    },
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildMembersTab(theme),
                      _buildRequestsTab(theme),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMembersTab(ThemeData theme) {
    final l10n = L10n.of(context);
    if (_membersLoading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('members-loading')),
      );
    }
    if (_membersError != null) {
      return Center(
        child: TextButton(
          key: const Key('members-retry-button'),
          onPressed: _loadMembers,
          child: Text(l10n.projLoadFailedRetryDetail(_membersError ?? '')),
        ),
      );
    }
    final members = _effectiveMembers;
    final tokens = KimiTokens.of(context);
    return RefreshIndicator(
      onRefresh: () => _loadMembers(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          if (_canManage)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  key: const Key('add-member-button'),
                  onPressed: _saving ? null : _addMember,
                  icon: const Icon(KimiLucideIcons.userPlus, size: 16),
                  label: Text(l10n.projAddMember),
                ),
              ),
            ),
          if (_ownerMissing)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                key: const ValueKey('members-owner-warning'),
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.space3,
                  vertical: tokens.space2,
                ),
                decoration: BoxDecoration(
                  color: tokens.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                ),
                child: Row(
                  children: [
                    Icon(
                      KimiLucideIcons.shieldAlert,
                      size: 16,
                      color: tokens.danger,
                    ),
                    SizedBox(width: tokens.space2),
                    Expanded(
                      child: Text(
                        l10n.projErrorLastOwner,
                        style: TextStyle(
                          fontSize: tokens.fontSm,
                          color: tokens.danger,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (members.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  l10n.projNoMembers,
                  key: const Key('members-empty'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          for (final member in members) _buildMemberRow(theme, member),
          if (_pendingRemovals.isNotEmpty)
            for (final userId in _pendingRemovals)
              if (_serverMembers.any((m) => m.userId == userId))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    key: ValueKey('member-pending-remove-$userId'),
                    children: [
                      Icon(
                        Icons.remove_circle_outline,
                        size: 16,
                        color: tokens.danger,
                      ),
                      SizedBox(width: tokens.space2),
                      Expanded(
                        child: Text(
                          l10n.projPendingRemove(
                            _serverMembers
                                .firstWhere((m) => m.userId == userId)
                                .effectiveName,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.textSecondary,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildMemberRow(ThemeData theme, ProjectMemberItem member) {
    final scheme = theme.colorScheme;
    final tokens = KimiTokens.of(context);
    final hasRoleChange = _pendingRoles.containsKey(member.userId);
    final roles = <String>[
      'viewer',
      'editor',
      'owner',
      if (!const ['viewer', 'editor', 'owner'].contains(member.role))
        member.role,
    ];
    final subtitleParts = <String>[
      if (member.username.trim().isNotEmpty) '@${member.username.trim()}',
      member.userId,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: hasRoleChange
              ? Color.alphaBlend(
                  scheme.primary.withValues(alpha: 0.06),
                  tokens.bgElevated,
                )
              : tokens.bgElevated,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          key: ValueKey('member-row-${member.userId}'),
          children: [
            CircleAvatar(
              radius: 18,
              child: Text(
                member.initial,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          member.effectiveName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_ownerMissing && hasRoleChange) ...[
                        SizedBox(width: tokens.space1),
                        Container(
                          key: ValueKey('member-owner-dot-${member.userId}'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tokens.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (_canManage)
              DropdownButton<String>(
                key: ValueKey('member-role-${member.userId}'),
                value: member.role,
                isDense: true,
                underline: const SizedBox.shrink(),
                items: [
                  for (final role in roles)
                    DropdownMenuItem<String>(
                      value: role,
                      child: Text(
                        roleLabel(role, L10n.of(context)),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) _changeRole(member, value);
                      },
              )
            else
              Container(
                key: ValueKey('member-role-chip-${member.userId}'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  roleLabel(member.role, L10n.of(context)),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            if (_canManage)
              IconButton(
                key: ValueKey('remove-member-${member.userId}'),
                tooltip: L10n.of(context).projRemoveMember,
                onPressed: _saving ? null : () => _removeMember(member),
                icon: const Icon(KimiLucideIcons.x, size: 18),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsTab(ThemeData theme) {
    final l10n = L10n.of(context);
    if (!_canManage) {
      return Center(
        child: Text(
          l10n.projJoinRequestsNoPermission,
          key: const Key('join-requests-no-permission'),
          style: theme.textTheme.bodyMedium,
        ),
      );
    }
    if (_requestsLoading && !_requestsLoaded) {
      return const Center(
        child: CircularProgressIndicator(key: Key('join-requests-loading')),
      );
    }
    if (_requestsError != null) {
      return Center(
        child: TextButton(
          key: const Key('join-requests-retry-button'),
          onPressed: _loadRequests,
          child: Text(l10n.projLoadFailedRetryDetail(_requestsError ?? '')),
        ),
      );
    }
    final pending = _requests.where((r) => r.isPending).toList();
    if (pending.isEmpty) {
      return Center(
        child: Text(
          l10n.projNoJoinRequests,
          key: const Key('join-requests-empty'),
          style: theme.textTheme.bodyMedium,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: pending.length,
        itemBuilder: (context, index) =>
            _buildRequestCard(theme, pending[index]),
      ),
    );
  }

  Widget _buildRequestCard(ThemeData theme, JoinRequestItem request) {
    final scheme = theme.colorScheme;
    final deciding = _decidingRequestIds.contains(request.id);
    final timeLabel = _formatRequestTime(request.createdAtMs);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MuseGroupCard(
        key: ValueKey('join-request-${request.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request.effectiveRequesterName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      roleLabel(request.requestedRole, L10n.of(context)),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
              if (request.message.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    request.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              if (timeLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    timeLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: ValueKey('reject-request-${request.id}'),
                    onPressed: deciding ? null : () => _rejectRequest(request),
                    child: Text(L10n.of(context).projReject),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    key: ValueKey('approve-request-${request.id}'),
                    onPressed: deciding ? null : () => _approveRequest(request),
                    child: Text(
                      deciding
                          ? L10n.of(context).projProcessing
                          : L10n.of(context).projApprove,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
