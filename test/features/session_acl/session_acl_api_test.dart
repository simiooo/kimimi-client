import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/core/api/retry_policy.dart';
import 'package:kimi_client/features/session_acl/session_acl_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';

String? _headerValue(RecordedRequest request, String name) {
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) {
      return entry.value?.toString();
    }
  }
  return null;
}

void main() {
  group('HttpSessionAclApi', () {
    test(
      'GET /api/v1/sessions/{sid}/acl 解析 visibility/members/owner 角色',
      () async {
        final adapter = FakeHttpClientAdapter();
        adapter.enqueueJson(<String, dynamic>{
          'code': 0,
          'msg': '',
          'data': <String, dynamic>{
            'session_id': 'sess-1',
            'visibility': 'members',
            'members': <Map<String, dynamic>>[
              <String, dynamic>{
                'user_id': 'owner-1',
                'username': 'alice',
                'display_name': 'Alice',
                'role': 'owner',
              },
              <String, dynamic>{
                'user_id': 'u2',
                'username': 'bob',
                'role': 'editor',
              },
              <String, dynamic>{'user_id': 'u3', 'role': 'viewer'},
            ],
            'updated_at_ms': 123456,
          },
        });
        final client = HostApiClient(
          baseUrl: 'http://gw.local:18800',
          accessTokenProvider: () => 'tok',
          httpClientAdapter: adapter,
        );
        addTearDown(client.close);
        final api = HttpSessionAclApi(client: client);

        final acl = await api.getSessionAcl('sess-1');
        expect(adapter.requestCount, 1);
        expect(adapter.lastRequest.method, 'GET');
        expect(adapter.lastRequest.uri.path, '/api/v1/sessions/sess-1/acl');
        expect(adapter.lastRequest.authorization, 'Bearer tok');
        expect(acl.sessionId, 'sess-1');
        expect(acl.visibility, 'members');
        expect(acl.updatedAtMs, 123456);
        expect(acl.members, hasLength(3));
        expect(acl.members[0].role, 'owner');
        expect(acl.members[0].isOwner, isTrue);
        expect(acl.members[0].displayLabel, 'Alice');
        expect(acl.members[1].role, 'editor');
        expect(acl.members[1].username, 'bob');
        expect(acl.members[2].role, 'viewer');
      },
    );

    test('PUT body 字段精确且携带 Idempotency-Key（显式 key 复用）', () async {
      final adapter = FakeHttpClientAdapter();
      Map<String, dynamic> responseBody() => <String, dynamic>{
        'code': 0,
        'msg': '',
        'data': <String, dynamic>{
          'session_id': 'sess-1',
          'visibility': 'members',
          'members': <Map<String, dynamic>>[
            <String, dynamic>{'user_id': 'u2', 'role': 'editor'},
          ],
          'updated_at_ms': 999,
        },
      };
      adapter.enqueueJson(responseBody());
      adapter.enqueueJson(responseBody());
      final client = HostApiClient(
        baseUrl: 'http://gw.local:18800',
        accessTokenProvider: () => 'tok',
        httpClientAdapter: adapter,
      );
      addTearDown(client.close);
      final api = HttpSessionAclApi(client: client);

      final members = const <SessionAclMemberInput>[
        SessionAclMemberInput(userId: 'u2', role: 'editor'),
      ];
      final first = await api.updateSessionAcl(
        'sess-1',
        visibility: 'members',
        members: members,
        idempotencyKey: 'IDEM-KEY-1',
      );
      final second = await api.updateSessionAcl(
        'sess-1',
        visibility: 'members',
        members: members,
        idempotencyKey: 'IDEM-KEY-1',
      );
      expect(first.visibility, 'members');
      expect(second.members.single.role, 'editor');
      expect(adapter.requestCount, 2);
      final request = adapter.lastRequest;
      expect(request.method, 'PUT');
      expect(request.uri.path, '/api/v1/sessions/sess-1/acl');
      expect(_headerValue(request, 'Idempotency-Key'), 'IDEM-KEY-1');
      expect(adapter.requests.first.headers['Idempotency-Key'], 'IDEM-KEY-1');
      final decoded = jsonDecode(request.bodyText) as Map<String, dynamic>;
      expect(decoded, <String, dynamic>{
        'visibility': 'members',
        'members': <Map<String, dynamic>>[
          <String, dynamic>{'user_id': 'u2', 'role': 'editor'},
        ],
      });
    });

    test('未传 idempotencyKey 时生成 ULID 并随内部重试复用同一 key', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueError(Exception('temporary socket failure'));
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': '',
        'data': <String, dynamic>{
          'session_id': 'sess-1',
          'visibility': 'inherited',
          'members': <dynamic>[],
          'updated_at_ms': 10,
        },
      });
      final client = HostApiClient(
        baseUrl: 'http://gw.local:18800',
        accessTokenProvider: () => 'tok',
        httpClientAdapter: adapter,
        retryConfig: const RetryConfig(
          maxAttempts: 2,
          readBaseDelay: Duration.zero,
          readCapDelay: Duration.zero,
        ),
      );
      addTearDown(client.close);
      final api = HttpSessionAclApi(
        client: client,
        idGenerator: () => '01ULIDFIXEDKEY000000000000',
      );
      final acl = await api.updateSessionAcl(
        'sess-1',
        visibility: 'inherited',
        members: const <SessionAclMemberInput>[],
      );
      expect(acl.visibility, 'inherited');
      expect(adapter.requestCount, 2);
      expect(
        adapter.requests.map((r) => _headerValue(r, 'Idempotency-Key')).toSet(),
        <String>{'01ULIDFIXEDKEY000000000000'},
      );
      expect(adapter.requests.map((r) => r.bodyText).toSet(), hasLength(1));
    });

    test('PUT 403/42010 抛 GatewayApiException 并映射中文权限提示', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(<String, dynamic>{
        'code': 42010,
        'msg': 'forbidden',
        'details': <String, dynamic>{'reason': 'TENANT_FORBIDDEN'},
      }, statusCode: 403);
      final client = HostApiClient(
        baseUrl: 'http://gw.local:18800',
        httpClientAdapter: adapter,
      );
      addTearDown(client.close);
      final api = HttpSessionAclApi(client: client);
      Object? caught;
      try {
        await api.updateSessionAcl(
          'sess-1',
          visibility: 'members',
          members: const <SessionAclMemberInput>[
            SessionAclMemberInput(userId: 'u2', role: 'editor'),
          ],
          idempotencyKey: 'k1',
        );
      } catch (error) {
        caught = error;
      }
      expect(caught, isA<GatewayApiException>());
      expect(isSessionAclForbidden(caught!), isTrue);
      expect(sessionAclErrorText(caught), '没有权限修改会话权限（需要会话所有者或项目所有者权限）');
    });
  });

  group('sessionAclErrorText', () {
    test('42001 锁占用与 42002 幂等冲突映射', () {
      final locked = GatewayApiException(
        ApiError.fromEnvelope(
          code: 42001,
          msg: 'locked',
          httpStatus: 409,
          details: <String, dynamic>{
            'reason': 'MUTATION_LOCKED',
            'holder_name': '张三',
          },
        ),
      );
      expect(isSessionAclLockConflict(locked), isTrue);
      expect(sessionAclErrorText(locked), '会话权限当前被 张三 占用，请稍后重试');

      final lockedNoHolder = GatewayApiException(
        ApiError.fromEnvelope(code: 42001, msg: 'locked', httpStatus: 409),
      );
      expect(sessionAclErrorText(lockedNoHolder), '会话权限当前被其他操作占用，请稍后重试');

      final reused = GatewayApiException(
        ApiError.fromEnvelope(
          code: 42002,
          msg: 'idempotency key reused',
          httpStatus: 409,
        ),
      );
      expect(sessionAclErrorText(reused), '请求内容已变化，请重新保存');

      final loadForbidden = GatewayApiException(
        ApiError.fromEnvelope(code: 42010, msg: 'forbidden', httpStatus: 403),
      );
      expect(
        sessionAclErrorText(loadForbidden, duringLoad: true),
        '没有权限查看会话权限（需要会话所有者或项目所有者权限）',
      );
    });
  });
}
