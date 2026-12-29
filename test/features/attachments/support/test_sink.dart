import 'package:kimi_client/features/attachments/attachments_feature.dart';

class SinkEvent {
  const SinkEvent({
    required this.hostId,
    required this.scopeKey,
    required this.attId,
    required this.state,
    required this.progress,
    this.upstreamFileId,
    this.errorMessage,
  });

  final String hostId;
  final String scopeKey;
  final String attId;
  final String state;
  final double progress;
  final String? upstreamFileId;
  final String? errorMessage;

  @override
  String toString() {
    return 'SinkEvent(att: $attId, state: $state, progress: ${progress.toStringAsFixed(2)}, '
        'upstream: $upstreamFileId, error: $errorMessage)';
  }
}

/// 记录型状态落点 fake：断言每次状态/进度/上游 file_id 回填序列。
class RecordingAttachmentStateSink implements AttachmentStateSink {
  final List<SinkEvent> events = <SinkEvent>[];

  Future<void> Function(SinkEvent event)? onEvent;

  @override
  Future<void> onUploadStateChanged({
    required String hostId,
    required String scopeKey,
    required String attId,
    required String state,
    required double progress,
    String? upstreamFileId,
    String? errorMessage,
  }) async {
    final event = SinkEvent(
      hostId: hostId,
      scopeKey: scopeKey,
      attId: attId,
      state: state,
      progress: progress,
      upstreamFileId: upstreamFileId,
      errorMessage: errorMessage,
    );
    events.add(event);
    final hook = onEvent;
    if (hook != null) await hook(event);
  }

  List<String> get states => events.map((e) => e.state).toList(growable: false);

  SinkEvent get last => events.last;

  List<double> progressOf(String attId) => events
      .where((e) => e.attId == attId)
      .map((e) => e.progress)
      .toList(growable: false);

  void clear() => events.clear();
}

/// 条件轮询等待（15ms 间隔 + 总超时），避免裸长 sleep。
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  Duration interval = const Duration(milliseconds: 15),
  String? reason,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError(
        'waitUntil timed out: ${reason ?? 'condition not met'} '
        'after ${timeout.inMilliseconds}ms',
      );
    }
    await Future<void>.delayed(interval);
  }
}
