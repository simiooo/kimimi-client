import 'package:ulid/ulid.dart';

import '../../../core/api/host_api_client.dart';
import '../../../l10n/l10n.dart';
import '../domain/session_acl_models.dart';

/// 会话级 ACL 接口抽象（测试注入 fake）。
abstract interface class SessionAclApi {
  Future<SessionAclModel> getSessionAcl(String sessionId);

  Future<SessionAclModel> updateSessionAcl(
    String sessionId, {
    required String visibility,
    required List<SessionAclMemberInput> members,
    String? idempotencyKey,
  });
}

/// 生产实现：基于注入的 [HostApiClient] 调用 Gateway 会话 ACL 端点。
///
/// - `GET /api/v1/sessions/{sid}/acl`
/// - `PUT /api/v1/sessions/{sid}/acl`，body `{visibility, members:[...]}`，
///   携带 `Idempotency-Key` 且标记 `idempotent_write` 以便传输层重试时
///   复用同一冻结 body 与同一幂等键。
class HttpSessionAclApi implements SessionAclApi {
  HttpSessionAclApi({
    required this.client,
    String apiPrefix = '/api/v1',
    String Function()? idGenerator,
  }) : _apiPrefix = apiPrefix.endsWith('/')
           ? apiPrefix.substring(0, apiPrefix.length - 1)
           : apiPrefix,
       _idGenerator = idGenerator ?? (() => Ulid().toString());

  final HostApiClient client;
  final String _apiPrefix;
  final String Function() _idGenerator;

  String _aclPath(String sessionId) =>
      '$_apiPrefix/sessions/${Uri.encodeComponent(sessionId)}/acl';

  @override
  Future<SessionAclModel> getSessionAcl(String sessionId) async {
    final response = await client.get(_aclPath(sessionId));
    final data = response.dataMap;
    if (data == null) {
      throw FormatException(L10n.current.sessAclInvalidResponse);
    }
    return SessionAclModel.fromJson(data, sessionIdFallback: sessionId);
  }

  @override
  Future<SessionAclModel> updateSessionAcl(
    String sessionId, {
    required String visibility,
    required List<SessionAclMemberInput> members,
    String? idempotencyKey,
  }) async {
    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey.trim()
        : _idGenerator();
    final body = <String, dynamic>{
      'visibility': normalizeSessionAclVisibility(visibility),
      'members': <Map<String, dynamic>>[
        for (final member in members) member.toJson(),
      ],
    };
    final response = await client.put(
      _aclPath(sessionId),
      data: body,
      headers: <String, String>{'Idempotency-Key': key},
      extra: <String, dynamic>{HostApiClient.extraIdempotentWrite: true},
    );
    final data = response.dataMap;
    if (data == null) {
      throw FormatException(L10n.current.sessAclInvalidResponse);
    }
    return SessionAclModel.fromJson(data, sessionIdFallback: sessionId);
  }
}
