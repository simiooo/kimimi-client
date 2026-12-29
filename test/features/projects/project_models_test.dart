import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';

void main() {
  group('项目模型解析与规范化', () {
    test('ProjectItem.fromJson 解析多目录/角色/聚合活动字段', () {
      final item = ProjectItem.fromJson({
        'workspace_id': 'ws1',
        'project_id': 'p1',
        'name': 'My Project',
        'custom_name': 'Custom',
        'root': '/home/u/my/',
        'additional_dirs': ['/home/u/a', '/home/u/b', ''],
        'archived': true,
        'claimed': true,
        'is_member': true,
        'unclaimed': false,
        'my_role': 'editor',
        'session_count': 7,
        'busy_session_count': 2,
        'pending_interaction_count': 3,
        'icon_badge': 'approval',
        'created_at_ms': 111,
        'updated_at_ms': 222,
      });
      expect(item.workspaceId, 'ws1');
      expect(item.projectId, 'p1');
      expect(item.name, 'My Project');
      expect(item.customName, 'Custom');
      expect(item.root, '/home/u/my/');
      expect(item.additionalDirs, ['/home/u/a', '/home/u/b']);
      expect(item.archived, isTrue);
      expect(item.claimed, isTrue);
      expect(item.isMember, isTrue);
      expect(item.myRole, 'editor');
      expect(item.canEditMetadata, isTrue);
      expect(item.isOwnerOrAdmin, isFalse);
      expect(item.sessionCount, 7);
      expect(item.busySessionCount, 2);
      expect(item.pendingInteractionCount, 3);
      expect(item.iconBadge, 'approval');
      expect(item.createdAtMs, 111);
      expect(item.updatedAtMs, 222);
    });

    test('ProjectItem.displayName 未命名时回退为 root basename', () {
      const unnamed = ProjectItem(
        workspaceId: 'ws',
        name: '',
        root: '/a/b/demo/',
      );
      expect(unnamed.displayName, 'demo');
      const empty = ProjectItem(workspaceId: 'ws');
      expect(empty.displayName, '未命名项目');
      const named = ProjectItem(workspaceId: 'ws', name: 'Named', root: '/a/b');
      expect(named.displayName, 'Named');
    });

    test('normalizeDirPath 去尾斜杠且保留根路径', () {
      expect(normalizeDirPath('/home/u/demo/'), '/home/u/demo');
      expect(normalizeDirPath('/home/u//demo///'), '/home/u/demo');
      expect(normalizeDirPath('/'), '/');
      expect(normalizeDirPath('  /a/b  '), '/a/b');
      expect(normalizeDirPath(''), '');
    });

    test('directoryBasename 兼容根目录与多级目录', () {
      expect(directoryBasename('/home/u/demo/'), 'demo');
      expect(directoryBasename('/'), '/');
      expect(directoryBasename('relative'), 'relative');
      expect(directoryBasename(''), '');
    });

    test('ProjectMemberItem 名称与首字母回退', () {
      const m = ProjectMemberItem(
        workspaceId: 'ws',
        userId: 'u1',
        username: 'alice',
      );
      expect(m.effectiveName, 'alice');
      expect(m.initial, 'A');
      const m2 = ProjectMemberItem(
        workspaceId: 'ws',
        userId: 'u2',
        displayName: 'Bob Display',
        username: 'bob',
      );
      expect(m2.effectiveName, 'Bob Display');
      expect(m2.initial, 'B');
      final parsed = ProjectMemberItem.fromJson({
        'workspace_id': 'ws',
        'user_id': 'u3',
        'role': 'owner',
        'username': 'carol',
      });
      expect(parsed.role, 'owner');
      expect(parsed.username, 'carol');
    });

    test('JoinRequestItem 解析 req_id 与申请人名称回退', () {
      final jr = JoinRequestItem.fromJson({
        'req_id': 'req-1',
        'workspace_id': 'ws',
        'requester_user_id': 'u9',
        'requested_role': 'editor',
        'message': 'hi',
        'status': 'pending',
        'created_at_ms': 123,
      });
      expect(jr.id, 'req-1');
      expect(jr.effectiveRequesterName, 'u9');
      expect(jr.isPending, isTrue);
      expect(jr.requestedRole, 'editor');
      final fallbackId = JoinRequestItem.fromJson({'id': 'legacy'});
      expect(fallbackId.id, 'legacy');
      expect(fallbackId.requestedRole, 'viewer');
      expect(fallbackId.effectiveRequesterName, '');
    });

    test('FsDirectoryEntry 与 DirectoryBrowseResult 兼容字段解析', () {
      final entry = FsDirectoryEntry.fromJson({
        'path': '/home/u/dir1',
        'is_dir': true,
      });
      expect(entry.name, 'dir1');
      expect(entry.isDir, isTrue);
      final file = FsDirectoryEntry.fromJson({
        'name': 'a.txt',
        'path': '/home/u/a.txt',
        'is_dir': false,
      });
      expect(file.isDir, isFalse);
      final result = DirectoryBrowseResult.fromJson({
        'path': '/home/u',
        'parent': '',
        'items': [
          {'name': 'dir1', 'path': '/home/u/dir1', 'is_dir': true},
        ],
      });
      expect(result.parent, isNull);
      expect(result.entries, hasLength(1));
    });
  });
}
