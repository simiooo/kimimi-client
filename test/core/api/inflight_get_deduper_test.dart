import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/inflight_get_deduper.dart';
import 'package:kimi_client/core/api/models.dart';

EnvelopeResponse _envelope(String id) {
  return EnvelopeResponse(code: 0, msg: 'ok', data: {'id': id});
}

void main() {
  group('InFlightGetDeduper 合并与取消隔离', () {
    test('10 个并发相同 GET（含 query 键顺序不同）只发 1 次网络请求', () async {
      var executeCalls = 0;
      final gate = Completer<EnvelopeResponse>();
      final deduper = InFlightGetDeduper(
        hostKey: 'host-a',
        execute: (path, query, token, extra) {
          executeCalls++;
          return gate.future;
        },
      );

      final futures = <Future<EnvelopeResponse>>[];
      for (var i = 0; i < 8; i++) {
        futures.add(
          deduper.get('/sessions', queryParameters: {'a': '1', 'b': '2'}),
        );
      }
      // 键顺序相反但语义相同，必须合并进同一 in-flight entry。
      futures.add(
        deduper.get('/sessions', queryParameters: {'b': '2', 'a': '1'}),
      );
      futures.add(
        deduper.get('/sessions', queryParameters: {'a': '1', 'b': '2'}),
      );
      await Future<void>.delayed(Duration.zero);
      expect(executeCalls, 1);
      expect(deduper.inFlightCount, 1);

      gate.complete(_envelope('shared'));
      final results = await Future.wait(futures);
      expect(executeCalls, 1);
      for (final result in results) {
        expect(result.dataMap?['id'], 'shared');
      }
      expect(deduper.inFlightCount, 0);
    });

    test('query 规范化：列表值顺序无关，值不同不合并', () async {
      final keys = <String>[];
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) async {
          keys.add(deduperKey(path, query));
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return _envelope('x');
        },
      );

      final listOrderA = deduper.get(
        '/sessions',
        queryParameters: {
          'tag': ['b', 'a'],
        },
      );
      final listOrderB = deduper.get(
        '/sessions',
        queryParameters: {
          'tag': ['a', 'b'],
        },
      );
      final f1Type = deduper.get('/sessions', queryParameters: {'page': 1});
      final f2Type = deduper.get('/sessions', queryParameters: {'page': '1'});
      final different = deduper.get('/sessions', queryParameters: {'page': 2});
      await Future.wait([listOrderA, listOrderB, f1Type, f2Type, different]);
      expect(keys.length, 3);
      expect(keys.toSet().length, 3);

      expect(
        InFlightGetDeduper.normalizeQuery({'a': '1', 'b': '2'}),
        InFlightGetDeduper.normalizeQuery({'b': '2', 'a': '1'}),
      );
      expect(
        InFlightGetDeduper.normalizeQuery({
          'x': [2, 1],
        }),
        InFlightGetDeduper.normalizeQuery({
          'x': ['1', '2'],
        }),
      );
    });

    test('A 取消只结束自己的 Future，B 照常成功且内部请求未被取消', () async {
      var executeCalls = 0;
      CancelToken? internalTokenSeen;
      final gate = Completer<EnvelopeResponse>();
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) {
          executeCalls++;
          internalTokenSeen = token;
          return gate.future;
        },
      );

      final tokenA = CancelToken();
      final tokenB = CancelToken();
      final futureA = deduper.get('/sessions', callerCancelToken: tokenA);
      final futureB = deduper.get('/sessions', callerCancelToken: tokenB);
      await Future<void>.delayed(Duration.zero);
      expect(executeCalls, 1);

      tokenA.cancel('A cancelled');
      await expectLater(
        futureA,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      expect(internalTokenSeen?.isCancelled, isFalse);
      expect(deduper.inFlightCount, 1);

      gate.complete(_envelope('for-b'));
      final resultB = await futureB;
      expect(resultB.dataMap?['id'], 'for-b');
      expect(executeCalls, 1);
      expect(deduper.inFlightCount, 0);
    });

    test('唯一订阅者取消：取消 internalToken 并清空 map', () async {
      CancelToken? internalTokenSeen;
      final gate = Completer<EnvelopeResponse>();
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) {
          internalTokenSeen = token;
          return gate.future;
        },
      );
      final callerToken = CancelToken();
      final future = deduper.get('/sessions', callerCancelToken: callerToken);
      await Future<void>.delayed(Duration.zero);
      expect(deduper.inFlightCount, 1);
      expect(internalTokenSeen?.isCancelled, isFalse);

      callerToken.cancel('gone');
      await expectLater(future, throwsA(isA<GatewayApiException>()));
      expect(internalTokenSeen?.isCancelled, isTrue);
      expect(deduper.inFlightCount, 0);

      // 迟到的底层结果不再触发任何回调/异常。
      gate.complete(_envelope('late'));
      await Future<void>.delayed(Duration.zero);
      expect(deduper.inFlightCount, 0);
    });

    test('完成顺序铁律：先在 .then 里立即重发同 URL 必须触发第 2 次网络请求', () async {
      var executeCalls = 0;
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) async {
          executeCalls++;
          return _envelope('call-$executeCalls');
        },
      );

      final secondResult = await deduper
          .get('/sessions', queryParameters: {'a': '1'})
          .then((first) {
            expect(first.dataMap?['id'], 'call-1');
            return deduper.get('/sessions', queryParameters: {'a': '1'});
          });
      expect(executeCalls, 2);
      expect(secondResult.dataMap?['id'], 'call-2');
    });

    test('底层错误分发全部订阅者并从 map 清理', () async {
      final gate = Completer<EnvelopeResponse>();
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) => gate.future,
      );
      final f1 = deduper.get('/sessions');
      final f2 = deduper.get('/sessions');
      await Future<void>.delayed(Duration.zero);

      gate.completeError(
        GatewayApiException(
          ApiError.fromEnvelope(code: 40901, httpStatus: 409),
        ),
      );
      await expectLater(
        f1,
        throwsA(
          isA<GatewayApiException>().having((e) => e.code, 'code', 40901),
        ),
      );
      await expectLater(
        f2,
        throwsA(
          isA<GatewayApiException>().having((e) => e.code, 'code', 40901),
        ),
      );
      expect(deduper.inFlightCount, 0);
    });

    test('调用方 token 已取消时直接返回 cancel 错误不触发底层执行', () async {
      var executeCalls = 0;
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) async {
          executeCalls++;
          return _envelope('never');
        },
      );
      final token = CancelToken()..cancel('already');
      await expectLater(
        deduper.get('/sessions', callerCancelToken: token),
        throwsA(isA<GatewayApiException>()),
      );
      expect(executeCalls, 0);
    });

    test('cancelAll 取消所有内部 token 并让订阅者收到 cancel 错误', () async {
      final internalTokens = <CancelToken>[];
      final gates = <Completer<EnvelopeResponse>>[];
      final deduper = InFlightGetDeduper(
        execute: (path, query, token, extra) {
          internalTokens.add(token);
          final gate = Completer<EnvelopeResponse>();
          gates.add(gate);
          return gate.future;
        },
      );
      final f1 = deduper.get('/a');
      final f2 = deduper.get('/b');
      await Future<void>.delayed(Duration.zero);
      expect(deduper.inFlightCount, 2);

      deduper.cancelAll('closed');
      await expectLater(
        f1,
        throwsA(
          isA<GatewayApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.cancelled,
          ),
        ),
      );
      await expectLater(f2, throwsA(isA<GatewayApiException>()));
      expect(internalTokens.every((t) => t.isCancelled), isTrue);
      expect(deduper.inFlightCount, 0);
    });
  });
}

String deduperKey(String path, Map<String, dynamic>? query) {
  return '$path|${InFlightGetDeduper.normalizeQuery(query)}';
}
