/// 传输层抽象：由上层注入实际 HTTP 客户端（纯 Dart 包内不创建 Dio / http.Client）。
class TransportResponse {
  const TransportResponse({
    required this.statusCode,
    this.headers = const <String, dynamic>{},
    this.body,
  });

  final int statusCode;
  final Map<String, dynamic> headers;

  /// 已解码的 JSON body：`Map<String, dynamic>` / `List` / `String` / null。
  final Object? body;
}

/// 统一的 HTTP 发送函数。
///
/// [method] 为大写 HTTP 方法（`GET` / `POST` / `PUT` / `PATCH` / `DELETE`）。
/// [path] 为含 `apiPrefix` 的完整路径（如 `/api/v1/sessions/s1:stop`）。
/// [body] 为原始 JSON 对象（`Map` / `List` / `String`），未包裹 Gateway 响应信封。
/// [headers] 为附加请求头（例如调用方传入的 `Idempotency-Key`）。
/// [queryParameters] 为查询参数（如 `{'page_size': '200'}`）。
/// [timeout] 为可选超时提示；实现方可忽略。
typedef TransportSender = Future<TransportResponse> Function(
  String method,
  String path, {
  Object? body,
  Map<String, String>? headers,
  Map<String, String>? queryParameters,
  Duration? timeout,
});
