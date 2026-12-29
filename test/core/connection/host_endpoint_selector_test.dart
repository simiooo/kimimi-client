import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/connection/host_endpoint_selector.dart';

void main() {
  test('LAN 不可达自动选公网', () async {
    final probed = <String>[];
    final selector = HostEndpointSelector.fromUrls(
      lanBaseUrl: 'http://lan.test:8080',
      publicBaseUrl: 'https://pub.test',
      probe: (url) async {
        probed.add(url);
        if (url.contains('lan')) return null;
        return const Duration(milliseconds: 5);
      },
    );
    final chosen = await selector.select();
    expect(chosen, 'https://pub.test');
    expect(probed.toSet(), {'http://lan.test:8080', 'https://pub.test'});
    expect(selector.current, 'https://pub.test');
    selector.dispose();
  });

  test('两者不可达返回明确错误', () async {
    final selector = HostEndpointSelector.fromUrls(
      lanBaseUrl: 'http://lan.test:8080',
      publicBaseUrl: 'https://pub.test',
      probe: (_) async => throw StateError('unreachable'),
    );
    late EndpointSelectionException error;
    try {
      await selector.select();
      fail('expected EndpointSelectionException');
    } on EndpointSelectionException catch (e) {
      error = e;
    }
    expect(error.failures.length, 2);
    expect(error.failures.map((f) => f.kind).toSet(), {
      EndpointKind.lan,
      EndpointKind.public,
    });
    expect(error.message, contains('No reachable endpoint'));
    selector.dispose();
  });

  test('并发 select 只跑一轮探测，缓存 TTL 内不重探，切网/失败上报清缓存', () async {
    var probeRounds = 0;
    var lanOk = false;
    final selector = HostEndpointSelector.fromUrls(
      lanBaseUrl: 'http://lan.test',
      publicBaseUrl: 'https://pub.test',
      cacheTtl: const Duration(minutes: 5),
      probe: (url) async {
        probeRounds++;
        if (url.contains('lan')) {
          return lanOk ? const Duration(milliseconds: 10) : null;
        }
        return const Duration(milliseconds: 20);
      },
    );
    final results = await Future.wait([
      selector.select(),
      selector.select(),
      selector.select(),
    ]);
    expect(results, [
      'https://pub.test',
      'https://pub.test',
      'https://pub.test',
    ]);
    // 两个候选各探一次 = 2 次探测调用
    expect(probeRounds, 2);

    final cached = await selector.select();
    expect(cached, 'https://pub.test');
    expect(probeRounds, 2);

    selector.onNetworkChanged();
    lanOk = true;
    final afterNetwork = await selector.select();
    expect(afterNetwork, 'http://lan.test');
    expect(probeRounds, 4);

    selector.reportFailure('http://lan.test');
    expect(selector.current, isNull);
    final reprobed = await selector.select();
    expect(reprobed, 'http://lan.test');
    expect(probeRounds, 6);
    selector.dispose();
  });

  test('LAN 在超时内成功时优先于更快的公网响应', () async {
    final lanCompleter = Completer<Duration?>();
    final publicCompleter = Completer<Duration?>();
    final selector = HostEndpointSelector.fromUrls(
      lanBaseUrl: 'http://lan.test',
      publicBaseUrl: 'https://pub.test',
      lanTimeout: const Duration(milliseconds: 200),
      publicTimeout: const Duration(milliseconds: 200),
      probe: (url) =>
          url.contains('lan') ? lanCompleter.future : publicCompleter.future,
    );
    final selection = selector.select();
    publicCompleter.complete(const Duration(milliseconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    lanCompleter.complete(const Duration(milliseconds: 20));
    expect(await selection, 'http://lan.test');
    selector.dispose();
  });

  test('LAN 探测超时后降级公网', () async {
    final never = Completer<Duration?>();
    final selector = HostEndpointSelector.fromUrls(
      lanBaseUrl: 'http://lan.test',
      publicBaseUrl: 'https://pub.test',
      lanTimeout: const Duration(milliseconds: 30),
      publicTimeout: const Duration(milliseconds: 200),
      probe: (url) async {
        if (url.contains('lan')) return never.future;
        return const Duration(milliseconds: 2);
      },
    );
    final chosen = await selector.select();
    expect(chosen, 'https://pub.test');
    selector.dispose();
  });
}
