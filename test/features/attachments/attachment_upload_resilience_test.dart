import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/daos.dart' show AttachmentUploadStates;
import 'package:kimi_client/features/attachments/attachments_feature.dart';

import 'support/simulated_attachment_server.dart';
import 'support/test_sink.dart';
import 'support/upload_test_support.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('att_resilience_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('响应丢失但服务端已落盘：重试前 GET 对账，从下一块续传无重复拼接', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    var dropped = false;
    server.onAfterPut = (req, normal) {
      if (!dropped && req.header('Upload-Offset') == '64') {
        dropped = true;
        // 服务端已追加字节并提交，但响应在回程丢失。
        throw const SocketException('connection reset by peer');
      }
      return normal;
    };
    final delays = <Duration>[];
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(
        chunkSize: 64,
        retryBaseDelay: const Duration(milliseconds: 5),
        retryMaxDelay: const Duration(milliseconds: 20),
      ),
      random: const MaxJitterRandom(),
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    // 没有任何字节被重复追加。
    expect(server.totalAppendedBytes, 500);
    final offsets = server.putRequests
        .map((r) => int.parse(r.header('Upload-Offset')!))
        .toList(growable: false);
    // 第 2 块（offset 64）响应丢失后，重试前 GET 查到 128，直接从 128 继续。
    expect(offsets, <int>[0, 64, 128, 192, 256, 320, 384, 448]);
    // 初次 GET(404) + 重试前对账 GET。
    expect(server.statusGetCount, greaterThanOrEqualTo(2));
    expect(delays.length, 1);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('网络连续抖动退避后成功（前 2 次超时第 3 次成功），退避有抖动上限', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    var failures = 0;
    server.onBeforePut = (req) {
      if (failures < 2) {
        failures++;
        throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 2),
          requestOptions: req.options,
        );
      }
    };
    final delays = <Duration>[];
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(
        chunkSize: 64,
        retryBaseDelay: const Duration(milliseconds: 5),
        retryMaxDelay: const Duration(milliseconds: 20),
      ),
      random: const MaxJitterRandom(),
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.totalAppendedBytes, 200);
    // 4 块：第 1 块重试 2 次（3 次 PUT 请求）+ 其余 3 块 = 6 次 PUT。
    expect(server.putCount, 6);
    expect(delays, <Duration>[
      const Duration(milliseconds: 5),
      const Duration(milliseconds: 10),
    ]);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('永久性 413/42008 超限：立即失败且绝不重试', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'big.png', bytes);
    final server = SimulatedAttachmentServer()..maxBytes = 100;
    final delays = <Duration>[];
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isFalse);
    expect(result.errorCode, 42008);
    expect(result.httpStatus, 413);
    expect(result.retryable, isFalse);
    expect(server.putCount, 1);
    expect(delays, isEmpty);
    expect(sink.states.last, AttachmentUploadStates.failed);
  });

  test('永久性 400 参数错误：立即失败不重试并置 failed 状态', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'bad.png', bytes);
    final server = SimulatedAttachmentServer();
    server.overridePut = (req) {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'code': 40001,
          'msg': 'kind must be image, video or file',
          'data': null,
          'details': <String, dynamic>{'reason': 'INVALID_KIND'},
        }),
        400,
        headers: <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      );
    };
    final delays = <Duration>[];
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64),
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isFalse);
    expect(result.errorCode, 40001);
    expect(result.httpStatus, 400);
    expect(result.retryable, isFalse);
    expect(server.putCount, 1);
    expect(delays, isEmpty);
    expect(sink.states.last, AttachmentUploadStates.failed);
    expect(sink.last.errorMessage, contains('kind must be'));
  });

  test('401 不盲重试：触发 onAuthRequired 且 PUT 仅 1 次', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer(
      requireAuth: true,
      token: 'other-token',
    );
    final sink = RecordingAttachmentStateSink();
    var authCallbacks = 0;
    final delays = <Duration>[];
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64, alwaysQueryFirst: false),
      onAuthRequired: () => authCallbacks++,
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isFalse);
    expect(result.unauthorized, isTrue);
    expect(result.httpStatus, 401);
    expect(authCallbacks, 1);
    expect(server.putCount, 1);
    expect(delays, isEmpty);
    // 鉴权失败不误报附件本身损坏/失败。
    expect(sink.states.contains(AttachmentUploadStates.failed), isFalse);
  });

  test('初始 GET 连续 5xx 按退避重试后成功继续上传', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    var getFailures = 0;
    server.overrideGet = (req, row) {
      if (getFailures < 2) {
        getFailures++;
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'code': 500,
            'msg': 'internal error',
            'data': null,
          }),
          500,
          headers: <String, List<String>>{
            'content-type': <String>['application/json'],
          },
        );
      }
      return null;
    };
    final delays = <Duration>[];
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(
        chunkSize: 64,
        retryBaseDelay: const Duration(milliseconds: 5),
        retryMaxDelay: const Duration(milliseconds: 20),
      ),
      random: const MaxJitterRandom(),
      delay: (d) async {
        delays.add(d);
      },
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(delays.length, 2);
  });

  test('校验不一致（整文件 sha256 被拒）：自动关闭 sha256 从 0 重试一次', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    var mismatched = false;
    server.overridePut = (req) {
      if (!mismatched && req.header('X-Content-SHA256') != null) {
        mismatched = true;
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'code': 40001,
            'msg': 'content sha256 mismatch',
            'data': null,
            'details': <String, dynamic>{'reason': 'CHECKSUM_MISMATCH'},
          }),
          400,
          headers: <String, List<String>>{
            'content-type': <String>['application/json'],
          },
        );
      }
      return null;
    };
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 1024, maxChunkRetries: 0),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(filePath: file.path, totalSizeBytes: bytes.length),
    );

    expect(result.success, isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.putCount, 2);
    expect(server.putRequests.first.header('X-Content-SHA256'), isNotNull);
    expect(server.putRequests.last.header('X-Content-SHA256'), isNull);
    expect(server.putRequests.last.header('Upload-Offset'), '0');
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });
}
