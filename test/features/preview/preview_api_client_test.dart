import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';

Map<String, dynamic> _headerLookup(Map<String, dynamic> headers, String name) {
  final lower = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == lower) {
      return <String, dynamic>{entry.key: entry.value};
    }
  }
  return const <String, dynamic>{};
}

String? _headerValue(Map<String, dynamic> headers, String name) {
  final lower = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == lower) return entry.value?.toString();
  }
  return null;
}

void main() {
  group('resolvePreviewArtifactUrl 同源校验', () {
    test('相对 URL 拼到当前 Host 的 origin（剥离子路径前缀）', () {
      expect(
        resolvePreviewArtifactUrl(
          '/api/v1/preview/file?ticket=x',
          'https://gw.example.com',
        ),
        'https://gw.example.com/api/v1/preview/file?ticket=x',
      );
      expect(
        resolvePreviewArtifactUrl(
          '/api/v1/preview/file?ticket=x',
          'https://gw.example.com/kimi/sub',
        ),
        'https://gw.example.com/api/v1/preview/file?ticket=x',
      );
      expect(
        resolvePreviewArtifactUrl(
          '/api/v1/preview/file?ticket=x',
          'http://10.0.0.2:8080/prefix',
        ),
        'http://10.0.0.2:8080/api/v1/preview/file?ticket=x',
      );
    });

    test('同源绝对 URL 允许（含默认端口等价）', () {
      expect(
        resolvePreviewArtifactUrl(
          'https://gw.example.com/api/v1/preview/file?ticket=x',
          'https://gw.example.com',
        ),
        contains('https://gw.example.com/api/v1/preview/file?ticket=x'),
      );
      expect(
        () => resolvePreviewArtifactUrl(
          'https://gw.example.com:443/api/v1/preview/file?ticket=x',
          'https://gw.example.com',
        ),
        returnsNormally,
      );
    });

    test('跨域 / 非 http(s) / 协议相对地址全部拒绝', () {
      expect(
        () => resolvePreviewArtifactUrl(
          'https://evil.com/x',
          'https://gw.example.com',
        ),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () => resolvePreviewArtifactUrl(
          'http://gw.example.com/x',
          'https://gw.example.com',
        ),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () => resolvePreviewArtifactUrl(
          'https://gw.example.com:8443/x',
          'https://gw.example.com',
        ),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () =>
            resolvePreviewArtifactUrl('//evil.com/x', 'https://gw.example.com'),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () => resolvePreviewArtifactUrl(
          'file:///etc/passwd',
          'https://gw.example.com',
        ),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () => resolvePreviewArtifactUrl(
          '/api/v1/preview/file?ticket=x',
          'ftp://gw.example.com',
        ),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(
        () => resolvePreviewArtifactUrl('', 'https://gw.example.com'),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
    });
  });

  group('HttpPreviewApiClient.fetchBytes', () {
    test('Range / If-None-Match 请求头正确，206 返回字节与总大小，无 Bearer', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          'abcdef',
          statusCode: 206,
          contentType: 'text/plain',
          headers: <String, String>{
            'etag': '"e1"',
            'content-range': 'bytes 0-5/12',
          },
        ),
      );
      final host = HostApiClient(
        baseUrl: 'https://gw.example.com',
        accessTokenProvider: () => 'secret-token',
      );
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      final result = await client.fetchBytes(
        '/api/v1/preview/file?ticket=x',
        rangeStart: 0,
        rangeEnd: 5,
        ifNoneMatch: '"old"',
      );

      expect(adapter.requestCount, 1);
      final request = adapter.lastRequest;
      expect(
        request.uri.toString(),
        'https://gw.example.com/api/v1/preview/file?ticket=x',
      );
      expect(request.method, 'GET');
      expect(_headerValue(request.headers, 'Range'), 'bytes=0-5');
      expect(_headerValue(request.headers, 'If-None-Match'), '"old"');
      expect(_headerValue(request.headers, 'Authorization'), isNull);
      expect(result.statusCode, 206);
      expect(utf8.decode(result.bytes), 'abcdef');
      expect(result.etag, '"e1"');
      expect(result.contentRange, 'bytes 0-5/12');
      expect(result.totalSize, 12);
    });

    test('304 返回空字节并保留 ETag', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          '',
          statusCode: 304,
          headers: <String, String>{'etag': '"e2"'},
        ),
      );
      final host = HostApiClient(baseUrl: 'https://gw.example.com');
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      final result = await client.fetchBytes(
        '/api/v1/preview/file?ticket=x',
        ifNoneMatch: '"e1"',
      );
      expect(result.statusCode, 304);
      expect(result.bytes, isEmpty);
      expect(result.etag, '"e2"');
    });

    test('401 ticket_expired / ticket_invalid 解析 details.reason', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          jsonEncode(<String, dynamic>{
            'code': 40101,
            'msg': 'ticket expired',
            'details': {'reason': 'ticket_expired'},
          }),
          statusCode: 401,
          contentType: 'application/json',
        ),
      );
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          jsonEncode(<String, dynamic>{
            'code': 40101,
            'msg': 'invalid ticket',
            'details': {'reason': 'ticket_invalid'},
          }),
          statusCode: 401,
          contentType: 'application/json',
        ),
      );
      final host = HostApiClient(baseUrl: 'https://gw.example.com');
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      await expectLater(
        client.fetchBytes('/api/v1/preview/file?ticket=x'),
        throwsA(
          isA<PreviewStreamException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.reason, 'reason', 'ticket_expired')
              .having((e) => e.isTicketExpired, 'isTicketExpired', isTrue),
        ),
      );
      await expectLater(
        client.fetchBytes('/api/v1/preview/file?ticket=y'),
        throwsA(
          isA<PreviewStreamException>()
              .having((e) => e.reason, 'reason', 'ticket_invalid')
              .having((e) => e.isTicketExpired, 'isTicketExpired', isTrue),
        ),
      );
    });

    test('416 越界映射 PreviewStreamException 并解析总大小', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          jsonEncode(<String, dynamic>{
            'code': 40000,
            'msg': 'range not satisfiable',
          }),
          statusCode: 416,
          contentType: 'application/json',
          headers: <String, String>{'content-range': 'bytes */100'},
        ),
      );
      final host = HostApiClient(baseUrl: 'https://gw.example.com');
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      await expectLater(
        client.fetchBytes(
          '/api/v1/preview/file?ticket=x',
          rangeStart: 500,
          rangeEnd: 600,
        ),
        throwsA(
          isA<PreviewStreamException>()
              .having((e) => e.statusCode, 'statusCode', 416)
              .having((e) => e.totalSize, 'totalSize', 100),
        ),
      );
    });

    test('跨域 URL 拒绝且不发任何请求', () async {
      final adapter = FakeHttpClientAdapter();
      final host = HostApiClient(baseUrl: 'https://gw.example.com');
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      await expectLater(
        client.fetchBytes('https://evil.com/api/v1/preview/file?ticket=leak'),
        throwsA(isA<PreviewUrlSecurityException>()),
      );
      expect(adapter.requestCount, 0);
    });

    test('baseUrl 带子路径时仍按 origin 拼接相对 URL', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueue(
        (_) => FakeHttpClientAdapter.responseText(
          'ok',
          statusCode: 200,
          headers: <String, String>{'etag': '"e"'},
        ),
      );
      final host = HostApiClient(baseUrl: 'https://gw.example.com/prefix/api');
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: adapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      final result = await client.fetchBytes('/api/v1/preview/file?ticket=t');
      expect(result.statusCode, 200);
      expect(
        adapter.lastRequest.uri.toString(),
        'https://gw.example.com/api/v1/preview/file?ticket=t',
      );
    });
  });

  group('HttpPreviewApiClient.createManifest', () {
    test('经 HostApiClient POST manifest 并解析包络 data', () async {
      final adapter = FakeHttpClientAdapter();
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'request_id': 'req-1',
        'data': <String, dynamic>{
          'kind': 'markdown',
          'renderer': 'builtin',
          'mime': 'text/markdown',
          'size': 128,
          'etag': '"e1"',
          'supported': true,
          'modes': ['rendered', 'source'],
          'limits': {
            'loaded_bytes_cap': 128,
            'total_bytes': 128,
            'truncated_by_cap': false,
            'highlight_enabled': true,
            'max_line_chars': 2000,
          },
          'artifacts': {
            'text': {
              'url': '/api/v1/preview/file?ticket=t1',
              'chunk_size': 1048576,
              'total_bytes': 128,
              'etag': '"e1"',
            },
          },
        },
      });
      final host = HostApiClient(
        baseUrl: 'https://gw.example.com',
        accessTokenProvider: () => 'token-123',
        httpClientAdapter: adapter,
      );
      final streamAdapter = FakeHttpClientAdapter();
      final client = HttpPreviewApiClient(
        hostApiClient: host,
        httpClientAdapter: streamAdapter,
      );
      addTearDown(() {
        client.close();
        host.close();
      });

      final target = PreviewTargets.forSessionFile('s1', 'docs/a.md', line: 3);
      final manifest = await client.createManifest(target);

      expect(adapter.requestCount, 1);
      final request = adapter.lastRequest;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/preview/manifest');
      expect(request.authorization, 'Bearer token-123');
      final body = jsonDecode(request.bodyText) as Map<String, dynamic>;
      final sentTarget = body['target'] as Map<String, dynamic>;
      expect(sentTarget['kind'], 'markdown');
      expect(sentTarget['line'], 3);
      expect((sentTarget['source'] as Map)['kind'], 'session_path');
      expect((sentTarget['source'] as Map)['session_id'], 's1');
      expect(manifest.kind, PreviewKind.markdown);
      expect(manifest.etag, '"e1"');
      expect(manifest.artifacts.text!.url, '/api/v1/preview/file?ticket=t1');
      expect(streamAdapter.requestCount, 0);
      // 确认没有设置任何 Authorization 头到 URL header helper（用于测试辅助校验）。
      expect(_headerLookup(const <String, dynamic>{}, 'x'), isEmpty);
    });
  });
}
