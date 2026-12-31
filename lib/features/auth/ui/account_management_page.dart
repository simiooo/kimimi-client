import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_icons.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../data/account_admin_api.dart';

enum _UserMenuAction { resetPassword, promote, demote, enable, disable }

/// 管理员账号管理页：成员账号列表与邀请码管理（Muse 灰底白卡风）。
class AccountManagementPage extends StatefulWidget {
  const AccountManagementPage({
    super.key,
    required this.api,
    this.currentUserId = '',
    this.baseUrl = '',
    this.headerTitle,
  });

  final AccountAdminApi api;
  final String currentUserId;
  final String baseUrl;
  final String? headerTitle;

  @override
  State<AccountManagementPage> createState() => _AccountManagementPageState();
}

class _AccountManagementPageState extends State<AccountManagementPage> {
  List<AdminUserAccount> _users = const <AdminUserAccount>[];
  List<AdminInviteItem> _invites = const <AdminInviteItem>[];
  bool _loadingUsers = true;
  bool _loadingInvites = true;
  Object? _usersError;
  Object? _invitesError;
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _loadInvites();
  }

  Future<void> _loadUsers({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _loadingUsers = true;
        _usersError = null;
      });
    }
    try {
      final users = await widget.api.listUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _usersError = null;
        _loadingUsers = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _usersError = error;
        _loadingUsers = false;
      });
    }
  }

  Future<void> _loadInvites({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _loadingInvites = true;
        _invitesError = null;
      });
    }
    try {
      final invites = await widget.api.listInvites();
      if (!mounted) return;
      setState(() {
        _invites = invites;
        _invitesError = null;
        _loadingInvites = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _invitesError = error;
        _loadingInvites = false;
      });
    }
  }

  Future<void> _refresh() async {
    await Future.wait<void>(<Future<void>>[_loadUsers(), _loadInvites()]);
  }

  void _retryUsers() {
    setState(() {
      _loadingUsers = true;
      _usersError = null;
    });
    _loadUsers();
  }

  void _retryInvites() {
    setState(() {
      _loadingInvites = true;
      _invitesError = null;
    });
    _loadInvites();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _applyUpdatedUser(AdminUserAccount updated) {
    final index = _users.indexWhere((u) => u.userId == updated.userId);
    if (index < 0) {
      setState(() => _users = <AdminUserAccount>[..._users, updated]);
      return;
    }
    final next = List<AdminUserAccount>.of(_users);
    next[index] = updated;
    setState(() => _users = next);
  }

  Future<void> _openCreateUserSheet() async {
    final created = await showGentleSheet<AdminUserAccount>(
      context,
      titleRow: Text(L10n.of(context).accountCreateTitle),
      child: _CreateUserSheet(api: widget.api),
    );
    if (!mounted || created == null) return;
    setState(() {
      _users = <AdminUserAccount>[
        ..._users.where((u) => u.userId != created.userId),
        created,
      ];
      _usersError = null;
      _loadingUsers = false;
    });
    _showSnack(L10n.of(context).accountCreatedSnack);
  }

  Future<void> _openUserMenu(AdminUserAccount user) async {
    final action = await showGentleSheet<_UserMenuAction>(
      context,
      titleRow: Text(
        user.username,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      child: Builder(
        builder: (sheetContext) {
          final l10n = L10n.of(sheetContext);
          final tokens = KimiTokens.of(sheetContext);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MuseMenuRow(
                key: const ValueKey('account-action-reset-password'),
                icon: Icons.lock_reset_rounded,
                title: l10n.accountActionResetPassword,
                showChevron: false,
                onTap: () =>
                    Navigator.of(sheetContext)
                        .pop(_UserMenuAction.resetPassword),
              ),
              MuseMenuRow(
                key: ValueKey(
                  user.isAdmin
                      ? 'account-action-demote'
                      : 'account-action-promote',
                ),
                icon: user.isAdmin
                    ? Icons.person_remove_alt_1_rounded
                    : Icons.admin_panel_settings_outlined,
                title: user.isAdmin
                    ? l10n.accountActionDemote
                    : l10n.accountActionPromote,
                showChevron: false,
                onTap: () => Navigator.of(sheetContext).pop(
                  user.isAdmin
                      ? _UserMenuAction.demote
                      : _UserMenuAction.promote,
                ),
              ),
              if (user.disabled)
                MuseMenuRow(
                  key: const ValueKey('account-action-enable'),
                  icon: Icons.check_circle_outline_rounded,
                  title: l10n.accountActionEnable,
                  showChevron: false,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_UserMenuAction.enable),
                )
              else if (user.userId != widget.currentUserId)
                MuseMenuRow(
                  key: const ValueKey('account-action-disable'),
                  icon: Icons.block_rounded,
                  title: l10n.accountActionDisable,
                  iconColor: tokens.danger,
                  textColor: tokens.danger,
                  showChevron: false,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_UserMenuAction.disable),
                ),
            ],
          );
        },
      ),
    );
    if (!mounted || action == null) return;
    final l10n = L10n.of(context);
    switch (action) {
      case _UserMenuAction.resetPassword:
        await _openResetPasswordSheet(user);
        break;
      case _UserMenuAction.promote:
        await _updateUser(
          user,
          systemRole: 'admin',
          successMessage: l10n.accountPromotedSnack,
        );
        break;
      case _UserMenuAction.demote:
        await _updateUser(
          user,
          systemRole: 'member',
          successMessage: l10n.accountDemotedSnack,
        );
        break;
      case _UserMenuAction.enable:
        await _updateUser(
          user,
          disabled: false,
          successMessage: l10n.accountEnabledSnack,
        );
        break;
      case _UserMenuAction.disable:
        await _confirmAndDisable(user);
        break;
    }
  }

  Future<void> _openResetPasswordSheet(AdminUserAccount user) async {
    final updated = await showGentleSheet<AdminUserAccount>(
      context,
      titleRow: Text(L10n.of(context).accountResetPasswordTitle),
      child: _ResetPasswordSheet(api: widget.api, userId: user.userId),
    );
    if (!mounted || updated == null) return;
    _applyUpdatedUser(updated);
    _showSnack(L10n.of(context).accountResetPasswordDone);
  }

  Future<void> _updateUser(
    AdminUserAccount user, {
    String? systemRole,
    bool? disabled,
    required String successMessage,
  }) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final updated = await widget.api.updateUser(
        userId: user.userId,
        systemRole: systemRole,
        disabled: disabled,
      );
      if (!mounted) return;
      _applyUpdatedUser(updated);
      _showSnack(successMessage);
    } catch (error) {
      if (!mounted) return;
      _showSnack(accountAdminErrorText(error));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _confirmAndDisable(AdminUserAccount user) async {
    final l10n = L10n.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = KimiTokens.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.accountDisableConfirmTitle),
          content: Text(l10n.accountDisableConfirmBody),
          actions: [
            TextButton(
              key: const ValueKey('account-disable-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('account-disable-confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.accountDisableConfirmAction),
            ),
          ],
        );
      },
      useRootNavigator: true,
    );
    if (!mounted || confirmed != true) return;
    await _updateUser(
      user,
      disabled: true,
      successMessage: l10n.accountDisabledSnack,
    );
  }

  Future<void> _openCreateInviteSheet() async {
    final created = await showGentleSheet<AdminInviteItem>(
      context,
      titleRow: Text(L10n.of(context).accountInviteCreateTitle),
      child: _CreateInviteSheet(
        api: widget.api,
        baseUrl: widget.baseUrl,
        onCreated: _onInviteCreated,
      ),
    );
    if (!mounted) return;
    if (created != null) _onInviteCreated(created);
  }

  void _onInviteCreated(AdminInviteItem invite) {
    if (!mounted) return;
    setState(() {
      _invites = <AdminInviteItem>[
        invite,
        ..._invites.where((item) => item.inviteId != invite.inviteId),
      ];
      _invitesError = null;
      _loadingInvites = false;
    });
  }

  Future<void> _revokeInvite(AdminInviteItem invite) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await widget.api.revokeInvite(invite.inviteId);
      if (!mounted) return;
      setState(() {
        _invites = _invites
            .map(
              (item) => item.inviteId == invite.inviteId
                  ? item.copyWith(revoked: true)
                  : item,
            )
            .toList(growable: false);
      });
      _showSnack(L10n.of(context).accountInviteRevokedSnack);
    } catch (error) {
      if (!mounted) return;
      _showSnack(accountAdminErrorText(error));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return MuseScaffold(
      headerActions: [
        MuseCircleButton(
          key: const ValueKey('account-create-open'),
          icon: Icons.person_add_alt_1_rounded,
          tooltip: l10n.accountCreateTooltip,
          onPressed: _openCreateUserSheet,
        ),
      ],
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const ValueKey('account-management-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            kMusePagePaddingH,
            4,
            kMusePagePaddingH,
            64,
          ),
          children: [
            if (widget.headerTitle != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                child: Text(
                  widget.headerTitle!,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            _centered(_buildMembersSection(tokens, l10n)),
            const SizedBox(height: kMuseSectionGap),
            _centered(_buildInvitesSection(tokens, l10n)),
          ],
        ),
      ),
    );
  }

  Widget _centered(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: child,
      ),
    );
  }

  Widget _buildMembersSection(KimiTokens tokens, AppLocalizations l10n) {
    final showCount = !_loadingUsers && _usersError == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              Text(
                l10n.accountSectionTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
              const Spacer(),
              if (showCount)
                Text(
                  l10n.accountMemberCount(_users.length),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
            ],
          ),
        ),
        MuseGroupCard(
          key: const ValueKey('account-users-card'),
          child: _buildMembersCardContent(tokens, l10n),
        ),
      ],
    );
  }

  Widget _buildMembersCardContent(KimiTokens tokens, AppLocalizations l10n) {
    if (_loadingUsers) {
      return _buildSkeleton(
        tokens,
        key: const ValueKey('account-users-skeleton'),
      );
    }
    final error = _usersError;
    if (error != null) {
      if (isAccountAdminForbidden(error)) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 22,
                color: tokens.textTertiary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.accountListForbidden,
                  key: const ValueKey('account-forbidden-notice'),
                  style: TextStyle(
                    fontSize: tokens.fontBase,
                    color: tokens.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('account-list-retry'),
            onPressed: _retryUsers,
            child: Text(l10n.accountListLoadFailed),
          ),
        ),
      );
    }
    if (_users.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Text(
          l10n.accountListEmpty,
          style: TextStyle(
            fontSize: tokens.fontBase,
            color: tokens.textTertiary,
          ),
        ),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < _users.length; i++) {
      if (i > 0) rows.add(const MuseRowDivider(indent: 74));
      rows.add(_buildUserRow(_users[i], tokens, l10n));
    }
    return Column(children: rows);
  }

  Widget _buildUserRow(
    AdminUserAccount user,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final trimmed = user.username.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : trimmed.substring(0, 1).toUpperCase();
    final isMe =
        widget.currentUserId.isNotEmpty && user.userId == widget.currentUserId;
    final roleLabel = user.isAdmin
        ? l10n.accountRoleAdmin
        : l10n.accountRoleMember;
    final subtitle = user.disabled
        ? '$roleLabel${l10n.accountDisabledTag}'
        : roleLabel;
    return InkWell(
      key: ValueKey('account-user-row-${user.userId}'),
      onTap: () => _openUserMenu(user),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kMuseRowPaddingH,
          vertical: kMuseRowPaddingV,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: user.disabled ? tokens.bgMuted : tokens.brandSoft,
                shape: BoxShape.circle,
              ),
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: user.disabled ? tokens.textTertiary : tokens.brand,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: user.disabled
                                ? tokens.textSecondary
                                : tokens.textPrimary,
                          ),
                        ),
                      ),
                      if (isMe)
                        Text(
                          l10n.accountMeSuffix,
                          style: TextStyle(
                            fontSize: tokens.fontXs,
                            fontWeight: FontWeight.w400,
                            color: tokens.textTertiary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: user.disabled
                          ? tokens.warning
                          : tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('account-user-menu-${user.userId}'),
              tooltip: l10n.accountUserMenuTooltip,
              onPressed: () => _openUserMenu(user),
              icon: Icon(Icons.more_horiz_rounded, color: tokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvitesSection(KimiTokens tokens, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
          child: Row(
            children: [
              Text(
                l10n.accountInviteSectionTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
              const Spacer(),
              TextButton(
                key: const ValueKey('invite-create-open'),
                onPressed: _openCreateInviteSheet,
                child: Text(l10n.accountInviteCreateOpen),
              ),
            ],
          ),
        ),
        MuseGroupCard(
          key: const ValueKey('account-invites-card'),
          child: _buildInvitesCardContent(tokens, l10n),
        ),
      ],
    );
  }

  Widget _buildInvitesCardContent(KimiTokens tokens, AppLocalizations l10n) {
    if (_loadingInvites) {
      return _buildSkeleton(
        tokens,
        key: const ValueKey('account-invites-skeleton'),
        rows: 2,
      );
    }
    if (_invitesError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('invite-list-retry'),
            onPressed: _retryInvites,
            child: Text(l10n.accountListLoadFailed),
          ),
        ),
      );
    }
    if (_invites.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Text(
          l10n.accountInviteEmpty,
          style: TextStyle(
            fontSize: tokens.fontBase,
            color: tokens.textTertiary,
          ),
        ),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < _invites.length; i++) {
      if (i > 0) rows.add(const MuseRowDivider(indent: 20));
      rows.add(_buildInviteRow(_invites[i], tokens, l10n));
    }
    return Column(children: rows);
  }

  Widget _buildInviteRow(
    AdminInviteItem invite,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final roleLabel = invite.isAdmin
        ? l10n.accountInviteRoleAdmin
        : l10n.accountInviteRoleMember;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  roleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: invite.isUsable
                        ? tokens.textPrimary
                        : tokens.textTertiary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _inviteStatus(invite, l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: invite.isUsable
                        ? tokens.textSecondary
                        : tokens.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (invite.isUsable)
            TextButton(
              key: ValueKey('invite-revoke-${invite.inviteId}'),
              onPressed: () => _revokeInvite(invite),
              style: TextButton.styleFrom(foregroundColor: tokens.danger),
              child: Text(l10n.accountInviteRevokeAction),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }

  String _inviteStatus(AdminInviteItem invite, AppLocalizations l10n) {
    if (invite.revoked) return l10n.accountInviteRevoked;
    if (invite.isExpired) return l10n.accountInviteExpired;
    final usage = l10n.accountInviteUsage(invite.maxUses, invite.usedCount);
    if (invite.expiresAtMs <= 0) return usage;
    final date = DateTime.fromMillisecondsSinceEpoch(invite.expiresAtMs);
    return '$usage · ${l10n.accountInviteExpiresAt(date.day, date.month)}';
  }

  Widget _buildSkeleton(KimiTokens tokens, {required Key key, int rows = 3}) {
    final barColor = tokens.borderSubtle;
    return Column(
      key: key,
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: barColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 110,
                        height: 12,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 64,
                        height: 10,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SheetFieldLabel extends StatelessWidget {
  const _SheetFieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: tokens.fontSm,
          fontWeight: FontWeight.w500,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}

class _ChoiceOption<T> {
  const _ChoiceOption({
    required this.value,
    required this.label,
    required this.key,
  });

  final T value;
  final String label;
  final Key key;
}

class _ChoiceSelector<T> extends StatelessWidget {
  const _ChoiceSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final List<_ChoiceOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tokens.bgCanvas,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: InkWell(
                key: option.key,
                borderRadius: BorderRadius.circular(tokens.radiusPill),
                onTap: enabled ? () => onChanged(option.value) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: option.value == selected
                        ? tokens.bgElevated
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(tokens.radiusPill),
                  ),
                  child: Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: option.value == selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: option.value == selected
                          ? tokens.textPrimary
                          : tokens.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CreateUserSheet extends StatefulWidget {
  const _CreateUserSheet({required this.api});

  final AccountAdminApi api;

  @override
  State<_CreateUserSheet> createState() => _CreateUserSheetState();
}

class _CreateUserSheetState extends State<_CreateUserSheet> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String _role = 'member';
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = L10n.of(context);
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty) {
      setState(() => _error = l10n.accountUsernameRequired);
      return;
    }
    if (password.length < 8) {
      setState(() => _error = l10n.accountPasswordTooShort);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.api.createUser(
        username: username,
        password: password,
        systemRole: _role,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = accountAdminErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetFieldLabel(l10n.accountUsernameLabel),
        TextField(
          key: const ValueKey('account-create-username'),
          controller: _usernameController,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: l10n.accountUsernameHint,
            fillColor: tokens.bgCanvas,
          ),
        ),
        const SizedBox(height: 12),
        _SheetFieldLabel(l10n.accountPasswordLabel),
        TextField(
          key: const ValueKey('account-create-password'),
          controller: _passwordController,
          obscureText: _obscurePassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: l10n.accountPasswordHint,
            fillColor: tokens.bgCanvas,
            suffixIcon: IconButton(
              key: const ValueKey('account-create-password-visibility'),
              tooltip: _obscurePassword
                  ? l10n.authShowPassword
                  : l10n.authHidePassword,
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword ? KimiIcons.eyeOff : KimiIcons.eye,
                size: 18,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _SheetFieldLabel(l10n.accountRoleLabel),
        _ChoiceSelector<String>(
          key: const ValueKey('account-create-role'),
          options: [
            _ChoiceOption<String>(
              value: 'member',
              label: l10n.accountRoleMember,
              key: const ValueKey('account-create-role-option-member'),
            ),
            _ChoiceOption<String>(
              value: 'admin',
              label: l10n.accountRoleAdmin,
              key: const ValueKey('account-create-role-option-admin'),
            ),
          ],
          selected: _role,
          enabled: !_submitting,
          onChanged: (value) => setState(() => _role = value),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              _error!,
              key: const ValueKey('account-create-error'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('account-create-submit'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(l10n.accountCreating),
                  ],
                )
              : Text(l10n.accountCreateSubmit),
        ),
      ],
    );
  }
}

class _ResetPasswordSheet extends StatefulWidget {
  const _ResetPasswordSheet({required this.api, required this.userId});

  final AccountAdminApi api;
  final String userId;

  @override
  State<_ResetPasswordSheet> createState() => _ResetPasswordSheetState();
}

class _ResetPasswordSheetState extends State<_ResetPasswordSheet> {
  final TextEditingController _passwordController = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = L10n.of(context);
    final password = _passwordController.text;
    if (password.length < 8) {
      setState(() => _error = l10n.accountPasswordTooShort);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final updated = await widget.api.resetPassword(
        userId: widget.userId,
        newPassword: password,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = accountAdminErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetFieldLabel(l10n.accountNewPasswordLabel),
        TextField(
          key: const ValueKey('account-reset-password-field'),
          controller: _passwordController,
          obscureText: _obscure,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: l10n.accountPasswordHint,
            fillColor: tokens.bgCanvas,
            suffixIcon: IconButton(
              key: const ValueKey('account-reset-password-visibility'),
              tooltip: _obscure ? l10n.authShowPassword : l10n.authHidePassword,
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? KimiIcons.eyeOff : KimiIcons.eye, size: 18),
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              _error!,
              key: const ValueKey('account-reset-password-error'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('account-reset-password-submit'),
          onPressed: _submitting ? null : _submit,
          child: Text(l10n.accountResetPasswordSubmit),
        ),
      ],
    );
  }
}

class _CreateInviteSheet extends StatefulWidget {
  const _CreateInviteSheet({
    required this.api,
    required this.baseUrl,
    required this.onCreated,
  });

  final AccountAdminApi api;
  final String baseUrl;
  final ValueChanged<AdminInviteItem> onCreated;

  @override
  State<_CreateInviteSheet> createState() => _CreateInviteSheetState();
}

class _CreateInviteSheetState extends State<_CreateInviteSheet> {
  final TextEditingController _maxUsesController = TextEditingController(
    text: '1',
  );
  String _role = 'member';
  int _expirySeconds = 72 * 3600;
  bool _submitting = false;
  String? _error;
  AdminInviteItem? _created;

  @override
  void dispose() {
    _maxUsesController.dispose();
    super.dispose();
  }

  String _inviteLinkFor(AdminInviteItem invite) {
    final code = invite.code ?? '';
    final base = widget.baseUrl.trim();
    if (base.isNotEmpty && code.isNotEmpty) {
      final trimmed = base.endsWith('/')
          ? base.substring(0, base.length - 1)
          : base;
      return '$trimmed/connect#i=${Uri.encodeComponent(code)}';
    }
    return invite.inviteLink ?? '';
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = L10n.of(context);
    final maxUses = int.tryParse(_maxUsesController.text.trim());
    if (maxUses == null || maxUses < 1 || maxUses > 999) {
      setState(() => _error = l10n.accountInviteMaxUsesInvalid);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.api.createInvite(
        systemRole: _role,
        maxUses: maxUses,
        expiresInSec: _expirySeconds,
      );
      if (!mounted) return;
      widget.onCreated(created);
      setState(() {
        _submitting = false;
        _created = created;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = accountAdminErrorText(error);
      });
    }
  }

  Future<void> _copy(String text) async {
    final l10n = L10n.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.accountCopiedSnack)));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final created = _created;
    if (created != null) {
      return _buildResult(tokens, l10n, created);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetFieldLabel(l10n.accountRoleLabel),
        _ChoiceSelector<String>(
          key: const ValueKey('invite-create-role'),
          options: [
            _ChoiceOption<String>(
              value: 'member',
              label: l10n.accountRoleMember,
              key: const ValueKey('invite-create-role-option-member'),
            ),
            _ChoiceOption<String>(
              value: 'admin',
              label: l10n.accountRoleAdmin,
              key: const ValueKey('invite-create-role-option-admin'),
            ),
          ],
          selected: _role,
          enabled: !_submitting,
          onChanged: (value) => setState(() => _role = value),
        ),
        const SizedBox(height: 12),
        _SheetFieldLabel(l10n.accountInviteMaxUsesLabel),
        TextField(
          key: const ValueKey('invite-create-max-uses'),
          controller: _maxUsesController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: l10n.accountInviteMaxUsesHint,
            fillColor: tokens.bgCanvas,
          ),
        ),
        const SizedBox(height: 12),
        _SheetFieldLabel(l10n.accountInviteExpiryLabel),
        _ChoiceSelector<int>(
          key: const ValueKey('invite-create-expiry'),
          options: [
            _ChoiceOption<int>(
              value: 24 * 3600,
              label: l10n.accountInviteExpiry24h,
              key: const ValueKey('invite-create-expiry-24h'),
            ),
            _ChoiceOption<int>(
              value: 72 * 3600,
              label: l10n.accountInviteExpiry72h,
              key: const ValueKey('invite-create-expiry-72h'),
            ),
            _ChoiceOption<int>(
              value: 7 * 24 * 3600,
              label: l10n.accountInviteExpiry7d,
              key: const ValueKey('invite-create-expiry-7d'),
            ),
          ],
          selected: _expirySeconds,
          enabled: !_submitting,
          onChanged: (value) => setState(() => _expirySeconds = value),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              _error!,
              key: const ValueKey('invite-create-error'),
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('invite-create-submit'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(l10n.accountInviteCreating),
                  ],
                )
              : Text(l10n.accountInviteCreateSubmit),
        ),
      ],
    );
  }

  Widget _buildResult(
    KimiTokens tokens,
    AppLocalizations l10n,
    AdminInviteItem created,
  ) {
    final code = created.code ?? '';
    final link = _inviteLinkFor(created);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.accountInviteCreatedTitle,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.accountInviteCreatedHint,
          style: TextStyle(
            fontSize: tokens.fontSm,
            color: tokens.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        if (code.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: tokens.bgCanvas,
              borderRadius: BorderRadius.circular(tokens.radiusLg),
            ),
            child: Text(
              code,
              key: const ValueKey('invite-created-code'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
                color: tokens.textPrimary,
                fontFamilyFallback: kimiMonoFontFallback,
              ),
            ),
          ),
        if (link.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            link,
            key: const ValueKey('invite-created-link'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontXs,
              color: tokens.textTertiary,
              fontFamilyFallback: kimiMonoFontFallback,
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('invite-copy-link'),
          onPressed: link.isEmpty ? null : () => _copy(link),
          child: Text(l10n.accountInviteCopyLink),
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: const ValueKey('invite-copy-code'),
          style: FilledButton.styleFrom(
            backgroundColor: tokens.brandSoft,
            foregroundColor: tokens.brand,
          ),
          onPressed: code.isEmpty ? null : () => _copy(code),
          child: Text(l10n.accountInviteCopyCode),
        ),
      ],
    );
  }
}
