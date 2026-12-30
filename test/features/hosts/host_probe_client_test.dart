import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/data/host_probe_client.dart';

import '../../core/api/fake_http_client_adapter.dart';

Map<String, dynamic> _ok(Object? data) => <String, dynamic>{
  'code': 0,
  'msg': 'ok',
  'data': data,
  'request_id': 'req-ok',
};

Map<String, dynamic> _err(int code) => <String, dynamic>{
  'code': code,
  'msg': 'error',
  'data': null,
  'request_id': 'req-err',
};

void main() {
  test('gateway/info parses instance_name', () async {
    final adapter = FakeHttpClientAdapter()
      ..enqueueJson(
        _ok(<String, dynamic>{
          'gateway_instance_id': 'gw-1',
          'gateway_version': '1.4.0',
          'instance_name': '松风书房·A3F9',
        }),
      );
    final client = HttpHostProbeClient(httpClientAdapter: adapter);
    final result = await client.probe('http://192.168.31.47:18800');
    expect(result.reachable, isTrue);
    expect(result.isGateway, isTrue);
    expect(result.instanceName, '松风书房·A3F9');
    expect(adapter.requestCount, 1);
  });

  test(
    'gateway/info without instance_name keeps null for old gateway',
    () async {
      final adapter = FakeHttpClientAdapter()
        ..enqueueJson(
          _ok(<String, dynamic>{
            'gateway_instance_id': 'gw-1',
            'gateway_version': '1.3.0',
          }),
        );
      final client = HttpHostProbeClient(httpClientAdapter: adapter);
      final result = await client.probe('http://192.168.31.47:18800');
      expect(result.reachable, isTrue);
      expect(result.instanceName, isNull);
    },
  );

  test('meta fallback parses instance_name', () async {
    final adapter = FakeHttpClientAdapter()
      ..enqueueJson(_err(40400), statusCode: 404)
      ..enqueueJson(
        _ok(<String, dynamic>{
          'server_id': 'srv-1',
          'server_version': '2.11.0',
          'instance_name': '松风书房·A3F9',
        }),
      );
    final client = HttpHostProbeClient(httpClientAdapter: adapter);
    final result = await client.probe('http://192.168.1.20:58627');
    expect(result.reachable, isTrue);
    expect(result.instanceName, '松风书房·A3F9');
    expect(adapter.requestCount, 2);
  });

  test('meta fallback accepts gateway_instance_name', () async {
    final adapter = FakeHttpClientAdapter()
      ..enqueueJson(_err(40400), statusCode: 404)
      ..enqueueJson(
        _ok(<String, dynamic>{
          'gateway_instance_id': 'gw-1',
          'gateway_instance_name': '书房·B7C2',
        }),
      );
    final client = HttpHostProbeClient(httpClientAdapter: adapter);
    final result = await client.probe('http://192.168.31.47:18800');
    expect(result.reachable, isTrue);
    expect(result.instanceName, '书房·B7C2');
  });
}
