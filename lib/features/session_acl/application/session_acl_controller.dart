import 'package:flutter/foundation.dart';
import 'package:ulid/ulid.dart';

import '../data/session_acl_api.dart';
import '../domain/session_acl_models.dart';

/// 会话级 ACL 状态与编辑控制器。
///
/// 保存采用同步闩锁防连点；失败时保留本地编辑态与同一幂等键，便于用户
/// 修改/重试；表单 payload 变化时自动生成新的幂等键。
class SessionAclController extends ChangeNotifier {
  SessionAclController({
    required this.api,
    required this.sessionId,
    String Function()? idGenerator,
    this.onSaved,
  }) : _idGenerator = idGenerator ?? (() => Ulid().toString());

  final SessionAclApi api;
  final String sessionId;
  final String Function() _idGenerator;
  final void Function(SessionAclModel acl)? onSaved;

  SessionAclModel? _snapshot;
  List<SessionAclMemberDraft> _draftMembers = const <SessionAclMemberDraft>[];
  String _draftVisibility = SessionAclVisibilities.inherited;

  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;
  String? _errorMessage;
  String? _saveError;
  bool _saveBlockedByPermission = false;
  String? _pendingIdempotencyKey;
  String? _pendingPayloadSignature;

  SessionAclModel? get acl => _snapshot;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isDisposed => _disposed;

  /// 加载失败错误文案（整页占位）。
  String? get errorMessage => _errorMessage;

  /// 内联保存错误文案（不清空表单）。
  String? get saveError => _saveError;

  /// 最近一次保存是否因权限不足失败（用于自动切只读提示）。
  bool get saveBlockedByPermission => _saveBlockedByPermission;

  List<SessionAclMemberDraft> get draftMembers =>
      List<SessionAclMemberDraft>.unmodifiable(_draftMembers);
  String get draftVisibility => _draftVisibility;

  /// 与已加载服务端快照是否存在未保存更改。
  ///
  /// 切到 `inherited` 时本地保留的 `draftMembers` 不参与有效 payload 比较，
  /// 因为服务端在 `inherited` 下会清空成员。
  bool get isDirty {
    final snapshot = _snapshot;
    if (snapshot == null) return false;
    final snapVisibility = normalizeSessionAclVisibility(snapshot.visibility);
    if (_draftVisibility != snapVisibility) return true;
    final effectiveDrafts = _draftVisibility == SessionAclVisibilities.members
        ? _draftMembers
        : const <SessionAclMemberDraft>[];
    final snapRoles = <String, String>{
      for (final member in snapshot.members)
        member.userId: normalizeSessionAclRole(member.role),
    };
    final draftRoles = <String, String>{
      for (final member in effectiveDrafts)
        member.userId: normalizeSessionAclRole(member.role),
    };
    if (snapRoles.length != draftRoles.length) return true;
    for (final entry in draftRoles.entries) {
      if (snapRoles[entry.key] != entry.value) return true;
    }
    return false;
  }

  /// 拉取服务端权限并初始化编辑态。
  ///
  /// 默认不覆盖已加载后用户尚未保存的编辑（[isDirty] 为 true 时直接返回）；
  /// 传入 `force: true` 才会强制覆盖。
  Future<void> load({bool force = false}) async {
    if (_disposed) return;
    if (!force && isDirty) return;
    _isLoading = true;
    _errorMessage = null;
    _notifyIfAlive();
    try {
      final acl = await api.getSessionAcl(sessionId);
      if (_disposed) return;
      _snapshot = acl;
      _resetDraftFromSnapshot(acl);
      _errorMessage = null;
      _saveError = null;
      _saveBlockedByPermission = false;
      _pendingIdempotencyKey = null;
      _pendingPayloadSignature = null;
    } catch (error) {
      if (_disposed) return;
      _errorMessage = sessionAclErrorText(error, duringLoad: true);
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _notifyIfAlive();
      }
    }
  }

  void _resetDraftFromSnapshot(SessionAclModel snapshot) {
    _draftVisibility = normalizeSessionAclVisibility(snapshot.visibility);
    _draftMembers = List<SessionAclMemberDraft>.unmodifiable(
      <SessionAclMemberDraft>[
        for (final member in snapshot.members)
          SessionAclMemberDraft.fromModel(member),
      ],
    );
  }

  /// 切换访问方式；切到 `inherited` 时保留本地 `draftMembers` 不清空，
  /// 方便用户切回 `members` 不丢刚配好的名单。
  void setVisibility(String visibility) {
    if (_disposed) return;
    final normalized = normalizeSessionAclVisibility(visibility);
    if (_draftVisibility == normalized) return;
    _draftVisibility = normalized;
    _saveError = null;
    _notifyIfAlive();
  }

  String? _editableRole(String role) {
    final normalized = role.trim().toLowerCase();
    if (normalized == SessionAclRoles.viewer ||
        normalized == SessionAclRoles.editor) {
      return normalized;
    }
    return null;
  }

  /// 添加成员。空白 userId、非法角色（非 viewer/editor）或目标为 owner 时
  /// 返回 false 且不修改列表；重复 userId 不新增行，改为更新其角色（新增
  /// 返回 true，重复/更新返回 false）。
  bool addMember(
    String userId, {
    String? label,
    String role = SessionAclRoles.editor,
  }) {
    if (_disposed) return false;
    final uid = userId.trim();
    if (uid.isEmpty) return false;
    final normalizedRole = _editableRole(role);
    if (normalizedRole == null) return false;
    final trimmedLabel = (label ?? '').trim();
    final existingIndex = _draftMembers.indexWhere((m) => m.userId == uid);
    if (existingIndex >= 0) {
      final existing = _draftMembers[existingIndex];
      if (existing.isOwner) return false;
      final updated = existing.copyWith(
        role: normalizedRole,
        label: trimmedLabel.isEmpty ? null : trimmedLabel,
      );
      if (updated != existing) {
        final next = List<SessionAclMemberDraft>.of(_draftMembers);
        next[existingIndex] = updated;
        _draftMembers = List.unmodifiable(next);
        _saveError = null;
        _notifyIfAlive();
      }
      return false;
    }
    final draft = SessionAclMemberDraft(
      userId: uid,
      label: trimmedLabel.isEmpty ? uid : trimmedLabel,
      role: normalizedRole,
    );
    _draftMembers = List.unmodifiable(<SessionAclMemberDraft>[
      ..._draftMembers,
      draft,
    ]);
    _saveError = null;
    _notifyIfAlive();
    return true;
  }

  /// 移除成员；`owner` 受保护不可移除，返回 false。
  bool removeMember(String userId) {
    if (_disposed) return false;
    final index = _draftMembers.indexWhere((m) => m.userId == userId);
    if (index < 0) return false;
    if (_draftMembers[index].isOwner) return false;
    final next = List<SessionAclMemberDraft>.of(_draftMembers)..removeAt(index);
    _draftMembers = List.unmodifiable(next);
    _saveError = null;
    _notifyIfAlive();
    return true;
  }

  /// 修改成员角色；仅接受 `viewer`/`editor`，`owner` 受保护不可修改。
  bool setMemberRole(String userId, String role) {
    if (_disposed) return false;
    final normalizedRole = _editableRole(role);
    if (normalizedRole == null) return false;
    final index = _draftMembers.indexWhere((m) => m.userId == userId);
    if (index < 0) return false;
    final existing = _draftMembers[index];
    if (existing.isOwner) return false;
    if (existing.role == normalizedRole) return true;
    final next = List<SessionAclMemberDraft>.of(_draftMembers);
    next[index] = existing.copyWith(role: normalizedRole);
    _draftMembers = List.unmodifiable(next);
    _saveError = null;
    _notifyIfAlive();
    return true;
  }

  /// 放弃未保存更改，重置回已保存快照。
  void discardChanges() {
    if (_disposed) return;
    final snapshot = _snapshot;
    if (snapshot == null) return;
    _resetDraftFromSnapshot(snapshot);
    _saveError = null;
    _saveBlockedByPermission = false;
    _pendingIdempotencyKey = null;
    _pendingPayloadSignature = null;
    _notifyIfAlive();
  }

  /// 保存权限（同步闩锁防连点；并发调用只发一次 PUT）。
  ///
  /// 失败时表单内容与待用幂等键保留；payload 变化后自动换新键。
  Future<bool> save({String? idempotencyKey}) async {
    if (_disposed || _isSaving) return false;
    final snapshot = _snapshot;
    if (snapshot == null) return false;
    _isSaving = true;
    _saveError = null;
    _saveBlockedByPermission = false;
    final visibility = _draftVisibility;
    final payloadMembers = visibility == SessionAclVisibilities.members
        ? <SessionAclMemberInput>[
            for (final member in _draftMembers)
              if (!member.isOwner &&
                  SessionAclRoles.editableRoles.contains(member.role))
                SessionAclMemberInput(userId: member.userId, role: member.role),
          ]
        : const <SessionAclMemberInput>[];
    final sortedForSignature = List<SessionAclMemberInput>.of(payloadMembers)
      ..sort((a, b) => a.userId.compareTo(b.userId));
    final signature =
        '$visibility|${sortedForSignature.map((m) => '${m.userId}:${m.role}').join(',')}';
    final explicitKey = idempotencyKey?.trim() ?? '';
    final String key;
    if (explicitKey.isNotEmpty) {
      key = explicitKey;
    } else if (_pendingIdempotencyKey != null &&
        _pendingPayloadSignature == signature) {
      key = _pendingIdempotencyKey!;
    } else {
      key = _idGenerator();
    }
    _pendingIdempotencyKey = key;
    _pendingPayloadSignature = signature;
    _notifyIfAlive();
    try {
      final newAcl = await api.updateSessionAcl(
        sessionId,
        visibility: visibility,
        members: payloadMembers,
        idempotencyKey: key,
      );
      if (_disposed) return false;
      _snapshot = newAcl;
      _resetDraftFromSnapshot(newAcl);
      _pendingIdempotencyKey = null;
      _pendingPayloadSignature = null;
      _saveError = null;
      _saveBlockedByPermission = false;
      _isSaving = false;
      _notifyIfAlive();
      onSaved?.call(newAcl);
      return true;
    } catch (error) {
      if (_disposed) return false;
      _isSaving = false;
      _saveError = sessionAclErrorText(error);
      _saveBlockedByPermission = isSessionAclForbidden(error);
      _notifyIfAlive();
      return false;
    }
  }

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
