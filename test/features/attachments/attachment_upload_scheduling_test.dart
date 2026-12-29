import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/attachments/attachments_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart'
    show DraftFileStore;

import 'support/simulated_attachment_server.dart';
import 'support/test_sink.dart';
import 'support/upload_test_support.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('att_sched_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('单飞去重：同一附件并发 startUpload 5 次只执行一轮上传', () async {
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

    final futures = List<Future<AttachmentUploadResult>>.generate(
      5,
      (_) => coordinator.startUpload(request),
    );
    expect(identical(futures[0], futures[1]), isTrue);
    expect(identical(futures[2], futures[4]), isTrue);

    final results = await Future.wait(futures);

    expect(results.every((r) => r.success), isTrue);
    expect(results.map((r) => r.upstreamFileId).toSet(), <String>{
      'up_cf_att_1',
    });
    expect(server.putCount, 8);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(sink.states.last, AttachmentUploadStates.readyUpstream);
  });

  test('全局并发上限（maxConcurrentProvider 返回 1）：两个附件严格串行', () async {
    final bytesA = sampleBytes(200);
    final bytesB = sampleBytes(180);
    final fileA = writeSampleFile(tempDir, 'a.png', bytesA);
    final fileB = writeSampleFile(tempDir, 'b.png', bytesB);
    final server = SimulatedAttachmentServer();
    final gate = Completer<void>();
    server.putGate = (req) => gate.future;
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64, maxConcurrent: 3),
      maxConcurrentProvider: () => 1,
    );
    final requestA = testUploadRequest(
      filePath: fileA.path,
      totalSizeBytes: bytesA.length,
      attId: 'att_a',
    );
    final requestB = testUploadRequest(
      filePath: fileB.path,
      totalSizeBytes: bytesB.length,
      attId: 'att_b',
    );

    final futureA = coordinator.startUpload(requestA);
    await waitUntil(() => server.putCount >= 1, reason: 'A first PUT sent');
    final futureB = coordinator.startUpload(requestB);
    expect(coordinator.activeCount, 1);
    expect(coordinator.queuedCount, 1);

    // 在 A 未完成前，B 不得发出任何请求（条件轮询检查若干轮）。
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(
        server.requests.where((r) => r.path.contains('cf_att_b')).length,
        0,
        reason: 'B must wait while A occupies the only concurrency slot',
      );
    }

    gate.complete();
    final results = await Future.wait(<Future<AttachmentUploadResult>>[
      futureA,
      futureB,
    ]);

    expect(results.every((r) => r.success), isTrue);
    expect(server.rows['cf_att_a']!.bytes, bytesA);
    expect(server.rows['cf_att_b']!.bytes, bytesB);
    expect(server.putCount, 4 + 3); // 200/64=4 块, 180/64=3 块
    expect(coordinator.activeCount, 0);
    expect(coordinator.queuedCount, 0);
  });

  test('cancel 进行中上传：进度停住并返回 cancelled，可重新 startUpload 从断点续传', () async {
    final bytes = sampleBytes(500);
    final file = writeSampleFile(tempDir, 'photo.png', bytes);
    final server = SimulatedAttachmentServer();
    final blockGate = Completer<void>();
    var blocked = false;
    server.putGate = (req) {
      if (!blocked && req.header('Upload-Offset') == '128') {
        blocked = true;
        return blockGate.future;
      }
      return null;
    };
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

    final firstFuture = coordinator.startUpload(request);
    await waitUntil(() => blocked, reason: 'third chunk blocked at offset 128');
    expect(coordinator.isUploading('att_1'), isTrue);

    expect(coordinator.cancel('att_1'), isTrue);
    final firstResult = await firstFuture;
    expect(firstResult.cancelled, isTrue);
    expect(firstResult.success, isFalse);
    expect(firstResult.uploadedBytes, 128);
    expect(coordinator.isUploading('att_1'), isFalse);
    // 服务端已确认提交前两块 128 字节，进度停住且不标记 failed。
    expect(server.rows['cf_att_1']!.bytes, bytes.sublist(0, 128));
    expect(sink.states.contains(AttachmentUploadStates.failed), isFalse);
    expect(sink.events.every((e) => e.progress <= 0.5), isTrue);

    // 再次 startUpload：先 GET 对齐 offset=128 续传剩余字节。
    final putsBeforeRestart = server.putCount;
    final secondResult = await coordinator.startUpload(request);

    expect(secondResult.success, isTrue);
    expect(secondResult.resumedFromOffset, 128);
    expect(secondResult.upstreamFileId, 'up_cf_att_1');
    expect(server.rows['cf_att_1']!.bytes, bytes);
    final resumedOffsets = server.putRequests
        .skip(putsBeforeRestart)
        .map((r) => int.parse(r.header('Upload-Offset')!))
        .toList(growable: false);
    expect(resumedOffsets, <int>[128, 192, 256, 320, 384, 448]);
    expect(server.totalAppendedBytes, 500);
  });

  test('排队中的任务可取消：不发出任何请求并返回 cancelled', () async {
    final bytesA = sampleBytes(128);
    final bytesB = sampleBytes(128);
    final fileA = writeSampleFile(tempDir, 'a.png', bytesA);
    final fileB = writeSampleFile(tempDir, 'b.png', bytesB);
    final server = SimulatedAttachmentServer();
    final gate = Completer<void>();
    server.putGate = (req) => gate.future;
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(chunkSize: 64, maxConcurrent: 1),
    );
    final futureA = coordinator.startUpload(
      testUploadRequest(
        filePath: fileA.path,
        totalSizeBytes: bytesA.length,
        attId: 'att_a',
      ),
    );
    await waitUntil(() => server.putCount >= 1, reason: 'A first PUT sent');
    final futureB = coordinator.startUpload(
      testUploadRequest(
        filePath: fileB.path,
        totalSizeBytes: bytesB.length,
        attId: 'att_b',
      ),
    );
    await waitUntil(() => coordinator.queuedCount == 1, reason: 'B queued');

    expect(coordinator.cancel('att_b'), isTrue);
    final resultB = await futureB;
    expect(resultB.cancelled, isTrue);
    expect(coordinator.queuedCount, 0);

    gate.complete();
    final resultA = await futureA;
    expect(resultA.success, isTrue);
    expect(server.rows['cf_att_a']!.bytes, bytesA);
    expect(server.requests.where((r) => r.path.contains('cf_att_b')), isEmpty);
  });

  test('跨实例（杀进程）恢复：从服务端断点续传剩余字节，拼接逐字节一致', () async {
    final sourceBytes = sampleBytes(500);
    final store = DraftFileStore(rootDirectoryProvider: () async => tempDir);
    final sourceFile = writeSampleFile(tempDir, 'upload_src.png', sourceBytes);
    final relPath = await store.importFile(
      source: sourceFile,
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
      scopeKey: kScopeKey,
      attId: 'att_1',
      originalName: 'photo.png',
    );
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DraftAttachmentRepository(db);
    await repo.upsertAttachment(
      DraftAttachmentFileRow(
        hostId: kHostId,
        ownerUserKey: kOwnerKey,
        scopeKey: kScopeKey,
        attId: 'att_1',
        originalLocalPath: relPath,
        kind: 'image',
        name: 'photo.png',
        mimeType: 'image/png',
        size: sourceBytes.length,
        exifOriented: false,
        compressed: false,
        clientFileId: 'cf_att_1',
        uploadState: AttachmentUploadStates.localOnly,
        updatedAtMs: 1,
      ).toCompanion(false),
    );

    // ---- 第一次进程：传完前 2 块（128 字节）后网络彻底不可用失败退出 ----
    final server = SimulatedAttachmentServer();
    server.onBeforePut = (req) {
      final offset = int.tryParse(req.header('Upload-Offset') ?? '') ?? 0;
      if (offset >= 128) {
        throw const SocketException('network unreachable');
      }
    };
    final coordinator1 = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: DatabaseAttachmentStateSink(
        repository: repo,
        ownerUserKey: kOwnerKey,
      ),
      config: testUploadConfig(
        chunkSize: 64,
        maxChunkRetries: 1,
        retryBaseDelay: const Duration(milliseconds: 1),
        retryMaxDelay: const Duration(milliseconds: 2),
      ),
      pendingSource: DatabasePendingUploadSource(
        database: db,
        fileStore: store,
      ),
    );
    final relativeRelPath = relPath;
    final pending1 = await coordinator1.resumePendingUploads(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
    );
    expect(pending1, hasLength(1));
    expect(pending1.single.success, isFalse);
    expect(server.rows['cf_att_1']!.bytes, sourceBytes.sublist(0, 128));
    var dbRow = await repo.getAttachment(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
      scopeKey: kScopeKey,
      attId: 'att_1',
    );
    expect(dbRow!.uploadState, AttachmentUploadStates.failed);
    expect(dbRow.upstreamFileId, isNull);

    // ---- 第二个全新进程（内存为空）：网络恢复，重启恢复继续传完 ----
    server.onBeforePut = null;
    final putsAfterFailure = server.putCount;
    final coordinator2 = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: DatabaseAttachmentStateSink(
        repository: repo,
        ownerUserKey: kOwnerKey,
      ),
      config: testUploadConfig(chunkSize: 64),
      pendingSource: DatabasePendingUploadSource(
        database: db,
        fileStore: store,
      ),
    );
    final pending2 = await coordinator2.resumePendingUploads(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
    );

    expect(pending2, hasLength(1));
    final resumed = pending2.single;
    expect(resumed.success, isTrue);
    expect(resumed.resumedFromOffset, 128);
    expect(resumed.upstreamFileId, 'up_cf_att_1');
    expect(server.rows['cf_att_1']!.bytes, sourceBytes);
    expect(server.totalAppendedBytes, 500);
    final resumedOffsets = server.putRequests
        .skip(putsAfterFailure)
        .map((r) => int.parse(r.header('Upload-Offset')!))
        .toList(growable: false);
    expect(resumedOffsets.first, 128);
    expect(resumedOffsets, isNot(contains(0)));
    expect(resumedOffsets, isNot(contains(64)));

    dbRow = await repo.getAttachment(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
      scopeKey: kScopeKey,
      attId: 'att_1',
    );
    expect(dbRow!.uploadState, AttachmentUploadStates.readyUpstream);
    expect(dbRow.upstreamFileId, 'up_cf_att_1');
    // 本地母本文件保留。
    final localFile = await store.resolveFile(relativeRelPath);
    expect(localFile.existsSync(), isTrue);
    expect(localFile.readAsBytesSync(), sourceBytes);

    // 再次恢复：终态附件直接跳过，零网络请求。
    final requestCountBefore = server.requests.length;
    final pending3 = await coordinator2.resumePendingUploads(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
    );
    expect(pending3, isEmpty);
    expect(server.requests.length, requestCountBefore);

    await db.close();
  });

  test('resumePendingUploads 通过注入 pendingProvider 工作并跳过本地文件缺失项', () async {
    final bytes = sampleBytes(200);
    final file = writeSampleFile(tempDir, 'b.png', bytes);
    final server = SimulatedAttachmentServer();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(chunkSize: 64),
      pendingProvider:
          ({required hostId, required ownerUserKey, scopeKey}) async {
            return <PendingAttachmentRecord>[
              PendingAttachmentRecord(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: kScopeKey,
                attId: 'att_b',
                clientFileId: 'cf_att_b',
                filePath: file.path,
                fileName: 'b.png',
                mimeType: 'image/png',
                kind: 'image',
                uploadState: AttachmentUploadStates.uploading,
              ),
              PendingAttachmentRecord(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: kScopeKey,
                attId: 'att_missing',
                clientFileId: 'cf_att_missing',
                filePath: '${tempDir.path}/does_not_exist.png',
                fileName: 'gone.png',
                uploadState: AttachmentUploadStates.localOnly,
              ),
              PendingAttachmentRecord(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: kScopeKey,
                attId: 'att_done',
                clientFileId: 'cf_att_done',
                filePath: file.path,
                fileName: 'done.png',
                uploadState: AttachmentUploadStates.readyUpstream,
              ),
            ];
          },
    );

    final results = await coordinator.resumePendingUploads(
      hostId: kHostId,
      ownerUserKey: kOwnerKey,
    );

    expect(results, hasLength(1));
    expect(results.single.attId, 'att_b');
    expect(results.single.success, isTrue);
    expect(server.rows['cf_att_b']!.bytes, bytes);
    expect(server.putCount, 4);
  });

  test(
    '未配置 pendingProvider/source 时 resumePendingUploads 抛出清晰 StateError',
    () async {
      final server = SimulatedAttachmentServer();
      final coordinator = AttachmentUploadCoordinator(
        api: testAttachmentApi(server),
      );
      await expectLater(
        coordinator.resumePendingUploads(
          hostId: kHostId,
          ownerUserKey: kOwnerKey,
        ),
        throwsA(isA<StateError>()),
      );
    },
  );
}
