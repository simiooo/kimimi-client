import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

class FakeSessionCommandPort implements SessionCommandPort {
  final List<QueueOrderInput> orderQueueCalls = <QueueOrderInput>[];
  final List<String> abortedIds = <String>[];
  final List<List<String>> steerCalls = <List<String>>[];

  Future<QueueOrderResult> Function(QueueOrderInput input)? onOrderQueue;
  Future<bool> Function(String promptId)? onAbort;
  Future<bool> Function(List<String> promptIds)? onSteer;

  @override
  Future<QueueOrderResult> orderQueue(QueueOrderInput input) {
    orderQueueCalls.add(input);
    final handler = onOrderQueue;
    if (handler != null) return handler(input);
    return Future<QueueOrderResult>.value(
      const QueueOrderResult(applied: true),
    );
  }

  @override
  Future<bool> abortQueuedPrompt({
    required String sessionId,
    required String promptId,
    String agentId = 'main',
  }) {
    abortedIds.add(promptId);
    final handler = onAbort;
    if (handler != null) return handler(promptId);
    return Future<bool>.value(true);
  }

  @override
  Future<bool> steerQueuedPrompt({
    required String sessionId,
    required List<String> promptIds,
  }) {
    steerCalls.add(List<String>.of(promptIds));
    final handler = onSteer;
    if (handler != null) return handler(promptIds);
    return Future<bool>.value(true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
