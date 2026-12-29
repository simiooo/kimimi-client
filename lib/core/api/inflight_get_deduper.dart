import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'envelope.dart';
import 'exceptions.dart';
import 'models.dart';

/// 底层 GET 执行器：由 [HostApiClient] 注入，接收 deduper 内部的独立
/// [CancelToken]（绝不使用任何调用方的外部 token）。
typedef GetRequestExecutor = Future<EnvelopeResponse> Function(
  String path,
  Map<String, dynamic>? queryParameters,
  CancelToken internalCancelToken,
  Map<String, dynamic>? extra,
);

class _Subscriber {
  _Subscriber(this.cancelToken);

  final CancelToken? cancelToken;
  final Completer<EnvelopeResponse> completer = Completer<EnvelopeResponse>();
  bool cancelled = false;
}

class _InFlightEntry {
  _InFlightEntry(this.key);

  final String key;
  final CancelToken internalToken = CancelToken();
  final Set<_Subscriber> subscribers = <_Subscriber>{};
  bool finished = false;
}

/// 按 host 实例隔离的并发相同 GET 合并器（PLAN §4.4(E) 1）。
///
/// - 合并键：`hostKey + GET + path + 规范化排序后的 query JSON`（GET 无 body）。
///   Map key 按字典序排序；query 列表值顺序无语义，统一转字符串后排序，
///   避免 `{a:1,b:2}` 与 `{b:2,a:1}` 漏合并。
/// - 每个调用方只取消「自己那次等待」：调用方 `callerCancelToken` 取消时
///   只移除自己的订阅并用 cancel 错误结束自己的 Future，其他订阅者照常
///   拿到结果；只有订阅者数归零才取消内部 `internalToken`。
/// - 完成顺序铁律：必须先从 `_inFlight` map 移除 entry 再 complete 订阅者，
///   防止调用方在 `.then` 里立即再次发起同 URL 请求时拿到正在清理的旧
///   entry 而永远不执行。
class InFlightGetDeduper {
  InFlightGetDeduper({required this.execute, this.hostKey = 'default'});

  final GetRequestExecutor execute;
  final String hostKey;
  final Map<String, _InFlightEntry> _inFlight = <String, _InFlightEntry>{};

  int get inFlightCount => _inFlight.length;

  bool get hasInFlight => _inFlight.isNotEmpty;

  /// 规范化 query 参数：Map key 排序；值为 Iterable 时元素转字符串后排序；
  /// null 值忽略（等价于不传）。
  static String normalizeQuery(Map<String, dynamic>? queryParameters) {
    if (queryParameters == null || queryParameters.isEmpty) return '';
    final keys = queryParameters.keys.toList()..sort();
    final normalized = <String, dynamic>{};
    for (final key in keys) {
      final value = _normalizeQueryValue(queryParameters[key]);
      if (value == null) continue;
      normalized[key] = value;
    }
    return jsonEncode(normalized);
  }

  static dynamic _normalizeQueryValue(dynamic value) {
    if (value == null) return null;
    if (value is Iterable) {
      final items =
          value
              .map(_normalizeQueryValue)
              .where((item) => item != null)
              .map((item) => item.toString())
              .toList()
            ..sort();
      return items;
    }
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      return jsonEncode(<String, dynamic>{
        for (final key in keys) key: _normalizeQueryValue(value[key]),
      });
    }
    return value.toString();
  }

  String buildKey(String path, Map<String, dynamic>? queryParameters) {
    return '$hostKey|GET|$path|${normalizeQuery(queryParameters)}';
  }

  Future<EnvelopeResponse> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? callerCancelToken,
    Map<String, dynamic>? extra,
  }) {
    if (callerCancelToken?.isCancelled ?? false) {
      return Future<EnvelopeResponse>.error(
        GatewayApiException(
          ApiError.cancelled(msg: 'Request cancelled by caller'),
        ),
      );
    }

    final key = buildKey(path, queryParameters);
    final subscriber = _Subscriber(callerCancelToken);
    var entry = _inFlight[key];
    if (entry == null) {
      entry = _InFlightEntry(key);
      _inFlight[key] = entry;
      final capturedEntry = entry;
      final capturedQuery = queryParameters == null
          ? null
          : Map<String, dynamic>.from(queryParameters);
      Future<EnvelopeResponse>.sync(
        () => execute(path, capturedQuery, capturedEntry.internalToken, extra),
      ).then(
        (response) => _completeEntry(capturedEntry, response: response),
        onError: (Object error, StackTrace stackTrace) =>
            _completeEntry(capturedEntry, error: error, stackTrace: stackTrace),
      );
    }

    final capturedEntry = entry;
    capturedEntry.subscribers.add(subscriber);
    callerCancelToken?.whenCancel.then((_) {
      _onSubscriberCancelled(capturedEntry, subscriber);
    });

    return subscriber.completer.future;
  }

  void _completeEntry(
    _InFlightEntry entry, {
    EnvelopeResponse? response,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (entry.finished) return;
    entry.finished = true;
    // 先从 map 移除，再 complete 订阅者：防止 .then 内立即重发同 URL 时
    // 命中已完成的旧 entry。
    if (identical(_inFlight[entry.key], entry)) {
      _inFlight.remove(entry.key);
    }
    final subscribers = entry.subscribers.toList();
    entry.subscribers.clear();
    for (final subscriber in subscribers) {
      if (subscriber.cancelled || subscriber.completer.isCompleted) continue;
      if (error != null) {
        subscriber.completer.completeError(error, stackTrace);
      } else {
        subscriber.completer.complete(response!);
      }
    }
  }

  void _onSubscriberCancelled(_InFlightEntry entry, _Subscriber subscriber) {
    if (subscriber.cancelled || subscriber.completer.isCompleted) return;
    subscriber.cancelled = true;
    if (!entry.subscribers.remove(subscriber)) return;
    if (!subscriber.completer.isCompleted) {
      subscriber.completer.completeError(
        GatewayApiException(
          ApiError.cancelled(msg: 'Request cancelled by caller'),
        ),
      );
    }
    if (entry.subscribers.isEmpty && !entry.finished) {
      entry.finished = true;
      if (identical(_inFlight[entry.key], entry)) {
        _inFlight.remove(entry.key);
      }
      if (!entry.internalToken.isCancelled) {
        entry.internalToken.cancel('All callers cancelled');
      }
    }
  }

  /// 关闭 client 时取消所有 in-flight 内部请求并清空 map。
  void cancelAll([Object? reason = 'HostApiClient closed']) {
    final entries = _inFlight.values.toList();
    _inFlight.clear();
    for (final entry in entries) {
      if (entry.finished) continue;
      entry.finished = true;
      final subscribers = entry.subscribers.toList();
      entry.subscribers.clear();
      for (final subscriber in subscribers) {
        if (subscriber.cancelled || subscriber.completer.isCompleted) continue;
        subscriber.cancelled = true;
        subscriber.completer.completeError(
          GatewayApiException(ApiError.cancelled(msg: reason.toString())),
        );
      }
      if (!entry.internalToken.isCancelled) {
        entry.internalToken.cancel(reason);
      }
    }
  }
}
