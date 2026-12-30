import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';

import '../../core/api/fake_http_client_adapter.dart';

void main() {
  HostApiClient makeClient(FakeHttpClientAdapter adapter) => HostApiClient(
    baseUrl: 'http://127.0.0.1:18800',
    httpClientAdapter: adapter,
  );

  Map<String, dynamic> envelope(Object? data) => <String, dynamic>{
    'code': 0,
    'msg': 'ok',
    'data': data,
  };

  test('文件/文件夹搜索自动取会话 cwd 作 roots，目录 kind=directory 归类正确且缓存 roots', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      final path = request.uri.path;
      if (path == '/api/v1/sessions/s1') {
        return FakeHttpClientAdapter.responseJson(
          envelope(<String, dynamic>{
            'id': 's1',
            'cwd': '/home/u/proj',
            'workspace_root': '/home/u/proj',
          }),
        );
      }
      if (path == '/api/v1/fs:suggest') {
        return FakeHttpClientAdapter.responseJson(
          envelope(<String, dynamic>{
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'kind': 'file',
                'name': 'a.dart',
                'path': 'lib/a.dart',
              },
              <String, dynamic>{
                'kind': 'directory',
                'name': 'lib',
                'path': 'lib',
              },
            ],
            'truncated': false,
          }),
        );
      }
      return FakeHttpClientAdapter.responseJson(envelope(<String, dynamic>{}));
    };

    final ds = HostMentionDataSource(
      client: makeClient(adapter),
      sessionIdProvider: () => 's1',
    );

    final files = await ds.searchFiles('', foldersOnly: false);
    final folders = await ds.searchFiles('', foldersOnly: true);

    expect(files.map((e) => e.path), <String>['lib/a.dart']);
    expect(folders.map((e) => e.path), <String>['lib']);
    expect(folders.single.kind, 'folder');

    final detailCalls = adapter.requests
        .where((r) => r.uri.path == '/api/v1/sessions/s1')
        .length;
    expect(detailCalls, 1, reason: '会话 roots 应缓存，不重复拉取 session 详情');

    final suggestReqs = adapter.requests
        .where((r) => r.uri.path == '/api/v1/fs:suggest')
        .toList();
    expect(suggestReqs, hasLength(2));
    for (final req in suggestReqs) {
      final body = jsonDecode(req.bodyText) as Map<String, dynamic>;
      expect(body['roots'], <String>['/home/u/proj']);
      expect(body['roots'], isNotEmpty);
    }
  });

  test('会话无 cwd 且 rootsProvider 为空时不发送空 roots 请求（避免 40001）', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) => FakeHttpClientAdapter.responseJson(
      envelope(<String, dynamic>{'id': 's2'}),
    );
    final ds = HostMentionDataSource(
      client: makeClient(adapter),
      sessionIdProvider: () => 's2',
    );

    final result = await ds.searchFiles('abc');
    expect(result, isEmpty);
    expect(
      adapter.requests.where((r) => r.uri.path.contains('fs:suggest')),
      isEmpty,
    );
  });

  test('skills 优先走会话 skills 接口、解析 skills 字段、排除禁用项并按本地 query 过滤', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      expect(request.uri.path, '/api/v1/sessions/s1/skills');
      expect(request.uri.queryParameters.containsKey('roots'), isFalse);
      return FakeHttpClientAdapter.responseJson(
        envelope(<String, dynamic>{
          'skills': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'coder',
              'description': 'write code',
              'path': '/tmp/coder/SKILL.md',
            },
            <String, dynamic>{
              'name': 'off-skill',
              'description': 'disabled skill',
              'path': '/tmp/off/SKILL.md',
              'enabled': false,
            },
            <String, dynamic>{
              'name': 'docs',
              'description': 'documentation helper',
              'path': 'builtin://docs',
            },
          ],
        }),
      );
    };
    final ds = HostMentionDataSource(
      client: makeClient(adapter),
      sessionIdProvider: () => 's1',
    );

    final byName = await ds.searchSkills('code');
    expect(byName.map((e) => e.name), <String>['coder']);
    final byDesc = await ds.searchSkills('documentation');
    expect(byDesc.map((e) => e.path), <String>['builtin://docs']);
    final disabled = await ds.searchSkills('off');
    expect(disabled, isEmpty);
  });

  test('无会话 id 时 /skills 不带 roots/query 参数并解析 skills 列表', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      expect(request.uri.path, '/api/v1/skills');
      expect(request.uri.queryParameters, isEmpty);
      return FakeHttpClientAdapter.responseJson(
        envelope(<String, dynamic>{
          'skills': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'review',
              'description': 'review code',
              'path': '/tmp/review/SKILL.md',
            },
          ],
        }),
      );
    };
    final ds = HostMentionDataSource(client: makeClient(adapter));
    final result = await ds.searchSkills('review');
    expect(result.single.name, 'review');
  });

  test('旧版 Gateway 无单冒号 fs:suggest 路由（404）时自动回退双冒号路径', () async {
    final adapter = FakeHttpClientAdapter();
    adapter.fallback = (request) {
      if (request.uri.path == '/api/v1/fs:suggest') {
        return FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 404,
          'msg': 'not found',
        }, statusCode: 404);
      }
      if (request.uri.path == '/api/v1/fs::suggest') {
        return FakeHttpClientAdapter.responseJson(
          envelope(<String, dynamic>{
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'kind': 'file',
                'name': 'a.txt',
                'path': 'a.txt',
              },
            ],
            'truncated': false,
          }),
        );
      }
      return FakeHttpClientAdapter.responseJson(
        envelope(<String, dynamic>{'cwd': '/root/proj'}),
      );
    };
    final ds = HostMentionDataSource(
      client: makeClient(adapter),
      rootsProvider: () => <String>['/root/proj'],
    );
    final result = await ds.searchFiles('a');
    expect(result.single.path, 'a.txt');
    expect(
      adapter.requests.where((r) => r.uri.path == '/api/v1/fs::suggest'),
      hasLength(1),
    );
  });
}
