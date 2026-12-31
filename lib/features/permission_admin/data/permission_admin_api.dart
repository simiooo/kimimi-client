import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/instance_admin/data/instance_admin_api.dart';
import 'package:kimi_client/features/permission_admin/domain/permission_models.dart';
import 'package:kimi_client/l10n/l10n.dart';

class PermissionAdminApi {
  PermissionAdminApi({required this.client});

  final HostApiClient client;

  static const String _base = '/api/v1/admin/permissions';

  Map<String, dynamic> _map(EnvelopeResponse res) =>
      res.dataMap ?? <String, dynamic>{};

  List<Map<String, dynamic>> _listOf(Object? raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      for (final e in raw)
        if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  Future<PermissionOverviewData> loadOverview() async {
    final res = await client.get('$_base/overview');
    return PermissionOverviewData.fromJson(_map(res));
  }

  Future<List<PermUserItem>> listUsers() async {
    final res = await client.get(
      '/api/v1/admin/users',
      queryParameters: const <String, dynamic>{'limit': 200, 'offset': 0},
    );
    return <PermUserItem>[
      for (final m in _listOf(_map(res)['items'] ?? res.data))
        PermUserItem.fromJson(m),
    ];
  }

  Future<List<PermProjectItem>> listProjects() async {
    final res = await client.get(
      '/api/v1/projects',
      queryParameters: const <String, dynamic>{'include_archived': false},
    );
    final data = _map(res);
    final rawItems = data['items'] ?? (res.data is List ? res.data : const []);
    final out = <PermProjectItem>[];
    for (final m in _listOf(rawItems)) {
      final item = PermProjectItem.fromJson(m);
      if (item.workspaceId.isNotEmpty &&
          !out.any((e) => e.workspaceId == item.workspaceId)) {
        out.add(item);
      }
    }
    return out;
  }

  Future<void> updateInstancePolicy(String policy) async {
    await client.put(
      '$_base/policy',
      data: <String, dynamic>{'unclaimed_policy': policy},
    );
  }

  Future<void> updateUserPolicy(String userId, PermUserPolicy policy) async {
    await client.put(
      '$_base/users/${Uri.encodeComponent(userId)}/policy',
      data: policy.toJson(),
    );
  }

  Future<void> updateUserSystemRole(String userId, String systemRole) async {
    await client.patch(
      '/api/v1/admin/users/${Uri.encodeComponent(userId)}',
      data: <String, dynamic>{'system_role': systemRole},
    );
  }

  Future<PermGroupItem> createGroup({
    required String name,
    String description = '',
  }) async {
    final res = await client.post(
      '$_base/groups',
      data: <String, dynamic>{
        'name': name.trim(),
        'description': description.trim(),
      },
    );
    return PermGroupItem.fromJson(_map(res));
  }

  Future<PermGroupItem> updateGroup({
    required String groupId,
    required String name,
    String description = '',
  }) async {
    final res = await client.put(
      '$_base/groups/${Uri.encodeComponent(groupId)}',
      data: <String, dynamic>{
        'name': name.trim(),
        'description': description.trim(),
      },
    );
    return PermGroupItem.fromJson(_map(res));
  }

  Future<void> deleteGroup(String groupId) async {
    await client.delete('$_base/groups/${Uri.encodeComponent(groupId)}');
  }

  Future<void> replaceGroupMembers(String groupId, List<String> userIds) async {
    await client.put(
      '$_base/groups/${Uri.encodeComponent(groupId)}/members',
      data: <String, dynamic>{'user_ids': userIds},
    );
  }

  Future<void> setGroupProjectRole(
    String groupId,
    String workspaceId,
    String role,
  ) async {
    await client.put(
      '$_base/groups/${Uri.encodeComponent(groupId)}/projects/${Uri.encodeComponent(workspaceId)}',
      data: <String, dynamic>{'role': role},
    );
  }

  Future<void> setUserProjectRole(
    String userId,
    String workspaceId,
    String role,
  ) async {
    final ws = Uri.encodeComponent(workspaceId);
    final uid = Uri.encodeComponent(userId);
    if (role.isEmpty || role == 'none') {
      await client.delete('/api/v1/projects/$ws/members/$uid');
    } else {
      await client.put(
        '/api/v1/projects/$ws/members/$uid',
        data: <String, dynamic>{'role': role},
      );
    }
  }
}

String friendlyPermissionError(AppLocalizations l10n, Object error) {
  if (error is GatewayApiException) {
    if (error.reason == 'GROUP_NAME_EXISTS' || error.code == 40922) {
      return l10n.permGroupDuplicate;
    }
    if (error.reason == 'GROUP_USER_INVALID') return l10n.permGroupUserInvalid;
    if (error.reason == 'GROUP_NOT_FOUND' || error.code == 40415) {
      return l10n.permGroupNotFound;
    }
    if (error.reason == 'LAST_OWNER' ||
        (error.code == 42003 &&
            error.msg.toLowerCase().contains('last project owner'))) {
      return l10n.permLastOwnerBlocked;
    }
    if (error.code == 40106 ||
        error.code == 40107 ||
        error.reason == 'LAST_ADMIN_PROTECTED') {
      return l10n.permLastAdminBlocked;
    }
    if (error.code == 40105 || error.reason == 'USER_NOT_FOUND') {
      return l10n.providerErrorNotFound;
    }
  }
  return friendlyInstanceAdminError(l10n, error);
}
