import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/features/composer/data/attachment_limits.dart';
import 'package:kimi_client/features/composer/data/image_compressor.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

Widget _wrap(ComposerBar bar) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(
      body: Align(alignment: Alignment.bottomCenter, child: bar),
    ),
  );
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxFrames = 150,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
}

class FakeComposerImageCompressor implements ComposerImageCompressor {
  final List<({String sourcePath, String fileName, String? mimeType})> calls =
      <({String sourcePath, String fileName, String? mimeType})>[];
  CompressedImageResult? Function(String sourcePath, String fileName)?
  resultBuilder;

  @override
  Future<CompressedImageResult?> compressForUpload(
    String sourcePath, {
    required String fileName,
    String? mimeType,
  }) async {
    calls.add((sourcePath: sourcePath, fileName: fileName, mimeType: mimeType));
    return resultBuilder?.call(sourcePath, fileName);
  }
}

class ThrowingImageSourcePicker implements ImageSourcePicker {
  @override
  Future<List<PickedAttachment>> pickImages({bool fromCamera = false}) async {
    throw Exception('picker boom');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  configureTestDrift();

  late Directory tempDir;
  late DraftFileStore fileStore;
  late AppDatabase db;
  late ComposerDraftController controller;

  void testBar(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      tempDir = Directory.systemTemp.createTempSync('composer_upload_test_');
      fileStore = tempFileStore(tempDir);
      db = createMemoryDbSync();
      controller = ComposerDraftController(
        scope: sessionScope(),
        database: db,
        fileStore: fileStore,
        throttle: const Duration(milliseconds: 10),
        selectionDebounce: const Duration(milliseconds: 5),
      );
      await controller.load();
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        if (!controller.isDisposed) {
          controller.dispose();
        }
        await controller.awaitPersistence();
        await db.close();
        deleteTempDirSync(tempDir);
      }
    });
  }

  group('附件批量边界纯函数', () {
    AttachmentCandidate candidate(
      String name, {
      int size = 1024,
      bool exists = true,
      String? mimeType,
    }) {
      return AttachmentCandidate(
        path: '/tmp/$name',
        name: name,
        mimeType: mimeType,
        sizeBytes: size,
        exists: exists,
      );
    }

    test('合法项保留，空文件/不存在/超大文件分别归类', () {
      final result = evaluateAttachmentBatch(<AttachmentCandidate>[
        candidate('ok.png', mimeType: 'image/png'),
        candidate('empty.txt', size: 0),
        candidate('missing.txt', exists: false),
        candidate(
          'big-image.png',
          size: kMaxRawImageBytes + 1,
          mimeType: 'image/png',
        ),
        candidate(
          'big-file.zip',
          size: kMaxAttachmentFileBytes + 1,
          mimeType: 'application/zip',
        ),
        candidate('ok.txt', mimeType: 'text/plain'),
      ], existingAttachmentCount: 0);
      expect(result.accepted.map((c) => c.displayName), <String>[
        'ok.png',
        'ok.txt',
      ]);
      expect(result.emptyNames, <String>['empty.txt']);
      expect(result.missingNames, <String>['missing.txt']);
      expect(result.tooLargeImageNames, <String>['big-image.png']);
      expect(result.tooLargeFileNames, <String>['big-file.zip']);
      expect(result.droppedForDraftLimit, 0);
      expect(result.droppedForImageBatchLimit, 0);
    });

    test('边界值恰好等于上限时允许通过', () {
      final result = evaluateAttachmentBatch(<AttachmentCandidate>[
        candidate(
          'edge-image.png',
          size: kMaxRawImageBytes,
          mimeType: 'image/png',
        ),
        candidate(
          'edge-file.bin',
          size: kMaxAttachmentFileBytes,
          mimeType: 'application/octet-stream',
        ),
      ], existingAttachmentCount: 0);
      expect(result.accepted, hasLength(2));
      expect(result.hasRejections, isFalse);
    });

    test('单次批量图片最多 9 张，其余转入超限计数', () {
      final candidates = <AttachmentCandidate>[
        for (var i = 0; i < 12; i++)
          candidate('img_$i.png', mimeType: 'image/png'),
      ];
      final result = evaluateAttachmentBatch(
        candidates,
        existingAttachmentCount: 0,
      );
      expect(result.accepted, hasLength(9));
      expect(result.droppedForImageBatchLimit, 3);
      expect(result.droppedForDraftLimit, 0);
    });

    test('草稿总数上限 20 与已有数量叠加计算', () {
      final result = evaluateAttachmentBatch(<AttachmentCandidate>[
        for (var i = 0; i < 5; i++)
          candidate('file_$i.txt', mimeType: 'text/plain'),
      ], existingAttachmentCount: 18);
      expect(result.accepted, hasLength(2));
      expect(result.droppedForDraftLimit, 3);
    });
  });

  group('FlutterImageCompressor', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('composer_compressor_test_');
    });

    tearDown(() {
      deleteTempDirSync(tmp);
    });

    Future<File> writeSized(String name, int size) async {
      final file = File('${tmp.path}${Platform.pathSeparator}$name');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(List<int>.filled(size, 7), flush: true);
      return file;
    }

    test('不存在的文件返回 null 且不抛异常', () async {
      final compressor = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              throw StateError('should not be invoked');
            },
      );
      final result = await compressor.compressForUpload(
        '${tmp.path}/missing.jpg',
        fileName: 'missing.jpg',
        mimeType: 'image/jpeg',
      );
      expect(result, isNull);
    });

    test('gif/svg 与小图直接跳过，不调用压缩器', () async {
      var invoked = 0;
      final compressor = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              invoked++;
              return Uint8List.fromList(<int>[1, 2, 3]);
            },
      );
      final gif = await writeSized('anim.gif', 1024 * 1024);
      final svg = await writeSized('icon.svg', 1024);
      final small = await writeSized('small.jpg', 1024);
      expect(
        await compressor.compressForUpload(
          gif.path,
          fileName: 'anim.gif',
          mimeType: 'image/gif',
        ),
        isNull,
      );
      expect(
        await compressor.compressForUpload(
          svg.path,
          fileName: 'icon.svg',
          mimeType: 'image/svg+xml',
        ),
        isNull,
      );
      expect(
        await compressor.compressForUpload(
          small.path,
          fileName: 'small.jpg',
          mimeType: 'image/jpeg',
        ),
        isNull,
      );
      expect(invoked, 0);
    });

    test('大 PNG 保留 PNG 输出与参数，写入临时文件且不覆盖原图', () async {
      final source = await writeSized('big.png', 600 * 1024);
      final originalBytes = source.readAsBytesSync();
      int? seenWidth;
      int? seenHeight;
      int? seenQuality;
      CompressFormat? seenFormat;
      final compressor = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              seenWidth = minWidth;
              seenHeight = minHeight;
              seenQuality = quality;
              seenFormat = format;
              return Uint8List.fromList(List<int>.filled(1024, 1));
            },
      );
      final result = await compressor.compressForUpload(
        source.path,
        fileName: 'big.png',
        mimeType: 'image/png',
      );
      expect(result, isNotNull);
      expect(result!.extension, 'png');
      expect(result.mimeType, 'image/png');
      expect(result.compressed, isTrue);
      expect(result.path, isNot(source.path));
      expect(File(result.path).existsSync(), isTrue);
      expect(File(result.path).lengthSync(), 1024);
      expect(source.readAsBytesSync(), originalBytes);
      expect(seenWidth, 2048);
      expect(seenHeight, 2048);
      expect(seenQuality, 90);
      expect(seenFormat, CompressFormat.png);
    });

    test('大 JPG 转为 JPEG 输出，HEIC 小文件也会压缩', () async {
      final jpg = await writeSized('big.jpg', 600 * 1024);
      final jpeg = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              expect(format, CompressFormat.jpeg);
              expect(quality, 85);
              return Uint8List.fromList(List<int>.filled(512, 2));
            },
      );
      final jpegResult = await jpeg.compressForUpload(
        jpg.path,
        fileName: 'big.jpg',
        mimeType: 'image/jpeg',
      );
      expect(jpegResult, isNotNull);
      expect(jpegResult!.extension, 'jpg');
      expect(jpegResult.mimeType, 'image/jpeg');

      final heic = await writeSized('photo.heic', 4096);
      final heicCompressor = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              return Uint8List.fromList(List<int>.filled(1024, 3));
            },
      );
      final heicResult = await heicCompressor.compressForUpload(
        heic.path,
        fileName: 'photo.heic',
        mimeType: 'image/heic',
      );
      expect(heicResult, isNotNull);
      expect(heicResult!.mimeType, 'image/jpeg');
    });

    test('压缩结果为空/更大或压缩器抛异常时安全回退 null', () async {
      final source = await writeSized('photo.heic', 4096);
      final larger = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              return Uint8List.fromList(List<int>.filled(4096, 1));
            },
      );
      expect(
        await larger.compressForUpload(
          source.path,
          fileName: 'photo.heic',
          mimeType: 'image/heic',
        ),
        isNull,
      );
      final empty = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              return null;
            },
      );
      expect(
        await empty.compressForUpload(
          source.path,
          fileName: 'photo.heic',
          mimeType: 'image/heic',
        ),
        isNull,
      );
      final throwing = FlutterImageCompressor(
        tempDirectory: tmp,
        compressFile:
            (
              path, {
              required minWidth,
              required minHeight,
              required quality,
              required format,
            }) async {
              throw Exception('MissingPluginException');
            },
      );
      expect(
        await throwing.compressForUpload(
          source.path,
          fileName: 'photo.heic',
          mimeType: 'image/heic',
        ),
        isNull,
      );
      final leftovers = tmp
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('composer_cmp_'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('默认平台实现缺失时安全返回 null', () async {
      final source = await writeSized('big.jpg', 600 * 1024);
      final compressor = FlutterImageCompressor(tempDirectory: tmp);
      final result = await compressor.compressForUpload(
        source.path,
        fileName: 'big.jpg',
        mimeType: 'image/jpeg',
      );
      expect(result, isNull);
    });
  });

  group('常驻加号与添加菜单', () {
    testBar('空附件时存在唯一加号，弹层三个菜单项与单根把手，取消选择静默', (tester) async {
      final picker = FakeImageSourcePicker();
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            imagePicker: picker,
            imageCompressor: FakeComposerImageCompressor(),
          ),
        ),
      );
      expect(find.byKey(const Key('composer-add-button')), findsOneWidget);
      expect(find.byKey(const Key('composer-attachment-strip')), findsNothing);

      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('composer-add-camera')), findsOneWidget);
      expect(find.byKey(const Key('composer-add-gallery')), findsOneWidget);
      expect(find.byKey(const Key('composer-add-file')), findsOneWidget);
      expect(
        find.byKey(const Key('composer-add-sheet-handle')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('composer-add-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await pumpFrames(tester);
      expect(picker.calls, 1);
      expect(controller.attachments, isEmpty);
      expect(
        find.byKey(const Key('composer-attach-snackbar-message')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-camera')));
      await pumpFrames(tester);
      expect(picker.calls, 2);
      expect(picker.lastFromCamera, isTrue);
    });

    testBar('相册图片经注入压缩器压缩后加入草稿，临时文件被清理；返回 null 时回退原图', (tester) async {
      final source = await writeTempFile(
        tempDir,
        'photo.png',
        List<int>.filled(2048, 5),
      );
      final compressedFile = await writeTempFile(
        tempDir,
        'photo_small.jpg',
        List<int>.filled(512, 6),
      );
      final compressor = FakeComposerImageCompressor()
        ..resultBuilder = (sourcePath, fileName) {
          return CompressedImageResult(
            path: compressedFile.path,
            extension: 'jpg',
            mimeType: 'image/jpeg',
            compressed: true,
          );
        };
      final picker = FakeImageSourcePicker()
        ..images = <PickedAttachment>[
          PickedAttachment(
            path: source.path,
            name: 'photo.png',
            mimeType: 'image/png',
          ),
        ];
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            imagePicker: picker,
            imageCompressor: compressor,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await _pumpUntil(tester, () => controller.attachments.length == 1);
      expect(controller.attachments, hasLength(1));
      expect(compressor.calls, hasLength(1));
      expect(compressor.calls.single.sourcePath, source.path);
      expect(compressor.calls.single.fileName, 'photo.png');
      final att = controller.attachments.single;
      expect(att.name, 'photo.jpg');
      expect(att.mimeType, 'image/jpeg');
      expect(att.size, 512);
      expect(att.originalLocalPath, startsWith('draft_attachments/'));
      await pumpFrames(tester);
      expect(compressedFile.existsSync(), isFalse);

      final second = await writeTempFile(
        tempDir,
        'fallback.png',
        List<int>.filled(1024, 8),
      );
      compressor.resultBuilder = null;
      picker.images = <PickedAttachment>[
        PickedAttachment(
          path: second.path,
          name: 'fallback.png',
          mimeType: 'image/png',
        ),
      ];
      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await _pumpUntil(tester, () => controller.attachments.length == 2);
      expect(compressor.calls, hasLength(2));
      final fallbackAtt = controller.attachments.firstWhere(
        (a) => a.name == 'fallback.png',
      );
      expect(fallbackAtt.mimeType, 'image/png');
      expect(fallbackAtt.size, 1024);
    });

    testBar('一次选 12 张图片仅加入 9 张并弹出 SnackBar 提示', (tester) async {
      final files = <File>[];
      for (var i = 0; i < 12; i++) {
        files.add(
          await writeTempFile(tempDir, 'img_$i.png', List<int>.filled(128, i)),
        );
      }
      final picker = FakeImageSourcePicker()
        ..images = <PickedAttachment>[
          for (var i = 0; i < files.length; i++)
            PickedAttachment(
              path: files[i].path,
              name: 'img_$i.png',
              mimeType: 'image/png',
            ),
        ];
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            imagePicker: picker,
            imageCompressor: FakeComposerImageCompressor(),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await _pumpUntil(tester, () => controller.attachments.length == 9);
      await pumpFrames(tester);
      expect(controller.attachments, hasLength(9));
      final snack = find.byKey(const Key('composer-attach-snackbar-message'));
      expect(snack, findsOneWidget);
      expect(tester.widget<Text>(snack).data, contains('图片一次最多选择 9 张'));
    });

    testBar('一次选 22 个文件仅加入 20 个并提示总数上限', (tester) async {
      final files = <File>[];
      for (var i = 0; i < 22; i++) {
        files.add(
          await writeTempFile(tempDir, 'note_$i.txt', List<int>.filled(16, i)),
        );
      }
      final picker = FakeFilePickerAdapter()
        ..files = <PickedAttachment>[
          for (var i = 0; i < files.length; i++)
            PickedAttachment(path: files[i].path, name: 'note_$i.txt'),
        ];
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            filePicker: picker,
            imageCompressor: FakeComposerImageCompressor(),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-file')));
      await _pumpUntil(tester, () => controller.attachments.length == 20);
      await pumpFrames(tester);
      expect(controller.attachments, hasLength(20));
      final snack = find.byKey(const Key('composer-attach-snackbar-message'));
      expect(snack, findsOneWidget);
      expect(tester.widget<Text>(snack).data, contains('最多同时添加 20 个附件'));
    });

    testBar('选择器异常显示友好失败提示，空结果静默不报错', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            imagePicker: ThrowingImageSourcePicker(),
            imageCompressor: FakeComposerImageCompressor(),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await pumpFrames(tester);
      expect(controller.attachments, isEmpty);
      final snack = find.byKey(const Key('composer-attach-snackbar-message'));
      expect(snack, findsOneWidget);
      expect(tester.widget<Text>(snack).data, contains('picker boom'));
    });
  });

  group('模型展示名优先', () {
    testBar('models 提供 label 时模型 pill 显示展示名而非 ID', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'k3.2-flash',
            currentThinking: 'high',
            models: const <ComposerModelOption>[
              ComposerModelOption(
                modelId: 'k3.2-flash',
                label: 'Kimi K3.2 Flash',
              ),
            ],
          ),
        ),
      );
      expect(find.text('Kimi K3.2 Flash · high'), findsOneWidget);
    });

    testBar('未匹配或 label 为空时回退模型 ID 短名，空模型显示选择提示', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'k3.2-flash',
            currentThinking: 'high',
            models: const <ComposerModelOption>[
              ComposerModelOption(modelId: 'k3.2-flash'),
            ],
          ),
        ),
      );
      expect(find.text('k3.2-flash · high'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'some/unknown-model',
            currentThinking: 'low',
            models: const <ComposerModelOption>[],
          ),
        ),
      );
      expect(find.text('unknown-model · low'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
          ),
        ),
      );
      expect(find.text('选择模型'), findsOneWidget);
    });
  });
}
