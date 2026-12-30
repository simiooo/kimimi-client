import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../app/ui/muse_ui.dart';
import '../../../l10n/l10n.dart';

/// 权限最终结论。
enum PermissionOutcome {
  adminFull,
  readWrite,
  readOnly,
  manageOnly,
  noAccess,
  unknown,
}

/// 权限结论来源。
enum PermissionSource {
  instanceAdmin,
  sessionMembers,
  projectRole,
  sessionRestricted,
  notJoined,
  unknown,
}

/// 按三级权限规则算出的最终结果。
@immutable
class PermissionResolution {
  const PermissionResolution({
    required this.outcome,
    required this.source,
    required this.canRead,
    required this.canWrite,
    required this.canManageAcl,
    required this.isUnknown,
  });

  final PermissionOutcome outcome;
  final PermissionSource source;
  final bool canRead;
  final bool canWrite;
  final bool canManageAcl;
  final bool isUnknown;
}

String _norm(String? raw) => (raw ?? '').trim().toLowerCase();

const PermissionResolution _unknown = PermissionResolution(
  outcome: PermissionOutcome.unknown,
  source: PermissionSource.unknown,
  canRead: false,
  canWrite: false,
  canManageAcl: false,
  isUnknown: true,
);

/// 纯函数：严格按服务端三级规则（实例系统角色 → 会话成员名单 → 项目角色）
/// 计算当前用户最终生效权限。
///
/// 1. `systemRole == 'admin'` 直接全权；
/// 2. 会话 `members` 模式优先于项目角色：名单内 `editor`/`owner` 可读写、
///    `viewer` 只读；名单外一律无内容访问权，仅项目 `owner` 保留管理权限；
/// 3. 会话 `inherited` 时沿用项目角色：`owner` 全部、`editor` 读写、
///    `viewer` 只读、`none` 无访问权限。
PermissionResolution resolvePermission({
  String? systemRole,
  String? projectRole,
  String? sessionMode,
  bool inSessionMembers = false,
  String? sessionMemberRole,
}) {
  final sys = _norm(systemRole);
  if (sys == 'admin') {
    return const PermissionResolution(
      outcome: PermissionOutcome.adminFull,
      source: PermissionSource.instanceAdmin,
      canRead: true,
      canWrite: true,
      canManageAcl: true,
      isUnknown: false,
    );
  }
  final proj = _norm(projectRole);
  final mode = _norm(sessionMode);
  final memberRole = _norm(sessionMemberRole);
  if (mode == 'members') {
    if (inSessionMembers) {
      if (memberRole == 'editor' || memberRole == 'owner') {
        return const PermissionResolution(
          outcome: PermissionOutcome.readWrite,
          source: PermissionSource.sessionMembers,
          canRead: true,
          canWrite: true,
          canManageAcl: false,
          isUnknown: false,
        );
      }
      if (memberRole == 'viewer') {
        return const PermissionResolution(
          outcome: PermissionOutcome.readOnly,
          source: PermissionSource.sessionMembers,
          canRead: true,
          canWrite: false,
          canManageAcl: false,
          isUnknown: false,
        );
      }
      return _unknown;
    }
    if (proj == 'owner') {
      return const PermissionResolution(
        outcome: PermissionOutcome.manageOnly,
        source: PermissionSource.sessionRestricted,
        canRead: false,
        canWrite: false,
        canManageAcl: true,
        isUnknown: false,
      );
    }
    if (proj.isNotEmpty) {
      return const PermissionResolution(
        outcome: PermissionOutcome.noAccess,
        source: PermissionSource.sessionRestricted,
        canRead: false,
        canWrite: false,
        canManageAcl: false,
        isUnknown: false,
      );
    }
    return _unknown;
  }
  if (mode == 'inherited') {
    switch (proj) {
      case 'owner':
        return const PermissionResolution(
          outcome: PermissionOutcome.readWrite,
          source: PermissionSource.projectRole,
          canRead: true,
          canWrite: true,
          canManageAcl: true,
          isUnknown: false,
        );
      case 'editor':
        return const PermissionResolution(
          outcome: PermissionOutcome.readWrite,
          source: PermissionSource.projectRole,
          canRead: true,
          canWrite: true,
          canManageAcl: false,
          isUnknown: false,
        );
      case 'viewer':
        return const PermissionResolution(
          outcome: PermissionOutcome.readOnly,
          source: PermissionSource.projectRole,
          canRead: true,
          canWrite: false,
          canManageAcl: false,
          isUnknown: false,
        );
      case 'none':
        return const PermissionResolution(
          outcome: PermissionOutcome.noAccess,
          source: PermissionSource.notJoined,
          canRead: false,
          canWrite: false,
          canManageAcl: false,
          isUnknown: false,
        );
    }
    return _unknown;
  }
  return _unknown;
}

String? _roleLabel(AppLocalizations l10n, String? raw) {
  switch (_norm(raw)) {
    case 'owner':
      return l10n.permOverviewRoleOwner;
    case 'editor':
      return l10n.permOverviewRoleEditor;
    case 'viewer':
      return l10n.permOverviewRoleViewer;
    case 'none':
      return l10n.permOverviewRoleNone;
    default:
      return null;
  }
}

String _outcomeLabel(AppLocalizations l10n, PermissionOutcome outcome) {
  switch (outcome) {
    case PermissionOutcome.adminFull:
      return l10n.permOutcomeAdminFull;
    case PermissionOutcome.readWrite:
      return l10n.permOutcomeReadWrite;
    case PermissionOutcome.readOnly:
      return l10n.permOutcomeReadOnly;
    case PermissionOutcome.manageOnly:
      return l10n.permOutcomeManageOnly;
    case PermissionOutcome.noAccess:
      return l10n.permOutcomeNoAccess;
    case PermissionOutcome.unknown:
      return l10n.permConclusionUnknown;
  }
}

String _sourceLabel(AppLocalizations l10n, PermissionSource source) {
  switch (source) {
    case PermissionSource.instanceAdmin:
      return l10n.permSourceInstanceAdmin;
    case PermissionSource.sessionMembers:
      return l10n.permSourceSessionMembers;
    case PermissionSource.projectRole:
      return l10n.permSourceProjectRole;
    case PermissionSource.sessionRestricted:
      return l10n.permSourceSessionRestricted;
    case PermissionSource.notJoined:
      return l10n.permSourceNotJoined;
    case PermissionSource.unknown:
      return l10n.permConclusionUnknown;
  }
}

/// 三级权限规则说明卡片（实例 / 项目 / 会话）。
class PermissionOverviewCard extends StatelessWidget {
  const PermissionOverviewCard({
    super.key,
    this.systemRole,
    this.projectRole,
    this.sessionMode,
    this.inSessionMembers = false,
    this.sessionMemberRole,
    this.compact = false,
  });

  final String? systemRole;
  final String? projectRole;
  final String? sessionMode;
  final bool inSessionMembers;
  final String? sessionMemberRole;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final resolution = resolvePermission(
      systemRole: systemRole,
      projectRole: projectRole,
      sessionMode: sessionMode,
      inSessionMembers: inSessionMembers,
      sessionMemberRole: sessionMemberRole,
    );
    final sys = _norm(systemRole);
    final instanceCurrent = sys == 'admin'
        ? l10n.permOverviewCurrentAdmin
        : sys == 'member'
        ? l10n.permOverviewCurrentMember
        : null;
    final projectRoleLabel = _roleLabel(l10n, projectRole);
    final projectCurrent = projectRoleLabel == null
        ? null
        : l10n.permOverviewProjectCurrent(projectRoleLabel);
    final mode = _norm(sessionMode);
    String? sessionCurrent;
    if (mode == 'members') {
      final memberLabel = _roleLabel(l10n, sessionMemberRole);
      final suffix = inSessionMembers
          ? (memberLabel == null
                ? ''
                : ' · ${l10n.permOverviewSessionInList(memberLabel)}')
          : ' · ${l10n.permOverviewSessionNotInList}';
      sessionCurrent = '${l10n.permOverviewSessionMembers}$suffix';
    } else if (mode == 'inherited') {
      sessionCurrent = l10n.permOverviewSessionInherited;
    }
    final conclusion = resolution.isUnknown
        ? l10n.permConclusionUnknown
        : l10n.permConclusionLine(
            _outcomeLabel(l10n, resolution.outcome),
            _sourceLabel(l10n, resolution.source),
          );
    final conclusionWidget = Container(
      key: const ValueKey('permission-overview-conclusion'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 7 : 10,
      ),
      decoration: BoxDecoration(
        color: kimiSelectedFill(context),
        borderRadius: BorderRadius.circular(compact ? 14 : 18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              resolution.isUnknown
                  ? Icons.info_outline
                  : Icons.verified_user_outlined,
              size: compact ? 14 : 16,
              color: resolution.isUnknown ? tokens.textSecondary : tokens.brand,
            ),
          ),
          SizedBox(width: compact ? 6 : 8),
          Expanded(
            child: Text(
              conclusion,
              style: TextStyle(
                fontSize: compact ? tokens.fontXs : tokens.fontSm,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    if (compact) {
      return MuseGroupCard(
        key: const ValueKey('permission-overview-card'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CompactLevelRow(
              index: '1',
              icon: Icons.computer_outlined,
              title: l10n.permOverviewInstanceTitle,
              current: instanceCurrent,
            ),
            const SizedBox(height: 8),
            _CompactLevelRow(
              index: '2',
              icon: Icons.folder_outlined,
              title: l10n.permOverviewProjectTitle,
              current: projectCurrent,
            ),
            const SizedBox(height: 8),
            _CompactLevelRow(
              index: '3',
              icon: Icons.forum_outlined,
              title: l10n.permOverviewSessionTitle,
              current: sessionCurrent,
            ),
            const SizedBox(height: 10),
            conclusionWidget,
          ],
        ),
      );
    }
    return MuseGroupCard(
      key: const ValueKey('permission-overview-card'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LevelBlock(
            index: '1',
            icon: Icons.computer_outlined,
            title: l10n.permOverviewInstanceTitle,
            description: l10n.permOverviewInstanceDesc,
            current: instanceCurrent,
          ),
          const SizedBox(height: 14),
          _LevelBlock(
            index: '2',
            icon: Icons.folder_outlined,
            title: l10n.permOverviewProjectTitle,
            description: l10n.permOverviewProjectDesc,
            current: projectCurrent,
          ),
          const SizedBox(height: 14),
          _LevelBlock(
            index: '3',
            icon: Icons.forum_outlined,
            title: l10n.permOverviewSessionTitle,
            description: l10n.permOverviewSessionDesc,
            current: sessionCurrent,
          ),
          const SizedBox(height: 14),
          conclusionWidget,
        ],
      ),
    );
  }
}

class _LevelBlock extends StatelessWidget {
  const _LevelBlock({
    required this.index,
    required this.icon,
    required this.title,
    required this.description,
    this.current,
  });

  final String index;
  final IconData icon;
  final String title;
  final String description;
  final String? current;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.bgCanvas,
            shape: BoxShape.circle,
          ),
          child: Text(
            index,
            style: TextStyle(
              fontSize: tokens.fontXs,
              fontWeight: FontWeight.w700,
              color: tokens.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(icon, size: 16, color: tokens.textSecondary),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  if (current != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8, top: 2),
                        child: Text(
                          current!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: tokens.fontXs,
                            color: tokens.textTertiary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactLevelRow extends StatelessWidget {
  const _CompactLevelRow({
    required this.index,
    required this.icon,
    required this.title,
    this.current,
  });

  final String index;
  final IconData icon;
  final String title;
  final String? current;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Row(
      children: [
        Text(
          index,
          style: TextStyle(
            fontSize: tokens.fontXs,
            fontWeight: FontWeight.w700,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(width: 6),
        Icon(icon, size: 14, color: tokens.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontSm,
              fontWeight: FontWeight.w500,
              color: tokens.textPrimary,
            ),
          ),
        ),
        if (current != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              current!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: tokens.fontXs,
                color: tokens.textTertiary,
              ),
            ),
          ),
      ],
    );
  }
}

/// 以干净的底部弹层展示三级权限规则说明。
Future<void> showPermissionOverviewSheet(
  BuildContext context, {
  String? systemRole,
  String? projectRole,
  String? sessionMode,
  bool inSessionMembers = false,
  String? sessionMemberRole,
  String? projectName,
}) {
  final l10n = L10n.of(context);
  final tokens = KimiTokens.of(context);
  final name = projectName?.trim() ?? '';
  return showGentleSheet<void>(
    context,
    titleRow: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.permSheetTitle),
        if (name.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textTertiary,
              ),
            ),
          ),
      ],
    ),
    child: PermissionOverviewCard(
      systemRole: systemRole,
      projectRole: projectRole,
      sessionMode: sessionMode,
      inSessionMembers: inSessionMembers,
      sessionMemberRole: sessionMemberRole,
    ),
  );
}
