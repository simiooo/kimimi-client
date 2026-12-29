import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/session_acl/session_acl_feature.dart';

class FakeSessionAclApi implements SessionAclApi {
  FakeSessionAclApi({required this.acl});

  SessionAclModel acl;
  Object? getError;
  Object? updateError;
  Completer<void>? updateGate;
  int getCalls = 0;
  int updateCalls = 0;
  final List<
    ({
      String sessionId,
      String visibility,
      List<SessionAclMemberInput> members,
      String? idempotencyKey,
    })
  >
  updates = [];

  @override
  Future<SessionAclModel> getSessionAcl(String sessionId) async {
    getCalls++;
    final error = getError;
    if (error != null) throw error;
    return acl;
  }

  @override
  Future<SessionAclModel> updateSessionAcl(
    String sessionId, {
    required String visibility,
    required List<SessionAclMemberInput> members,
    String? idempotencyKey,
  }) async {
    updateCalls++;
    updates.add((
      sessionId: sessionId,
      visibility: visibility,
      members: List<SessionAclMemberInput>.of(members),
      idempotencyKey: idempotencyKey,
    ));
    final gate = updateGate;
    if (gate != null) await gate.future;
    final error = updateError;
    if (error != null) throw error;
    final response = SessionAclModel(
      sessionId: sessionId,
      visibility: normalizeSessionAclVisibility(visibility),
      members: <SessionAclMemberModel>[
        for (final member in members)
          SessionAclMemberModel(
            userId: member.userId,
            username: member.username,
            displayName: member.displayName,
            role: member.role,
          ),
      ],
      updatedAtMs: acl.updatedAtMs + 100,
    );
    acl = response;
    return response;
  }
}

SessionAclModel _snapshot({
  String visibility = 'members',
  List<SessionAclMemberModel> members = const <SessionAclMemberModel>[],
}) {
  return SessionAclModel(
    sessionId: 'sess-1',
    visibility: visibility,
    members: members,
    updatedAtMs: 1000,
  );
}

GatewayApiException _forbidden() {
  return GatewayApiException(
    ApiError.fromEnvelope(
      code: 42010,
      msg: 'forbidden',
      httpStatus: 403,
      details: <String, dynamic>{'reason': 'TENANT_FORBIDDEN'},
    ),
  );
}

void main() {
  group('SessionAclController 编辑态', () {
    test('load 初始化编辑态；inherited ↔ members 切换不丢本地 draftMembers', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(
              userId: 'owner-1',
              username: 'alice',
              role: 'owner',
            ),
            SessionAclMemberModel(
              userId: 'u2',
              username: 'bob',
              role: 'viewer',
            ),
          ],
        ),
      );
      final controller = SessionAclController(api: api, sessionId: 'sess-1');
      await controller.load();
      expect(controller.isLoading, isFalse);
      expect(controller.acl?.sessionId, 'sess-1');
      expect(controller.draftVisibility, 'members');
      expect(controller.draftMembers.map((m) => m.userId).toList(), <String>[
        'owner-1',
        'u2',
      ]);
      expect(controller.isDirty, isFalse);

      controller.setVisibility('inherited');
      expect(controller.draftVisibility, 'inherited');
      expect(controller.draftMembers, hasLength(2));
      expect(controller.isDirty, isTrue);

      controller.setVisibility('members');
      expect(controller.draftMembers.map((m) => m.userId).toList(), <String>[
        'owner-1',
        'u2',
      ]);
      expect(controller.isDirty, isFalse);
      controller.dispose();
    });

    test('继承快照下设 members 添加成员再切回 inherited 不丢名单且不算脏', () async {
      final api = FakeSessionAclApi(acl: _snapshot(visibility: 'inherited'));
      final controller = SessionAclController(api: api, sessionId: 'sess-1');
      await controller.load();
      expect(controller.draftVisibility, 'inherited');
      expect(controller.draftMembers, isEmpty);

      controller.setVisibility('members');
      expect(controller.addMember('u9', label: '九号', role: 'editor'), isTrue);
      expect(controller.isDirty, isTrue);
      controller.setVisibility('inherited');
      expect(controller.draftMembers.map((m) => m.userId).toList(), <String>[
        'u9',
      ]);
      expect(controller.isDirty, isFalse);
      controller.setVisibility('members');
      expect(controller.draftMembers.single.label, '九号');
      controller.dispose();
    });

    test('addMember 去重更新角色、空输入/非法角色拒绝、owner 不可改不可删', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'owner-1', role: 'owner'),
          ],
        ),
      );
      final controller = SessionAclController(api: api, sessionId: 'sess-1');
      await controller.load();

      expect(controller.addMember('   ', role: 'editor'), isFalse);
      expect(controller.addMember('u3', role: 'owner'), isFalse);
      expect(controller.draftMembers, hasLength(1));

      expect(controller.addMember(' u3 ', role: 'editor'), isTrue);
      expect(controller.draftMembers, hasLength(2));
      expect(controller.draftMembers.last.userId, 'u3');
      expect(controller.draftMembers.last.role, 'editor');

      expect(controller.addMember('u3', role: 'viewer'), isFalse);
      expect(controller.draftMembers, hasLength(2));
      expect(controller.draftMembers.last.role, 'viewer');

      expect(controller.addMember('owner-1', role: 'editor'), isFalse);
      expect(controller.draftMembers.first.role, 'owner');

      expect(controller.setMemberRole('owner-1', 'editor'), isFalse);
      expect(controller.setMemberRole('u3', 'owner'), isFalse);
      expect(controller.removeMember('owner-1'), isFalse);
      expect(controller.draftMembers.first.role, 'owner');

      expect(controller.setMemberRole('u3', 'editor'), isTrue);
      expect(controller.draftMembers.last.role, 'editor');
      expect(controller.removeMember('u3'), isTrue);
      expect(controller.draftMembers, hasLength(1));
      controller.dispose();
    });

    test('discardChanges 重置回已保存快照；isDirty 时 load 不覆盖编辑', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'u2', role: 'viewer'),
          ],
        ),
      );
      final controller = SessionAclController(api: api, sessionId: 'sess-1');
      await controller.load();
      controller.setMemberRole('u2', 'editor');
      controller.addMember('u3');
      expect(controller.isDirty, isTrue);

      await controller.load();
      expect(api.getCalls, 1);
      expect(controller.draftMembers.map((m) => m.userId).toList(), <String>[
        'u2',
        'u3',
      ]);
      expect(controller.draftMembers.first.role, 'editor');

      controller.discardChanges();
      expect(controller.isDirty, isFalse);
      expect(controller.draftMembers, hasLength(1));
      expect(controller.draftMembers.single.role, 'viewer');
      controller.dispose();
    });

    test('load 失败记录中文错误，重试成功恢复', () async {
      final api = FakeSessionAclApi(acl: _snapshot())
        ..getError = Exception('500 server error');
      final controller = SessionAclController(api: api, sessionId: 'sess-1');
      await controller.load();
      expect(controller.errorMessage, contains('500 server error'));
      expect(controller.acl, isNull);
      api.getError = null;
      await controller.load();
      expect(controller.errorMessage, isNull);
      expect(controller.acl, isNotNull);
      controller.dispose();
    });
  });

  group('SessionAclController 保存', () {
    test('保存成功更新快照、isDirty=false、触发 onSaved，且 PUT 排除 owner', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'owner-1', role: 'owner'),
            SessionAclMemberModel(userId: 'u2', role: 'viewer'),
          ],
        ),
      );
      final saved = <SessionAclModel>[];
      final controller = SessionAclController(
        api: api,
        sessionId: 'sess-1',
        idGenerator: () => 'K1',
        onSaved: saved.add,
      );
      await controller.load();
      controller.addMember('u3', label: '三号', role: 'editor');
      expect(controller.isDirty, isTrue);

      final ok = await controller.save();
      expect(ok, isTrue);
      expect(api.updateCalls, 1);
      final call = api.updates.single;
      expect(call.sessionId, 'sess-1');
      expect(call.visibility, 'members');
      expect(call.idempotencyKey, 'K1');
      expect(
        call.members.map((m) => '${m.userId}:${m.role}').toList(),
        <String>['u2:viewer', 'u3:editor'],
      );
      expect(saved, hasLength(1));
      expect(saved.single.updatedAtMs, 1100);
      expect(controller.isDirty, isFalse);
      expect(controller.isSaving, isFalse);
      expect(controller.saveError, isNull);
      expect(controller.draftMembers.map((m) => m.userId).toList(), <String>[
        'u2',
        'u3',
      ]);
      controller.dispose();
    });

    test('保存 403 显示中文权限提示、表单成员保留、blocked 标记，重试复用同 key / 改表单换 key', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'u2', role: 'viewer'),
          ],
        ),
      )..updateError = _forbidden();
      var keySeq = 0;
      final controller = SessionAclController(
        api: api,
        sessionId: 'sess-1',
        idGenerator: () => 'KEY-${++keySeq}',
      );
      await controller.load();
      controller.setMemberRole('u2', 'editor');
      controller.addMember('u3', label: '三号');

      expect(await controller.save(), isFalse);
      expect(controller.saveError, '没有权限修改会话权限（需要会话所有者或项目所有者权限）');
      expect(controller.saveBlockedByPermission, isTrue);
      expect(controller.isSaving, isFalse);
      expect(controller.isDirty, isTrue);
      expect(
        controller.draftMembers.map((m) => '${m.userId}:${m.role}').toList(),
        <String>['u2:editor', 'u3:editor'],
      );
      expect(api.updates.single.idempotencyKey, 'KEY-1');

      // 同一 payload 重试：复用 KEY-1。
      api.updateError = _forbidden();
      expect(await controller.save(), isFalse);
      expect(api.updates.last.idempotencyKey, 'KEY-1');

      // 修改表单 payload：换新 key。
      controller.removeMember('u3');
      api.updateError = null;
      expect(await controller.save(), isTrue);
      expect(api.updates.last.idempotencyKey, 'KEY-2');
      expect(controller.saveError, isNull);
      expect(controller.isDirty, isFalse);
      expect(
        controller.draftMembers.map((m) => '${m.userId}:${m.role}').toList(),
        <String>['u2:editor'],
      );
      controller.dispose();
    });

    test('并发点保存 3 次只发一次 PUT', () async {
      final api = FakeSessionAclApi(acl: _snapshot())
        ..updateGate = Completer<void>();
      final controller = SessionAclController(
        api: api,
        sessionId: 'sess-1',
        idGenerator: () => 'LOCK-KEY',
      );
      await controller.load();
      controller.addMember('u5');

      final first = controller.save();
      final second = controller.save();
      final third = controller.save();
      expect(controller.isSaving, isTrue);
      expect(api.updateCalls, 1);

      api.updateGate!.complete();
      final results = await Future.wait<bool>([first, second, third]);
      expect(results, <bool>[true, false, false]);
      expect(api.updateCalls, 1);
      expect(controller.isSaving, isFalse);
      expect(controller.isDirty, isFalse);
      controller.dispose();
    });

    test('继承模式提交空 members 列表且保留本地草稿名单', () async {
      final api = FakeSessionAclApi(
        acl: _snapshot(
          members: const <SessionAclMemberModel>[
            SessionAclMemberModel(userId: 'u2', role: 'editor'),
          ],
        ),
      );
      final controller = SessionAclController(
        api: api,
        sessionId: 'sess-1',
        idGenerator: () => 'INHERIT-KEY',
      );
      await controller.load();
      controller.setVisibility('inherited');
      expect(await controller.save(), isTrue);
      final call = api.updates.single;
      expect(call.visibility, 'inherited');
      expect(call.members, isEmpty);
      expect(controller.acl?.visibility, 'inherited');
      expect(controller.isDirty, isFalse);
      // 服务端继承模式返回空成员，但切换回 members 前本地名单已按服务端快照重置。
      controller.setVisibility('members');
      expect(controller.draftMembers, isEmpty);
      controller.dispose();
    });
  });
}
