import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/attachments/attachments_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';

import 'support/simulated_attachment_server.dart';
import 'support/test_sink.dart';
import 'support/upload_test_support.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('att_media_sink_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('source_path_on_host 快路径：不发任何 HTTP 直接标记就绪', () async {
    final file = writeSampleFile(tempDir, 'host.png', sampleBytes(100));
    final server = SimulatedAttachmentServer();
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
      config: testUploadConfig(),
    );

    final result = await coordinator.startUpload(
      testUploadRequest(
        filePath: file.path,
        totalSizeBytes: 100,
        sourcePathOnHost: '/home/user/project/assets/host.png',
      ),
    );

    expect(result.success, isTrue);
    expect(result.usedSourcePathOnHost, isTrue);
    expect(result.upstreamFileId, isNull);
    expect(result.state, AttachmentUploadStates.readyUpstream);
    expect(server.requests, isEmpty);
    expect(sink.last.state, AttachmentUploadStates.readyUpstream);
    expect(sink.last.progress, 1.0);
    expect(sink.last.upstreamFileId, isNull);
  });

  test('markLocalPathAttachmentReady 直接可用', () async {
    final server = SimulatedAttachmentServer();
    final sink = RecordingAttachmentStateSink();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: sink,
    );
    final result = await coordinator.markLocalPathAttachmentReady(
      testUploadRequest(
        filePath: '${tempDir.path}/unused.png',
        sourcePathOnHost: '/host/path.png',
      ),
    );
    expect(result.success, isTrue);
    expect(result.usedSourcePathOnHost, isTrue);
    expect(server.requests, isEmpty);
    expect(sink.states, <String>[AttachmentUploadStates.readyUpstream]);
  });

  test(
    'fetchThumbBytes 带 Authorization header；404 降级 raw；LRU 缓存命中不重复请求',
    () async {
      final server = SimulatedAttachmentServer(
        requireAuth: true,
        token: kTestToken,
      );
      final rawBytes = Uint8List.fromList(sampleBytes(64));
      server.rows['cf_raw'] = SimulatedAttachmentRow(clientFileId: 'cf_raw')
        ..bytes.addAll(rawBytes);
      server.thumbs['cf_thumb'] = Uint8List.fromList(<int>[9, 8, 7, 6]);

      final coordinator = AttachmentUploadCoordinator(
        api: testAttachmentApi(server),
        config: testUploadConfig(thumbCacheCapacity: 2),
      );

      // 1. thumb 命中，带 Bearer 鉴权头。
      final thumb = await coordinator.fetchThumbBytes('cf_thumb');
      expect(thumb, <int>[9, 8, 7, 6]);
      expect(server.thumbRequests, hasLength(1));
      expect(
        server.thumbRequests.single.header('authorization'),
        'Bearer $kTestToken',
      );

      // 2. 缓存命中不再发请求。
      final requestsAfterThumb = server.requests.length;
      final cached = await coordinator.fetchThumbBytes('cf_thumb');
      expect(cached, <int>[9, 8, 7, 6]);
      expect(server.requests.length, requestsAfterThumb);

      // 3. thumb 404 → 降级 /raw 一次成功，带鉴权头。
      final fallback = await coordinator.fetchThumbBytes('cf_raw');
      expect(fallback, rawBytes);
      expect(server.thumbRequests, hasLength(2));
      expect(server.rawRequests, hasLength(1));
      expect(
        server.rawRequests.single.header('authorization'),
        'Bearer $kTestToken',
      );
      final requestsAfterFallback = server.requests.length;
      final cachedRaw = await coordinator.fetchThumbBytes('cf_raw');
      expect(cachedRaw, rawBytes);
      expect(server.requests.length, requestsAfterFallback);

      // 4. LRU 容量 2：缓存顺序 [cf_thumb, cf_raw]；再取 cf_thumb 触达后插入 cf_third，
      //    淘汰最久未用的 cf_raw。
      await coordinator.fetchThumbBytes(
        'cf_thumb',
      ); // 命中 → 顺序 [cf_raw, cf_thumb]
      server.thumbs['cf_third'] = Uint8List.fromList(<int>[1, 2, 3]);
      await coordinator.fetchThumbBytes('cf_third'); // 插入 → 淘汰 cf_raw
      expect(server.requests.length, requestsAfterFallback + 1);

      // cf_thumb 与 cf_third 仍命中缓存。
      final beforeHits = server.requests.length;
      expect(await coordinator.fetchThumbBytes('cf_thumb'), <int>[9, 8, 7, 6]);
      expect(await coordinator.fetchThumbBytes('cf_third'), <int>[1, 2, 3]);
      expect(server.requests.length, beforeHits);

      // cf_raw 已被淘汰 → 重新请求。
      expect(await coordinator.fetchThumbBytes('cf_raw'), rawBytes);
      expect(server.requests.length, beforeHits + 2); // thumb 404 + raw 200

      // clearThumbCache 后全部重新请求。
      coordinator.clearThumbCache();
      final beforeClearFetch = server.requests.length;
      expect(await coordinator.fetchThumbBytes('cf_thumb'), <int>[9, 8, 7, 6]);
      expect(server.requests.length, beforeClearFetch + 1);
    },
  );

  test('fetchRawBytes 直接拉原图字节并带 Authorization', () async {
    final server = SimulatedAttachmentServer(
      requireAuth: true,
      token: kTestToken,
    );
    final rawBytes = Uint8List.fromList(sampleBytes(40));
    server.rows['cf_raw'] = SimulatedAttachmentRow(clientFileId: 'cf_raw')
      ..bytes.addAll(rawBytes);
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
    );

    final bytes = await coordinator.fetchRawBytes('cf_raw');

    expect(bytes, rawBytes);
    expect(server.rawRequests, hasLength(1));
    expect(
      server.rawRequests.single.header('authorization'),
      'Bearer $kTestToken',
    );
  });

  test(
    'ComposerAttachmentStateSink：驱动真实 ComposerDraftController 与本地 A 类表',
    () async {
      final store = DraftFileStore(rootDirectoryProvider: () async => tempDir);
      final db = AppDatabase(NativeDatabase.memory());
      final scope = DraftScope.session(
        hostId: kHostId,
        ownerUserKey: kOwnerKey,
        sessionId: 'sess-1',
        agentId: 'main',
        workspaceId: 'ws-1',
      );
      final controller = ComposerDraftController(
        scope: scope,
        database: db,
        fileStore: store,
        throttle: const Duration(milliseconds: 10),
        selectionDebounce: const Duration(milliseconds: 10),
      );
      await controller.load();
      final bytes = sampleBytes(300);
      final sourceFile = writeSampleFile(tempDir, 'in.png', bytes);
      final attachment = await controller.addAttachmentFromPath(
        sourceFile.path,
        mimeType: 'image/png',
        kind: 'image',
        name: 'in.png',
      );
      expect(attachment, isNotNull);
      final att = attachment!;
      expect(att.uploadState, AttachmentUploadStates.localOnly);

      final server = SimulatedAttachmentServer();
      final coordinator = AttachmentUploadCoordinator(
        api: testAttachmentApi(server),
        config: testUploadConfig(chunkSize: 128),
      );

      final result = await coordinator.startUploadForComposerAttachment(
        controller: controller,
        attachment: att,
      );

      expect(result.success, isTrue);
      expect(result.upstreamFileId, 'up_${att.clientFileId}');
      expect(server.rows[att.clientFileId]!.bytes, bytes);

      final updated = controller.attachments.firstWhere(
        (a) => a.attId == att.attId,
      );
      expect(updated.uploadState, AttachmentUploadStates.readyUpstream);
      expect(updated.upstreamFileId, 'up_${att.clientFileId}');
      expect(updated.errorMessage, isNull);
      expect(updated.uploadProgress, 1.0);

      final repo = DraftAttachmentRepository(db);
      final row = await repo.getAttachment(
        hostId: scope.hostId,
        ownerUserKey: scope.ownerUserKey,
        scopeKey: scope.scopeKey,
        attId: att.attId,
      );
      expect(row, isNotNull);
      expect(row!.uploadState, AttachmentUploadStates.readyUpstream);
      expect(row.upstreamFileId, 'up_${att.clientFileId}');
      expect(row.name, 'in.png');
      expect(row.originalLocalPath, att.originalLocalPath);

      // 失败态映射：errorMessage/进度同步到控制器视图与本地表。
      final sink = ComposerAttachmentStateSink(controller);
      await sink.onUploadStateChanged(
        hostId: scope.hostId,
        scopeKey: scope.scopeKey,
        attId: att.attId,
        state: AttachmentUploadStates.failed,
        progress: 0.5,
        errorMessage: 'network down',
      );
      final failedView = controller.attachments.firstWhere(
        (a) => a.attId == att.attId,
      );
      expect(failedView.uploadState, AttachmentUploadStates.failed);
      expect(failedView.hasUploadError, isTrue);
      expect(failedView.errorMessage, 'network down');
      expect(failedView.uploadProgress, 0.5);
      final failedRow = await repo.getAttachment(
        hostId: scope.hostId,
        ownerUserKey: scope.ownerUserKey,
        scopeKey: scope.scopeKey,
        attId: att.attId,
      );
      expect(failedRow!.uploadState, AttachmentUploadStates.failed);
      // 失败不丢上行已拿到的 upstream_file_id，且原始母本行字段完整。
      expect(failedRow.upstreamFileId, 'up_${att.clientFileId}');
      expect(failedRow.size, 300);

      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
    },
  );

  test(
    'DatabaseAttachmentStateSink：更新 upload_state/upstream_file_id 并保留其余列',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DraftAttachmentRepository(db);
      await repo.upsertAttachment(
        DraftAttachmentFileRow(
          hostId: kHostId,
          ownerUserKey: kOwnerKey,
          scopeKey: kScopeKey,
          attId: 'att_db',
          originalLocalPath: 'draft_attachments/hash/att_db.png',
          editedLocalPath: 'draft_attachments/hash/att_db_edited.png',
          thumbLocalPath: 'draft_attachments/hash/att_db_thumb.jpg',
          kind: 'image',
          name: 'db.png',
          customName: '自定义名',
          mimeType: 'image/png',
          size: 123,
          width: 10,
          height: 20,
          exifOriented: true,
          compressed: true,
          clientFileId: 'cf_att_db',
          uploadState: AttachmentUploadStates.localOnly,
          upstreamFileId: null,
          expiresAtMs: 999,
          updatedAtMs: 1,
        ).toCompanion(false),
      );
      final sink = DatabaseAttachmentStateSink(
        repository: repo,
        ownerUserKey: kOwnerKey,
        now: () => DateTime.fromMillisecondsSinceEpoch(4242),
      );

      await sink.onUploadStateChanged(
        hostId: kHostId,
        scopeKey: kScopeKey,
        attId: 'att_db',
        state: AttachmentUploadStates.uploading,
        progress: 0.5,
      );
      var row = await repo.getAttachment(
        hostId: kHostId,
        ownerUserKey: kOwnerKey,
        scopeKey: kScopeKey,
        attId: 'att_db',
      );
      expect(row, isNotNull);
      expect(row!.uploadState, AttachmentUploadStates.uploading);
      expect(row.upstreamFileId, isNull);
      expect(row.updatedAtMs, 4242);
      expect(row.originalLocalPath, 'draft_attachments/hash/att_db.png');
      expect(row.editedLocalPath, 'draft_attachments/hash/att_db_edited.png');
      expect(row.thumbLocalPath, 'draft_attachments/hash/att_db_thumb.jpg');
      expect(row.customName, '自定义名');
      expect(row.size, 123);
      expect(row.width, 10);
      expect(row.height, 20);
      expect(row.exifOriented, isTrue);
      expect(row.compressed, isTrue);
      expect(row.clientFileId, 'cf_att_db');
      expect(row.expiresAtMs, 999);

      await sink.onUploadStateChanged(
        hostId: kHostId,
        scopeKey: kScopeKey,
        attId: 'att_db',
        state: AttachmentUploadStates.readyUpstream,
        progress: 1.0,
        upstreamFileId: 'up_xyz',
      );
      row = await repo.getAttachment(
        hostId: kHostId,
        ownerUserKey: kOwnerKey,
        scopeKey: kScopeKey,
        attId: 'att_db',
      );
      expect(row!.uploadState, AttachmentUploadStates.readyUpstream);
      expect(row.upstreamFileId, 'up_xyz');

      // 不存在的行静默忽略，不抛异常。
      await sink.onUploadStateChanged(
        hostId: kHostId,
        scopeKey: kScopeKey,
        attId: 'att_missing',
        state: AttachmentUploadStates.uploading,
        progress: 0,
      );
      await db.close();
    },
  );

  test('单飞 key 按 hostId 隔离：不同 host 同 attId 可并行启动', () async {
    final bytes = sampleBytes(128);
    final file = writeSampleFile(tempDir, 'x.png', bytes);
    final server = SimulatedAttachmentServer();
    final coordinator = AttachmentUploadCoordinator(
      api: testAttachmentApi(server),
      stateSink: RecordingAttachmentStateSink(),
      config: testUploadConfig(chunkSize: 64),
    );
    final base = testUploadRequest(
      filePath: file.path,
      totalSizeBytes: bytes.length,
    );
    final requestHost2 = UploadTaskRequest(
      clientFileId: 'cf_host2',
      attId: base.attId,
      hostId: 'host-2',
      ownerUserKey: base.ownerUserKey,
      scopeKey: base.scopeKey,
      filePath: base.filePath,
      fileName: base.fileName,
      mimeType: base.mimeType,
      kind: base.kind,
      totalSizeBytes: base.totalSizeBytes,
    );
    final f1 = coordinator.startUpload(base);
    final f2 = coordinator.startUpload(requestHost2);
    expect(identical(f1, f2), isFalse);
    final results = await Future.wait([f1, f2]);
    expect(results.every((r) => r.success), isTrue);
    expect(server.rows['cf_att_1']!.bytes, bytes);
    expect(server.rows['cf_host2']!.bytes, bytes);
    expect(server.putCount, 4);
  });
}
