import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/auth/data/account_admin_api.dart';
import 'package:kimi_client/l10n/gen/app_localizations_en.dart';
import 'package:kimi_client/l10n/gen/app_localizations_zh.dart';
import 'package:kimi_client/l10n/l10n.dart';

import '../../core/api/fake_http_client_adapter.dart';
import '../../core/api/test_delay_scheduler.dart';

Map<String, dynamic> _ok([Object? data]) => <String, dynamic>{
  'code': 0,
  'msg': 'ok',
  'data': data,
  'request_id': 'req-1',
};

Map<String, dynamic> _err(
  int code, {
  String msg = 'error',
  Map<String, dynamic>? details,
}) => <String, dynamic>{
  'code': code,
  'msg': msg,
  'data': null,
  'request_id': 'req-1',
  'details': ?details,
};

Map<String, dynamic> _userJson({
  String userId = 'u_1',
  String username = 'alice',
  String systemRole = 'admin',
  bool disabled = false,
}) => <String, dynamic>{
  'user_id': userId,
  'username': username,
  'system_role': systemRole,
  'disabled': disabled,
  'created_at_ms': 1000,
  'updated_at_ms': 2000,
};

Map<String, dynamic> _inviteJson({
  String inviteId = 'inv_1',
  String? code,
  String? inviteLink,
  String systemRole = 'member',
  int maxUses = 1,
  int usedCount = 0,
  int expiresAtMs = 9000000000000,
  bool revoked = false,
}) => <String, dynamic>{
  'invite_id': inviteId,
  'code': ?code,
  'invite_link': ?inviteLink,
  'system_role': systemRole,
  'project_grants': <dynamic>['proj-1'],
  'max_uses': maxUses,
  'used_count': usedCount,
  'expires_at_ms': expiresAtMs,
  'created_by': 'u_1',
  'revoked': revoked,
  'created_at_ms': 1000,
};

HostApiClient _buildClient(FakeHttpClientAdapter adapter) {
  return HostApiClient(
    baseUrl: 'http://device.test',
    httpClientAdapter: adapter,
    accessTokenProvider: () => 'access-1',
    delayScheduler: RecordingDelayScheduler(),
    random: math.Random(1),
  );
}

Map<String, dynamic> _body(RecordedRequest request) {
  final decoded = jsonDecode(request.bodyText);
  return Map<String, dynamic>.from(decoded as Map);
}

void main() {
  group('HttpAccountAdminApi users', () {
    test('listUsers GET /api/v1/admin/users?limit=200&offset=0', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(<String, dynamic>{
          'items': <dynamic>[
            _userJson(),
            _userJson(
              userId: 'u_2',
              username: 'bob',
              systemRole: 'member',
              disabled: true,
            ),
          ],
          'total': 2,
        }),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final users = await api.listUsers();

      final request = adapter.lastRequest;
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/v1/admin/users');
      expect(request.uri.queryParameters['limit'], '200');
      expect(request.uri.queryParameters['offset'], '0');
      expect(request.authorization, 'Bearer access-1');
      expect(users, hasLength(2));
      expect(users.first.userId, 'u_1');
      expect(users.first.username, 'alice');
      expect(users.first.isAdmin, isTrue);
      expect(users.first.disabled, isFalse);
      expect(users.first.createdAtMs, 1000);
      expect(users.first.updatedAtMs, 2000);
      expect(users.last.isAdmin, isFalse);
      expect(users.last.disabled, isTrue);
      client.close();
    });

    test('createUser POST body 含 username/password/system_role', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(_userJson(userId: 'u_2', username: 'bob', systemRole: 'member')),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final created = await api.createUser(
        username: 'bob',
        password: 'password123',
        systemRole: 'member',
      );

      final request = adapter.lastRequest;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/admin/users');
      expect(_body(request), <String, dynamic>{
        'username': 'bob',
        'password': 'password123',
        'system_role': 'member',
      });
      expect(created.userId, 'u_2');
      expect(created.username, 'bob');
      expect(created.isAdmin, isFalse);
      client.close();
    });

    test('updateUser PATCH 只发非 null 字段并编码 user_id', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_ok(_userJson(userId: 'u 1', systemRole: 'admin')));
      adapter.enqueueJson(
        _ok(_userJson(userId: 'u_2', systemRole: 'member', disabled: true)),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final promoted = await api.updateUser(userId: 'u 1', systemRole: 'admin');
      final first = adapter.requests[0];
      expect(first.method, 'PATCH');
      expect(first.uri.toString(), contains('/api/v1/admin/users/u%201'));
      expect(_body(first), <String, dynamic>{'system_role': 'admin'});
      expect(promoted.isAdmin, isTrue);

      final disabled = await api.updateUser(userId: 'u_2', disabled: true);
      final second = adapter.requests[1];
      expect(second.method, 'PATCH');
      expect(second.uri.path, '/api/v1/admin/users/u_2');
      expect(_body(second), <String, dynamic>{'disabled': true});
      expect(disabled.disabled, isTrue);
      client.close();
    });

    test('resetPassword POST :reset-password 携带 new_password', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_ok(_userJson(userId: 'u_2', systemRole: 'member')));
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final updated = await api.resetPassword(
        userId: 'u_2',
        newPassword: 'newpass123',
      );

      final request = adapter.lastRequest;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/admin/users/u_2:reset-password');
      expect(_body(request), <String, dynamic>{'new_password': 'newpass123'});
      expect(updated.userId, 'u_2');
      client.close();
    });
  });

  group('HttpAccountAdminApi invites', () {
    test('listInvites 解析 invites key 与字段', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(<String, dynamic>{
          'invites': <dynamic>[
            _inviteJson(
              systemRole: 'admin',
              maxUses: 3,
              usedCount: 1,
              expiresAtMs: 5000,
            ),
          ],
        }),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final invites = await api.listInvites();

      final request = adapter.lastRequest;
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/v1/admin/invites');
      expect(request.uri.queryParameters['limit'], '50');
      expect(request.uri.queryParameters['offset'], '0');
      expect(invites, hasLength(1));
      final invite = invites.single;
      expect(invite.inviteId, 'inv_1');
      expect(invite.systemRole, 'admin');
      expect(invite.isAdmin, isTrue);
      expect(invite.projectGrants, <String>['proj-1']);
      expect(invite.maxUses, 3);
      expect(invite.usedCount, 1);
      expect(invite.expiresAtMs, 5000);
      expect(invite.createdBy, 'u_1');
      expect(invite.revoked, isFalse);
      expect(invite.code, isNull);
      expect(invite.inviteLink, isNull);
      expect(invite.isExpiredAt(4999), isFalse);
      expect(invite.isExpiredAt(5000), isTrue);
      expect(invite.isUsable, isFalse);
      client.close();
    });

    test('listInvites 兼容 items key', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(<String, dynamic>{
          'items': <dynamic>[_inviteJson(inviteId: 'inv_2')],
        }),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final invites = await api.listInvites();

      expect(invites, hasLength(1));
      expect(invites.single.inviteId, 'inv_2');
      expect(invites.single.isUsable, isTrue);
      client.close();
    });

    test('createInvite POST 使用 expires_in_sec 并解析明文 code/link', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(
          _inviteJson(
            code: 'ABCD-1234',
            inviteLink: 'kimiapp://invite?code=ABCD-1234',
            systemRole: 'admin',
            maxUses: 2,
          ),
        ),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      final created = await api.createInvite(
        systemRole: 'admin',
        maxUses: 2,
        expiresInSec: 3600,
      );

      final request = adapter.lastRequest;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/admin/invites');
      expect(_body(request), <String, dynamic>{
        'system_role': 'admin',
        'max_uses': 2,
        'expires_in_sec': 3600,
      });
      expect(created.code, 'ABCD-1234');
      expect(created.inviteLink, 'kimiapp://invite?code=ABCD-1234');
      expect(created.isAdmin, isTrue);
      expect(created.isUsable, isTrue);
      client.close();
    });

    test('createInvite 默认参数为成员/1 次/72 小时', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(_ok(_inviteJson(code: 'XYZ')));
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      await api.createInvite();

      expect(_body(adapter.lastRequest), <String, dynamic>{
        'system_role': 'member',
        'max_uses': 1,
        'expires_in_sec': 72 * 3600,
      });
      client.close();
    });

    test('revokeInvite DELETE /api/v1/admin/invites/{id}', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _ok(<String, dynamic>{'invite_id': 'inv_1', 'deleted': true}),
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);

      await api.revokeInvite('inv_1');

      final request = adapter.lastRequest;
      expect(request.method, 'DELETE');
      expect(request.uri.path, '/api/v1/admin/invites/inv_1');
      client.close();
    });
  });

  test('changeOwnPassword POST /api/v1/auth/change-password', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.enqueueJson(_ok(<String, dynamic>{'ok': true}));
    final client = _buildClient(adapter);
    final api = HttpAccountAdminApi(client: client);

    await api.changeOwnPassword(
      oldPassword: 'oldpass123',
      newPassword: 'newpass456',
    );

    final request = adapter.lastRequest;
    expect(request.method, 'POST');
    expect(request.uri.path, '/api/v1/auth/change-password');
    expect(_body(request), <String, dynamic>{
      'old_password': 'oldpass123',
      'new_password': 'newpass456',
    });
    client.close();
  });

  group('错误码抛 GatewayApiException', () {
    Future<GatewayApiException> captureError(
      int code,
      String msg, {
      required int httpStatus,
      Map<String, dynamic>? details,
      Future<Object?> Function(AccountAdminApi api)? call,
    }) async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(
        _err(code, msg: msg, details: details),
        statusCode: httpStatus,
      );
      final client = _buildClient(adapter);
      final api = HttpAccountAdminApi(client: client);
      try {
        await (call ?? (a) => a.updateUser(userId: 'u_2', disabled: true))(api);
        fail('expected GatewayApiException for code $code');
      } on GatewayApiException catch (error) {
        expect(error.code, code);
        expect(error.httpStatus, httpStatus);
        return error;
      } finally {
        client.close();
      }
    }

    test('40106 最后一名管理员保护（409）', () async {
      final error = await captureError(
        40106,
        'cannot demote the last admin',
        httpStatus: 409,
      );
      expect(error.httpStatus, 409);
    });

    test('40107 不能停用自己（409）', () async {
      await captureError(40107, 'cannot disable self', httpStatus: 409);
    });

    test('40002 用户名已存在（409）', () async {
      await captureError(
        40002,
        'username already exists',
        httpStatus: 409,
        call: (api) => api.createUser(username: 'bob', password: 'password123'),
      );
    });

    test('40001 弱密码携带 reason', () async {
      final error = await captureError(
        40001,
        'password must be at least 8 characters',
        httpStatus: 400,
        details: <String, dynamic>{'reason': 'WEAK_PASSWORD'},
        call: (api) => api.createUser(username: 'bob', password: 'short'),
      );
      expect(error.reason, 'WEAK_PASSWORD');
    });

    test('42010 无权限（403）', () async {
      await captureError(
        42010,
        'forbidden: admin only',
        httpStatus: 403,
        call: (api) => api.listUsers(),
      );
    });

    test('40101 未登录（401）', () async {
      await captureError(
        40101,
        'unauthorized',
        httpStatus: 401,
        call: (api) => api.listInvites(),
      );
    });

    test('40105 目标用户不存在（404）', () async {
      await captureError(
        40105,
        'user not found',
        httpStatus: 404,
        call: (api) =>
            api.resetPassword(userId: 'u_x', newPassword: 'password123'),
      );
    });
  });

  group('accountAdminErrorText 本地化映射', () {
    tearDown(() {
      L10n.current = AppLocalizationsZh();
    });

    GatewayApiException apiError(
      int code, {
      String msg = '',
      int? httpStatus,
      Map<String, dynamic>? details,
    }) {
      return GatewayApiException(
        ApiError.fromEnvelope(
          code: code,
          msg: msg,
          httpStatus: httpStatus,
          details: details,
        ),
      );
    }

    test('中文友好文案', () {
      L10n.current = AppLocalizationsZh();
      expect(
        accountAdminErrorText(
          apiError(
            40001,
            msg: 'old password is incorrect',
            httpStatus: 400,
            details: <String, dynamic>{'reason': 'OLD_PASSWORD_MISMATCH'},
          ),
        ),
        '当前密码不正确',
      );
      expect(
        accountAdminErrorText(
          apiError(
            40001,
            msg: 'password must be at least 8 characters',
            httpStatus: 400,
            details: <String, dynamic>{'reason': 'WEAK_PASSWORD'},
          ),
        ),
        '密码太简单，请至少使用 8 位字符',
      );
      expect(
        accountAdminErrorText(apiError(40002, httpStatus: 409)),
        '用户名已被使用',
      );
      expect(
        accountAdminErrorText(apiError(42010, httpStatus: 403)),
        '仅管理员账号可以管理成员',
      );
      expect(
        accountAdminErrorText(apiError(40101, httpStatus: 401)),
        '登录状态已失效，请重新登录',
      );
      expect(
        accountAdminErrorText(apiError(40105, httpStatus: 404)),
        '该成员不存在或已被删除',
      );
      expect(
        accountAdminErrorText(apiError(40106, httpStatus: 409)),
        '至少需要保留一名管理员',
      );
      expect(
        accountAdminErrorText(apiError(40107, httpStatus: 409)),
        '不能停用自己的账号',
      );
      expect(
        accountAdminErrorText(GatewayApiException(ApiError.network(msg: 'x'))),
        '网络连接失败，请稍后重试',
      );
      expect(accountAdminErrorText(StateError('boom')), '操作失败，请稍后重试');
      expect(
        accountAdminErrorText(apiError(50001, msg: '服务暂时不可用', httpStatus: 500)),
        '网络连接失败，请稍后重试',
      );
    });

    test('英文友好文案不暴露技术词', () {
      L10n.current = AppLocalizationsEn();
      expect(
        accountAdminErrorText(apiError(40002, httpStatus: 409)),
        'That username is already taken',
      );
      expect(
        accountAdminErrorText(apiError(40106, httpStatus: 409)),
        'At least one admin must remain',
      );
      expect(
        accountAdminErrorText(
          apiError(
            40001,
            msg: 'old password is incorrect',
            httpStatus: 400,
            details: <String, dynamic>{'reason': 'OLD_PASSWORD_MISMATCH'},
          ),
        ),
        'Current password is incorrect',
      );
    });
  });
}
