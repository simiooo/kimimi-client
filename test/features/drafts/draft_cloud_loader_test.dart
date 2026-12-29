import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';

void main() {
  test(
    'HttpDraftCloudLoader GET /api/v1/drafts 解析 data.drafts 并透传查询参数',
    () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': '',
        'data': <String, dynamic>{
          'drafts': <Map<String, dynamic>>[
            <String, dynamic>{
              'draft_key': 'personal:u1:s:sess-1:a:main',
              'scope_key': 's:sess-1:a:main',
              'scope_type': 'session',
              'session_id': 'sess-1',
              'agent_id': 'main',
              'preview_text': 'hi',
              'updated_at_ms': 1000,
              'shared': false,
            },
          ],
        },
      });
      final client = HostApiClient(
        baseUrl: 'http://gw.local:18800',
        accessTokenProvider: () => 'tok',
        httpClientAdapter: adapter,
      );
      addTearDown(client.close);
      final loader = HttpDraftCloudLoader(
        client,
        scopeType: 'session',
        sessionId: 'sess-1',
      );
      final drafts = await loader.load();
      expect(drafts, hasLength(1));
      expect(drafts.single['scope_key'], 's:sess-1:a:main');
      expect(adapter.requestCount, 1);
      final request = adapter.lastRequest;
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/v1/drafts');
      expect(request.uri.queryParameters['scope_type'], 'session');
      expect(request.uri.queryParameters['session_id'], 'sess-1');
      expect(request.authorization, 'Bearer tok');
    },
  );

  test('HttpDraftCloudLoader 无参 call 可赋给 DraftCloudLoader 并返回空列表容错', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': '',
      'data': <String, dynamic>{'drafts': 'bad'},
    });
    final client = HostApiClient(
      baseUrl: 'http://gw.local:18800',
      httpClientAdapter: adapter,
    );
    addTearDown(client.close);
    final DraftCloudLoader loader = HttpDraftCloudLoader(client).call;
    expect(await loader(), isEmpty);
    expect(adapter.lastRequest.uri.queryParameters, isEmpty);
  });

  test('HttpDraftCloudLoader 包络错误抛 GatewayApiException', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.enqueueJson(<String, dynamic>{
      'code': 42010,
      'msg': 'forbidden',
    }, statusCode: 403);
    final client = HostApiClient(
      baseUrl: 'http://gw.local:18800',
      httpClientAdapter: adapter,
    );
    addTearDown(client.close);
    final loader = HttpDraftCloudLoader(client);
    await expectLater(loader.load(), throwsA(isA<GatewayApiException>()));
  });
}
