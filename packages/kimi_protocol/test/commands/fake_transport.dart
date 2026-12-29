import 'dart:async';

import 'package:kimi_protocol/commands.dart';

class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.path,
    this.body,
    this.headers,
    this.queryParameters,
  });

  final String method;
  final String path;
  final Object? body;
  final Map<String, String>? headers;
  final Map<String, String>? queryParameters;

  Map<String, dynamic> get bodyMap =>
      asStringKeyedMap(body) ?? const <String, dynamic>{};

  @override
  String toString() =>
      'RecordedRequest($method $path, body: $body, headers: $headers, '
      'query: $queryParameters)';
}

typedef TransportHandler = FutureOr<TransportResponse> Function(
  RecordedRequest request,
);

class FakeTransport {
  FakeTransport([this.handler]);

  TransportHandler? handler;
  final List<RecordedRequest> requests = <RecordedRequest>[];

  Future<TransportResponse> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? timeout,
  }) async {
    final request = RecordedRequest(
      method: method,
      path: path,
      body: body,
      headers: headers,
      queryParameters: queryParameters,
    );
    requests.add(request);
    final current = handler;
    if (current == null) return ok(const <String, dynamic>{});
    final result = current(request);
    if (result is Future<TransportResponse>) return result;
    return result;
  }

  TransportSender get sender => send;

  List<RecordedRequest> requestsWhere(bool Function(RecordedRequest) test) =>
      requests.where(test).toList(growable: false);

  RecordedRequest requestAt(int index) => requests[index];
}

TransportResponse ok(
  Object? data, {
  int statusCode = 200,
  Map<String, dynamic> headers = const <String, dynamic>{},
}) {
  return TransportResponse(
    statusCode: statusCode,
    headers: headers,
    body: <String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'request_id': 'req-test',
      'data': data,
    },
  );
}

TransportResponse accepted202(Object? data) => ok(data, statusCode: 202);

TransportResponse failure(
  int code, {
  int statusCode = 400,
  String msg = 'error',
  Map<String, dynamic>? details,
}) {
  return TransportResponse(
    statusCode: statusCode,
    body: <String, dynamic>{
      'code': code,
      'msg': msg,
      'request_id': 'req-test',
      'data': null,
      if (details != null) 'details': details,
    },
  );
}

TransportResponse directOk(Object? data) =>
    TransportResponse(statusCode: 200, body: data);

/// 递归收集任意 JSON body 里的所有 Map key（含嵌套 Map / List）。
Set<String> collectAllJsonKeys(Object? value) {
  final keys = <String>{};
  if (value is Map) {
    for (final entry in value.entries) {
      keys.add(entry.key.toString());
      keys.addAll(collectAllJsonKeys(entry.value));
    }
  } else if (value is List) {
    for (final item in value) {
      keys.addAll(collectAllJsonKeys(item));
    }
  }
  return keys;
}

Map<String, dynamic> makeTurn({
  required String turnId,
  int? turnNumber,
  int ordinal = 0,
  List<String> promptIds = const <String>[],
  String? userText,
  List<Map<String, dynamic>>? items,
}) {
  return <String, dynamic>{
    'turn_id': turnId,
    'ordinal': ordinal,
    'kind': 'agent',
    'status': 'ended',
    'started_at': '2026-01-01T00:00:00Z',
    'steps': const <Object>[],
    if (turnNumber != null) 'turn_number': turnNumber,
    if (promptIds.isNotEmpty) 'prompt_ids': promptIds,
    'items': items ??
        <Map<String, dynamic>>[
          if (userText != null)
            <String, dynamic>{
              'type': 'user_message',
              'item_id': 'item-$turnId',
              'status': 'ended',
              'created_at': '2026-01-01T00:00:00Z',
              'prompt_ids': promptIds,
              'placement': 'opener',
              'origin': const <String, dynamic>{'kind': 'user'},
              'text': userText,
              'attachments': const <Object>[],
              'skills': const <Object>[],
            },
        ],
  };
}
