import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../instance_admin/ui/admin_common.dart';
import '../../../l10n/l10n.dart';
import '../application/permission_admin_providers.dart';
import '../data/permission_admin_api.dart';
import '../domain/permission_models.dart';
import 'perm_widgets.dart';

class UserPermissionPage extends ConsumerStatefulWidget {
  const UserPermissionPage({
    super.key,
    required this.hostId,
    required this.user,
    this.projectLabels = const <String, String>{},
  });

  final String hostId;
  final PermUserItem user;
  final Map<String, String> projectLabels;

  @override
  ConsumerState<UserPermissionPage> createState() => _UserPermissionPageState();
}

class _UserPermissionPageState extends ConsumerState<UserPermissionPage> {
  PermissionOverviewData? _ov;
  List<PermProjectItem> _projects = const <PermProjectItem>[];
  bool _loading = true;
  String? _loadError;
  String _accessMode = 'inherit';
  String _unclaimedPolicy = '';
  String _systemRole = 'member';
  String _baseAccessMode = 'inherit';
  String _baseUnclaimedPolicy = '';
  String _baseSystemRole = 'member';
  bool _saving = false;
  String? _actionError;
  String? _busyProjectId;
  Timer? _refreshTimer;

  PermissionAdminApi get _api =>
      ref.read(permissionAdminApiProvider(widget.hostId));

  @override
  void initState() {
    super.initState();
    _systemRole = widget.user.systemRole;
    _baseSystemRole = widget.user.systemRole;
    unawaited(_load());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_load(silent: true)),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  bool get _isTargetAdmin => _systemRole == 'admin';

  bool get _hasUnsaved =>
      _accessMode != _baseAccessMode ||
      (_accessMode == 'inherit' && _unclaimedPolicy != _baseUnclaimedPolicy) ||
      _systemRole != _baseSystemRole;

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        _api.loadOverview(),
        _api.listProjects().then<Object?>(
          (v) => v,
          onError: (Object _) => const <PermProjectItem>[],
        ),
      ]);
      if (!mounted) return;
      final ov = results[0] as PermissionOverviewData;
      final up = ov.policyForUser(widget.user.userId);
      setState(() {
        _ov = ov;
        if (results[1] is List<PermProjectItem>) {
          _projects = results[1]! as List<PermProjectItem>;
        }
        if (!_hasUnsaved) {
          _accessMode = up.accessMode;
          _unclaimedPolicy = up.unclaimedPolicy;
          _baseAccessMode = up.accessMode;
          _baseUnclaimedPolicy = up.unclaimedPolicy;
        }
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_ov == null) {
          _loadError = friendlyPermissionError(L10n.of(context), error);
        }
      });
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
    for (final ws in widget.projectLabels.keys) {
      set.add(ws);
    }
    return set.toList()..sort();
  }

  String _projectLabel(String ws) {
    for (final p in _projects) {
      if (p.workspaceId == ws && p.name.trim().isNotEmpty) return p.name;
    }
    final custom = _ov?.workspaceNames[ws]?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final pLabel = widget.projectLabels[ws]?.trim();
    if (pLabel != null && pLabel.isNotEmpty) return pLabel;
    return ws;
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = L10n.of(context);
    final policyDirty =
        _accessMode != _baseAccessMode ||
        (_accessMode == 'inherit' && _unclaimedPolicy != _baseUnclaimedPolicy);
    final roleDirty = _systemRole != _baseSystemRole;

    if (roleDirty) {
      final ok = await confirmAdminAction(
        context,
        title: _systemRole == 'admin'
            ? l10n.permRoleAdmin
            : l10n.permRoleMember,
        body: _systemRole == 'admin'
            ? l10n.permSystemRoleAdminNote
            : l10n.permSystemRoleLabel,
        confirmLabel: l10n.providerSaveAction,
      );
      if (!mounted || !ok) return;
    }

    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      if (policyDirty) {
        final newPolicy = _accessMode == 'inherit'
            ? PermUserPolicy(
                accessMode: 'inherit',
                unclaimedPolicy: _unclaimedPolicy,
              )
            : PermUserPolicy(accessMode: _accessMode, unclaimedPolicy: '');
        await _api.updateUserPolicy(widget.user.userId, newPolicy);
        _baseAccessMode = newPolicy.accessMode;
        _baseUnclaimedPolicy = newPolicy.unclaimedPolicy;
      }
      if (roleDirty) {
        await _api.updateUserSystemRole(widget.user.userId, _systemRole);
        _baseSystemRole = _systemRole;
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
      });
      await _load(silent: true);
      if (mounted) showAdminSnack(context, l10n.permSavedToast);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _actionError = friendlyPermissionError(l10n, error);
      });
    }
  }

  Future<void> _pickProjectRole(String ws) async {
    if (_busyProjectId != null) return;
    final l10n = L10n.of(context);
    final current = _ov?.userRoleInWorkspace(widget.user.userId, ws) ?? '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: KimiTokens.of(context).bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.permChooseRole,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: KimiTokens.of(ctx).textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                for (final r in const <String>[
                  'owner',
                  'editor',
                  'viewer',
                  '',
                ]) ...[
                  permRadioRow(
                    ctx,
                    rowKey: Key('perm-role-option-${r.isEmpty ? 'none' : r}'),
                    label: r.isEmpty
                        ? l10n.permRemoveRole
                        : permRoleLabel(l10n, r),
                    selected: current == r,
                    onTap: () => Navigator.of(ctx).pop(r),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || picked == null || picked == current) return;
    setState(() {
      _busyProjectId = ws;
      _actionError = null;
    });
    try {
      await _api.setUserProjectRole(widget.user.userId, ws, picked);
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _actionError = friendlyPermissionError(L10n.of(context), error),
        );
      }
    } finally {
      if (mounted) setState(() => _busyProjectId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final dirtyNow = _hasUnsaved;

    return MuseScaffold(
      showBackWhenCanPop: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null && _ov == null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AdminLockState(
                  title: l10n.permissionManageTitle,
                  message: _loadError,
                  onAction: () => _load(),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        adminPageTitle(
                          context,
                          widget.user.username,
                          subtitle: l10n.permissionManageTitle,
                        ),
                        if (_actionError != null)
                          AdminInlineError(
                            message: _actionError!,
                            onRetry: _saving ? null : _save,
                          ),
                        MuseGroupCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              adminFieldLabel(
                                context,
                                l10n.permSystemRoleLabel,
                              ),
                              permRadioRow(
                                context,
                                rowKey: const Key('user-sysrole-member'),
                                label: l10n.permRoleMember,
                                selected: _systemRole != 'admin',
                                onTap: () => setState(() {
                                  _systemRole = 'member';
                                }),
                              ),
                              permRadioRow(
                                context,
                                rowKey: const Key('user-sysrole-admin'),
                                label: l10n.permRoleAdmin,
                                subtitle: l10n.permSystemRoleAdminNote,
                                selected: _systemRole == 'admin',
                                onTap: () => setState(() {
                                  _systemRole = 'admin';
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        MuseGroupCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              adminFieldLabel(
                                context,
                                l10n.permUserAccessLabel,
                              ),
                              permRadioRow(
                                context,
                                rowKey: const Key('user-access-inherit'),
                                label: l10n.permAccessInherit,
                                selected: _accessMode == 'inherit',
                                onTap: _isTargetAdmin
                                    ? null
                                    : () => setState(() {
                                        _accessMode = 'inherit';
                                      }),
                              ),
                              permRadioRow(
                                context,
                                rowKey: const Key('user-access-read_only'),
                                label: l10n.permAccessReadOnly,
                                subtitle: l10n.permAccessReadOnlySub,
                                selected: _accessMode == 'read_only',
                                onTap: _isTargetAdmin
                                    ? null
                                    : () => setState(() {
                                        _accessMode = 'read_only';
                                      }),
                              ),
                              permRadioRow(
                                context,
                                rowKey: const Key('user-access-denied'),
                                label: l10n.permAccessDenied,
                                subtitle: l10n.permAccessDeniedSub,
                                selected: _accessMode == 'denied',
                                onTap: _isTargetAdmin
                                    ? null
                                    : () => setState(() {
                                        _accessMode = 'denied';
                                      }),
                              ),
                              if (_isTargetAdmin)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    l10n.permSystemRoleAdminNote,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ),
                              if (_accessMode == 'inherit' &&
                                  !_isTargetAdmin) ...[
                                const SizedBox(height: 14),
                                adminFieldLabel(
                                  context,
                                  l10n.permUserDefaultLabel,
                                ),
                                permRadioRow(
                                  context,
                                  rowKey: const Key('user-default-inherit'),
                                  label: l10n.permFollowInstanceDefault,
                                  selected: _unclaimedPolicy.isEmpty,
                                  onTap: () => setState(() {
                                    _unclaimedPolicy = '';
                                  }),
                                ),
                                permRadioRow(
                                  context,
                                  rowKey: const Key('user-default-viewer'),
                                  label: l10n.permPolicyViewer,
                                  selected: _unclaimedPolicy == 'viewer',
                                  onTap: () => setState(() {
                                    _unclaimedPolicy = 'viewer';
                                  }),
                                ),
                                permRadioRow(
                                  context,
                                  rowKey: const Key('user-default-open'),
                                  label: l10n.permPolicyOpen,
                                  selected:
                                      _unclaimedPolicy == 'open' ||
                                      _unclaimedPolicy == 'editor',
                                  onTap: () => setState(() {
                                    _unclaimedPolicy = 'open';
                                  }),
                                ),
                                permRadioRow(
                                  context,
                                  rowKey: const Key('user-default-admin_only'),
                                  label: l10n.permPolicyAdminOnly,
                                  selected: _unclaimedPolicy == 'admin_only',
                                  onTap: () => setState(() {
                                    _unclaimedPolicy = 'admin_only';
                                  }),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        MuseGroupCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              adminFieldLabel(
                                context,
                                l10n.permProjectRolesLabel,
                              ),
                              if (_allWorkspaceIds.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Text(
                                    '—',
                                    style: TextStyle(
                                      color: tokens.textTertiary,
                                    ),
                                  ),
                                )
                              else
                                for (final ws in _allWorkspaceIds)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: InkWell(
                                      key: Key('user-project-role-$ws'),
                                      onTap: _busyProjectId != null
                                          ? null
                                          : () => _pickProjectRole(ws),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                          horizontal: 4,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _projectLabel(ws),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  color: tokens.textPrimary,
                                                ),
                                              ),
                                            ),
                                            if (_busyProjectId == ws)
                                              const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            else
                                              Text(
                                                permRoleLabel(
                                                  l10n,
                                                  _ov?.userRoleInWorkspace(
                                                        widget.user.userId,
                                                        ws,
                                                      ) ??
                                                      '',
                                                ),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: tokens.textSecondary,
                                                ),
                                              ),
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.chevron_right,
                                              size: 18,
                                              color: tokens.textTertiary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          key: const Key('user-permission-save'),
                          onPressed: _saving || !dirtyNow ? null : _save,
                          style: adminDarkButtonStyle(tokens).copyWith(
                            minimumSize: const WidgetStatePropertyAll(
                              Size.fromHeight(48),
                            ),
                          ),
                          child: Text(l10n.permSaveChanges),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
