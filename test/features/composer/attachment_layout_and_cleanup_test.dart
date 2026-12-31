import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/daos.dart';
import 'package:kimi_client/features/attachments/attachments_feature.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

ComposerAttachment _fileItem(String id, String name) => ComposerAttachment(
  attId: id,
  kind: ComposerAttachmentKinds.file,
  name: name,
  mimeType: 'application/pdf',
  size: 2048,
  originalLocalPath: 'draft_attachments/x/$id.pdf',
  clientFileId: 'cf_$id',
  uploadState: AttachmentUploadStates.localOnly,
);

class _DelayedResolveFileStore extends DraftFileStore {
  _DelayedResolveFileStore(Future<Directory> Function() rootProvider, this.gate)
    : super(rootDirectoryProvider: rootProvider);

  final Future<void> gate;

  @override
  Future<File> resolveFile(String relativePath) async {
    await gate;
    return super.resolveFile(relativePath);
  }
}

class _RecordingStartCoordinator extends AttachmentUploadCoordinator {
  _RecordingStartCoordinator()
    : super(
        api: GatewayAttachmentApi(
          baseUrl: 'http://127.0.0.1:18800',
          tokenProvider: () => 't',
        ),
      );

  final List<UploadTaskRequest> startedRequests = <UploadTaskRequest>[];

  @override
  Future<AttachmentUploadResult> startUpload(UploadTaskRequest request) {
    startedRequests.add(request);
    return Future<AttachmentUploadResult>.value(
      AttachmentUploadResult.success(
        attId: request.attId,
        clientFileId: request.clientFileId,
        upstreamFileId: 'up_${request.attId}',
      ),
    );
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Widget _wrapApp(Widget home) => MaterialApp(
  theme: KimiTheme.light(),
  home: Scaffold(body: Center(child: home)),
);

void main() {
  configureTestDrift();

  testWidgets('附件容器 Wrap 自动换行、最大宽度受限且容器内文字单行不换行省略', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = DraftFileStore();
    final items = <ComposerAttachment>[
      for (var i = 0; i < 12; i++)
        _fileItem('f$i', '很长很长的附件文件名报告文档第$i号最终确认版本.pdf'),
    ];
    await tester.pumpWidget(
      _wrapApp(
        SizedBox(
          width: 600,
          child: AttachmentStrip(
            attachments: items,
            fileStore: store,
            maxContainerWidth: 360,
            onRemove: (_) {},
            onRetry: (_) {},
            onPreview: (_, _) {},
            onEditImage: (_) {},
            onRestoreOriginal: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final wrapFinder = find.byKey(const Key('composer-attachment-strip'));
    expect(wrapFinder, findsOneWidget);
    expect(tester.widget(wrapFinder), isA<Wrap>());

    final container = find
        .ancestor(of: wrapFinder, matching: find.byType(ConstrainedBox))
        .first;
    final cbox = tester.widget<ConstrainedBox>(container);
    expect(cbox.constraints.maxWidth, lessThanOrEqualTo(360));

    final texts = find.descendant(of: wrapFinder, matching: find.byType(Text));
    for (final t in tester.widgetList<Text>(texts)) {
      expect(t.maxLines, 1);
      expect(t.softWrap, isFalse);
      expect(t.overflow, TextOverflow.ellipsis);
    }
  });

  testWidgets('20 个附件在 390x600 矮屏自动换行并受最大高度内部滚动，不撑爆输入框', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = DraftFileStore();
    final items = [
      for (var i = 0; i < 20; i++) _fileItem('chip$i', 'file_name_$i.pdf'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: AttachmentStrip(
                attachments: items,
                fileStore: store,
                onRemove: (_) {},
                onRetry: (_) {},
                onPreview: (_, _) {},
                onEditImage: (_) {},
                onRestoreOriginal: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final directScroll = find
        .ancestor(
          of: find.byKey(const Key('composer-attachment-strip')),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final scrollRect = tester.getRect(directScroll);
    expect(scrollRect.height, lessThanOrEqualTo(216.5));
    expect(scrollRect.bottom, lessThanOrEqualTo(600));
  });

  test('真实删除清理：私有副本删除、原始文件不动、迟到回调与并发重复删除安全', () async {
    final tempDir = await Directory.systemTemp.createTemp('att_cleanup_unit_');
    final db = createMemoryDbSync();
    final fileStore = tempFileStore(tempDir);
    final controller = ComposerDraftController(
      scope: sessionScope(),
      database: db,
      fileStore: fileStore,
    );
    addTearDown(() async {
      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    await controller.load();

    final source = await writeTempFile(
      tempDir,
      '季度财务报表最终版.pdf',
      List<int>.filled(2048, 7),
    );
    final added = (await controller.addAttachmentFromPath(
      source.path,
      name: '季度财务报表最终版.pdf',
      mimeType: 'application/pdf',
    ))!;
    final privateFile = await fileStore.resolveFile(added.originalLocalPath);
    expect(privateFile.existsSync(), isTrue);

    final removedIds = <String>[];
    controller.onAttachmentRemoved = removedIds.add;
    await controller.removeAttachment(added.attId);

    expect(controller.attachments, isEmpty);
    expect(removedIds, <String>[added.attId]);
    expect(privateFile.existsSync(), isFalse);
    expect(source.existsSync(), isTrue);
    final rows = await DraftAttachmentRepository(db).listForScope(
      hostId: controller.scope.hostId,
      ownerUserKey: controller.scope.ownerUserKey,
      scopeKey: controller.scope.scopeKey,
    );
    expect(rows, isEmpty);

    await controller.updateAttachmentUploadState(
      attId: added.attId,
      state: 'ready',
      upstreamFileId: 'late_ghost_file',
      progress: 1.0,
    );
    expect(controller.attachments, isEmpty);
    expect(composerAttachments(controller.doc).has(added.attId), isFalse);

    await Future.wait(<Future<void>>[
      controller.removeAttachment(added.attId),
      controller.removeAttachment(added.attId),
    ]);
    expect(controller.attachments, isEmpty);
  });

  testWidgets('附件详情弹层展示完整名称与可读 meta，删除需确认且防双击重复执行', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final att = _fileItem('fileA', '季度财务报表与税务申报最终完整版说明文档.pdf');
    final deleted = <String>[];
    final gate = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              key: const Key('open-detail'),
              onPressed: () => showAttachmentDetailSheet(
                context,
                attachment: att,
                onDelete: (id) async {
                  deleted.add(id);
                  await gate.future;
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-detail')));
    await _pumpFrames(tester, frames: 20);

    expect(find.text('附件详情'), findsOneWidget);
    final fullName = tester.widget<SelectableText>(
      find.byKey(const Key('attachment-detail-full-name')),
    );
    expect(fullName.data, att.name);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.text('待上传'), findsOneWidget);
    expect(find.textContaining('local_only'), findsNothing);

    await tester.tap(find.byKey(Key('attachment-detail-delete-${att.attId}')));
    await _pumpFrames(tester, frames: 10);
    expect(find.text('删除这个附件？'), findsOneWidget);
    await tester.tap(find.byKey(const Key('attachment-detail-delete-cancel')));
    await _pumpFrames(tester, frames: 12);
    expect(deleted, isEmpty);

    await tester.tap(find.byKey(Key('attachment-detail-delete-${att.attId}')));
    await _pumpFrames(tester, frames: 10);
    final confirmFinder = find.byKey(
      const Key('attachment-detail-delete-confirm'),
    );
    await tester.tap(confirmFinder);
    await tester.pump();
    // 确认弹窗关闭后详情弹层按钮处于 loading，不可再触发。
    gate.complete();
    await _pumpFrames(tester, frames: 20);
    expect(deleted, <String>[att.attId]);
    expect(find.text('附件详情'), findsNothing);
  });

  test('上传准备异步窗口内 cancel 与 remove 都不会启动幽灵上传任务', () async {
    for (final cancelMode in <String>['cancel', 'remove']) {
      final tempDir = await Directory.systemTemp.createTemp(
        'att_prep_race_$cancelMode',
      );
      final db = createMemoryDbSync();
      final gate = Completer<void>();
      final store = _DelayedResolveFileStore(() async => tempDir, gate.future);
      final controller = ComposerDraftController(
        scope: sessionScope(),
        database: db,
        fileStore: store,
      );
      await controller.load();
      final added = await controller.addAttachmentFromPath(
        (await writeTempFile(tempDir, 'race_$cancelMode.txt', <int>[
          1,
          2,
          3,
        ])).path,
        name: 'race.txt',
      );
      final coordinator = _RecordingStartCoordinator();

      final pending = coordinator.startUploadForComposerAttachment(
        controller: controller,
        attachment: added!,
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (cancelMode == 'cancel') {
        coordinator.cancel(added.attId, hostId: controller.scope.hostId);
      } else {
        unawaited(controller.removeAttachment(added.attId));
      }
      gate.complete();

      final result = await pending;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(result.cancelled, isTrue, reason: '$cancelMode 下准备完成后应直接取消');
      expect(coordinator.startedRequests, isEmpty);

      controller.dispose();
      await controller.awaitPersistence();
      await db.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    }
  });

  test('相邻前缀附件清理互不误伤（ab 与 ab2 边界严格区分）', () async {
    final tempDir = await Directory.systemTemp.createTemp('att_prefix_guard_');
    final store = tempFileStore(tempDir);
    final p1 = await store.importFile(
      source: await writeTempFile(tempDir, 'src1.txt', <int>[1]),
      hostId: 'h',
      ownerUserKey: 'o',
      scopeKey: 's',
      attId: 'ab',
      originalName: 'src1.txt',
    );
    final p2 = await store.importFile(
      source: await writeTempFile(tempDir, 'src2.txt', <int>[2]),
      hostId: 'h',
      ownerUserKey: 'o',
      scopeKey: 's',
      attId: 'ab2',
      originalName: 'src2.txt',
    );
    await store.deleteAttachmentFiles(
      hostId: 'h',
      ownerUserKey: 'o',
      scopeKey: 's',
      attId: 'ab',
      candidateRelativePaths: <String>[p1],
    );
    expect(await store.exists(p1), isFalse);
    expect(await store.exists(p2), isTrue);
    await tempDir.delete(recursive: true);
  });

  testWidgets('图片查看器支持删除同步缩减列表；删到最后一张自动关闭且无越界异常', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = DraftFileStore();

    var items = <ComposerAttachment>[
      ComposerAttachment(
        attId: 'i1',
        kind: ComposerAttachmentKinds.image,
        name: 'pic1.png',
        mimeType: 'image/png',
        size: 100,
        originalLocalPath: '',
        clientFileId: 'c1',
        uploadState: AttachmentUploadStates.readyUpstream,
        upstreamFileId: 'up1',
      ),
      ComposerAttachment(
        attId: 'i2',
        kind: ComposerAttachmentKinds.image,
        name: 'pic2.png',
        mimeType: 'image/png',
        size: 100,
        originalLocalPath: '',
        clientFileId: 'c2',
        uploadState: AttachmentUploadStates.readyUpstream,
        upstreamFileId: 'up2',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              key: const Key('open-viewer'),
              onPressed: () => showAttachmentPreviewDialog(
                context,
                attachments: items,
                fileStore: store,
                onDelete: (id) async {
                  items = items.where((e) => e.attId != id).toList();
                },
                attachmentsResolver: () => items,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-viewer')));
    await _pumpFrames(tester, frames: 20);

    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('attachment-preview-delete')));
    await _pumpFrames(tester, frames: 10);
    await tester.tap(
      find.byKey(const Key('attachment-preview-delete-confirm')),
    );
    await _pumpFrames(tester, frames: 20);
    expect(tester.takeException(), isNull);
    expect(items, hasLength(1));
    expect(find.text('1/2'), findsNothing);

    await tester.tap(find.byKey(const Key('attachment-preview-delete')));
    await _pumpFrames(tester, frames: 10);
    await tester.tap(
      find.byKey(const Key('attachment-preview-delete-confirm')),
    );
    await _pumpFrames(tester, frames: 20);
    expect(tester.takeException(), isNull);
    expect(items, isEmpty);
    expect(find.byKey(const Key('attachment-preview-close')), findsNothing);
  });
}
