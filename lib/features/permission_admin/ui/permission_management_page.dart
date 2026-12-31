import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../instance_admin/data/instance_admin_api.dart'
    show isAdminForbiddenError, isGatewayAuthError;
import '../../instance_admin/ui/admin_common.dart';
import '../../hosts/state/host_auth_summary_provider.dart';
import '../../session_acl/ui/permission_overview_card.dart';
import '../../../l10n/l10n.dart';
import '../application/permission_admin_providers.dart';
import '../data/permission_admin_api.dart';
import '../domain/permission_models.dart';
import 'perm_widgets.dart';
import 'user_permission_page.dart';

class PermissionManagementPage extends ConsumerStatefulWidget {
  const PermissionManagementPage({
    super.key,
    required this.hostId,
    this.initialTab = 1,
    this.systemRole,
    this.onOpenLogin,
  });

  final String hostId;
  final int initialTab;
  final String? systemRole;
  final VoidCallback? onOpenLogin;

  @override
  ConsumerState<PermissionManagementPage> createState() =>
      _PermissionManagementPageState();
}

class _PermissionManagementPageState
    extends ConsumerState<PermissionManagementPage> {
  late int _tab = widget.initialTab.clamp(0, 2);
  PermissionOverviewData? _ov;
  List<PermUserItem> _users = const <PermUserItem>[];
  List<PermProjectItem> _projects = const <PermProjectItem>[];
  bool _loading = true;
  bool _inFlight = false;
  String? _error;
  Object? _rawError;
  String _selectedPolicy = 'admin_only';
  bool _policyDirty = false;
  bool _savingPolicy = false;
  final Set<String> _busyKeys = <String>{};
  Timer? _pollTimer;

  PermissionAdminApi get _api =>
      ref.read(permissionAdminApiProvider(widget.hostId));

  @override
  void initState() {
    super.initState();
    unawaited(_load(silent: false));
    _pollTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_load(silent: true)),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({required bool silent}) async {
    if (_inFlight) return;
    _inFlight = true;
    if (!silent && mounted) {
      setState(() {
        if (_ov == null) _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        _api.loadOverview(),
        _api.listUsers(),
        _api.listProjects().then<Object?>(
          (v) => v,
          onError: (Object _) => const <PermProjectItem>[],
        ),
      ]);
      if (!mounted) return;
      final ov = results[0] as PermissionOverviewData;
      setState(() {
        if (!_policyDirty || !silent) {
          _selectedPolicy = ov.unclaimedPolicy;
          _policyDirty = false;
        }
        _ov = ov;
        _users = results[1] as List<PermUserItem>;
        if (results[2] is List<PermProjectItem>) {
          _projects = results[2]! as List<PermProjectItem>;
        }
        _loading = false;
        _error = null;
        _rawError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent || _ov == null) {
          _error = friendlyPermissionError(L10n.of(context), error);
          _rawError = error;
        }
      });
    } finally {
      _inFlight = false;
    }
  }

  List<String> get _allWorkspaceIds {
    final set = <String>{};
    for (final p in _projects) {
      if (p.workspaceId.isNotEmpty) set.add(p.workspaceId);
    }
    for (final ws in _ov?.workspaceIds ?? const <String>[]) {
      set.add(ws);
    }
    return set.toList()..sort();
  }

  String _projectLabel(String ws) {
    for (final p in _projects) {
      if (p.workspaceId == ws && p.name.trim().isNotEmpty) return p.name;
    }
    final custom = _ov?.workspaceNames[ws];
    if (custom != null && custom.trim().isNotEmpty) return custom;
    return ws;
  }

  String _usernameOf(String userId) {
    for (final u in _users) {
      if (u.userId == userId && u.username.isNotEmpty) return u.username;
    }
    return userId.length > 8 ? userId.substring(0, 8) : userId;
  }

  Future<void> _savePolicy() async {
    if (_savingPolicy) return;
    setState(() => _savingPolicy = true);
    try {
      await _api.updateInstancePolicy(_selectedPolicy);
      await _load(silent: true);
      if (mounted) {
        setState(() {
          _savingPolicy = false;
          _policyDirty = false;
          _selectedPolicy = _ov?.unclaimedPolicy ?? _selectedPolicy;
        });
        showAdminSnack(context, L10n.of(context).permSavedToast);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingPolicy = false;
        _error = friendlyPermissionError(L10n.of(context), error);
      });
    }
  }

  void _goGatewayLogin() {
    if (widget.onOpenLogin != null) {
      widget.onOpenLogin!();
      return;
    }
    unawaited(_load(silent: false));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return MuseScaffold(
      showBackWhenCanPop: true,
      headerActions: [
        IconButton(
          key: const Key('permission-open-guide'),
          tooltip: l10n.permissionRulesTitle,
          style: IconButton.styleFrom(
            backgroundColor: tokens.bgElevated,
            shape: const CircleBorder(),
          ),
          onPressed: () => unawaited(
            showPermissionOverviewSheet(
              context,
              systemRole:
                  widget.systemRole ??
                  ref
                      .read(hostAuthSummaryProvider(widget.hostId))
                      .value
                      ?.systemRole ??
                  'admin',
            ),
          ),
          icon: Icon(
            Icons.info_outline_rounded,
            size: 21,
            color: tokens.textPrimary,
          ),
        ),
      ],
      child: ListView(
        key: const Key('permission-management-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  adminPageTitle(context, l10n.permissionManageTitle),
                  _buildSegmentedBar(tokens, l10n),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null && _ov == null)
                    _buildErrorState(tokens, l10n)
                  else ...[
                    if (_error != null && _tab == 0)
                      AdminInlineError(
                        message: _error!,
                        onRetry: _savingPolicy ? null : _savePolicy,
                      ),
                    switch (_tab) {
                      0 => _buildDefaultTab(tokens, l10n),
                      1 => _buildMembersTab(tokens, l10n),
                      _ => _buildGroupsTab(tokens, l10n),
                    },
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(KimiTokens tokens, AppLocalizations l10n) {
    if (isGatewayAuthError(_rawError ?? Object()) ||
        isAdminForbiddenError(_rawError ?? Object())) {
      return AdminLockState(
        title: l10n.permissionManageTitle,
        message: l10n.providerAdminOnlyHint,
        actionLabel: isGatewayAuthError(_rawError ?? Object())
            ? l10n.providerGoGatewayLogin
            : l10n.commonRetry,
        onAction: isGatewayAuthError(_rawError ?? Object())
            ? _goGatewayLogin
            : () => _load(silent: false),
      );
    }
    return AdminLockState(
      title: l10n.permLoadFailed,
      message: _error,
      onAction: () => _load(silent: false),
    );
  }

  Widget _buildSegmentedBar(KimiTokens tokens, AppLocalizations l10n) {
    final labels = <String>[
      l10n.permTabDefault,
      l10n.permTabMembers,
      l10n.permTabGroups,
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: tokens.bgSurface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                key: Key('perm-tab-$i'),
                onTap: () => setState(() => _tab = i),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: i == _tab
                      ? ShapeDecoration(
                          color: tokens.bgElevated,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        )
                      : null,
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: i == _tab ? FontWeight.w700 : FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDefaultTab(KimiTokens tokens, AppLocalizations l10n) {
    final currentServer = _ov?.unclaimedPolicy ?? 'admin_only';
    final changed = _selectedPolicy != currentServer;
    final options = <({String value, String label, String sub})>[
      (
        value: 'admin_only',
        label: l10n.permPolicyAdminOnly,
        sub: l10n.permPolicyAdminOnlySub,
      ),
      (
        value: 'viewer',
        label: l10n.permPolicyViewer,
        sub: l10n.permPolicyViewerSub,
      ),
      (value: 'open', label: l10n.permPolicyOpen, sub: l10n.permPolicyOpenSub),
    ];
    final isOwnerPolicy = _selectedPolicy.startsWith('owner:');
    return MuseGroupCard(
      key: const Key('perm-default-policy-card'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          adminFieldLabel(context, l10n.permInstancePolicyLabel),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.permInstancePolicySub,
              style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
            ),
          ),
          for (final opt in options)
            permRadioRow(
              context,
              rowKey: Key('perm-policy-${opt.value}'),
              label: opt.label,
              subtitle: opt.sub,
              selected: _selectedPolicy == opt.value,
              onTap: () => setState(() {
                _selectedPolicy = opt.value;
                _policyDirty = true;
              }),
            ),
          if (isOwnerPolicy)
            permRadioRow(
              context,
              rowKey: const Key('perm-policy-owner_custom'),
              label: currentServer,
              selected: true,
              onTap: null,
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('perm-save-policy'),
            onPressed: changed && !_savingPolicy ? _savePolicy : null,
            style: adminDarkButtonStyle(tokens).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(46)),
            ),
            child: _savingPolicy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.permSaveChanges),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersTab(KimiTokens tokens, AppLocalizations l10n) {
    final activeUsers = <PermUserItem>[
      for (final u in _users)
        if (!u.disabled) u,
    ];
    return MuseGroupCard(
      child: Column(
        children: [
          for (var i = 0; i < activeUsers.length; i++) ...[
            _userRow(context, tokens, l10n, activeUsers[i]),
            if (i < activeUsers.length - 1) const MuseRowDivider(indent: 64),
          ],
        ],
      ),
    );
  }

  Widget _userRow(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    PermUserItem u,
  ) {
    final up = _ov?.policyForUser(u.userId) ?? const PermUserPolicy();
    final tags = <Widget>[];
    if (up.accessMode == 'read_only') {
      tags.add(
        permTag(context, l10n.permStatusTagReadOnly, color: tokens.warning),
      );
    } else if (up.accessMode == 'denied') {
      tags.add(
        permTag(context, l10n.permStatusTagBlocked, color: tokens.danger),
      );
    } else if (up.unclaimedPolicy.isNotEmpty) {
      tags.add(permTag(context, l10n.permStatusTagCustomDefault));
    }

    return InkWell(
      key: Key('perm-user-row-${u.userId}'),
      onTap: () async {
        final labels = <String, String>{
          for (final ws in _allWorkspaceIds) ws: _projectLabel(ws),
        };
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => UserPermissionPage(
              hostId: widget.hostId,
              user: u,
              projectLabels: labels,
            ),
          ),
        );
        if (mounted) unawaited(_load(silent: true));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: tokens.bgSurface,
              child: Text(
                u.username.isEmpty
                    ? '?'
                    : u.username.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    u.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      permTag(
                        context,
                        u.isAdmin ? l10n.permRoleAdmin : l10n.permRoleMember,
                        bg: u.isAdmin
                            ? tokens.textPrimary.withValues(alpha: 0.09)
                            : tokens.bgSurface,
                        color: tokens.textPrimary,
                      ),
                      ...tags,
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 19, color: tokens.textTertiary),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupsTab(KimiTokens tokens, AppLocalizations l10n) {
    final groups = _ov?.groups ?? const <PermGroupItem>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const Key('perm-group-create'),
            onPressed: () => _openGroupDialog(),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l10n.permGroupCreate),
            style: adminDarkButtonStyle(
              tokens,
            ).copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 42))),
          ),
        ),
        const SizedBox(height: 14),
        if (groups.isEmpty)
          MuseGroupCard(
            padding: const EdgeInsets.all(22),
            child: Text(
              l10n.permGroupsEmpty,
              style: TextStyle(color: tokens.textSecondary, fontSize: 14),
            ),
          )
        else
          for (final g in groups) ...[
            _groupCard(context, tokens, l10n, g),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _groupCard(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    PermGroupItem g,
  ) {
    final expanded = _busyKeys.contains('expand:${g.groupId}');
    final projectIds = _allWorkspaceIds;
    final names = g.memberUserIds.map(_usernameOf).toList();
    final visibleNames = names.take(6).toList();

    return MuseGroupCard(
      key: Key('perm-group-card-${g.groupId}'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      g.name,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    permTag(
                      context,
                      l10n.permGroupMembersLabel(g.memberUserIds.length),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('perm-group-edit-${g.groupId}'),
                onPressed: () => _openGroupDialog(existing: g),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
              IconButton(
                key: Key('perm-group-delete-${g.groupId}'),
                onPressed: () => _deleteGroup(g),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: tokens.danger,
                ),
              ),
            ],
          ),
          if (g.description.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              g.description,
              style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (names.isEmpty)
                Text('—', style: TextStyle(color: tokens.textTertiary))
              else ...[
                for (final n in visibleNames)
                  permTag(context, n, color: tokens.textPrimary),
                if (names.length > visibleNames.length)
                  permTag(context, '+${names.length - visibleNames.length}'),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('perm-group-members-btn-${g.groupId}'),
                  onPressed: () => _openGroupMembersSheet(g),
                  icon: const Icon(Icons.people_outline_rounded, size: 18),
                  label: Text(l10n.permGroupManageMembers),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                    side: BorderSide.none,
                    backgroundColor: tokens.bgSurface,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('perm-group-projects-toggle-${g.groupId}'),
                  onPressed: () => setState(() {
                    if (expanded) {
                      _busyKeys.remove('expand:${g.groupId}');
                    } else {
                      _busyKeys.add('expand:${g.groupId}');
                    }
                  }),
                  icon: Icon(
                    expanded ? Icons.expand_less : Icons.tune_rounded,
                    size: 18,
                  ),
                  label: Text(
                    expanded
                        ? l10n.permCollapseProjects
                        : l10n.permExpandProjects,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                    side: BorderSide.none,
                    backgroundColor: tokens.bgSurface,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: 14),
            Text(
              l10n.permGroupMergeNote,
              style: TextStyle(
                fontSize: 12,
                color: tokens.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.builder(
                key: Key('perm-group-project-list-${g.groupId}'),
                shrinkWrap: true,
                itemCount: projectIds.length,
                itemBuilder: (context, index) {
                  final ws = projectIds[index];
                  final role = _ov?.groupRoleInWorkspace(g.groupId, ws) ?? '';
                  final busyKey = 'grole:${g.groupId}:$ws';
                  final busy = _busyKeys.contains(busyKey);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _projectLabel(ws),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (busy)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              key: Key('perm-group-role-$ws'),
                              value: role == 'viewer' || role == 'editor'
                                  ? role
                                  : '',
                              isDense: true,
                              dropdownColor: tokens.bgElevated,
                              items: [
                                DropdownMenuItem(
                                  value: '',
                                  child: Text(
                                    l10n.permGroupClearRole,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'viewer',
                                  child: Text(
                                    l10n.permProjectRoleViewer,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'editor',
                                  child: Text(
                                    l10n.permProjectRoleEditor,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (next) =>
                                  _setGroupRole(g.groupId, ws, next ?? ''),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openGroupDialog({PermGroupItem? existing}) async {
    final res = await showGroupEditDialog(
      context,
      initialName: existing?.name ?? '',
      initialDescription: existing?.description ?? '',
    );
    if (!mounted || res == null) return;
    try {
      if (existing == null) {
        await _api.createGroup(
          name: res['name']!,
          description: res['description'] ?? '',
        );
      } else {
        await _api.updateGroup(
          groupId: existing.groupId,
          name: res['name']!,
          description: res['description'] ?? '',
        );
      }
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          friendlyPermissionError(L10n.of(context), error),
        );
      }
    }
  }

  Future<void> _deleteGroup(PermGroupItem g) async {
    final ok = await confirmAdminAction(
      context,
      title: L10n.of(context).permGroupEditTitle,
      body: L10n.of(context).permGroupDeleteConfirm(g.name),
      confirmLabel: L10n.of(context).providerDeleteConfirmAction,
      danger: true,
    );
    if (!mounted || !ok) return;
    try {
      await _api.deleteGroup(g.groupId);
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          friendlyPermissionError(L10n.of(context), error),
        );
      }
    }
  }

  Future<void> _openGroupMembersSheet(PermGroupItem g) async {
    final users = <PermUserItem>[
      for (final u in _users)
        if (!u.disabled) u,
    ];
    final savedIds = await showModalBottomSheet<List<String>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: KimiTokens.of(context).bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        final selected = <String>{...g.memberUserIds};
        final tokens = KimiTokens.of(ctx);
        final l10n = L10n.of(ctx);
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                        child: Text(
                          '${g.name} · ${l10n.permGroupManageMembers}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: users.length,
                          itemBuilder: (context, i) {
                            final u = users[i];
                            final checked = selected.contains(u.userId);
                            return CheckboxListTile(
                              key: Key('group-member-check-${u.userId}'),
                              value: checked,
                              title: Text(
                                u.username,
                                style: TextStyle(color: tokens.textPrimary),
                              ),
                              onChanged: (v) => setSheetState(() {
                                if (v == true) {
                                  selected.add(u.userId);
                                } else {
                                  selected.remove(u.userId);
                                }
                              }),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                        child: FilledButton(
                          key: const Key('group-members-save'),
                          onPressed: () =>
                              Navigator.of(ctx)
                                  .pop(selected.toList(growable: false)),
                          style: adminDarkButtonStyle(tokens),
                          child: Text(l10n.providerSaveAction),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted || savedIds == null) return;
    try {
      await _api.replaceGroupMembers(g.groupId, savedIds);
      await _load(silent: true);
      if (mounted) showAdminSnack(context, L10n.of(context).permSavedToast);
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          friendlyPermissionError(L10n.of(context), error),
        );
      }
    }
  }

  Future<void> _setGroupRole(
    String groupId,
    String workspaceId,
    String role,
  ) async {
    final key = 'grole:$groupId:$workspaceId';
    if (_busyKeys.contains(key)) return;
    setState(() => _busyKeys.add(key));
    try {
      await _api.setGroupProjectRole(groupId, workspaceId, role);
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          friendlyPermissionError(L10n.of(context), error),
        );
      }
    } finally {
      if (mounted) setState(() => _busyKeys.remove(key));
    }
  }
}
