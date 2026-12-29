import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

import '../sessions/fakes.dart';

void main() {
  group('HttpProjectsDataSource', () {
    test('listProjects 发送 GET include_archived 与 query 并解析项目字段', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'projects': [
              {
                'workspace_id': 'ws1',
                'project_id': 'ws1',
                'name': 'Alpha',
                'custom_name': 'Alpha Custom',
                'root': '/home/u/alpha',
                'additional_dirs': ['/home/u/alpha2', '/home/u/alpha3'],
                'archived': false,
                'claimed': true,
                'is_member': true,
                'my_role': 'owner',
                'session_count': 4,
                'busy_session_count': 2,
                'pending_interaction_count': 1,
                'icon_badge': 'approval',
              },
            ],
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final items = await ds.listProjects(includeArchived: true, query: 'alp');
      expect(items, hasLength(1));
      final item = items.single;
      expect(item.workspaceId, 'ws1');
      expect(item.displayName, 'Alpha');
      expect(item.customName, 'Alpha Custom');
      expect(item.root, '/home/u/alpha');
      expect(item.additionalDirs, ['/home/u/alpha2', '/home/u/alpha3']);
      expect(item.myRole, 'owner');
      expect(item.sessionCount, 4);
      expect(item.busySessionCount, 2);
      expect(item.pendingInteractionCount, 1);
      expect(item.iconBadge, 'approval');
      final call = transport.calls.single;
      expect(call.method, 'GET');
      expect(call.path, '/api/v1/projects');
      expect(call.queryParameters, {
        'include_archived': 'true',
        'query': 'alp',
      });
      expect(call.headers, isNull);
    });

    test('listProjects 无 query 时不带 query 参数', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({'projects': <dynamic>[]}),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final items = await ds.listProjects();
      expect(items, isEmpty);
      expect(transport.calls.single.queryParameters, {
        'include_archived': 'false',
      });
    });

    test('createProject POST body 与 Idempotency-Key 头透传', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'workspace_id': 'ws-new',
            'name': 'New Project',
            'root': '/home/u/new',
            'additional_dirs': ['/home/u/extra'],
            'my_role': 'owner',
            'claimed': true,
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final item = await ds.createProject(
        root: '/home/u/new',
        additionalDirs: ['/home/u/extra'],
        name: ' New Project ',
        idempotencyKey: 'IDEM-1',
      );
      expect(item.workspaceId, 'ws-new');
      expect(item.additionalDirs, ['/home/u/extra']);
      final call = transport.calls.single;
      expect(call.method, 'POST');
      expect(call.path, '/api/v1/projects');
      expect(call.headers, {'Idempotency-Key': 'IDEM-1'});
      expect(call.body, {
        'root': '/home/u/new',
        'additional_dirs': ['/home/u/extra'],
        'name': 'New Project',
      });
    });

    test('createProject 未传幂等键时不发送 Idempotency-Key', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({'workspace_id': 'ws-new', 'root': '/r', 'name': 'r'}),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      await ds.createProject(root: '/r');
      final call = transport.calls.single;
      expect(call.headers, isNull);
      expect(call.body, {'root': '/r'});
    });

    test('updateProject 发送 PATCH 字段与 metadata_rev', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'workspace_id': 'ws1',
            'name': 'Renamed',
            'root': '/r',
            'additional_dirs': ['/a'],
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final updated = await ds.updateProject(
        workspaceId: 'ws1',
        name: 'Renamed',
        additionalDirs: ['/a'],
        expectedMetadataRev: 123,
        idempotencyKey: 'IDEM-2',
      );
      expect(updated.name, 'Renamed');
      final call = transport.calls.single;
      expect(call.method, 'PATCH');
      expect(call.path, '/api/v1/projects/ws1');
      expect(call.headers, {'Idempotency-Key': 'IDEM-2'});
      expect(call.body, {
        'name': 'Renamed',
        'additional_dirs': ['/a'],
        'metadata_rev': 123,
      });
    });

    test('setPrimaryDir/archive/restore/claim 路径与 body 对齐 Gateway', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'workspace_id': 'ws1',
            'root': '/new/root',
            'additional_dirs': ['/old/root'],
            'existing_sessions_cwd_unchanged': true,
          }),
          okEnvelope({'workspace_id': 'ws1', 'archived': true}),
          okEnvelope({'workspace_id': 'ws1', 'archived': false}),
          okEnvelope({'workspace_id': 'ws1', 'claimed': true}),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final primary = await ds.setPrimaryDir('ws1', '/new/root');
      expect(primary.root, '/new/root');
      expect(primary.existingSessionsCwdUnchanged, isTrue);
      await ds.archiveProject('ws1');
      await ds.restoreProject('ws1');
      await ds.claimProject('ws1', ownerUserId: 'u1');

      expect(transport.calls[0].path, '/api/v1/projects/ws1:primary');
      expect(transport.calls[0].body, {'path': '/new/root'});
      expect(transport.calls[1].method, 'POST');
      expect(transport.calls[1].path, '/api/v1/projects/ws1:archive');
      expect(transport.calls[2].path, '/api/v1/projects/ws1:restore');
      expect(transport.calls[3].path, '/api/v1/projects/ws1:claim');
      expect(transport.calls[3].body, {'owner_user_id': 'u1'});
    });

    test('成员管理：listMembers/putMember/removeMember', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'workspace_id': 'ws1',
            'members': [
              {
                'workspace_id': 'ws1',
                'user_id': 'u1',
                'username': 'alice',
                'display_name': 'Alice',
                'role': 'owner',
                'added_at_ms': 10,
              },
              {'workspace_id': 'ws1', 'user_id': 'u2', 'role': 'viewer'},
            ],
          }),
          okEnvelope({
            'workspace_id': 'ws1',
            'user_id': 'u2',
            'role': 'editor',
          }),
          okEnvelope({'ok': true}),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final members = await ds.listMembers('ws1');
      expect(members, hasLength(2));
      expect(members.first.effectiveName, 'Alice');
      expect(members.first.initial, 'A');
      expect(members.first.role, 'owner');

      final updated = await ds.putMember('ws1', 'u2', 'editor');
      expect(updated.role, 'editor');
      await ds.removeMember('ws1', 'u2');

      expect(transport.calls[0].path, '/api/v1/projects/ws1/members');
      expect(transport.calls[1].method, 'PUT');
      expect(transport.calls[1].path, '/api/v1/projects/ws1/members/u2');
      expect(transport.calls[1].body, {'role': 'editor'});
      expect(transport.calls[2].method, 'DELETE');
      expect(transport.calls[2].path, '/api/v1/projects/ws1/members/u2');
    });

    test('加入申请：list/create/approve/reject 字段与路径', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'workspace_id': 'ws1',
            'requests': [
              {
                'req_id': 'req1',
                'workspace_id': 'ws1',
                'requester_user_id': 'u3',
                'username': 'bob',
                'requested_role': 'editor',
                'message': 'please',
                'status': 'pending',
                'created_at_ms': 100,
              },
            ],
          }),
          okEnvelope({
            'req_id': 'req2',
            'workspace_id': 'ws1',
            'requester_user_id': 'u4',
            'status': 'pending',
          }),
          okEnvelope({
            'req_id': 'req1',
            'workspace_id': 'ws1',
            'requester_user_id': 'u3',
            'status': 'approved',
          }),
          okEnvelope({
            'req_id': 'req2',
            'workspace_id': 'ws1',
            'requester_user_id': 'u4',
            'status': 'rejected',
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final list = await ds.listJoinRequests('ws1', status: 'pending');
      expect(list.single.id, 'req1');
      expect(list.single.effectiveRequesterName, 'bob');
      expect(list.single.isPending, isTrue);

      final created = await ds.createJoinRequest(
        'ws1',
        requestedRole: 'editor',
        message: 'hi',
        idempotencyKey: 'JOIN-1',
      );
      expect(created.id, 'req2');
      final approved = await ds.approveJoinRequest('req1');
      expect(approved.status, 'approved');
      final rejected = await ds.rejectJoinRequest('req2');
      expect(rejected.status, 'rejected');

      expect(transport.calls[0].path, '/api/v1/projects/ws1/join-requests');
      expect(transport.calls[0].queryParameters, {'status': 'pending'});
      expect(transport.calls[1].method, 'POST');
      expect(transport.calls[1].body, {
        'requested_role': 'editor',
        'message': 'hi',
      });
      expect(transport.calls[1].headers, {'Idempotency-Key': 'JOIN-1'});
      expect(transport.calls[2].path, '/api/v1/join-requests/req1:approve');
      expect(transport.calls[3].path, '/api/v1/join-requests/req2:reject');
    });

    test('目录浏览/新建目录/宿主目录路径与响应解析', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'path': '/home/u/projects',
            'parent': '/home/u',
            'entries': [
              {
                'name': 'alpha',
                'path': '/home/u/projects/alpha',
                'is_dir': true,
              },
            ],
          }),
          okEnvelope({'path': '/home/u/projects/demo'}),
          okEnvelope({
            'home': '/home/u/projects',
            'recent_roots': ['/home/u/projects'],
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final browse = await ds.browseDirectory('/home/u/projects');
      expect(browse.path, '/home/u/projects');
      expect(browse.parent, '/home/u');
      expect(browse.entries.single.name, 'alpha');
      expect(browse.entries.single.isDir, isTrue);

      final created = await ds.createDirectory('/home/u/projects', 'demo');
      expect(created.path, '/home/u/projects/demo');
      expect(created.isDir, isTrue);

      final home = await ds.fetchHome();
      expect(home.home, '/home/u/projects');
      expect(home.recentRoots, ['/home/u/projects']);

      expect(transport.calls[0].method, 'GET');
      expect(transport.calls[0].path, '/api/v1/fs::browse');
      expect(transport.calls[0].queryParameters, {'path': '/home/u/projects'});
      expect(transport.calls[1].method, 'POST');
      expect(transport.calls[1].path, '/api/v1/fs::mkdir');
      expect(transport.calls[1].body, {'path': '/home/u/projects/demo'});
      expect(transport.calls[2].path, '/api/v1/fs::home');
    });

    test('browseDirectory(null) 不带 path 参数且 parent=null 解析为 null', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope({
            'path': '/home/u/projects',
            'parent': null,
            'entries': <dynamic>[],
          }),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final result = await ds.browseDirectory(null);
      expect(result.parent, isNull);
      expect(transport.calls.single.queryParameters, isEmpty);
    });

    test('错误信封抛出带 code/msg/details 的 ProjectsApiException', () async {
      final transport = FakeTransport(
        responses: [
          errorEnvelope(
            code: 42007,
            msg: 'path forbidden by policy',
            statusCode: 403,
            details: {'reason': 'PATH_FORBIDDEN'},
          ),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      await expectLater(
        ds.browseDirectory('/etc'),
        throwsA(
          isA<ProjectsApiException>()
              .having((e) => e.code, 'code', 42007)
              .having((e) => e.msg, 'msg', 'path forbidden by policy')
              .having((e) => e.httpStatus, 'httpStatus', 403)
              .having((e) => e.isPathForbidden, 'isPathForbidden', isTrue),
        ),
      );
    });

    test('40006 重复目录 / LAST_OWNER 判定与错误文案映射', () async {
      const dup = ProjectsApiException(
        code: 40006,
        msg: 'Duplicate source folder',
      );
      expect(dup.isDuplicateDir, isTrue);
      expect(projectsErrorText(dup), '存在重复目录');

      const forbidden = ProjectsApiException(code: 42007, msg: 'forbidden');
      expect(projectsErrorText(forbidden), '目录不在允许范围内');

      const lastOwner = ProjectsApiException(
        code: 42003,
        msg: 'cannot remove or demote the last project owner',
        details: {'reason': 'LAST_OWNER'},
      );
      expect(lastOwner.isLastOwner, isTrue);
      expect(projectsErrorText(lastOwner), '至少需要保留一位项目所有者');
    });

    test('listProjects 兼容裸数组响应', () async {
      final transport = FakeTransport(
        responses: [
          okEnvelope([
            {'workspace_id': 'ws1', 'name': 'Bare', 'root': '/bare'},
          ]),
        ],
      );
      final ds = HttpProjectsDataSource(transport.send);
      final items = await ds.listProjects();
      expect(items.single.displayName, 'Bare');
    });

    test('ProjectsRepository 在未传 key 时生成固定 ULID，重试复用传入 key', () async {
      final transport = FakeTransport(
        handler: (call) =>
            okEnvelope({'workspace_id': 'ws1', 'name': 'P', 'root': '/p'}),
      );
      final repo = ProjectsRepository(HttpProjectsDataSource(transport.send));

      await repo.createProject(root: '/p');
      final firstKey = transport.calls[0].headers?['Idempotency-Key'];
      expect(firstKey, isNotNull);
      expect(firstKey!.length, 26);

      await repo.createProject(root: '/p', idempotencyKey: firstKey);
      expect(transport.calls[1].headers?['Idempotency-Key'], firstKey);

      await repo.createProject(root: '/p');
      final secondKey = transport.calls[2].headers?['Idempotency-Key'];
      expect(secondKey, isNotNull);
      expect(secondKey, isNot(firstKey));
    });

    test('unwrapProjectsResponse 处理 HTTP 错误与裸数据', () {
      final bare = unwrapProjectsResponse(
        const TransportResponse(
          statusCode: 200,
          body: {'workspace_id': 'ws1', 'name': 'bare'},
        ),
      );
      expect(bare, isA<Map<String, dynamic>>());
      expect(
        () => unwrapProjectsResponse(
          const TransportResponse(statusCode: 500, body: 'oops'),
        ),
        throwsA(isA<ProjectsApiException>()),
      );
    });
  });
}
