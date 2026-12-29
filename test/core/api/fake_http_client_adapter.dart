import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef FakeAdapterHandler = FutureOr<ResponseBody> Function(
  RecordedRequest request,
);

class RecordedRequest {
  RecordedRequest(this.options, this.bodyBytes);

  final RequestOptions options;
  final Uint8List bodyBytes;

  String get method => options.method;

  Uri get uri => options.uri;

  Map<String, dynamic> get headers => options.headers;

  String? get authorization {
    for (final entry in options.headers.entries) {
      if (entry.key.toLowerCase() == 'authorization') {
        return entry.value?.toString();
      }
    }
    return null;
  }

  String get bodyText => utf8.decode(bodyBytes, allowMalformed: true);
}

class _ErrorBox {
  _ErrorBox(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

class _CancelledMarker {
  const _CancelledMarker();
}

/// 可编程的 fake [HttpClientAdapter]：记录全部请求并按队列/回退处理器返回响应；
/// 阻塞中的测试响应会监听 Dio 传入的 `cancelFuture`，请求取消时立即中止。
class FakeHttpClientAdapter implements HttpClientAdapter {
  final List<RecordedRequest> requests = <RecordedRequest>[];
  final List<FakeAdapterHandler> _handlers = <FakeAdapterHandler>[];
  FakeAdapterHandler? fallback;
  bool closed = false;
  bool lastCloseForce = false;

  int get requestCount => requests.length;

  RecordedRequest get lastRequest => requests.last;

  void enqueue(FakeAdapterHandler handler) {
    _handlers.add(handler);
  }

  void enqueueJson(
    Object? envelope, {
    int statusCode = 200,
    Map<String, String>? headers,
  }) {
    enqueue(
      (_) => responseJson(envelope, statusCode: statusCode, headers: headers),
    );
  }

  void enqueueText(
    String body, {
    int statusCode = 200,
    Map<String, String>? headers,
  }) {
    enqueue(
      (_) => responseText(body, statusCode: statusCode, headers: headers),
    );
  }

  void enqueueError(Object error) {
    enqueue((_) => throw error);
  }

  static ResponseBody responseJson(
    Object? envelope, {
    int statusCode = 200,
    Map<String, String>? headers,
  }) {
    return responseText(
      jsonEncode(envelope),
      statusCode: statusCode,
      contentType: 'application/json',
      headers: headers,
    );
  }

  static ResponseBody responseText(
    String body, {
    int statusCode = 200,
    String contentType = 'text/html',
    Map<String, String>? headers,
  }) {
    final responseHeaders = <String, List<String>>{
      'content-type': <String>[contentType],
    };
    headers?.forEach((key, value) {
      responseHeaders[key.toLowerCase()] = <String>[value];
    });
    return ResponseBody.fromString(body, statusCode, headers: responseHeaders);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var bytes = Uint8List(0);
    if (requestStream != null) {
      final builder = BytesBuilder(copy: false);
      await for (final chunk in requestStream) {
        builder.add(chunk);
      }
      bytes = builder.toBytes();
    }
    final record = RecordedRequest(options, bytes);
    requests.add(record);

    final handler = _handlers.isNotEmpty ? _handlers.removeAt(0) : fallback;
    if (handler == null) {
      throw StateError(
        'No fake response programmed for ${options.method} ${options.uri}',
      );
    }

    final resultFuture = Future<ResponseBody>.sync(() => handler(record)).then(
      (value) => value as Object?,
      onError: (Object error, StackTrace stackTrace) =>
          _ErrorBox(error, stackTrace),
    );

    if (cancelFuture != null) {
      final result = await Future.any<Object?>(<Future<Object?>>[
        resultFuture,
        cancelFuture.then<Object?>((_) => const _CancelledMarker()),
      ]);
      if (result is _CancelledMarker) {
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'adapter cancelled',
        );
      }
      if (result is _ErrorBox) {
        Error.throwWithStackTrace(result.error, result.stackTrace);
      }
      return result as ResponseBody;
    }

    final awaited = await resultFuture;
    if (awaited is _ErrorBox) {
      Error.throwWithStackTrace(awaited.error, awaited.stackTrace);
    }
    return awaited as ResponseBody;
  }

  @override
  void close({bool force = false}) {
    closed = true;
    lastCloseForce = force;
  }
}
