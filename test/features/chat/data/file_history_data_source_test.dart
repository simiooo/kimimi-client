import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/chat/data/file_history_data_source.dart';

import '../../../core/api/fake_http_client_adapter.dart';

void main() {
  late FakeHttpClientAdapter adapter;
  late HostApiClient client;
  late HttpFileHistoryDataSource dataSource;

  setUp(() {
    adapter = FakeHttpClientAdapter();
    client = HostApiClient(
      baseUrl: 'http://host.example:8080',
      httpClientAdapter: adapter,
    );
    dataSource = HttpFileHistoryDataSource(client: client);
  });

  tearDown(() {
    client.close();
  });

  test('fetchChanges 编码 sessionId 并发送 turn_number，解析容错且带缓存', () async {
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'changes': <dynamic>[
          <String, dynamic>{
            'path': 'lib/main.dart',
            'status': 'modified',
            'additions': 3,
            'deletions': 1,
          },
          <String, dynamic>{
            'path': 'assets/logo.png',
            'status': 'added',
            'additions': '2',
            'deletions': null,
            'binary': true,
          },
          'not-a-map',
          <String, dynamic>{'status': 'deleted'},
        ],
        'recorded': true,
      },
    });

    final first = await dataSource.fetchChanges(
      sessionId: 'sess/with space',
      turnNumber: 7,
    );
    expect(adapter.requestCount, 1);
    final request = adapter.lastRequest;
    expect(request.method, 'GET');
    expect(request.uri.toString(), contains('/file-history/changes'));
    expect(request.uri.toString(), contains('sess%2Fwith%20space'));
    expect(request.uri.queryParameters['turn_number'], '7');
    expect(first.recorded, isTrue);
    expect(first.changes, hasLength(2));
    expect(first.changes[0].path, 'lib/main.dart');
    expect(first.changes[0].status, 'modified');
    expect(first.changes[0].additions, 3);
    expect(first.changes[0].deletions, 1);
    expect(first.changes[1].path, 'assets/logo.png');
    expect(first.changes[1].additions, 2);
    expect(first.changes[1].deletions, 0);
    expect(first.changes[1].isBinary, isTrue);

    final second = await dataSource.fetchChanges(
      sessionId: 'sess/with space',
      turnNumber: 7,
    );
    expect(adapter.requestCount, 1, reason: '缓存命中不应重复请求');
    expect(second.changes.length, 2);
    expect(second.recorded, isTrue);
  });

  test('fetchChanges 对非 List changes 视为空数组且 recorded 缺省 false', () async {
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{'changes': 'broken'},
    });
    final result = await dataSource.fetchChanges(
      sessionId: 's1',
      turnNumber: 1,
    );
    expect(result.changes, isEmpty);
    expect(result.recorded, isFalse);
  });

  test('fetchChanges 失败不缓存 Future，随后重试会重新请求', () async {
    adapter.enqueueJson(<String, dynamic>{
      'code': 40400,
      'msg': 'not found',
    }, statusCode: 404);
    await expectLater(
      dataSource.fetchChanges(sessionId: 's1', turnNumber: 2),
      throwsA(isA<GatewayApiException>()),
    );
    expect(adapter.requestCount, 1);

    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'changes': <dynamic>[
          <String, dynamic>{
            'path': 'a.txt',
            'status': 'added',
            'additions': 5,
            'deletions': 0,
          },
        ],
        'recorded': true,
      },
    });
    final result = await dataSource.fetchChanges(
      sessionId: 's1',
      turnNumber: 2,
    );
    expect(adapter.requestCount, 2);
    expect(result.changes.single.path, 'a.txt');
    expect(result.recorded, isTrue);
  });

  test('fetchContent 携带 turn_number/path/phase 并缓存成功结果与 null', () async {
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'content': <String, dynamic>{
          'version': 3,
          'content': 'hello\nworld',
          'binary': false,
        },
      },
    }, statusCode: 200);

    final start = await dataSource.fetchContent(
      sessionId: 'sess 1',
      turnNumber: 9,
      path: 'lib/a b.dart',
      phase: 'start',
    );
    expect(adapter.requestCount, 1);
    final request = adapter.lastRequest;
    expect(request.uri.toString(), contains('/file-history/content'));
    expect(request.uri.toString(), contains('sess%201'));
    expect(request.uri.queryParameters['turn_number'], '9');
    expect(request.uri.queryParameters['path'], 'lib/a b.dart');
    expect(request.uri.queryParameters['phase'], 'start');
    expect(start, isNotNull);
    expect(start!.version, 3);
    expect(start.content, 'hello\nworld');
    expect(start.isBinary, isFalse);

    final cached = await dataSource.fetchContent(
      sessionId: 'sess 1',
      turnNumber: 9,
      path: 'lib/a b.dart',
      phase: 'start',
    );
    expect(adapter.requestCount, 1);
    expect(cached!.content, 'hello\nworld');

    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{'content': null},
    });
    final missing = await dataSource.fetchContent(
      sessionId: 'sess 1',
      turnNumber: 9,
      path: 'deleted.dart',
      phase: 'end',
    );
    expect(adapter.requestCount, 2);
    expect(missing, isNull);
    final missingAgain = await dataSource.fetchContent(
      sessionId: 'sess 1',
      turnNumber: 9,
      path: 'deleted.dart',
      phase: 'end',
    );
    expect(adapter.requestCount, 2);
    expect(missingAgain, isNull);
  });

  test('fetchContent 可省略 phase 且坏 content 字段安全返回 null', () async {
    adapter.enqueueJson(<String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{'content': 'not-a-map'},
    });
    final content = await dataSource.fetchContent(
      sessionId: 's1',
      turnNumber: 1,
      path: 'x.dart',
    );
    expect(content, isNull);
    expect(
      adapter.lastRequest.uri.queryParameters.containsKey('phase'),
      isFalse,
    );
  });
}
