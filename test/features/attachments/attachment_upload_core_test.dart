import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show ResponseBody;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/daos.dart' show AttachmentUploadStates;
import 'package:kimi_client/features/attachments/attachments_feature.dart';

import 'support/simulated_attachment_server.dart';
import 'support/test_sink.dart';
import 'support/upload_test_support.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('att_core_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('小文件多 chunk 流式上传：Upload-Offset 递增正确、字节精确一致、不传 chunk sha256', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );
    final request = testUploadRequest(
      filePath: file.path,
      totalSizeBytes: bytes.length,
    );

    final result = await coordinator.startUpload(request);

    expect(result.success, isTrue);
    expect(result.state, AttachmentUploadStates.readyUpstream);
    expect(result.upstreamFileId, 'up_cf_att_1');
    expect(result.totalBytes, 500);
    expect(result.uploadedBytes, 500);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.putCount, 8);

    final offsets = server.putRequests
        .map((r) => int.parse(r.header('Upload-Offset')!))
        .toList(growable: false);
    expect(offsets, <int>[0, 64, 128, 192, 256, 320, 384, 448]);
    for (final put in server.putRequests) {
      expect(put.header('Upload-Length'), '500');
      expect(put.header('X-Content-SHA256'), isNull);
      expect(put.query('name'), 'photo.png');
      expect(put.query('mime_type'), 'image/png');
      expect(put.query('kind'), 'image');
      expect(put.query('session_id'), 'sess-1');
      expect(put.query('scope_key'), kScopeKey);
      expect(put.header('content-type'), contains('application/octet-stream'));
    }

    // 每块请求体拼接结果与源文件逐字节一致。
    final joined = <int>[];
    for (final put in server.putRequests) {
      joined.addAll(put.bodyBytes);
    }
    expect(joined, bytes);

    // 进度单调递增到 1.0，最终 ready_upstream 回填 upstream_file_id。
    final progresses = sink.events
        .map((e) => e.progress)
        .toList(growable: false);
    for (var i = 1; i < progresses.length; i++) {
      expect(
        progresses[i],
        greaterThanOrEqualTo(progresses[i - 1]),
        reason: 'progress must be monotonic: $progresses',
      );
    }
    expect(progresses.last, 1.0);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
    expect(sink.last.upstreamFileId, 'up_cf_att_1');
    expect(sink.last.hostId, kHostId);
    expect(sink.last.scopeKey, kScopeKey);
    expect(
      sink.states.where((s) => s == AttachmentUploadStates.failed),
      isEmpty,
    );
  });

  test('整文件单块上传：携带全文件 X-Content-SHA256，服务端校验通过', () async {
    final bytes = sampleBytes(300);
    final file = writeSampleFile(tempDir, 'single.png', bytes);
    final server = SimulatedAttachmentServer();
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 1024),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(
        filePath: file.path,
        totalSizeBytes: bytes.length,
        fileName: 'single.png',
      ),
    );

    expect(result.success, isTrue);
    expect(server.putCount, 1);
    final put = server.putRequests.single;
    expect(put.header('Upload-Offset'), '0');
    expect(put.header('Upload-Length'), '300');
    expect(put.header('X-Content-SHA256'), sha256.convert(bytes).toString());
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('42014 偏移错位自愈（data 带 offset）：对齐服务端偏移续传且不清零重传', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    server.seedPartial('cf_att_1', bytes.sublist(0, 200), expectedSize: 500);
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      // 关闭首次 GET，模拟客户端不知道服务端已有残留而从 offset 0 发起。
      config: testUploadConfig(chunkSize: 64, alwaysQueryFirst: false),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    // 只新增上传剩余 300 字节，已提交的 200 字节没有清零重传。
    expect(server.totalAppendedBytes, 300);
    final offsets = server.putRequests
        .map((r) => int.parse(r.header('Upload-Offset')!))
        .toList(growable: false);
    expect(offsets.first, 0);
    expect(offsets.sublist(1), <int>[200, 264, 328, 392, 456]);
    expect(
      server.putRequests.where((r) => r.header('Upload-Offset') == '0').length,
      1,
    );
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('42014 偏移错位自愈（只在 details 带 offset）', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer()
      ..mismatchOffsetInData = false
      ..mismatchOffsetInDetails = true;
    server.seedPartial('cf_att_1', bytes.sublist(0, 200), expectedSize: 500);
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(chunkSize: 64, alwaysQueryFirst: false),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.totalAppendedBytes, 300);
    // 直接使用 details 里的 offset 对齐续传，无需额外 GET 对账。
    expect(server.requests[1].method, 'PUT');
    expect(server.requests[1].header('Upload-Offset'), '200');
  });

  test('42014 响应不带 offset：客户端立即 GET 对账服务端偏移后对齐续传', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer()
      ..mismatchOffsetInData = false
      ..mismatchOffsetInDetails = false;
    server.seedPartial('cf_att_1', bytes.sublist(0, 200), expectedSize: 500);
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(chunkSize: 64, alwaysQueryFirst: false),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.totalAppendedBytes, 300);
    expect(server.statusGetCount, greaterThanOrEqualTo(1));
  });

  test('连续 42014 超过熔断阈值中止本次上传并报错', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    server.overridePut = (req) {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'code': 42014,
          'msg': 'upload offset mismatch',
          'data': <String, dynamic>{
            'client_file_id': 'cf_att_1',
            'upload_offset': 0,
          },
          'details': <String, dynamic>{'reason': 'UPLOAD_OFFSET_MISMATCH'},
        }),
        409,
        headers: <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      );
    };
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(
        chunkSize: 64,
        alwaysQueryFirst: false,
        maxOffsetMismatchCount: 5,
      ),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isFalse);
    expect(result.errorMessage, contains('偏移'));
    expect(server.putCount, 6); // 连续第 6 次冲突触发熔断
    expect(sink.states.last, AttachmentUploadStates.failed);
  });

  test(
    '转存轮询：stored → transferring×2 → ready 且拿到 upstream_file_id 才算成功',
    () async {
      final bytes = sampleBytes(500);
      final file = writeSampleFile(tempDir, 'photo.png', bytes);
      final server = SimulatedAttachmentServer()
        ..transferringGetsBeforeReady = 2;
      final sink = RecordingAttachmentStateSink();
      var readyObservedWithServerReady = false;
      sink.onEvent = (event) async {
        if (event.state == AttachmentUploadStates.readyUpstream) {
          final row = server.rows['cf_att_1']!;
          expect(row.state, 'ready');
          expect(row.upstreamFileId, isNotNull);
          readyObservedWithServerReady = true;
        }
      };
      final coordinator = AttachmentUploadCoordinator(
        api: testAttachmentApi(server),
        stateSink: sink,
        config: testUploadConfig(chunkSize: 64),
      );

      final result = await coordinator.startUpload(
        testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
      );

      expect(result.success, isTrue);
      expect(result.upstreamFileId, 'up_cf_att_1');
      expect(readyObservedWithServerReady, isTrue);
      final states = sink.states;
      expect(
        states.where((s) => s == AttachmentUploadStates.readyUpstream).length,
        1,
      );
      expect(states.last, AttachmentUploadStates.readyUpstream);
      // 最终 ready 之前只允许 uploading 展示态，不误报完成。
      expect(
        states
            .sublist(0, states.length - 1)
            .every((s) => s == AttachmentUploadStates.uploading),
        isTrue,
      );
      // 初始 GET(404) + 两份 transferring + 一次 ready 轮询。
      expect(server.statusGetCount, greaterThanOrEqualTo(3));
    },
  );

  test('转存 failed 在超时内立即报错并置 failed 状态', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    server.onBeforeGet = (req) {
      final row = server.rows['cf_att_1'];
      if (row != null && row.state == 'stored') {
        row.state = 'failed';
        row.errorCode = 502;
        row.errorMessage = 'upstream transfer failed';
        row.errorRetryable = false;
      }
    };
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isFalse);
    expect(result.retryable, isFalse);
    expect(result.errorMessage, contains('upstream transfer failed'));
    expect(sink.states.last, AttachmentUploadStates.failed);
    expect(sink.last.errorMessage, contains('upstream transfer failed'));
    expect(server.putCount, 8); // retryable=false 不重触发
  });

  test('转存 failed 且 retryable=true：0 字节 PUT 重触发一次并最终成功', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    var injected = false;
    server.onBeforeGet = (req) {
      final row = server.rows['cf_att_1'];
      if (!injected && row != null && row.state == 'stored') {
        injected = true;
        row.state = 'failed';
        row.errorCode = 503;
        row.errorMessage = 'transient transfer failure';
        row.errorRetryable = true;
      }
    };
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(result.upstreamFileId, 'up_cf_att_1');
    expect(server.putCount, 9); // 8 块 + 1 次 0 字节重触发
    final retrigger = server.putRequests.last;
    expect(retrigger.header('Upload-Offset'), '500');
    expect(retrigger.header('Upload-Length'), '500');
    expect(retrigger.bodyBytes, isEmpty);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('转存轮询超时按失败处理（有界等待）', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer()..autoTransfer = false;
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(
        chunkSize: 64,
        transferPollTimeout: const Duration(milliseconds: 150),
        transferPollInterval: const Duration(milliseconds: 15),
        transferPollMaxInterval: const Duration(milliseconds: 30),
      ),
    );

    final watch = Stopwatch()..start();
    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );
    watch.stop();

    expect(result.success, isFalse);
    expect(result.errorMessage, contains('超时'));
    expect(result.retryable, isTrue);
    expect(sink.states.last, AttachmentUploadStates.failed);
    expect(watch.elapsedMilliseconds, lessThan(1500));
  });

  test('跨进程秒恢复：服务端已 ready 时只 GET 不重传，直接回填完成态', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    server.seedPartial(
      'cf_att_1',
      bytes,
      expectedSize: 500,
      state: 'ready',
      upstreamFileId: 'up_existing',
    );
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(result.upstreamFileId, 'up_existing');
    expect(server.putCount, 0);
    expect(server.statusGetCount, 1);
    expect(sink.last.state, AttachmentUploadStates.readyUpstream);
    expect(sink.last.upstreamFileId, 'up_existing');
  });

  test('服务端已 stored 且字节齐全：不发 PUT 直接进入转存轮询', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer()..transferringGetsBeforeReady = 1;
    server.seedPartial('cf_att_1', bytes, expectedSize: 500, state: 'stored');
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(result.upstreamFileId, 'up_cf_att_1');
    expect(server.putCount, 0);
    expect(server.statusGetCount, greaterThanOrEqualTo(2));
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test(
    'Direct 模式：multipart 上传 /api/v1/files（字段 file）并回填 upstream_file_id',
    () async {
      final bytes = sampleBytes(256);
      final file = writeSampleFile(tempDir, 'direct.png', bytes);
      final server = SimulatedAttachmentServer(
        requireAuth: true,
        token: kTestToken,
      );
      final sink = RecordingAttachmentStateSink();
      final coordinator = AttachmentUploadCoordinator(
        api: testAttachmentApi(server),
        stateSink: sink,
        config: testUploadConfig(chunkSize: 64),
      );

      final result = await coordinator.startUpload(
        testUploadRequest(
          filePath: file.path,
          totalSizeBytes: bytes.length,
          fileName: 'photo.png',
          mode: AttachmentUploadMode.direct,
          expiresInSec: 3600,
        ),
      );

      expect(result.success, isTrue);
      expect(result.upstreamFileId, 'up_direct_1');
      expect(sink.last.state, AttachmentUploadStates.readyUpstream);
      expect(sink.last.upstreamFileId, 'up_direct_1');
      expect(server.directUploadCount, 1);
      expect(server.putCount, 0);
      final post = server.requests.singleWhere(
        (r) => r.method == 'POST' && r.path == '/api/v1/files',
      );
      expect(post.header('authorization'), 'Bearer $kTestToken');
      expect(post.header('content-type'), contains('multipart/form-data'));
      expect(server.directUploadFilenames.single, 'photo.png');
      final body = server.directUploadBodies.single;
      final latin = latin1.decode(body);
      expect(latin, contains('name="file"'));
      expect(latin, contains('name="expires_in_sec"'));
      expect(latin, contains('3600'));
      expect(containsSublist(body, bytes), isTrue);
    },
  );

  test('0 字节文件也能完成上传（不携带 Upload-Length）', () async {
    final file = writeSampleFile(tempDir, 'empty.bin', const <int>[]);
    final server = SimulatedAttachmentServer();
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(
        filePath: file.path,
        totalSizeBytes: 0,
        fileName: 'empty.bin',
        kind: 'file',
        mimeType: 'application/octet-stream',
      ),
    );

    expect(result.success, isTrue);
    expect(server.putCount, 1);
    final put = server.putRequests.single;
    expect(put.header('Upload-Offset'), '0');
    expect(put.header('Upload-Length'), isNull);
    expect(put.bodyBytes, isEmpty);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('上传结束后本地母本文件保留未删除', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'keep.png', bytes);
    final server = SimulatedAttachmentServer();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(chunkSize: 64),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), bytes);
  });
}
