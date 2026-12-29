import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

void main() {
  testWidgets('手机 390×844 与平板 1400×1000 渲染无 RenderFlex overflow', (
    tester,
  ) async {
    final api = FakePreviewApiClient();
    final longName =
        'very_long_document_name_for_layout_overflow_check_测试文档_1234567890.md';
    const code = '# Title\n\nSome markdown content\n';
    api.onManifest = (target, callIndex) async => textManifest(
      textUrl: '/api/v1/preview/file?ticket=md',
      totalBytes: code.length,
      chunkSize: 1024,
      languageId: 'dart',
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(code, totalSize: code.length);

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/$longName'),
      api: api,
    );
    addTearDown(controller.dispose);

    for (final size in <Size>[const Size(390, 844), const Size(1400, 1000)]) {
      setTestViewSize(tester, size);
      await tester.pumpWidget(
        wrapPreview(CodexPreviewSidebar(controller: controller)),
      );
      await pumpPreviewFrames(tester, frames: 15);
      expect(tester.takeException(), isNull, reason: 'size=$size');

      // 切到源码模式，确保工具栏在窄屏下也不溢出。
      await tester.tap(
        find.byKey(const ValueKey('preview-markdown-source-tab')),
      );
      await pumpPreviewFrames(tester, frames: 8);
      expect(tester.takeException(), isNull, reason: 'source size=$size');
    }
  });

  testWidgets('平板侧边栏拖拽左边缘调整宽度并限制在 [320, 720]', (tester) async {
    setTestViewSize(tester, const Size(1400, 1000));
    final api = FakePreviewApiClient();
    final code = 'hello\nworld\n';
    api.onManifest = (target, callIndex) async => textManifest(
      kind: PreviewKind.source,
      textUrl: '/api/v1/preview/file?ticket=src',
      totalBytes: code.length,
      languageId: 'dart',
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(code, totalSize: code.length);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/a.dart'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(
        Align(
          alignment: Alignment.centerRight,
          child: CodexPreviewSidebar(
            controller: controller,
            initialWidth: 420,
            minWidth: 320,
            maxWidth: 720,
          ),
        ),
      ),
    );
    await pumpPreviewFrames(tester, frames: 12);

    final panel = find.byKey(const ValueKey('preview-sidebar-panel'));
    expect(tester.getSize(panel).width, 420);

    final handle = find.byKey(const ValueKey('preview-resize-handle'));
    await tester.drag(handle, const Offset(-1000, 0));
    await pumpPreviewFrames(tester, frames: 4);
    expect(tester.getSize(panel).width, 720);

    await tester.drag(handle, const Offset(2000, 0));
    await pumpPreviewFrames(tester, frames: 4);
    expect(tester.getSize(panel).width, 320);
  });

  testWidgets('多 Tab 切换保留模式，关闭标签选择新激活项', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    final longDoc = List<String>.generate(
      80,
      (index) => 'line $index: some markdown paragraph content',
    ).join('\n');
    api.onManifest = (target, callIndex) async {
      final path = target.source.path ?? '';
      final text = path.endsWith('a.md') ? longDoc : '# B\n';
      return textManifest(
        kind: PreviewKind.markdown,
        textUrl: '/api/v1/preview/file?ticket=$path',
        totalBytes: text.length,
        chunkSize: 65536,
      );
    };
    api.onFetch = (call, callIndex) async {
      if (call.url.contains('a.md')) {
        return bytesResult(longDoc, totalSize: longDoc.length);
      }
      return bytesResult('# B\n', totalSize: 4);
    };
    final targetA = PreviewTargets.forSessionFile('s1', 'docs/a.md');
    final targetB = PreviewTargets.forSessionFile('s1', 'docs/b.md');
    final controller = PreviewSessionController(
      initialTarget: targetA,
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 12);
    expect(find.byKey(const ValueKey('preview-tab-0')), findsOneWidget);

    // A 切到源码模式并保存滚动位置。
    await tester.tap(find.byKey(const ValueKey('preview-markdown-source-tab')));
    await pumpPreviewFrames(tester);
    controller.updateScrollOffset(42.0);

    await controller.openTarget(targetB);
    await pumpPreviewFrames(tester, frames: 12);
    expect(find.byKey(const ValueKey('preview-tab-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-tab-1')), findsOneWidget);
    expect(controller.activeTabIndex, 1);

    await tester.tap(find.byKey(const ValueKey('preview-tab-0')));
    await pumpPreviewFrames(tester, frames: 8);
    expect(controller.activeTabIndex, 0);
    expect(controller.viewState!.markdownMode, PreviewMarkdownMode.source);
    expect(controller.viewState!.scrollOffset, 42.0);

    // 关闭标签 B（index 1）后仍保留 A。
    await tester.tap(find.byKey(const ValueKey('preview-tab-close-1')));
    await pumpPreviewFrames(tester, frames: 6);
    expect(controller.tabs.length, 1);
    expect(controller.activeTabIndex, 0);
    expect(find.byKey(const ValueKey('preview-tab-1')), findsNothing);
  });

  testWidgets('dispose 后无 pending Timer（跳行高亮定时器随 State 取消）', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    const code = 'a\nb\nc\n';
    api.onManifest = (target, callIndex) async => textManifest(
      kind: PreviewKind.source,
      textUrl: '/api/v1/preview/file?ticket=src',
      totalBytes: code.length,
      languageId: 'dart',
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(code, totalSize: code.length);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/a.dart', line: 2),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 12);
    expect(controller.viewState!.highlightedLine, 2);

    // 立刻卸载触发 dispose，取消 1.5s 高亮定时器。
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 2000));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PreviewPage 全屏页面带关闭按钮并可触发 onClose', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    const code = 'hello\n';
    api.onManifest = (target, callIndex) async => textManifest(
      kind: PreviewKind.source,
      textUrl: '/api/v1/preview/file?ticket=src',
      totalBytes: code.length,
      languageId: 'dart',
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(code, totalSize: code.length);
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'lib/a.dart'),
      api: api,
    );
    addTearDown(controller.dispose);
    var closed = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: PreviewPage(controller: controller, onClose: () => closed++),
      ),
    );
    await pumpPreviewFrames(tester, frames: 12);
    expect(find.byKey(const ValueKey('preview-close-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('preview-close-button')));
    await pumpPreviewFrames(tester);
    expect(closed, 1);
  });
}
