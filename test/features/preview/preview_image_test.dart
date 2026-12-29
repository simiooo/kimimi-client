import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

void main() {
  testWidgets('图片预览显示 InteractiveViewer/Image、信息条与双击缩放', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async =>
        imageManifest(width: 2, height: 2, size: 2048);
    api.onFetch = (call, callIndex) async => rawBytesResult(
      tinyPngBytes,
      totalSize: tinyPngBytes.length,
      etag: '"img"',
    );

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'assets/pic.png'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('preview-image-viewer')), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-bytes')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-info')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-image-dimensions')),
      findsOneWidget,
    );
    expect(find.text('2×2'), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-size')), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.textContaining('pic.png'), findsWidgets);

    final viewer = tester.widget<InteractiveViewer>(
      find.byKey(const ValueKey('preview-image-viewer')),
    );
    expect(viewer.minScale, 0.5);
    expect(viewer.maxScale, 8.0);
    final transformation = viewer.transformationController!;
    expect(transformation.value.getMaxScaleOnAxis(), closeTo(1.0, 0.001));

    final gesture = find.byKey(const ValueKey('preview-image-gesture'));
    await tester.tap(gesture);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(gesture);
    await tester.pump(const Duration(milliseconds: 350));
    expect(transformation.value.getMaxScaleOnAxis(), greaterThan(1.5));

    // 再次双击还原。
    await tester.tap(gesture);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(gesture);
    await tester.pump(const Duration(milliseconds: 350));
    expect(transformation.value.getMaxScaleOnAxis(), closeTo(1.0, 0.001));
  });

  testWidgets('图片加载失败显示错误占位与重试，重试后成功显示', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => imageManifest();
    api.onFetch = (call, callIndex) async {
      if (callIndex == 0) {
        throw const PreviewStreamException(statusCode: 500, message: '加载图片失败');
      }
      return rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);
    };

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'assets/pic.png'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(find.byKey(const ValueKey('preview-image-error')), findsOneWidget);
    expect(find.textContaining('加载图片失败'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-image-retry-button')),
      findsOneWidget,
    );
    expect(api.manifestCalls, 1);
    expect(api.fetchCallsCount, 1);

    await tester.tap(find.byKey(const ValueKey('preview-image-retry-button')));
    await pumpPreviewFrames(tester, frames: 15);

    expect(api.fetchCallsCount, 2);
    expect(api.manifestCalls, 1);
    expect(find.byKey(const ValueKey('preview-image-viewer')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-error')), findsNothing);
  });

  testWidgets('多图 Tab 显示缩略图条与左右切换', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async =>
        imageManifest(url: '/api/v1/preview/file?ticket=img');
    api.onFetch = (call, callIndex) async =>
        rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'assets/one.png'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 12);

    await controller.openTarget(
      PreviewTargets.forSessionFile('s1', 'assets/two.png'),
    );
    await pumpPreviewFrames(tester, frames: 12);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('preview-image-gallery')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-thumb-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-image-thumb-1')), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview-image-prev-button')));
    await pumpPreviewFrames(tester);
    expect(controller.activeTabIndex, 0);
    expect(find.text('1/2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview-image-thumb-1')));
    await pumpPreviewFrames(tester);
    expect(controller.activeTabIndex, 1);
  });
}
