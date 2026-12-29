import 'dart:async';
import 'dart:math' as math;

import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/connection/sync_transport.dart';

class FakeSyncTransport implements SyncTransport {
  FakeSyncTransport({this.connected = false});

  bool connected;
  final List<Map<String, dynamic>> sentFrames = <Map<String, dynamic>>[];
  int digestRequests = 0;

  final StreamController<Map<String, dynamic>> _framesController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<ConnectionSnapshot> _snapshotsController =
      StreamController<ConnectionSnapshot>.broadcast();

  @override
  bool get isConnected => connected;

  @override
  bool sendFrame(Map<String, dynamic> frame) {
    if (!connected) return false;
    sentFrames.add(Map<String, dynamic>.from(frame));
    return true;
  }

  @override
  Stream<Map<String, dynamic>> get frames => _framesController.stream;

  @override
  Stream<ConnectionSnapshot> get connectionSnapshots =>
      _snapshotsController.stream;

  @override
  void requestDigest() {
    if (connected) digestRequests++;
  }

  void emitOnline() {
    connected = true;
    _snapshotsController.add(
      const ConnectionSnapshot(phase: ConnectionPhase.online),
    );
  }

  void emitOffline() {
    connected = false;
    _snapshotsController.add(
      const ConnectionSnapshot(phase: ConnectionPhase.disconnected),
    );
  }

  void pushFrame(Map<String, dynamic> frame) {
    _framesController.add(frame);
  }

  List<Map<String, dynamic>> sentOfType(String type) => sentFrames
      .where((frame) => frame['type'] == type)
      .toList(growable: false);

  Future<void> dispose() async {
    await _framesController.close();
    await _snapshotsController.close();
  }
}

Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  Duration interval = const Duration(milliseconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitUntil timed out after $timeout');
    }
    await Future<void>.delayed(interval);
  }
}

Future<void> waitForAsync(
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  Duration interval = const Duration(milliseconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitForAsync timed out after $timeout');
    }
    await Future<void>.delayed(interval);
  }
}

class FixedRandom implements math.Random {
  FixedRandom({this.doubleValue = 0.5, this.intValue = 0});

  final double doubleValue;
  final int intValue;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => doubleValue;

  @override
  int nextInt(int max) => intValue % max;
}
