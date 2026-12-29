import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';

Response<dynamic> _response(
  dynamic body, {
  int statusCode = 200,
  String? statusMessage,
  Map<String, List<String>>? headers,
}) {
  return Response<dynamic>(
    data: body,
    statusCode: statusCode,
    statusMessage: statusMessage,
    requestOptions: RequestOptions(path: '/api/v1/test'),
    headers: Headers.fromMap(headers ?? <String, List<String>>{}),
  );
}

void main() {
  group('envelope 解析', () {
    test('HTTP 200 code 0 解出 data 与 request_id', () {
      final response = _response(<String, dynamic>{
        'code': 0,
        'msg': 'ok',
        'data': <String, dynamic>{'id': 's1', 'title': 'hello'},
        'request_id': 'req-1',
      });
      final envelope = parseEnvelopeResponse(response);
      expect(envelope.code, 0);
      expect(envelope.msg, 'ok');
      expect(envelope.requestId, 'req-1');
      expect(envelope.httpStatus, 200);
      final map = envelope.dataAs<Map<String, dynamic>>(
        (data) => Map<String, dynamic>.from(data as Map),
      );
      expect(map['id'], 's1');
      expect(envelope.dataMap?['title'], 'hello');
    });

    test('HTTP 200 但 code=40901 抛业务异常并保留 code/request_id/details.reason', () {
      final response = _response(<String, dynamic>{
        'code': 40901,
        'msg': 'session busy',
        'data': null,
        'request_id': 'req-busy',
        'details': <String, dynamic>{'reason': 'running_turn'},
      });
      late GatewayApiException caught;
      try {
        parseEnvelopeResponse(response);
        fail('should throw');
      } on GatewayApiException catch (e) {
        caught = e;
      }
      expect(caught.code, 40901);
      expect(caught.msg, 'session busy');
      expect(caught.requestId, 'req-busy');
      expect(caught.httpStatus, 200);
      expect(caught.kind, ApiErrorKind.conflict);
      expect(caught.reason, 'running_turn');
      expect(caught.details?['reason'], 'running_turn');
    });

    test('响应体是字符串但内容为 JSON 时也正确解析；非 JSON 安全降级', () {
      final stringBody = _response(
        '{"code":0,"msg":"ok","data":{"n":1},"request_id":"r-str"}',
        headers: <String, List<String>>{
          'content-type': <String>['text/plain'],
        },
      );
      final envelope = parseEnvelopeResponse(stringBody);
      expect(envelope.code, 0);
      expect(envelope.requestId, 'r-str');
      expect(envelope.dataMap?['n'], 1);

      final html502 = _response(
        '<html><body><h1>502 Bad Gateway</h1></body></html>',
        statusCode: 502,
        statusMessage: 'Bad Gateway',
        headers: <String, List<String>>{
          'content-type': <String>['text/html'],
        },
      );
      late GatewayApiException caught;
      try {
        parseEnvelopeResponse(html502);
        fail('should throw');
      } on GatewayApiException catch (e) {
        caught = e;
      }
      expect(caught.code, -502);
      expect(caught.httpStatus, 502);
      expect(caught.kind, ApiErrorKind.gatewayOrTimeout5xx);
      expect(caught.msg, 'Bad Gateway');
    });

    test('HTTP 非 2xx 无有效整数 code 映射 code=-httpStatus 并保留 details.reason', () {
      final response = _response(<String, dynamic>{
        'code': null,
        'msg': 'broken',
        'details': <String, dynamic>{'reason': 'missing_field'},
      }, statusCode: 412);
      late GatewayApiException caught;
      try {
        parseEnvelopeResponse(response);
        fail('should throw');
      } on GatewayApiException catch (e) {
        caught = e;
      }
      expect(caught.code, -412);
      expect(caught.httpStatus, 412);
      expect(caught.msg, 'broken');
      expect(caught.reason, 'missing_field');
      expect(caught.kind, ApiErrorKind.unknownHttp);
    });

    test('HTTP 429 包络 42901 映射 rateLimitedBan 并解析 Retry-After', () {
      final response = _response(
        <String, dynamic>{
          'code': 42901,
          'msg': 'auth rate limited',
          'data': null,
          'request_id': 'req-ban',
        },
        statusCode: 429,
        headers: <String, List<String>>{
          'retry-after': <String>['60'],
        },
      );
      late GatewayApiException caught;
      try {
        parseEnvelopeResponse(response);
        fail('should throw');
      } on GatewayApiException catch (e) {
        caught = e;
      }
      expect(caught.kind, ApiErrorKind.rateLimitedBan);
      expect(caught.code, 42901);
      expect(caught.httpStatus, 429);
      expect(caught.retryAfter, const Duration(seconds: 60));
    });

    test('HTTP 2xx 非包络 body（如二进制）视为成功原样返回', () {
      final bytes = <int>[1, 2, 3, 4];
      final response = _response(bytes, statusCode: 200);
      final envelope = parseEnvelopeResponse(response);
      expect(envelope.code, 0);
      expect(envelope.data, same(bytes));
    });

    test('parseRetryAfterHeader 支持秒数与非法值', () {
      expect(parseRetryAfterHeader('7'), const Duration(seconds: 7));
      expect(parseRetryAfterHeader(' 0 '), Duration.zero);
      expect(parseRetryAfterHeader('-3'), Duration.zero);
      expect(parseRetryAfterHeader('not-a-date'), isNull);
      expect(parseRetryAfterHeader(null), isNull);
    });
  });
}
