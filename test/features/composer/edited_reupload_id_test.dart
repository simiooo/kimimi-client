import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/controller/composer_draft_controller.dart';
import 'package:kimi_client/features/composer/data/draft_file_store.dart';
import 'package:kimi_client/features/composer/domain/draft_scope.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('kimimi-edit-reupload-');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('image edit assigns fresh clientFileId and clears stale upload state while keeping original master', () async {
    final scope = DraftScope.session(
      hostId: 'h1',
      ownerUserKey: 'u1',
      sessionId: 's1',
      workspaceId: 'w1',
    );
    final store = DraftFileStore(rootDirectoryProvider: () async => tempDir);
    final controller = ComposerDraftController(
      scope: scope,
      database: db,
      fileStore: store,
      throttle: const Duration(milliseconds: 20),
    );
    await controller.load();

    final srcBytes = Uint8List.fromList(
      List<int>.generate(120, (i) => (i * 7) % 256),
    );
    final srcFile = File('${tempDir.path}/src.png');
    await srcFile.writeAsBytes(srcBytes, flush: true);
    await controller.addAttachmentFromPath(
      srcFile.path,
      kind: 'image',
      name: 'src.png',
      mimeType: 'image/png',
    );

    final first = controller.attachments.first;
    await controller.updateAttachmentUploadState(
      attId: first.attId,
      state: AttachmentUploadStates.readyUpstream,
      progress: 1,
      upstreamFileId: 'up_old_123',
    );
    final oldClientId = first.clientFileId;
    final masterFile = await store.resolveFile(first.originalLocalPath);

    await controller.applyEditedImageBytes(
      attId: first.attId,
      pngBytes: Uint8List.fromList(
        List<int>.generate(80, (i) => (i * 3) % 256),
      ),
    );

    final after = controller.attachments.first;
    expect(after.clientFileId, isNot(oldClientId));
    expect(after.uploadState, AttachmentUploadStates.localOnly);
    final repo = DraftAttachmentRepository(db);
    final row = await repo.getAttachment(
      hostId: 'h1',
      ownerUserKey: 'u1',
      scopeKey: scope.scopeKey,
      attId: first.attId,
    );
    expect(row?.upstreamFileId, isNull);
    expect(row?.uploadState, AttachmentUploadStates.localOnly);

    final attMap = controller.doc.getMap('attachments')!;
    final rawMeta = attMap.get(first.attId)?.toString() ?? '{}';
    expect(jsonDecode(rawMeta)['upstream_file_id'], isNull);

    await controller.restoreOriginalImage(first.attId);
    final restored = controller.attachments.first;
    expect(restored.clientFileId, isNot(after.clientFileId));
    expect(restored.uploadState, AttachmentUploadStates.localOnly);

    controller.dispose();
    expect(await masterFile.exists(), isTrue);
  });
}
