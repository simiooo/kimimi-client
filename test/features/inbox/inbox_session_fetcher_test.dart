import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/inbox/data/inbox_session_fetcher.dart';
import 'package:kimi_client/features/inbox/domain/inbox_models.dart';

import '../../core/api/fake_http_client_adapter.dart';

void main() {
  final host = const InboxHostDescriptor(
    hostId: 'h1',
    name: '家中电脑',
    baseUrl: 'http://h1.local:58627',
  );

  group('parseInboxSessionsPayload 兼容结构', () {
    test('裸 List', () {
      final items = parseInboxSessionsPayload(<dynamic>[
        <String, dynamic>{'id': 's1'},
        'invalid',
        <String, dynamic>{'id': 's2'},
      ]);
      expect(items.map((e) => e['id']).toList(), <String>['s1', 's2']);
    });

    test('分页 items 与 sessions 字段', () {
      final fromItems = parseInboxSessionsPayload(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{'id': 's1'},
        ],
        'has_more': true,
      });
      expect(fromItems, hasLength(1));
      final fromSessions = parseInboxSessionsPayload(<String, dynamic>{
        'sessions': <dynamic>[
          <String, dynamic>{'id': 's2'},
        ],
      });
      expect(fromSessions, hasLength(1));
      expect(fromSessions.single['id'], 's2');
    });

    test('groups 分组拍平并注入 workspace 信息', () {
      final items = parseInboxSessionsPayload(<String, dynamic>{
        'groups': <dynamic>[
          <String, dynamic>{
            'workspace_id': 'ws1',
            'workspace_name': '项目甲',
            'sessions': <dynamic>[
              <String, dynamic>{'id': 's1'},
              <String, dynamic>{'id': 's2', 'workspace_id': 'ws-own'},
            ],
          },
        ],
      });
      expect(items, hasLength(2));
      expect(items[0]['workspace_id'], 'ws1');
      expect(items[0]['workspace_name'], '项目甲');
      expect(items[1]['workspace_id'], 'ws-own');
    });

    test('by_workspace Map 嵌套 sessions 列表拍平', () {
      final items = parseInboxSessionsPayload(<String, dynamic>{
        'by_workspace': <String, dynamic>{
          'ws1': <String, dynamic>{
            'workspace_name': '项目甲',
            'sessions': <dynamic>[
              <String, dynamic>{'id': 's1'},
            ],
          },
          'ws2': <String, dynamic>{
            'sessions': <dynamic>[
              <String, dynamic>{'id': 's2'},
            ],
          },
        },
      });
      expect(items, hasLength(2));
      expect(items[0]['id'], 's1');
      expect(items[0]['workspace_id'], 'ws1');
      expect(items[0]['workspace_name'], '项目甲');
      expect(items[1]['workspace_id'], 'ws2');
    });

    test('by_workspace Map 值为裸列表与 List 分组结构', () {
      final mapList = parseInboxSessionsPayload(<String, dynamic>{
        'by_workspace': <String, dynamic>{
          'ws1': <dynamic>[
            <String, dynamic>{'id': 's1'},
          ],
        },
      });
      expect(mapList, hasLength(1));
      expect(mapList.single['workspace_id'], 'ws1');

      final listGroups = parseInboxSessionsPayload(<String, dynamic>{
        'by_workspace': <dynamic>[
          <String, dynamic>{
            'workspace_id': 'ws9',
            'sessions': <dynamic>[
              <String, dynamic>{'id': 's9'},
            ],
          },
        ],
      });
      expect(listGroups, hasLength(1));
      expect(listGroups.single['id'], 's9');
      expect(listGroups.single['workspace_id'], 'ws9');
    });

    test('无效 payload 返回空列表', () {
      expect(parseInboxSessionsPayload(null), isEmpty);
      expect(parseInboxSessionsPayload('oops'), isEmpty);
      expect(parseInboxSessionsPayload(<String, dynamic>{}), isEmpty);
    });
  });

  group('HttpInboxSessionFetcher', () {
    test('请求 /api/v1/sessions?page_size=100 并解析 data', () async {
      final adapter = FakeHttpClientAdapter();
      final client = HostApiClient(
        baseUrl: host.baseUrl,
        httpClientAdapter: adapter,
      );
      addTearDown(client.close);
      final resolvedHosts = <String>[];
      final fetcher = HttpInboxSessionFetcher(
        clientResolver: (h) {
          resolvedHosts.add(h.hostId);
          return client;
        },
      );
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 's1',
              'title': '会话一',
              'pending_interaction': 'approval',
            },
          ],
          'has_more': false,
        },
      });

      final sessions = await fetcher.fetch(host);
      expect(sessions, hasLength(1));
      expect(sessions.single['id'], 's1');
      expect(resolvedHosts, <String>['h1']);

      final request = adapter.lastRequest;
      expect(request.uri.path, '/api/v1/sessions');
      expect(request.uri.queryParameters['page_size'], '100');
    });

    test('data 直接为 list 时同样兼容', () async {
      final adapter = FakeHttpClientAdapter();
      final client = HostApiClient(
        baseUrl: host.baseUrl,
        httpClientAdapter: adapter,
      );
      addTearDown(client.close);
      final fetcher = HttpInboxSessionFetcher(clientResolver: (_) => client);
      adapter.enqueueJson(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <dynamic>[
          <String, dynamic>{'id': 's1'},
          <String, dynamic>{'id': 's2'},
        ],
      });
      final sessions = await fetcher.fetch(host);
      expect(sessions.map((e) => e['id']).toList(), <String>['s1', 's2']);
    });
  });
}
