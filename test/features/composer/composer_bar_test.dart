import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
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

Finder get _textField => find.byKey(const Key('composer-text-field'));

String _textValue(WidgetTester tester) {
  final field = tester.widget<TextField>(_textField);
  return field.controller?.text ?? '';
}

bool _sendEnabled(WidgetTester tester) {
  final button = tester.widget<IconButton>(
    find.byKey(const Key('composer-send-button')),
  );
  return button.onPressed != null;
}

void main() {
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
      tempDir = Directory.systemTemp.createTempSync('composer_bar_test_');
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

  group('发送流程与防连点', () {
    testBar('同步防连点闩锁：连续 tap 两次只调用一次 handler', (tester) async {
      final handler = FakeSubmitHandler()
        ..gate = Completer<ComposerSubmitResult>();
      await tester.pumpWidget(
        _wrap(ComposerBar(draftController: controller, onSubmit: handler.call)),
      );
      await tester.enterText(_textField, 'hello');
      await tester.pump();
      expect(controller.displayText, 'hello');

      await tester.tap(find.byKey(const Key('composer-send-button')));
      await tester.tap(find.byKey(const Key('composer-send-button')));
      await tester.pump();
      expect(handler.requests, hasLength(1));

      handler.gate!.complete(ComposerSubmitResult.success());
      await pumpFrames(tester);
      expect(_textValue(tester), isEmpty);
      expect(controller.displayText, isEmpty);
    });

    testBar('发送失败保留草稿、显示错误条与重试（同一 promptId）+ 保存草稿并关闭', (tester) async {
      final handler = FakeSubmitHandler()
        ..results.addAll(<ComposerSubmitResult Function()>[
          () => ComposerSubmitResult.failure('网络断开'),
          () => ComposerSubmitResult.success(),
        ]);
      var saveAndClose = 0;
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: handler.call,
            onSaveAndClose: () => saveAndClose++,
          ),
        ),
      );
      await tester.enterText(_textField, '失败重试的草稿');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send-button')));
      await pumpFrames(tester);

      expect(handler.requests, hasLength(1));
      final firstPromptId = handler.requests.first.promptId;
      expect(find.byKey(const Key('composer-send-error')), findsOneWidget);
      expect(find.text('网络断开'), findsOneWidget);
      expect(find.text('草稿已自动保存'), findsOneWidget);
      expect(_textValue(tester), '失败重试的草稿');

      await tester.tap(find.byKey(const Key('composer-save-close-button')));
      await tester.pump();
      expect(saveAndClose, 1);

      await tester.tap(find.byKey(const Key('composer-retry-send-button')));
      await pumpFrames(tester);
      expect(handler.requests, hasLength(2));
      expect(handler.requests[1].promptId, firstPromptId);
      expect(find.byKey(const Key('composer-send-error')), findsNothing);
      expect(_textValue(tester), isEmpty);
    });

    testBar('内置命令 compact 走 onBuiltinAction 而非 onSubmit，参数写入 command_state', (
      tester,
    ) async {
      await controller.load();
      final submitHandler = FakeSubmitHandler();
      final builtinCalls =
          <({String action, String arg, ComposerSubmitRequest request})>[];
      final barKey = GlobalKey<ComposerBarState>();
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            key: barKey,
            draftController: controller,
            onSubmit: submitHandler.call,
            onBuiltinAction: (action, arg, request) async {
              builtinCalls.add((action: action, arg: arg, request: request));
              return ComposerSubmitResult.success();
            },
          ),
        ),
      );
      unawaited(barKey.currentState!.openCommandPicker());
      await pumpFrames(tester);
      expect(find.byKey(const Key('command-item-compact')), findsOneWidget);
      await tester.tap(find.byKey(const Key('command-item-compact')));
      await pumpFrames(tester);
      expect(controller.commandState.isBuiltinActionMode, isTrue);
      expect(controller.commandState.builtinAction, 'compact');
      expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('composer-command-arg-field')),
        '保留数据库迁移',
      );
      await tester.pump();
      expect(controller.commandState.builtinActionDraftArg, '保留数据库迁移');

      await tester.tap(find.byKey(const Key('composer-send-button')));
      await pumpFrames(tester);
      expect(submitHandler.requests, isEmpty);
      expect(builtinCalls, hasLength(1));
      expect(builtinCalls.single.action, 'compact');
      expect(builtinCalls.single.arg, '保留数据库迁移');
      expect(builtinCalls.single.request.commandAction?.action, 'compact');
      expect(controller.commandState.mode, ComposerCommandModes.normal);
    });

    testBar('运行中显示停止按钮并保留按 delivery 发送的发送按钮', (tester) async {
      final handler = FakeSubmitHandler();
      var stopCalls = 0;
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: handler.call,
            isSessionBusy: true,
            onStop: () => stopCalls++,
          ),
        ),
      );
      expect(find.byKey(const Key('composer-stop-button')), findsOneWidget);
      expect(find.byKey(const Key('composer-send-button')), findsNothing);
      expect(find.text('选择模型'), findsOneWidget);
      await tester.tap(find.byKey(const Key('composer-stop-button')));
      await tester.pump();
      expect(stopCalls, 1);

      await tester.enterText(_textField, '排队消息');
      await tester.pump();
      expect(find.byKey(const Key('composer-stop-button')), findsNothing);
      await tester.tap(find.byKey(const Key('composer-send-button')));
      await pumpFrames(tester);
      expect(handler.requests, hasLength(1));
      expect(handler.requests.single.delivery, RunningSendMode.queue);
    });
  });

  group('Mention 面板与胶囊', () {
    testBar('四 Tab 切换与搜索选择插入 mention chip，退格整体删除 chip', (tester) async {
      final dataSource = FakeMentionDataSource();
      final barKey = GlobalKey<ComposerBarState>();
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            key: barKey,
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            mentionDataSource: dataSource,
          ),
        ),
      );
      unawaited(barKey.currentState!.openMentionPicker());
      await pumpFrames(tester);
      expect(find.byKey(const Key('mention-search-field')), findsOneWidget);
      for (final tab in ['file', 'folder', 'skill', 'session']) {
        expect(find.byKey(Key('mention-tab-$tab')), findsOneWidget);
      }
      expect(find.text('login.ts'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mention-tab-folder')));
      await pumpFrames(tester);
      expect(find.text('auth'), findsOneWidget);
      expect(find.text('login.ts'), findsNothing);

      await tester.tap(find.byKey(const Key('mention-tab-skill')));
      await pumpFrames(tester);
      expect(find.text('review'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mention-tab-session')));
      await pumpFrames(tester);
      expect(find.text('登录重构'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mention-tab-file')));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('mention-search-field')),
        'log',
      );
      await pumpFrames(tester, frames: 8);
      expect(find.text('login.ts'), findsOneWidget);
      expect(find.text('main.dart'), findsNothing);
      expect(
        dataSource.queries.any((q) => q.kind == 'file' && q.query == 'log'),
        isTrue,
      );

      await tester.tap(find.byKey(const Key('mention-candidate-0')));
      await pumpFrames(tester);
      expect(controller.displayText, '@login.ts');
      expect(controller.wireText, contains('[login.ts](src/auth/login.ts)'));
      expect(_textValue(tester), '@login.ts');

      // 退格删除 token 末尾一个字符 → 整颗 chip 原子删除。
      await tester.enterText(_textField, '@login.t');
      await tester.pump();
      expect(controller.displayText, isEmpty);
      expect(controller.wireText, isEmpty);
      expect(_textValue(tester), isEmpty);

      // 键入 '@' 自动弹出 mention 面板，选中后触发器 @ 被替换为 token。
      await tester.enterText(_textField, '@');
      await tester.pump();
      await pumpFrames(tester);
      expect(find.byKey(const Key('mention-search-field')), findsOneWidget);
      await tester.tap(find.byKey(const Key('mention-candidate-0')));
      await pumpFrames(tester);
      expect(controller.displayText, '@login.ts');
      expect(controller.wireText, contains('[login.ts](src/auth/login.ts)'));
    });

    testBar('MentionTextEditingController.buildTextSpan 给 token 与远端选区着色', (
      tester,
    ) async {
      final map = ComposerSourceMap.parse('看 [login.ts](src/auth/login.ts) hi');
      final textController = MentionTextEditingController(
        sourceMap: map,
        remotePresences: const <EditorPresence>[
          EditorPresence(
            userId: 'u2',
            name: 'Bob',
            colorValue: 0xFF1783FF,
            selectionStart: 0,
            selectionEnd: 2,
          ),
        ],
      );
      addTearDown(textController.dispose);
      TextSpan? captured;
      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: Builder(
            builder: (context) {
              captured = textController.buildTextSpan(
                context: context,
                style: const TextStyle(fontSize: 14),
                withComposing: false,
              );
              return const SizedBox();
            },
          ),
        ),
      );
      final children = captured!.children!.whereType<TextSpan>().toList();
      final tokenSpan = children.firstWhere(
        (span) => (span.text ?? '').contains('@login.ts'),
      );
      expect(tokenSpan.style?.backgroundColor, isNull);
      expect(
        tokenSpan.style?.color,
        kimiLinkColor(tester.element(find.byType(SizedBox))),
      );
      final remoteSpan = children.firstWhere((span) => span.text == '看 ');
      expect(remoteSpan.style?.backgroundColor, isNotNull);

      textController.value = TextEditingValue(
        text: map.displayText,
        selection: const TextSelection.collapsed(offset: 0),
        composing: const TextRange(start: 0, end: 1),
      );
      await tester.pump();
      final composingSpan = textController.buildTextSpan(
        context: tester.element(find.byType(SizedBox)),
        style: const TextStyle(fontSize: 14),
        withComposing: true,
      );
      final composingChildren = composingSpan.children!
          .whereType<TextSpan>()
          .toList();
      expect(
        composingChildren.any(
          (span) => span.style?.decoration == TextDecoration.underline,
        ),
        isTrue,
      );
    });
  });

  group('附件横滑条、编辑与预览', () {
    testBar('选图/选文件复制私有目录、进度/失败重传、图片编辑母本不变、大图预览 InteractiveViewer', (
      tester,
    ) async {
      final sourceImage = await writeTempFile(
        tempDir,
        'album.png',
        kTinyPngBytes,
      );
      final sourceText = await writeTempFile(
        tempDir,
        'note.txt',
        utf8.encode('hello note'),
      );
      final editedImage = await writeTempFile(
        tempDir,
        'album_edited.png',
        kTinyPngBytes,
      );
      final imagePicker = FakeImageSourcePicker()
        ..images = <PickedAttachment>[
          PickedAttachment(path: sourceImage.path, name: 'album.png'),
        ];
      final filePicker = FakeFilePickerAdapter()
        ..files = <PickedAttachment>[
          PickedAttachment(path: sourceText.path, name: 'note.txt'),
        ];
      final retried = <String>[];
      String? editedSourcePath;
      final barKey = GlobalKey<ComposerBarState>();
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            key: barKey,
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            imagePicker: imagePicker,
            filePicker: filePicker,
            onRetryUploadAttachment: retried.add,
            imageEditorLauncher: (path) async {
              editedSourcePath = path;
              return editedImage.path;
            },
          ),
        ),
      );

      expect(find.byKey(const Key('composer-add-button')), findsOneWidget);
      unawaited(barKey.currentState!.openAddSheet());
      await pumpFrames(tester);
      expect(find.byKey(const Key('composer-add-gallery')), findsOneWidget);
      await tester.tap(find.byKey(const Key('composer-add-gallery')));
      await pumpFrames(tester);
      expect(imagePicker.calls, 1);
      expect(imagePicker.lastFromCamera, isFalse);
      expect(controller.attachments, hasLength(1));
      final att = controller.attachments.single;
      expect(att.isImage, isTrue);
      expect(att.originalLocalPath, startsWith('draft_attachments/'));
      final privateFile = await fileStore.resolveFile(att.originalLocalPath);
      expect(privateFile.existsSync(), isTrue);

      expect(
        find.byKey(const Key('composer-attachment-strip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('composer-attachment-pending-hint')),
        findsNothing,
      );
      expect(_sendEnabled(tester), isFalse);

      // 上传中在附件卡片处显示 loading 遮罩与进度条，无全局提示文案。
      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'uploading',
        progress: 0.5,
      );
      await tester.pump();
      expect(
        find.byKey(Key('attachment-loading-overlay-${att.attId}')),
        findsOneWidget,
      );
      expect(
        find.byKey(Key('attachment-progress-${att.attId}')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('composer-attachment-pending-hint')),
        findsNothing,
      );

      // 上传失败显示错误与重传按钮。
      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'failed',
        errorMessage: 'network down',
      );
      await tester.pump();
      expect(find.byKey(Key('attachment-retry-${att.attId}')), findsOneWidget);
      await tester.tap(find.byKey(Key('attachment-retry-${att.attId}')));
      await pumpFrames(tester);
      expect(retried, <String>[att.attId]);
      expect(
        controller.attachments.single.uploadState,
        AttachmentUploadStates.failed,
      );

      // 上传完成 -> loading 消失且可发送。
      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'ready',
        upstreamFileId: 'file_1',
      );
      await tester.pump();
      expect(
        find.byKey(Key('attachment-loading-overlay-${att.attId}')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('composer-attachment-pending-hint')),
        findsNothing,
      );
      expect(_sendEnabled(tester), isTrue);

      // 通过文件选择器添加文本附件。
      await tester.tap(find.byKey(const Key('composer-add-button')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('composer-add-file')));
      await pumpFrames(tester);
      expect(filePicker.calls, 1);
      expect(controller.attachments, hasLength(2));
      expect(find.text('note.txt'), findsOneWidget);

      // 点击图片缩略图打开内部大图查看器（InteractiveViewer），在查看器内完成编辑与恢复。
      final originalBytes = privateFile.readAsBytesSync();
      await tester.tap(find.byKey(Key('attachment-card-${att.attId}')));
      await pumpFrames(tester, frames: 12);
      expect(find.byType(InteractiveViewer), findsWidgets);
      expect(find.byKey(const Key('attachment-preview-viewer')), findsWidgets);
      expect(find.byKey(const Key('attachment-preview-close')), findsOneWidget);

      await tester.tap(find.byKey(Key('attachment-edit-${att.attId}')));
      await pumpFrames(tester, frames: 20);
      expect(editedSourcePath, privateFile.path);
      final editedAttachment = controller.attachments.firstWhere(
        (a) => a.attId == att.attId,
      );
      expect(editedAttachment.hasEditedImage, isTrue);
      expect(editedAttachment.editedLocalPath, isNotNull);
      expect(privateFile.readAsBytesSync(), originalBytes);
      expect(
        find.byKey(Key('attachment-restore-${att.attId}')),
        findsOneWidget,
      );

      // 查看器内还原原图后关闭查看器。
      await tester.tap(find.byKey(Key('attachment-restore-${att.attId}')));
      await pumpFrames(tester, frames: 20);
      expect(
        controller.attachments
            .firstWhere((a) => a.attId == att.attId)
            .hasEditedImage,
        isFalse,
      );

      await tester.tap(find.byKey(const Key('attachment-preview-close')));
      await pumpFrames(tester, frames: 15);
      expect(find.byType(InteractiveViewer), findsNothing);
    });
  });

  group('在线成员、模型/思考与发送方式', () {
    testBar('在线头像条与成员面板展示名字、绿点与正在编辑状态', (tester) async {
      const presences = <EditorPresence>[
        EditorPresence(
          userId: 'u1',
          name: '张三',
          colorValue: 0xFF1783FF,
          isTyping: true,
        ),
        EditorPresence(userId: 'u2', name: '李四', colorValue: 0xFF0E9F6E),
        EditorPresence(userId: 'u3', name: '王五', colorValue: 0xFFD97706),
        EditorPresence(userId: 'u4', name: '赵六', colorValue: 0xFFE11D48),
      ];
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            onlineEditors: presences,
          ),
        ),
      );
      expect(find.byKey(const Key('composer-online-editors')), findsOneWidget);
      expect(find.byKey(const Key('composer-online-avatar-0')), findsOneWidget);
      expect(find.byKey(const Key('composer-online-avatar-2')), findsOneWidget);
      expect(find.byKey(const Key('composer-online-avatar-3')), findsNothing);
      expect(find.byKey(const Key('composer-online-more')), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('composer-online-editors')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('online-editors-title')), findsOneWidget);
      for (final p in presences) {
        expect(find.byKey(Key('online-editor-${p.userId}')), findsOneWidget);
      }
      expect(find.text('正在编辑…'), findsOneWidget);
      expect(find.text('空闲'), findsNWidgets(3));
    });

    testBar('模型/思考 pill 选择回调与发送方式 queue→steer 切换持久化', (tester) async {
      ModelThinkingSelection? selected;
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'kimi/K3.2',
            currentThinking: 'high',
            models: const <ComposerModelOption>[
              ComposerModelOption(modelId: 'kimi/K3.2', label: 'K3.2'),
              ComposerModelOption(modelId: 'kimi/K4', label: 'K4'),
            ],
            onModelThinkingChanged: (selection) => selected = selection,
          ),
        ),
      );
      expect(find.text('K3.2 · high'), findsOneWidget);
      await tester.tap(find.byKey(const Key('composer-model-pill')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('model-search-field')), findsOneWidget);
      expect(find.text('最近使用'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-option-kimi/K4')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('model-thinking-row')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('thinking-option-medium')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('model-thinking-confirm')));
      await pumpFrames(tester);
      expect(selected?.modelId, 'kimi/K4');
      expect(selected?.thinking, 'medium');
      expect(find.text('K4 · medium'), findsOneWidget);
      expect(controller.selectedModel, 'kimi/K4');
      expect(controller.selectedThinking, 'medium');
      await controller.flush();

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await controller.awaitPersistence();

      controller = ComposerDraftController(
        scope: sessionScope(),
        database: db,
        fileStore: fileStore,
      );
      await controller.load();
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'kimi/K3.2',
            currentThinking: 'high',
            models: const <ComposerModelOption>[
              ComposerModelOption(modelId: 'kimi/K3.2', label: 'K3.2'),
              ComposerModelOption(modelId: 'kimi/K4', label: 'K4'),
            ],
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('K4 · medium'), findsOneWidget);

      await tester.enterText(_textField, '待发送');
      await tester.pump();
      await tester.longPress(find.byKey(const Key('composer-send-button')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('send-mode-queue')), findsOneWidget);
      expect(find.byKey(const Key('send-mode-steer')), findsOneWidget);
      await tester.tap(find.byKey(const Key('send-mode-steer')));
      await pumpFrames(tester);
      expect(controller.sendMode, RunningSendMode.steer);
    });
  });

  group('多尺寸布局无 overflow', () {
    testBar('手机 390×844 与平板 1400×1000 渲染正常', (tester) async {
      controller.applyDisplayEdit(
        '这是一段比较长的测试草稿内容，用于验证窄屏输入框、附件条与命令胶囊不会发生布局溢出。',
        baseOffset: 10,
      );
      controller.selectSkill(
        name: 'review',
        path: 'skills/review',
        args: 'src/auth',
      );
      final source = await writeTempFile(tempDir, 'layout.png', kTinyPngBytes);
      final att = (await controller.addAttachmentFromPath(source.path))!;
      await controller.updateAttachmentUploadState(
        attId: att.attId,
        state: 'ready',
        upstreamFileId: 'file_layout',
      );
      const presences = <EditorPresence>[
        EditorPresence(userId: 'u1', name: '张三', colorValue: 0xFF1783FF),
        EditorPresence(userId: 'u2', name: '李四', colorValue: 0xFF0E9F6E),
        EditorPresence(userId: 'u3', name: '王五', colorValue: 0xFFD97706),
        EditorPresence(userId: 'u4', name: '赵六', colorValue: 0xFFE11D48),
      ];

      for (final size in const <Size>[Size(390, 844), Size(1400, 1000)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          _wrap(
            ComposerBar(
              draftController: controller,
              onSubmit: FakeSubmitHandler().call,
              isSessionBusy: true,
              onStop: () {},
              currentModel: 'kimi/K3.2',
              currentThinking: 'high',
              models: const <ComposerModelOption>[
                ComposerModelOption(modelId: 'kimi/K3.2'),
              ],
              onlineEditors: presences,
            ),
          ),
        );
        await pumpFrames(tester, frames: 4);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('ComposerWidget 集成', () {
    testBar('通过 Registry 加载持久化草稿并在 dispose 时 flush 回库', (tester) async {
      final scope = sessionScope(sessionId: 'sess-widget');
      final seeder = ComposerDraftController(
        scope: scope,
        database: db,
        fileStore: fileStore,
        throttle: const Duration(milliseconds: 5),
      );
      await seeder.load();
      seeder.applyDisplayEdit('已有草稿', baseOffset: 2);
      await seeder.flush();
      seeder.dispose();
      await seeder.awaitPersistence();

      ComposerDraftController? created;
      final registry = ComposerDraftRegistry(
        database: db,
        graceDuration: const Duration(milliseconds: 20),
        controllerFactory: (s, d) {
          final c = ComposerDraftController(
            scope: s,
            database: d,
            fileStore: fileStore,
            throttle: const Duration(milliseconds: 5),
          );
          created = c;
          return c;
        },
      );
      final handler = FakeSubmitHandler();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KimiTheme.light(),
            home: Scaffold(
              body: ComposerWidget(
                scope: scope,
                registry: registry,
                onSubmit: handler.call,
              ),
            ),
          ),
        ),
      );
      await pumpFrames(tester, frames: 8);
      expect(created, isNotNull);
      expect(_textValue(tester), '已有草稿');

      await tester.enterText(_textField, '修改后的草稿');
      await tester.pump();
      expect(created!.displayText, '修改后的草稿');

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        ),
      );
      await pumpFrames(
        tester,
        frames: 6,
        step: const Duration(milliseconds: 20),
      );
      await tester.runAsync(() async {
        await created!.awaitPersistence();
        final restored = ComposerDraftController(
          scope: scope,
          database: db,
          fileStore: fileStore,
        );
        await restored.load();
        expect(restored.displayText, '修改后的草稿');
        restored.dispose();
        await restored.awaitPersistence();
      });
      expect(created!.isDisposed, isTrue);
      registry.dispose();
    });
  });
  group('斜杠命令互斥与流式命令栏', () {
    testBar('已选技能时拒绝内置命令且不清空技能；已选内置命令时拒绝技能', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
          ),
        ),
      );
      expect(
        controller.trySelectSkill(name: 'review', path: 'skills/review'),
        isTrue,
      );
      expect(controller.commandState.selectedSkills.single.name, 'review');
      expect(
        controller.rejectionForBuiltinAction('compact'),
        ComposerCommandRejection.builtinBlockedBySkills,
      );
      expect(
        controller.trySelectBuiltinAction(
          'compact',
          displayLabel: '/compact',
          draftArg: '',
        ),
        isFalse,
      );
      expect(controller.commandState.isSkillMode, isTrue);
      expect(controller.commandState.selectedSkills.single.name, 'review');
      expect(controller.commandState.builtinAction, isNull);

      controller.clearCommandState();
      expect(
        controller.trySelectBuiltinAction(
          'compact',
          displayLabel: '/compact',
          draftArg: '',
        ),
        isTrue,
      );
      expect(
        controller.rejectionForSkill(name: 'review', path: 'skills/review'),
        ComposerCommandRejection.skillBlockedByBuiltin,
      );
      expect(
        controller.trySelectSkill(name: 'review', path: 'skills/review'),
        isFalse,
      );
      expect(controller.commandState.builtinAction, 'compact');
      expect(controller.commandState.selectedSkills, isEmpty);

      expect(
        controller.trySelectBuiltinAction(
          'goal',
          displayLabel: '/goal',
          draftArg: '',
        ),
        isFalse,
      );
      expect(controller.commandState.builtinAction, 'compact');
      expect(
        controller.trySelectBuiltinAction(
          'compact',
          displayLabel: '/compact',
          draftArg: '',
        ),
        isTrue,
      );
    });

    testBar('命令栏 Wrap 流式排列多技能并保留参数输入框与移除交互', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
          ),
        ),
      );
      expect(
        controller.trySelectSkill(name: 'review', path: 'skills/review'),
        isTrue,
      );
      expect(
        controller.trySelectSkill(name: 'explain', path: 'skills/explain'),
        isTrue,
      );
      await tester.pump();
      final wrapFinder = find.byKey(const Key('composer-command-chips'));
      expect(tester.widget(wrapFinder), isA<Wrap>());
      final wrap = tester.widget<Wrap>(wrapFinder);
      expect(wrap.spacing, 8);
      expect(wrap.runSpacing, 6);
      expect(
        find.byKey(const Key('composer-skill-chip-review')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('composer-skill-chip-explain')),
        findsOneWidget,
      );
      expect(
        controller.trySelectSkill(name: 'review', path: 'skills/review'),
        isFalse,
      );
      expect(controller.commandState.selectedSkills, hasLength(2));

      await tester.tap(find.byKey(const Key('composer-skill-chip-review')));
      await tester.pump();
      expect(
        controller.commandState.selectedSkills.map((skill) => skill.name),
        ['explain'],
      );

      await tester.tap(find.byKey(const Key('composer-command-clear')));
      await tester.pump();
      expect(controller.commandState.isActive, isFalse);
      expect(
        controller.trySelectBuiltinAction(
          'compact',
          displayLabel: '/compact',
          draftArg: '',
        ),
        isTrue,
      );
      await tester.pump();
      expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);
      expect(
        find.byKey(const Key('composer-command-arg-field')),
        findsOneWidget,
      );
    });
  });
  group('Muse 输入组第一层', () {
    testBar('第一层仅保留模型信息/上下文指示器/发送按钮，多行输入与 command 蓝色文字', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ComposerBar(
            draftController: controller,
            onSubmit: FakeSubmitHandler().call,
            currentModel: 'kimi/K3.2',
            currentThinking: 'high',
            contextIndicator: const Text('ctx', key: Key('context-usage-ring')),
          ),
        ),
      );
      expect(find.byKey(const Key('composer-model-pill')), findsOneWidget);
      expect(find.byKey(const Key('context-usage-ring')), findsOneWidget);
      expect(find.byKey(const Key('composer-send-button')), findsOneWidget);
      expect(find.byKey(const Key('composer-add-button')), findsOneWidget);
      expect(find.byKey(const Key('composer-mention-button')), findsNothing);
      expect(find.byKey(const Key('composer-command-button')), findsNothing);
      expect(find.byKey(const Key('composer-send-mode-button')), findsNothing);

      final field = tester.widget<TextField>(_textField);
      expect(field.minLines, 3);
      expect(field.maxLines, 8);
      expect(field.decoration?.filled, isFalse);
      expect(field.decoration?.border, InputBorder.none);

      controller.selectBuiltinAction(
        'compact',
        displayLabel: '/compact',
        draftArg: '',
      );
      await tester.pump();
      final chipFinder = find.byKey(const Key('composer-command-chip'));
      final chip = tester.widget<Text>(chipFinder);
      expect(chip.style?.color, kimiLinkColor(tester.element(chipFinder)));
      expect(
        find.byKey(const Key('composer-command-arg-field')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('composer-command-clear')), findsOneWidget);
    });
  });
}
