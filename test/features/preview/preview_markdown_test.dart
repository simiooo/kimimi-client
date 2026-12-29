import 'package:flutter_test/flutter_test.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

void main() {
  testWidgets('Markdown 渲染/源码切换，相对图片按主文件目录解析并显示', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final mdText = '# Title\n\n![](images/a.png)\n';
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      if (target.kind == PreviewKind.image) {
        return imageManifest(
          url: '/api/v1/preview/file?ticket=img',
          width: 12,
          height: 12,
        );
      }
      return textManifest(
        textUrl: '/api/v1/preview/file?ticket=md',
        totalBytes: mdText.length,
        chunkSize: 1024,
      );
    };
    api.onFetch = (call, callIndex) async {
      if (call.url.contains('ticket=md')) {
        return bytesResult(mdText, totalSize: mdText.length);
      }
      expect(call.url, contains('ticket=img'));
      return rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);
    };

    final target = PreviewTargets.forSessionFile('s1', 'docs/guide.md');
    final controller = PreviewSessionController(
      initialTarget: target,
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 20);

    expect(tester.takeException(), isNull);
    expect(find.byType(GptMarkdown), findsWidgets);
    expect(
      find.byKey(const ValueKey('preview-markdown-rendered-tab')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('preview-markdown-source-tab')),
      findsOneWidget,
    );

    // 相对图片使用主文件目录解析后的 image target 调 manifest。
    expect(api.manifestCalls, 2);
    final imageRequest = api.manifestTargets.last;
    expect(imageRequest.kind, PreviewKind.image);
    expect(imageRequest.source.kind, PreviewSourceKind.sessionPath);
    expect(imageRequest.source.sessionId, 's1');
    expect(imageRequest.source.path, 'docs/images/a.png');
    expect(
      find.byKey(
        const ValueKey('preview-markdown-image-bytes-docs/images/a.png'),
      ),
      findsOneWidget,
    );

    // 切到源码模式。
    await tester.tap(find.byKey(const ValueKey('preview-markdown-source-tab')));
    await pumpPreviewFrames(tester);
    expect(find.byKey(const ValueKey('preview-language-chip')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-source-line-1')), findsOneWidget);
    expect(controller.viewState!.markdownMode, PreviewMarkdownMode.source);

    // 切回渲染模式。
    await tester.tap(
      find.byKey(const ValueKey('preview-markdown-rendered-tab')),
    );
    await pumpPreviewFrames(tester);
    expect(find.byType(GptMarkdown), findsWidgets);
    expect(controller.viewState!.markdownMode, PreviewMarkdownMode.rendered);
  });

  testWidgets('.mdx 含 script/JSX 只当文本渲染，不执行任何回调', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    const mdx =
        '# MDX Doc\n\n<script>window.hacked = true</script>\n\n'
        '<MyComponent foo={1} />\n\n[external](https://example.com/page)\n';
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      return textManifest(
        textUrl: '/api/v1/preview/file?ticket=mdx',
        totalBytes: mdx.length,
        chunkSize: 4096,
      );
    };
    api.onFetch = (call, callIndex) async =>
        bytesResult(mdx, totalSize: mdx.length);

    final openedExternal = <String>[];
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/page.mdx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(
        CodexPreviewSidebar(
          controller: controller,
          onOpenExternalUrl: openedExternal.add,
        ),
      ),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(tester.takeException(), isNull);
    expect(find.byType(GptMarkdown), findsWidgets);
    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    final allText = richTexts.map((r) => r.text.toPlainText()).join('\n');
    expect(allText.contains('<script>'), isTrue);
    expect(allText.contains('<MyComponent'), isTrue);
    expect(openedExternal, isEmpty);

    // 只有显式点击外链才交给外部打开回调；javascript: 被忽略。
    final markdownWidget = tester.widget<GptMarkdown>(
      find.byType(GptMarkdown).first,
    );
    markdownWidget.onLinkTap?.call('https://example.com/page', 'external');
    expect(openedExternal, <String>['https://example.com/page']);
    markdownWidget.onLinkTap?.call('javascript:alert(1)', 'bad');
    expect(openedExternal, <String>['https://example.com/page']);
  });

  testWidgets('截断提示显示且「加载更多」按偏移发 Range 追加文本', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final firstChunk = '# Big\n${'x' * (1024 - 6)}';
    final secondChunk = 'MORE\n${'y' * (1024 - 5)}';
    expect(firstChunk.length, 1024);
    expect(secondChunk.length, 1024);

    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      return textManifest(
        textUrl: '/api/v1/preview/file?ticket=md',
        chunkSize: 1024,
        totalBytes: 4096,
        loadedBytesCap: 1024,
        truncatedByCap: true,
        etag: '"big-etag"',
      );
    };
    api.onFetch = (call, callIndex) async {
      if (callIndex == 0) {
        expect(call.rangeStart, 0);
        expect(call.rangeEnd, 1023);
        return bytesResult(
          firstChunk,
          statusCode: 206,
          totalSize: 4096,
          contentRange: 'bytes 0-1023/4096',
        );
      }
      expect(call.rangeStart, 1024);
      expect(call.rangeEnd, 2047);
      return bytesResult(
        secondChunk,
        statusCode: 206,
        totalSize: 4096,
        contentRange: 'bytes 1024-2047/4096',
      );
    };

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/big.md'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('preview-truncation-banner')),
      findsOneWidget,
    );
    expect(find.textContaining('文件过大，仅显示前'), findsOneWidget);
    expect(find.textContaining('已加载 1.0 KB / 4.0 KB'), findsWidgets);
    expect(
      find.byKey(const ValueKey('preview-load-more-button')),
      findsOneWidget,
    );

    final button = find.byKey(const ValueKey('preview-load-more-button'));
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await pumpPreviewFrames(tester, frames: 15);

    expect(api.fetchCallsCount, 2);
    expect(controller.viewState!.loadedBytes, 2048);
    expect(controller.viewState!.text, contains('MORE'));
    expect(find.textContaining('已加载 2.0 KB / 4.0 KB'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空文件显示占位不报错', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async =>
        textManifest(size: 0, totalBytes: 0, chunkSize: 1024);
    api.onFetch = (call, callIndex) async => bytesResult('', totalSize: 0);

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/empty.md'),
      api: api,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester);
    expect(find.byKey(const ValueKey('preview-empty-file')), findsOneWidget);
    expect(find.text('空文件（0 B）'), findsOneWidget);
    expect(api.fetchCallsCount, 0);
  });
}
