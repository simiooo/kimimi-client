import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/retry_policy.dart';
import 'package:kimi_client/features/permission_admin/application/permission_admin_providers.dart';
import 'package:kimi_client/features/permission_admin/data/permission_admin_api.dart';
import 'package:kimi_client/features/permission_admin/domain/permission_models.dart';
import 'package:kimi_client/features/permission_admin/ui/permission_management_page.dart';
import 'package:kimi_client/features/permission_admin/ui/user_permission_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/fake_http_client_adapter.dart';

class _PermFakeServer {
  _PermFakeServer();

  bool adminOk = true;
  String policy = 'admin_only';
  Map<String, Map<String, dynamic>> userPolicies = {};
  Map<String, Map<String, String>> userRoles = {
    'u1': {'ws1': 'editor'},
  };
  List<Map<String, dynamic>> groups = [];
  Map<String, String> groupProjectRoles = <String, String>{};

  int putPolicyCalls = 0;
  int putUserPolicyCalls = 0;
  int patchRoleCalls = 0;
  int putGroupMembersCalls = 0;
  int putGroupRoleCalls = 0;
  int putMemberRoleCalls = 0;
  bool failNextLastOwner = false;

  static const users = <Map<String, dynamic>>[
    {
      'user_id': 'u1',
      'username': 'alice',
      'system_role': 'member',
      'disabled': false,
    },
    {
      'user_id': 'u2',
      'username': 'bob',
      'system_role': 'member',
      'disabled': false,
    },
    {
      'user_id': 'u3',
      'username': 'root',
      'system_role': 'admin',
      'disabled': false,
    },
  ];

  ResponseBody ok(Object? data, {int status = 200}) {
    return FakeHttpClientAdapter.responseJson({
      'code': 0,
      'msg': 'ok',
      'data': data,
    }, statusCode: status);
  }

  ResponseBody handle(RecordedRequest req) {
    if (!adminOk) {
      return FakeHttpClientAdapter.responseJson({
        'code': 42010,
        'msg': 'forbidden',
        'details': {'reason': 'ADMIN_REQUIRED'},
      }, statusCode: 403);
    }
    final method = req.method.toUpperCase();
    final path = req.uri.path;
    final body = req.bodyText.trim().isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(req.bodyText) as Map);

    if (method == 'GET' && path == '/api/v1/admin/permissions/overview') {
      final upr = <Map<String, dynamic>>[];
      userRoles.forEach((uid, m) {
        m.forEach((ws, role) {
          upr.add({'workspace_id': ws, 'user_id': uid, 'role': role});
        });
      });
      final gpr = <Map<String, dynamic>>[];
      groupProjectRoles.forEach((k, role) {
        final parts = k.split('|');
        gpr.add({'workspace_id': parts[1], 'group_id': parts[0], 'role': role});
      });
      return ok({
        'policy': {'unclaimed_policy': policy},
        'groups': groups,
        'user_policies': userPolicies,
        'user_project_roles': upr,
        'group_project_roles': gpr,
        'workspace_ids': ['ws1', 'ws2'],
        'workspace_names': {'ws1': 'Alpha 项目', 'ws2': 'Beta 项目'},
      });
    }
    if (method == 'GET' && path == '/api/v1/admin/users') {
      return ok({'items': users, 'total': users.length});
    }
    if (method == 'GET' && path == '/api/v1/projects') {
      return ok({
        'items': [
          {'workspace_id': 'ws1', 'name': 'Alpha 项目'},
          {'workspace_id': 'ws2', 'name': 'Beta 项目'},
        ],
      });
    }
    if (method == 'PUT' && path == '/api/v1/admin/permissions/policy') {
      putPolicyCalls++;
      policy = body['unclaimed_policy'].toString();
      return ok({'unclaimed_policy': policy});
    }
    if (method == 'PUT' &&
        path.startsWith('/api/v1/admin/permissions/users/')) {
      putUserPolicyCalls++;
      final uid = path.split('/')[6];
      userPolicies[uid] = {
        'access_mode': body['access_mode'],
        'unclaimed_policy': body['unclaimed_policy'],
      };
      return ok({'user_id': uid, ...userPolicies[uid]!});
    }
    if (method == 'PATCH' && path.startsWith('/api/v1/admin/users/')) {
      patchRoleCalls++;
      final uid = path.split('/').last;
      final idx = users.indexWhere((u) => u['user_id'] == uid);
      if (uid == 'u3' && body['system_role'] == 'member') {
        return FakeHttpClientAdapter.responseJson({
          'code': 40106,
          'msg': 'last admin',
          'details': {'reason': 'LAST_ADMIN_PROTECTED'},
        }, statusCode: 409);
      }
      return ok({
        'user_id': uid,
        'system_role': body['system_role'] ?? users[idx]['system_role'],
      });
    }
    if (method == 'POST' && path == '/api/v1/admin/permissions/groups') {
      final name = body['name'].toString();
      if (groups.any((g) => g['name'] == name)) {
        return FakeHttpClientAdapter.responseJson({
          'code': 40922,
          'msg': 'dup',
          'details': {'reason': 'GROUP_NAME_EXISTS'},
        }, statusCode: 409);
      }
      final g = {
        'group_id': 'g${groups.length + 1}',
        'name': name,
        'description': body['description'] ?? '',
        'member_user_ids': <String>[],
      };
      groups.add(g);
      return ok(g, status: 201);
    }
    final gm = RegExp(r'^/api/v1/admin/permissions/groups/([^/]+)/members$')
        .firstMatch(path);
    if (method == 'PUT' && gm != null) {
      putGroupMembersCalls++;
      final gid = gm.group(1)!;
      final uids = (body['user_ids'] as List).map((e) => e.toString()).toList();
      final idx = groups.indexWhere((g) => g['group_id'] == gid);
      groups[idx] = Map<String, dynamic>.from(groups[idx])
        ..['member_user_ids'] = uids;
      return ok(groups[idx]);
    }
    final gp = RegExp(
      r'^/api/v1/admin/permissions/groups/([^/]+)/projects/([^/]+)$',
    ).firstMatch(path);
    if (method == 'PUT' && gp != null) {
      putGroupRoleCalls++;
      final key = '${gp.group(1)}|${gp.group(2)}';
      final role = body['role'].toString();
      if (role.isEmpty) {
        groupProjectRoles.remove(key);
      } else {
        groupProjectRoles[key] = role;
      }
      return ok({'role': role});
    }
    if (method == 'DELETE' &&
        RegExp(r'^/api/v1/admin/permissions/groups/[^/]+$').hasMatch(path)) {
      final gid = path.split('/').last;
      groups.removeWhere((g) => g['group_id'] == gid);
      groupProjectRoles.removeWhere((k, _) => k.startsWith('$gid|'));
      return FakeHttpClientAdapter.responseText('', statusCode: 204);
    }
    if (path.startsWith('/api/v1/projects/') && path.contains('/members/')) {
      putMemberRoleCalls++;
      if (failNextLastOwner) {
        failNextLastOwner = false;
        return FakeHttpClientAdapter.responseJson({
          'code': 42003,
          'msg': 'last project owner',
          'details': {'reason': 'LAST_OWNER'},
        }, statusCode: 409);
      }
      final parts = path.split('/');
      final ws = parts[4];
      final uid = parts[6];
      final role = method == 'DELETE' ? '' : body['role'].toString();
      userRoles.putIfAbsent(uid, () => {})[ws] = role;
      return ok({'workspace_id': ws, 'user_id': uid, 'role': role});
    }
    return ok({});
  }
}

void main() {
  late _PermFakeServer server;
  late FakeHttpClientAdapter adapter;
  late HostApiClient client;

  Future<void> pumpPage(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          permissionAdminApiProvider.overrideWith(
            (ref, hostId) => PermissionAdminApi(client: client),
          ),
        ],
        child: MaterialApp(theme: KimiTheme.light(), home: home),
      ),
    );
  }

  Future<void> pumpSteps(WidgetTester tester, [int n = 14]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> tapVis(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(f);
    await pumpSteps(tester, 16);
  }

  setUp(() {
    server = _PermFakeServer();
    adapter = FakeHttpClientAdapter()..fallback = server.handle;
    client = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
      retryConfig: const RetryConfig(maxAttempts: 1),
    );
  });

  tearDown(() async {
    client.close(force: true);
  });

  testWidgets('默认规则 Tab：修改实例成员默认权限后保存生效，未改时按钮禁用', (tester) async {
    await pumpPage(
      tester,
      const PermissionManagementPage(hostId: 'h1', initialTab: 0),
    );
    await pumpSteps(tester, 15);

    expect(find.byKey(const Key('perm-save-policy')), findsOneWidget);
    var btn = tester.widget<FilledButton>(
      find.byKey(const Key('perm-save-policy')),
    );
    expect(btn.onPressed, isNull);

    await tester.tap(find.byKey(const Key('perm-policy-viewer')));
    await pumpSteps(tester, 2);
    btn = tester.widget<FilledButton>(
      find.byKey(const Key('perm-save-policy')),
    );
    expect(btn.onPressed, isNotNull);

    await tapVis(tester, find.byKey(const Key('perm-save-policy')));
    expect(server.putPolicyCalls, 1);
    expect(server.policy, 'viewer');
  });

  testWidgets('特定用户：个人只读规则保存、系统角色提权确认、项目角色分配与最后 owner 拦截', (tester) async {
    await pumpPage(
      tester,
      const UserPermissionPage(
        hostId: 'h1',
        user: PermUserItem(
          userId: 'u1',
          username: 'alice',
          systemRole: 'member',
          disabled: false,
        ),
      ),
    );
    await pumpSteps(tester, 15);

    await tester.tap(find.byKey(const Key('user-access-read_only')));
    await pumpSteps(tester, 3);
    await tapVis(tester, find.byKey(const Key('user-permission-save')));
    expect(server.putUserPolicyCalls, 1);
    expect(server.userPolicies['u1']!['access_mode'], 'read_only');

    // 切回 inherit 并提权系统角色 -> 需确认弹窗，确认后调用 PATCH。
    await tapVis(tester, find.byKey(const Key('user-access-inherit')));
    await tapVis(tester, find.byKey(const Key('user-sysrole-admin')));
    await pumpSteps(tester, 3);
    await tapVis(tester, find.byKey(const Key('user-permission-save')));
    expect(find.byKey(const Key('admin-confirm-accept')), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-confirm-accept')));
    await pumpSteps(tester, 20);
    expect(server.patchRoleCalls, 1);
    expect(server.userPolicies['u1']!['access_mode'], 'inherit');

    // 项目角色分配：ws2 设为只读。
    await tapVis(tester, find.byKey(const Key('user-project-role-ws2')));
    await tester.tap(find.byKey(const Key('perm-role-option-viewer')));
    await pumpSteps(tester, 20);
    expect(server.userRoles['u1']!['ws2'], 'viewer');

    // 最后一名所有者拦截：ws1 当前 alice 为 editor，这里模拟后端拒绝并保留提示。
    server.failNextLastOwner = true;
    await tapVis(tester, find.byKey(const Key('user-project-role-ws1')));
    await tester.tap(find.byKey(const Key('perm-role-option-none')));
    await pumpSteps(tester, 20);
    expect(server.failNextLastOwner, isFalse);
    expect(find.text('需至少保留一名项目所有者，无法移除或降级'), findsWidgets);
  });

  testWidgets('用户组：新建校验与去重提示、本地多选成员一次保存、项目角色授予与删除原子清理', (tester) async {
    server.groups = [
      {
        'group_id': 'g1',
        'name': '现有组',
        'description': '',
        'member_user_ids': <String>['u1'],
      },
    ];
    await pumpPage(
      tester,
      const PermissionManagementPage(hostId: 'h1', initialTab: 2),
    );
    await pumpSteps(tester, 15);
    expect(find.byKey(const Key('perm-group-card-g1')), findsOneWidget);

    // 新建空名校验 + 重名提示。
    await tapVis(tester, find.byKey(const Key('perm-group-create')));
    await tester.tap(find.byKey(const Key('group-edit-confirm')));
    await pumpSteps(tester, 4);
    expect(server.groups, hasLength(1));

    await tester.enterText(find.byKey(const Key('group-name-input')), '现有组');
    await tester.tap(find.byKey(const Key('group-edit-confirm')));
    await pumpSteps(tester, 16);
    // 服务端 409 组名重复通过 snackbar 提示（不抛异常到测试框架）。
    expect(server.groups, hasLength(1));

    // 打开成员管理多选本地勾选 u2，保存仅写一次。
    await tapVis(tester, find.byKey(const Key('perm-group-members-btn-g1')));
    await tester.tap(find.byKey(const Key('group-member-check-u2')));
    await pumpSteps(tester, 3);
    await tester.tap(find.byKey(const Key('group-members-save')));
    await pumpSteps(tester, 18);
    expect(server.putGroupMembersCalls, 1);
    final g1 = server.groups.firstWhere((g) => g['group_id'] == 'g1');
    expect((g1['member_user_ids'] as List).toSet(), {'u1', 'u2'});

    // 展开项目权限给 ws2 设置读写。
    await tapVis(
      tester,
      find.byKey(const Key('perm-group-projects-toggle-g1')),
    );
    await tester.tap(find.byKey(const Key('perm-group-role-ws2')));
    await pumpSteps(tester, 12);
    await tester.tap(find.text('可读写').last);
    await pumpSteps(tester, 20);
    expect(server.putGroupRoleCalls, 1);
    expect(server.groupProjectRoles['g1|ws2'], 'editor');

    // 删除组确认后调用 DELETE。
    await tapVis(tester, find.byKey(const Key('perm-group-delete-g1')));
    await tester.tap(find.byKey(const Key('admin-confirm-accept')));
    await pumpSteps(tester, 20);
    expect(server.groups, isEmpty);
    expect(server.groupProjectRoles, isEmpty);
  });

  testWidgets('组编辑弹窗与成员弹层注册在根路由上：返回操作先关弹层不退出页面', (tester) async {
    server.groups.add({
      'group_id': 'g9',
      'name': '测试组',
      'description': '',
      'member_user_ids': <String>[],
    });
    await pumpPage(
      tester,
      const PermissionManagementPage(hostId: 'h1', initialTab: 2),
    );
    await pumpSteps(tester, 15);

    await tapVis(tester, find.byKey(const Key('perm-group-create')));
    expect(find.byKey(const Key('group-name-input')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpSteps(tester, 15);
    expect(find.byKey(const Key('group-name-input')), findsNothing);
    expect(find.byKey(const Key('permission-management-list')), findsOneWidget);

    await tapVis(tester, find.byKey(const Key('perm-group-members-btn-g9')));
    expect(find.byKey(const Key('group-members-save')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpSteps(tester, 15);
    expect(find.byKey(const Key('group-members-save')), findsNothing);
    expect(find.byKey(const Key('permission-management-list')), findsOneWidget);
  });

  testWidgets('非管理员权限锁态下右上角仍可打开权限规则说明', (tester) async {
    server.adminOk = false;
    await pumpPage(tester, const PermissionManagementPage(hostId: 'h1'));
    await pumpSteps(tester, 15);
    expect(find.byKey(const Key('admin-lock-retry')), findsOneWidget);

    await tapVis(tester, find.byKey(const Key('permission-open-guide')));
    expect(find.text('权限规则说明'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpSteps(tester, 15);
    expect(find.byKey(const Key('admin-lock-retry')), findsOneWidget);
  });
}
