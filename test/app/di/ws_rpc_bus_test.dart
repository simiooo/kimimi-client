import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:kimi_client/app/di/ws_rpc_bus.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';
import 'package:kimi_client/core/sync/sync_events.dart';

class _FakeTransport implements SyncTransport {
  bool connected = true;
  final sent = <Map<String, dynamic>>[];
  final _frames = StreamController<Map<String, dynamic>>.broadcast();
  final _conns = StreamController<ConnectionSnapshot>.broadcast();

  @override
  bool get isConnected => connected;

  @override
  bool sendFrame(Map<String, dynamic> frame) {
    if (!connected) return false;
    sent.add(frame);
    return true;
  }

  @override
  Stream<ConnectionSnapshot> get connectionSnapshots => _conns.stream;

  @override
  Stream<Map<String, dynamic>> get frames => _frames.stream;

  @override
  void requestDigest() {}

  void emitFrame(Map<String, dynamic> f) => _frames.add(f);

  Future<void> close() async {
    await _frames.close();
    await _conns.close();
  }
}

void main() {
  test('matches responses by request_id even when out of order', () async {
    final t = _FakeTransport();
    final bus = WsRpcBus(transport: t, idGenerator: () => 'unused');
    var i = 0;
    final bus2 = WsRpcBus(transport: t, idGenerator: () => 'req-${++i}');
    bus.dispose();

    final f1 = bus2.sendCommand('task.watch', {'task_id': 't1'});
    final f2 = bus2.sendCommand('task.stop', {'task_id': 't2'});
    expect(t.sent[0]['request_id'], 'req-1');
    expect(t.sent[1]['request_id'], 'req-2');

    // Respond to req-2 first.
    t.emitFrame({
      'type': 'response',
      'request_id': 'req-2',
      'channel': 'system',
      'payload': {
        'code': 0,
        'msg': 'ok',
        'data': {'stopped': 't2'},
      },
    });
    t.emitFrame({
      'type': 'response',
      'request_id': 'req-1',
      'channel': 'system',
      'payload': {
        'code': 0,
        'msg': 'ok',
        'data': {'watching': 't1'},
      },
    });

    expect((await f1)['watching'], 't1');
    expect((await f2)['stopped'], 't2');
    expect(bus2.pendingCount, 0);
    bus2.dispose();
    bus2.dispose();
    await t.close();
  });

  test('non-zero code completes with CommandException carrying code', () async {
    final t = _FakeTransport();
    final bus = WsRpcBus(transport: t, idGenerator: () => 'r40904');
    final f = bus.taskCommand('task.stop', {'task_id': 'gone'});
    final matcher = expectLater(
      f,
      throwsA(isA<CommandException>().having((e) => e.code, 'code', 40904)),
    );
    t.emitFrame({
      'type': 'response',
      'request_id': 'r40904',
      'payload': {'code': 40904, 'msg': 'task already finished'},
    });
    await matcher;
    expect(bus.pendingCount, 0);
    bus.dispose();
    await t.close();
  });

  test('timeout cleans pending and completes with TimeoutException', () async {
    final t = _FakeTransport();
    final bus = WsRpcBus(transport: t, idGenerator: () => 'slow1');
    final f = bus.sendCommand('task.watch', {
      'task_id': 't',
    }, timeout: const Duration(milliseconds: 40));
    final matcher = expectLater(f, throwsA(isA<TimeoutException>()));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await matcher;
    expect(bus.pendingCount, 0);
    bus.dispose();
    await t.close();
  });

  test('disconnected or sendFrame false fails fast without hanging', () async {
    final t = _FakeTransport()..connected = false;
    final bus = WsRpcBus(transport: t);
    await expectLater(
      bus.sendCommand('task.stop', {'task_id': 'x'}),
      throwsA(isA<CommandException>()),
    );
    expect(t.sent, isEmpty);

    // Connection drop fails in-flight requests.
    t.connected = true;
    final f = bus.sendCommand('task.watch', {
      'task_id': 'y',
    }, timeout: const Duration(seconds: 30));
    final matcher = expectLater(f, throwsA(isA<CommandException>()));
    t._conns.add(const ConnectionSnapshot(phase: ConnectionPhase.disconnected));
    await matcher;
    expect(bus.pendingCount, 0);
    bus.dispose();
    await t.close();
  });

  test('late response after dispose is ignored cleanly', () async {
    final t = _FakeTransport();
    final bus = WsRpcBus(transport: t, idGenerator: () => 'late1');
    final f = bus.sendCommand('task.watch', {'task_id': 'a'});
    final matcher = expectLater(f, throwsA(isA<CommandException>()));
    bus.dispose();
    await matcher;
    t.emitFrame({
      'type': 'response',
      'request_id': 'late1',
      'payload': {'code': 0, 'data': {}},
    });
    expect(bus.pendingCount, 0);
    await t.close();
  });

  test(
    'swarmEventsForSession filters by session and unwraps upstream payload',
    () async {
      final controller = StreamController<SessionEvent>();
      final stream = swarmEventsForSession(controller.stream, 's1');
      final future = stream.take(2).toList();
      controller.add(
        SessionStreamEvent(
          hostId: 'h',
          sessionId: 'other',
          agentId: 'main',
          payload: {'type': 'task.list', 'tasks': []},
        ),
      );
      controller.add(
        SessionStreamEvent(
          hostId: 'h',
          sessionId: 's1',
          agentId: 'main',
          payload: {
            'type': 'task.list',
            'tasks': [
              {'task_id': 'a'},
            ],
          },
        ),
      );
      controller.add(
        SessionStreamEvent(
          hostId: 'h',
          sessionId: 's1',
          agentId: 'main',
          payload: {
            'type': 'task.output',
            'task_id': 'a',
            'text': 'log',
            'offset': 0,
          },
        ),
      );
      final out = await future;
      expect(out.length, 2);
      expect(out[0]['type'], 'task.list');
      expect(out[1]['type'], 'task.output');
      await controller.close();
    },
  );
}
