import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

// ignore: depend_on_referenced_packages
import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class FakeWebSocketSink implements WebSocketSink {
  FakeWebSocketSink(this._channel);

  final FakeWebSocketChannel _channel;
  final List<Object?> added = <Object?>[];
  int closeCalls = 0;
  bool _closed = false;
  final Completer<void> _done = Completer<void>();

  @override
  void add(dynamic data) {
    if (_closed) return;
    added.add(data);
    _channel.onClientAdded?.call(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final event in stream) {
      add(event);
    }
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    closeCalls++;
    if (_closed) return;
    _closed = true;
    if (!_done.isCompleted) _done.complete();
    _channel._closeFromClient();
  }

  @override
  Future<void> get done => _done.future;
}

class FakeWebSocketChannel extends StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  FakeWebSocketChannel({bool completeReady = true})
    : _completeReady = completeReady {
    if (completeReady) {
      markReady();
    }
  }

  final bool _completeReady;
  final StreamController<dynamic> _incoming = StreamController<dynamic>();
  final Completer<void> _ready = Completer<void>();
  late final FakeWebSocketSink _sink = FakeWebSocketSink(this);

  @override
  String? protocol;

  @override
  int? closeCode;

  @override
  String? closeReason;

  @override
  WebSocketSink get sink => _sink;

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  Future<void> get ready => _ready.future;

  void Function(Object? data)? onClientAdded;

  bool get completeReadyOnConstruct => _completeReady;

  bool get isClientClosed => _sink.closeCalls > 0;

  int get closeCalls => _sink.closeCalls;

  List<Object?> get rawSent => _sink.added;

  List<Map<String, dynamic>> get sentFrames => _sink.added
      .map((raw) => Map<String, dynamic>.from(jsonDecode(raw as String) as Map))
      .toList(growable: false);

  List<Map<String, dynamic>> sentFramesOfType(String type) => sentFrames
      .where((frame) => frame['type'] == type)
      .toList(growable: false);

  void markReady() {
    if (!_ready.isCompleted) _ready.complete();
  }

  void markReadyError(Object error, [StackTrace? stackTrace]) {
    if (!_ready.isCompleted) _ready.completeError(error, stackTrace);
  }

  void pushFrame(Map<String, dynamic> frame) {
    if (!_incoming.isClosed) _incoming.add(jsonEncode(frame));
  }

  void pushRaw(Object? data) {
    if (!_incoming.isClosed) _incoming.add(data);
  }

  void simulateServerClose({int? code, String? reason}) {
    closeCode = code;
    closeReason = reason;
    if (!_incoming.isClosed) {
      _incoming.close();
    }
    if (!_sink._done.isCompleted) _sink._done.complete();
  }

  void simulateError(Object error) {
    if (!_incoming.isClosed) _incoming.addError(error);
  }

  void _closeFromClient() {
    if (!_incoming.isClosed) {
      _incoming.close();
    }
  }
}

class FakeChannelFactory {
  FakeChannelFactory({this.builder});

  final FakeWebSocketChannel Function(
    int index,
    Uri uri,
    Map<String, dynamic>? headers,
    Iterable<String>? protocols,
  )?
  builder;

  final List<FakeWebSocketChannel> channels = <FakeWebSocketChannel>[];
  final List<Uri> uris = <Uri>[];
  final List<Map<String, dynamic>?> headers = <Map<String, dynamic>?>[];
  final List<Iterable<String>?> protocols = <Iterable<String>?>[];

  WebSocketChannel call(
    Uri uri, {
    Map<String, dynamic>? headers,
    Iterable<String>? protocols,
  }) {
    final index = channels.length;
    uris.add(uri);
    this.headers.add(
      headers == null ? null : Map<String, dynamic>.from(headers),
    );
    this.protocols.add(protocols?.toList(growable: false));
    final channel =
        builder?.call(index, uri, headers, protocols) ?? FakeWebSocketChannel();
    channels.add(channel);
    return channel;
  }
}

/// 固定随机数，便于确定 Full Jitter 退避区间。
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
