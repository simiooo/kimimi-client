import 'package:flutter/services.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

void main() {
  const sampleCode = 'void main() {\n  print("hi");\n}\n';

  FakePreviewApiClient buildSourceApi(String code, {int maxLineChars = 2000}) {
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => textManifest(
      kind: PreviewKind.source,
      textUrl: '/api/v1/preview/file?ticket=src',
      totalBytes: code.length,
      chunkSize: 1024,
      languageId: 'dart',
      maxLineChars: maxLineChars,
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(code, totalSize: code.length);
    return api;
  }

  testWidgets('源码行号渲染、合法跳行、越界钳制与 1.5s 高亮清除', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = buildSourceApi(sampleCode);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/main.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(tester.takeException(), isNull);

    expect(find.byKey(const ValueKey('preview-source-line-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-source-line-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-source-line-3')), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(find.text('2'), findsWidgets);
    expect(find.text('3'), findsWidgets);
    expect(find.byKey(const ValueKey('preview-language-chip')), findsOneWidget);
    expect(find.text('Dart'), findsOneWidget);

    final input = find.byKey(const ValueKey('preview-jump-line-input'));
    final button = find.byKey(const ValueKey('preview-jump-line-button'));

    await tester.enterText(input, '2');
    await tester.tap(button);
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightedLine, 2);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(controller.viewState!.highlightedLine, isNull);

    // 越界行号钳制到 [1, lineCount]。
    await tester.enterText(input, '999');
    await tester.tap(button);
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightedLine, 3);

    await tester.enterText(input, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightedLine, 1);

    // 非法输入不崩溃也不改变高亮。
    await tester.enterText(input, 'abc');
    await tester.tap(button);
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightedLine, 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('target.line 初始自动高亮指定行', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = buildSourceApi(sampleCode);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile(
        's1',
        'lib/main.dart',
        line: 2,
      ),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(controller.viewState!.highlightedLine, 2);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 2000));
  });

  testWidgets('换行开关/高亮开关切换与 limits.highlight_enabled 控制', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = buildSourceApi(sampleCode);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/main.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(controller.viewState!.wordWrap, isTrue);
    await tester.tap(
      find.byKey(const ValueKey('preview-source-word-wrap-toggle')),
    );
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.wordWrap, isFalse);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('preview-source-word-wrap-toggle')),
    );
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.wordWrap, isTrue);

    expect(controller.viewState!.highlightEnabled, isTrue);
    await tester.tap(
      find.byKey(const ValueKey('preview-source-highlight-toggle')),
    );
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightEnabled, isFalse);
    await tester.tap(
      find.byKey(const ValueKey('preview-source-highlight-toggle')),
    );
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.highlightEnabled, isTrue);
  });

  testWidgets('limits.highlight_enabled=false 时高亮开关禁用且默认关闭', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => textManifest(
      kind: PreviewKind.source,
      textUrl: '/api/v1/preview/file?ticket=src',
      totalBytes: sampleCode.length,
      languageId: 'dart',
      highlightEnabled: false,
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(sampleCode, totalSize: sampleCode.length);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/main.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(controller.viewState!.highlightEnabled, isFalse);
    final toggle = tester.widget<TextButton>(
      find.byKey(const ValueKey('preview-source-highlight-toggle')),
    );
    expect(toggle.onPressed, isNull);
    expect(find.text('高亮 关'), findsOneWidget);
  });

  testWidgets('超长行截断提示与「展开该行/收起该行」', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final longLine = 'a' * 100;
    final code = '$longLine\nshort\n';
    final api = buildSourceApi(code, maxLineChars: 40);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/long.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('preview-long-line-notice-1')),
      findsOneWidget,
    );
    expect(find.textContaining('此行过长已截断'), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-expand-line-1')), findsOneWidget);
    expect(find.text('展开该行'), findsOneWidget);
    expect(controller.viewState!.expandedLongLines.contains(1), isFalse);

    await tester.tap(find.byKey(const ValueKey('preview-expand-line-1')));
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.expandedLongLines.contains(1), isTrue);
    expect(find.text('收起该行'), findsOneWidget);
    expect(find.textContaining('长行已展开'), findsOneWidget);
    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    expect(
      richTexts.any((r) => r.text.toPlainText().contains(longLine)),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('preview-expand-line-1')));
    await pumpPreviewFrames(tester);
    expect(controller.viewState!.expandedLongLines.contains(1), isFalse);
  });

  testWidgets('复制全部已加载文本调用 Clipboard', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    String? clipboardText;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map) {
          clipboardText = args['text'] as String?;
        }
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final api = buildSourceApi(sampleCode);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/main.dart'),
      api: api,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    await tester.tap(find.byKey(const ValueKey('preview-copy-all-button')));
    await pumpPreviewFrames(tester);
    expect(clipboardText, sampleCode);
  });

  testWidgets('manifest 错误显示中文原因与重试；重试成功后显示源码', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      if (callIndex == 0) {
        throw Exception('网络连接中断');
      }
      return textManifest(
        kind: PreviewKind.source,
        textUrl: '/api/v1/preview/file?ticket=src',
        totalBytes: sampleCode.length,
        languageId: 'dart',
      );
    };
    api.onFetch = (call, callIndex) async =>
        bytesResult(sampleCode, totalSize: sampleCode.length);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/main.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(find.byKey(const ValueKey('preview-error-view')), findsOneWidget);
    expect(find.textContaining('网络连接中断'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-error-retry-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('preview-error-retry-button')));
    await pumpPreviewFrames(tester, frames: 15);
    expect(api.manifestCalls, 2);
    expect(find.byKey(const ValueKey('preview-source-line-1')), findsOneWidget);
  });

  testWidgets('manifest 403/42007 映射为无权限中文提示', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      throw GatewayApiException(
        ApiError.fromEnvelope(
          code: 42007,
          msg: 'forbidden',
          httpStatus: 403,
          details: const <String, dynamic>{
            'reason': 'PATH_FORBIDDEN_BY_POLICY',
          },
        ),
      );
    };
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'secret.md'),
      api: api,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(find.byKey(const ValueKey('preview-error-view')), findsOneWidget);
    expect(find.text('无权限预览此文件或路径不在白名单内'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-error-retry-button')),
      findsOneWidget,
    );
  });
}
