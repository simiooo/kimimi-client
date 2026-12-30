import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_tokens.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';
import '../application/session_acl_controller.dart';
import '../data/session_acl_api.dart';
import '../domain/session_acl_models.dart';
import 'permission_overview_card.dart';

String _roleOptionLabel(String role, AppLocalizations l10n) {
  return role == SessionAclRoles.editor
      ? l10n.sessAclRoleEditor
      : l10n.sessAclRoleViewer;
}

String _avatarInitial(String label) {
  final trimmed = label.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.substring(0, 1).toUpperCase();
}

/// 会话级 ACL 权限管理页（手机单列 / 平板内容最大宽 900 居中）。
class SessionAclPage extends StatefulWidget {
  const SessionAclPage({
    super.key,
    required this.api,
    required this.sessionId,
    this.canManage = true,
    this.onClose,
    this.userSearchLoader,
    this.popOnSave = true,
    this.isSheet = false,
    this.systemRole,
    this.projectRole,
    this.currentUserId,
  });

  final SessionAclApi api;
  final String sessionId;

  /// 是否可管理；传 null 视为未知（尝试允许，保存返回 403 后自动切只读）。
  final bool? canManage;

  /// 可选：当前用户在实例层的系统角色（`admin` / `member`）。
  final String? systemRole;

  /// 可选：当前用户在所属项目的角色（`owner` / `editor` / `viewer` / `none`）。
  final String? projectRole;

  /// 可选：当前用户 ID，用于在会话成员名单中定位自己的角色。
  final String? currentUserId;
  final VoidCallback? onClose;
  final UserSearchLoader? userSearchLoader;

  /// 保存成功后是否自动 `Navigator.pop`；测试可传 false 保持页面。
  final bool popOnSave;

  /// 底部弹窗内嵌形态（无 AppBar，自带拖拽把手与标题栏）。
  final bool isSheet;

  @override
  State<SessionAclPage> createState() => _SessionAclPageState();
}

class _SessionAclPageState extends State<SessionAclPage> {
  late SessionAclController _controller;
  final TextEditingController _addMemberController = TextEditingController();
  Timer? _searchDebounce;
  List<SessionAclMemberModel> _suggestions = const <SessionAclMemberModel>[];
  String? _selectedLabel;
  String _addRole = SessionAclRoles.editor;
  String? _addError;
  bool _searching = false;
  int _searchSeq = 0;
  bool _permissionDenied = false;

  bool get _canEdit => (widget.canManage ?? true) && !_permissionDenied;

  @override
  void initState() {
    super.initState();
    _controller = _buildController();
    unawaited(_controller.load());
  }

  SessionAclController _buildController() {
    return SessionAclController(api: widget.api, sessionId: widget.sessionId);
  }

  @override
  void didUpdateWidget(covariant SessionAclPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId != widget.sessionId ||
        oldWidget.api != widget.api) {
      _searchDebounce?.cancel();
      _controller.dispose();
      _controller = _buildController();
      _permissionDenied = false;
      _suggestions = const <SessionAclMemberModel>[];
      _selectedLabel = null;
      _addMemberController.clear();
      unawaited(_controller.load());
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _addMemberController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onAddMemberTextChanged(String value) {
    if (_addError != null) setState(() => _addError = null);
    _selectedLabel = null;
    final loader = widget.userSearchLoader;
    if (loader == null) return;
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      _searchSeq++;
      setState(() {
        _suggestions = const <SessionAclMemberModel>[];
        _searching = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(query, loader));
    });
  }

  Future<void> _runSearch(String query, UserSearchLoader loader) async {
    final seq = ++_searchSeq;
    if (mounted) setState(() => _searching = true);
    try {
      final results = await loader(query);
      if (!mounted || seq != _searchSeq) return;
      if (_addMemberController.text.trim() != query) return;
      setState(() {
        _suggestions = List<SessionAclMemberModel>.unmodifiable(results);
        _searching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _suggestions = const <SessionAclMemberModel>[];
        _searching = false;
      });
    }
  }

  void _selectSuggestion(SessionAclMemberModel member) {
    _searchDebounce?.cancel();
    _searchSeq++;
    _addMemberController.text = member.userId;
    setState(() {
      _selectedLabel = member.displayLabel;
      _suggestions = const <SessionAclMemberModel>[];
      _searching = false;
      _addError = null;
    });
  }

  void _handleAddMember() {
    if (!_canEdit || _controller.isSaving) return;
    final userId = _addMemberController.text.trim();
    if (userId.isEmpty) {
      setState(() => _addError = L10n.of(context).sessAclUserIdRequired);
      return;
    }
    final label = _selectedLabel;
    final added = _controller.addMember(
      userId,
      label: (label != null && label.trim().isNotEmpty && label != userId)
          ? label
          : null,
      role: _addRole,
    );
    if (!added) {
      final exists = _controller.draftMembers.any((m) => m.userId == userId);
      final l10n = L10n.of(context);
      setState(
        () => _addError = exists
            ? l10n.sessAclMemberExists
            : l10n.sessAclCannotAddMember,
      );
      return;
    }
    _addMemberController.clear();
    _searchDebounce?.cancel();
    _searchSeq++;
    setState(() {
      _suggestions = const <SessionAclMemberModel>[];
      _selectedLabel = null;
      _addError = null;
    });
  }

  Future<void> _handleSave() async {
    final saved = await _controller.save();
    if (!mounted) return;
    if (!saved) {
      if (_controller.saveBlockedByPermission) {
        setState(() => _permissionDenied = true);
      }
      return;
    }
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(L10n.of(context).sessAclSaved)));
    widget.onClose?.call();
    if (widget.popOnSave && mounted) {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final content = _buildContent(context);
        if (widget.isSheet) {
          final theme = Theme.of(context);
          final l10n = L10n.of(context);
          return Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.2,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.sessAclTitle,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          key: const Key('session-acl-close'),
                          tooltip: l10n.commonClose,
                          onPressed:
                              widget.onClose ??
                              () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: content),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(L10n.of(context).sessAclTitle),
            leading: widget.onClose != null
                ? IconButton(
                    key: const Key('session-acl-close'),
                    tooltip: L10n.of(context).commonClose,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  )
                : null,
          ),
          body: SafeArea(top: false, child: content),
        );
      },
    );
  }

  Widget _buildOverviewCard(SessionAclController controller) {
    final acl = controller.acl;
    final uid = widget.currentUserId?.trim() ?? '';
    var inMembers = false;
    String? memberRole;
    if (acl != null && uid.isNotEmpty) {
      for (final member in acl.members) {
        if (member.userId == uid) {
          inMembers = true;
          memberRole = member.role;
          break;
        }
      }
    }
    return PermissionOverviewCard(
      systemRole: widget.systemRole,
      projectRole: widget.projectRole,
      sessionMode: acl?.visibility,
      inSessionMembers: inMembers,
      sessionMemberRole: memberRole,
    );
  }

  Widget _buildContent(BuildContext context) {
    final controller = _controller;
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    if (controller.isLoading && controller.acl == null) {
      return SingleChildScrollView(
        key: const Key('session-acl-loading'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildOverviewCard(controller),
                const SizedBox(height: 12),
                MuseGroupCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.sessAclLoadingHint,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: tokens.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (controller.errorMessage != null && controller.acl == null) {
      return _buildErrorState(context, controller.errorMessage!);
    }
    final canEdit = _canEdit;
    final isSaving = controller.isSaving;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildOverviewCard(controller),
                    const SizedBox(height: 12),
                    if (!canEdit && controller.saveError != null) ...[
                      _buildSaveErrorBanner(tokens, controller.saveError!),
                      const SizedBox(height: 12),
                    ],
                    if (!canEdit) _buildReadOnlyHint(tokens),
                    if (!canEdit) const SizedBox(height: 12),
                    _buildVisibilityCard(
                      context,
                      controller,
                      canEdit: canEdit,
                      isSaving: isSaving,
                    ),
                    const SizedBox(height: 12),
                    if (controller.draftVisibility ==
                        SessionAclVisibilities.members)
                      _buildMembersCard(
                        context,
                        controller,
                        canEdit: canEdit,
                        isSaving: isSaving,
                      )
                    else
                      _buildInheritedHint(context),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (canEdit) _buildBottomBar(context, controller),
      ],
    );
  }

  Widget _buildErrorState(BuildContext context, String message) {
    final theme = Theme.of(context);
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildOverviewCard(_controller),
              const SizedBox(height: 12),
              MuseGroupCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 20,
                            color: tokens.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.sessAclErrorTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        key: const Key('session-acl-error'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const Key('session-acl-retry'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          elevation: 0,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(22),
                            side: BorderSide.none,
                          ),
                        ),
                        onPressed: () =>
                            unawaited(_controller.load(force: true)),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(l10n.commonRetry),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSaveErrorBanner(KimiTokens tokens, String message) {
    return Container(
      key: const Key('acl-readonly-save-error-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: tokens.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              key: const Key('acl-save-error'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyHint(KimiTokens tokens) {
    return Container(
      key: const Key('session-acl-readonly-hint'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 18, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              L10n.of(context).sessAclReadOnlyHint,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisibilityCard(
    BuildContext context,
    SessionAclController controller, {
    required bool canEdit,
    required bool isSaving,
  }) {
    final enabled = canEdit && !isSaving;
    return MuseGroupCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              L10n.of(context).sessAclVisibilityTitle,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          RadioGroup<String>(
            groupValue: controller.draftVisibility,
            onChanged: (value) {
              if (value == null || !enabled) return;
              controller.setVisibility(value);
            },
            child: Column(
              children: [
                RadioListTile<String>(
                  key: const Key('acl-visibility-inherited'),
                  value: SessionAclVisibilities.inherited,
                  enabled: enabled,
                  title: Text(L10n.of(context).sessAclInheritedTitle),
                  subtitle: Text(L10n.of(context).sessAclInheritedSubtitle),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                RadioListTile<String>(
                  key: const Key('acl-visibility-members'),
                  value: SessionAclVisibilities.members,
                  enabled: enabled,
                  title: Text(L10n.of(context).sessAclMembersTitle),
                  subtitle: Text(L10n.of(context).sessAclMembersSubtitle),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildInheritedHint(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      key: const Key('acl-inherited-hint'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 20, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              L10n.of(context).sessAclInheritedHint,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersCard(
    BuildContext context,
    SessionAclController controller, {
    required bool canEdit,
    required bool isSaving,
  }) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final members = controller.draftMembers;
    return MuseGroupCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                L10n.of(context).sessAclMembersHeading,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (members.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Text(
                  L10n.of(context).sessAclMembersEmpty,
                  key: const Key('acl-members-empty'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              )
            else
              for (final member in members)
                _buildMemberRow(
                  context,
                  controller,
                  member,
                  canEdit: canEdit,
                  isSaving: isSaving,
                ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _buildAddMemberArea(context, controller, isSaving: isSaving),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMemberRow(
    BuildContext context,
    SessionAclController controller,
    SessionAclMemberDraft member, {
    required bool canEdit,
    required bool isSaving,
  }) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final avatar = CircleAvatar(
      radius: 18,
      backgroundColor: tokens.brandSoft,
      child: Text(
        _avatarInitial(member.label),
        style: theme.textTheme.labelMedium?.copyWith(
          color: tokens.brand,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final info = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            member.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            member.userId,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: tokens.textTertiary,
            ),
          ),
        ],
      ),
    );
    final Widget roleControl;
    if (member.isOwner) {
      roleControl = Container(
        key: ValueKey('acl-member-owner-role-${member.userId}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Text(
          l10n.sessAclOwner,
          style: theme.textTheme.labelSmall?.copyWith(
            color: tokens.textSecondary,
          ),
        ),
      );
    } else if (canEdit) {
      roleControl = DropdownButton<String>(
        key: ValueKey('acl-member-role-${member.userId}'),
        value: member.role,
        isDense: true,
        underline: const SizedBox.shrink(),
        items: [
          for (final role in SessionAclRoles.editableRoles)
            DropdownMenuItem<String>(
              value: role,
              child: Text(
                _roleOptionLabel(role, l10n),
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
        onChanged: isSaving
            ? null
            : (value) {
                if (value != null) {
                  controller.setMemberRole(member.userId, value);
                }
              },
      );
    } else {
      roleControl = Text(
        member.isOwner
            ? l10n.sessAclOwner
            : _roleOptionLabel(member.role, l10n),
        key: ValueKey('acl-member-role-readonly-${member.userId}'),
        style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
      );
    }
    final deleteButton = (!member.isOwner && canEdit)
        ? IconButton(
            key: ValueKey('acl-member-remove-${member.userId}'),
            tooltip: l10n.sessAclRemoveMember,
            onPressed: isSaving
                ? null
                : () => controller.removeMember(member.userId),
            icon: Icon(Icons.close, size: 18, color: tokens.textSecondary),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    avatar,
                    const SizedBox(width: 10),
                    info,
                    ?deleteButton,
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 46, top: 2),
                  child: roleControl,
                ),
              ],
            );
          }
          return Row(
            children: [
              avatar,
              const SizedBox(width: 10),
              info,
              const SizedBox(width: 8),
              roleControl,
              ?deleteButton,
            ],
          );
        },
      ),
    );
  }

  Widget _buildAddMemberArea(
    BuildContext context,
    SessionAclController controller, {
    required bool isSaving,
  }) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final hasLoader = widget.userSearchLoader != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.sessAclAddMember,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('acl-add-member-field'),
          controller: _addMemberController,
          enabled: !isSaving,
          textInputAction: TextInputAction.done,
          onChanged: _onAddMemberTextChanged,
          onSubmitted: (_) => _handleAddMember(),
          decoration: InputDecoration(
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            hintText: hasLoader
                ? l10n.sessAclSearchHint
                : l10n.sessAclUserIdHint,
            prefixIcon: const Icon(Icons.search, size: 18),
          ),
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.sessAclSearching,
              key: const Key('acl-search-loading'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: tokens.textTertiary,
              ),
            ),
          ),
        if (_suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Material(
              key: const Key('acl-suggestions'),
              color: tokens.bgSurface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Column(
                children: [
                  for (final member in _suggestions)
                    ListTile(
                      key: ValueKey('acl-suggestion-${member.userId}'),
                      dense: true,
                      title: Text(member.displayLabel),
                      subtitle: Text(member.userId),
                      trailing: Text(
                        _roleOptionLabel(member.role, l10n),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                      onTap: () => _selectSuggestion(member),
                    ),
                ],
              ),
            ),
          ),
        if (_addError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _addError!,
              key: const Key('acl-add-member-error'),
              style: theme.textTheme.bodySmall?.copyWith(color: tokens.danger),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              key: const Key('acl-add-role-editor'),
              label: Text(l10n.sessAclRoleEditorShort),
              selected: _addRole == SessionAclRoles.editor,
              onSelected: isSaving
                  ? null
                  : (_) => setState(() => _addRole = SessionAclRoles.editor),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              key: const Key('acl-add-role-viewer'),
              label: Text(l10n.sessAclRoleViewerShort),
              selected: _addRole == SessionAclRoles.viewer,
              onSelected: isSaving
                  ? null
                  : (_) => setState(() => _addRole = SessionAclRoles.viewer),
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              key: const Key('acl-add-member-button'),
              onPressed: isSaving ? null : _handleAddMember,
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: Text(l10n.sessAclAdd),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    SessionAclController controller,
  ) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    return Container(
      key: const Key('acl-bottom-bar'),
      decoration: BoxDecoration(color: tokens.bgElevated),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (controller.saveError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 16,
                            color: tokens.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              controller.saveError!,
                              key: const Key('acl-save-error'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: tokens.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      if (controller.isDirty) ...[
                        Container(
                          key: const Key('acl-dirty-dot'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tokens.warning,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.sessAclDirty,
                          key: const Key('acl-dirty-indicator'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.warning,
                          ),
                        ),
                      ],
                      const Spacer(),
                      TextButton(
                        key: const Key('acl-discard-button'),
                        onPressed: (controller.isDirty && !controller.isSaving)
                            ? controller.discardChanges
                            : null,
                        child: Text(l10n.sessAclDiscard),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const Key('acl-save-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.brand,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Color.alphaBlend(
                            tokens.textPrimary.withValues(alpha: 0.06),
                            tokens.bgCanvas,
                          ),
                          disabledForegroundColor: tokens.textTertiary,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          elevation: 0,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(22),
                            side: BorderSide.none,
                          ),
                        ),
                        onPressed: (!controller.isDirty || controller.isSaving)
                            ? null
                            : _handleSave,
                        child: controller.isSaving
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(l10n.sessAclSaving),
                                ],
                              )
                            : Text(l10n.sessAclSave),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 弹出会话级 ACL 权限管理 BottomSheet。
Future<void> showSessionAclSheet(
  BuildContext context, {
  required SessionAclApi api,
  required String sessionId,
  bool? canManage = true,
  VoidCallback? onClose,
  UserSearchLoader? userSearchLoader,
  String? systemRole,
  String? projectRole,
  String? currentUserId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: false,
    elevation: 0,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      side: BorderSide.none,
    ),
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.of(sheetContext).size.height * 0.9,
      child: SessionAclPage(
        api: api,
        sessionId: sessionId,
        canManage: canManage,
        onClose: onClose,
        userSearchLoader: userSearchLoader,
        isSheet: true,
        systemRole: systemRole,
        projectRole: projectRole,
        currentUserId: currentUserId,
      ),
    ),
  );
}
