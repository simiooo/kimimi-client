import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../sessions/presentation/kimi_lucide_icons.dart';

import '../application/projects_providers.dart';
import '../data/projects_data_source.dart';
import '../domain/project_models.dart';

/// 成员页初始 Tab。
enum ProjectMembersTab { members, joinRequests }

String _memberErrorText(Object error) {
  if (error is ProjectsApiException && error.isLastOwner) {
    return '至少需要保留一位项目所有者';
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
      setState(() => _errorText = '请输入用户 ID 或用户名');
      return;
    }
    Navigator.of(context).pop((userId: userId, role: _role));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('添加成员'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('add-member-userid-field'),
            controller: _userIdController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '用户 ID / 用户名',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _confirm(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('add-member-role-field'),
            initialValue: _role,
            decoration: const InputDecoration(
              labelText: '角色',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'viewer', child: Text('viewer')),
              DropdownMenuItem(value: 'editor', child: Text('editor')),
              DropdownMenuItem(value: 'owner', child: Text('owner')),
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
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('add-member-confirm-button'),
          onPressed: _confirm,
          child: const Text('添加'),
        ),
      ],
    );
  }
}

/// 项目成员与加入申请页（两个 Tab）。
class ProjectMembersPage extends ConsumerStatefulWidget {
  const ProjectMembersPage({
    super.key,
    required this.project,
    this.initialTab = ProjectMembersTab.members,
    this.currentUserId,
    this.canManage,
  });

  final ProjectItem project;
  final ProjectMembersTab initialTab;
  final String? currentUserId;

  /// 是否可管理成员；默认仅项目 owner / admin 可管理。
  final bool? canManage;

  @override
  ConsumerState<ProjectMembersPage> createState() => _ProjectMembersPageState();
}

class _ProjectMembersPageState extends ConsumerState<ProjectMembersPage> {
  List<ProjectMemberItem> _members = const <ProjectMemberItem>[];
  List<JoinRequestItem> _requests = const <JoinRequestItem>[];
  final Set<String> _updatingUserIds = <String>{};
  final Set<String> _decidingRequestIds = <String>{};

  bool _membersLoading = true;
  String? _membersError;
  bool _requestsLoading = false;
  String? _requestsError;
  bool _requestsLoaded = false;

  bool get _canManage => widget.canManage ?? widget.project.isOwnerOrAdmin;

  String get _workspaceId => widget.project.workspaceId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadMembers();
      if (_canManage) _loadRequests();
    });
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
      final members = await ref
          .read(projectsDataSourceProvider)
          .listMembers(_workspaceId);
      if (!mounted) return;
      setState(() {
        _members = members;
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
      final requests = await ref
          .read(projectsDataSourceProvider)
          .listJoinRequests(_workspaceId, status: 'pending');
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

  Future<void> _changeRole(ProjectMemberItem member, String newRole) async {
    if (_updatingUserIds.contains(member.userId)) return;
    if (newRole == member.role) return;
    final index = _members.indexWhere((m) => m.userId == member.userId);
    if (index < 0) return;
    setState(() {
      _updatingUserIds.add(member.userId);
      final updated = List<ProjectMemberItem>.of(_members);
      updated[index] = member.copyWith(role: newRole);
      _members = updated;
    });
    try {
      final updated = await ref
          .read(projectsDataSourceProvider)
          .putMember(_workspaceId, member.userId, newRole);
      if (!mounted) return;
      setState(() {
        _updatingUserIds.remove(member.userId);
        final currentIndex = _members.indexWhere(
          (m) => m.userId == member.userId,
        );
        if (currentIndex >= 0) {
          final list = List<ProjectMemberItem>.of(_members);
          list[currentIndex] = updated.copyWith(
            username: updated.username.isEmpty
                ? member.username
                : updated.username,
            displayName: updated.displayName.isEmpty
                ? member.displayName
                : updated.displayName,
          );
          _members = list;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _updatingUserIds.remove(member.userId);
        final currentIndex = _members.indexWhere(
          (m) => m.userId == member.userId,
        );
        if (currentIndex >= 0) {
          final list = List<ProjectMemberItem>.of(_members);
          list[currentIndex] = member;
          _members = list;
        }
      });
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _removeMember(ProjectMemberItem member) async {
    if (_updatingUserIds.contains(member.userId)) return;
    setState(() => _updatingUserIds.add(member.userId));
    try {
      await ref
          .read(projectsDataSourceProvider)
          .removeMember(_workspaceId, member.userId);
      if (!mounted) return;
      setState(() {
        _updatingUserIds.remove(member.userId);
        _members = _members
            .where((m) => m.userId != member.userId)
            .toList(growable: false);
      });
      _showSnack('已移除成员');
    } catch (error) {
      if (!mounted) return;
      setState(() => _updatingUserIds.remove(member.userId));
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _addMember() async {
    final result = await showDialog<({String userId, String role})>(
      context: context,
      builder: (_) => const AddProjectMemberDialog(),
    );
    if (!mounted || result == null) return;
    try {
      await ref
          .read(projectsDataSourceProvider)
          .putMember(_workspaceId, result.userId, result.role);
      if (!mounted) return;
      await _loadMembers(showLoading: false);
      _showSnack('已添加成员');
    } catch (error) {
      if (!mounted) return;
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _approveRequest(JoinRequestItem request) async {
    if (_decidingRequestIds.contains(request.id)) return;
    setState(() => _decidingRequestIds.add(request.id));
    try {
      await ref.read(projectsDataSourceProvider).approveJoinRequest(request.id);
      if (!mounted) return;
      setState(() {
        _decidingRequestIds.remove(request.id);
        _requests = _requests
            .where((r) => r.id != request.id)
            .toList(growable: false);
      });
      await _loadMembers(showLoading: false);
      _showSnack('已同意加入申请');
    } catch (error) {
      if (!mounted) return;
      setState(() => _decidingRequestIds.remove(request.id));
      _showSnack(_memberErrorText(error));
    }
  }

  Future<void> _rejectRequest(JoinRequestItem request) async {
    if (_decidingRequestIds.contains(request.id)) return;
    setState(() => _decidingRequestIds.add(request.id));
    try {
      await ref.read(projectsDataSourceProvider).rejectJoinRequest(request.id);
      if (!mounted) return;
      setState(() {
        _decidingRequestIds.remove(request.id);
        _requests = _requests
            .where((r) => r.id != request.id)
            .toList(growable: false);
      });
      _showSnack('已拒绝加入申请');
    } catch (error) {
      if (!mounted) return;
      setState(() => _decidingRequestIds.remove(request.id));
      _showSnack(_memberErrorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.project.displayName.isEmpty
                ? '成员管理'
                : '${widget.project.displayName} · 成员',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: const TabBar(
            tabs: [
              Tab(key: Key('members-tab'), text: '成员'),
              Tab(key: Key('join-requests-tab'), text: '加入申请'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: TabBarView(
              children: [_buildMembersTab(theme), _buildRequestsTab(theme)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMembersTab(ThemeData theme) {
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
          child: Text('加载失败 · 点击重试（$_membersError）'),
        ),
      );
    }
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
                  onPressed: _addMember,
                  icon: const Icon(KimiLucideIcons.userPlus, size: 16),
                  label: const Text('添加成员'),
                ),
              ),
            ),
          if (_members.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  '暂无项目成员',
                  key: const Key('members-empty'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          for (final member in _members) _buildMemberRow(theme, member),
        ],
      ),
    );
  }

  Widget _buildMemberRow(ThemeData theme, ProjectMemberItem member) {
    final scheme = theme.colorScheme;
    final updating = _updatingUserIds.contains(member.userId);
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                Text(
                  member.effectiveName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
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
                    child: Text(role, style: theme.textTheme.bodySmall),
                  ),
              ],
              onChanged: updating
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
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(member.role, style: theme.textTheme.labelSmall),
            ),
          if (_canManage)
            IconButton(
              key: ValueKey('remove-member-${member.userId}'),
              tooltip: '移除成员',
              onPressed: updating ? null : () => _removeMember(member),
              icon: const Icon(KimiLucideIcons.x, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _buildRequestsTab(ThemeData theme) {
    if (!_canManage) {
      return Center(
        child: Text(
          '仅项目所有者可查看加入申请',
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
          child: Text('加载失败 · 点击重试（$_requestsError）'),
        ),
      );
    }
    final pending = _requests.where((r) => r.isPending).toList();
    if (pending.isEmpty) {
      return Center(
        child: Text(
          '暂无待处理的加入申请',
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
    return Card(
      key: ValueKey('join-request-${request.id}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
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
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    request.requestedRole,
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
                  child: const Text('拒绝'),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  key: ValueKey('approve-request-${request.id}'),
                  onPressed: deciding ? null : () => _approveRequest(request),
                  child: Text(deciding ? '处理中…' : '同意'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
