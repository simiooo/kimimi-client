import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

class _RecordingPlugin implements PreviewRendererPlugin {
  @override
  String get id => 'plugin:office';

  @override
  List<String> get supportedKinds => const <String>[
    'office_doc',
    'office_sheet',
  ];

  int buildCalls = 0;
  PreviewRenderContext? lastContext;

  @override
  Widget buildRenderer(
    BuildContext context,
    PreviewRenderContext renderContext,
  ) {
    buildCalls++;
    lastContext = renderContext;
    return Center(
      key: const ValueKey('fake-plugin-renderer'),
      child: Text('PLUGIN:${renderContext.manifest.renderer}'),
    );
  }
}

void main() {
  testWidgets('Office supported:false 占位卡与 download 回调', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      message: '暂不支持 Office 在线预览',
      suggestedAction: PreviewSuggestedAction.download,
      size: 20480,
      downloadUrl: '/api/v1/preview/file?ticket=dl1',
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);
    final downloads = <({String url, String name})>[];

    await tester.pumpWidget(
      wrapPreview(
        CodexPreviewSidebar(
          controller: controller,
          onDownloadFile: (url, name) => downloads.add((url: url, name: name)),
        ),
      ),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('preview-unsupported-card')),
      findsOneWidget,
    );
    expect(find.textContaining('report.docx'), findsWidgets);
    expect(find.text('20.0 KB'), findsOneWidget);
    expect(find.text('暂不支持 Office 在线预览'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-unsupported-download-button')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('preview-unsupported-download-button')),
    );
    await pumpPreviewFrames(tester);
    expect(downloads, hasLength(1));
    expect(downloads.single.url, '/api/v1/preview/file?ticket=dl1');
    expect(downloads.single.name, 'report.docx');
    expect(api.fetchCallsCount, 0);
  });

  testWidgets('未注入下载回调时调用 API 下载并提示已下载字节数', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      suggestedAction: PreviewSuggestedAction.download,
      downloadUrl: '/api/v1/preview/file?ticket=dl1',
    );
    api.onFetch = (call, callIndex) async {
      expect(call.url, '/api/v1/preview/file?ticket=dl1');
      return bytesResult('hello world!', totalSize: 12);
    };
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    await tester.tap(
      find.byKey(const ValueKey('preview-unsupported-download-button')),
    );
    await pumpPreviewFrames(tester, frames: 10);
    expect(find.text('已下载 12 B'), findsOneWidget);
    expect(api.fetchCallsCount, 1);
  });

  testWidgets('CAD open_external 占位卡与回调', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.cadDrawing,
      message: 'CAD 暂不支持',
      suggestedAction: PreviewSuggestedAction.openExternal,
      mime: 'image/vnd.dwg',
      downloadUrl: '/api/v1/preview/file?ticket=cadticket',
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'drawings/plan.dwg'),
      api: api,
    );
    addTearDown(controller.dispose);
    final opened = <({String url, String name})>[];

    await tester.pumpWidget(
      wrapPreview(
        CodexPreviewSidebar(
          controller: controller,
          onOpenExternal: (url, name) => opened.add((url: url, name: name)),
        ),
      ),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(find.text('CAD 暂不支持'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-unsupported-open-external-button')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('preview-unsupported-open-external-button')),
    );
    await pumpPreviewFrames(tester);
    expect(opened, hasLength(1));
    expect(opened.single.url, '/api/v1/preview/file?ticket=cadticket');
    expect(opened.single.name, 'plan.dwg');
  });

  testWidgets('PDF retry 占位卡点击重试重新加载 manifest', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.pdf,
      message: 'PDF 暂不支持在线预览',
      suggestedAction: PreviewSuggestedAction.retry,
      mime: 'application/pdf',
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/spec.pdf'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(api.manifestCalls, 1);
    expect(
      find.byKey(const ValueKey('preview-unsupported-retry-button')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('preview-unsupported-retry-button')),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(api.manifestCalls, 2);
  });

  testWidgets('conversion converting 进度占位与刷新按钮', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      supported: true,
      suggestedAction: PreviewSuggestedAction.download,
      conversion: const PreviewConversionModel(
        state: PreviewConversionState.converting,
        progress: 40,
        engine: 'libreoffice',
        pollAfterMs: 1500,
      ),
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(
      find.byKey(const ValueKey('preview-conversion-card')),
      findsOneWidget,
    );
    expect(find.text('正在转换预览…'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('转换引擎：libreoffice'), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('preview-conversion-progress')),
    );
    expect(progress.value, closeTo(0.4, 0.001));
    expect(api.fetchCallsCount, 0);

    await tester.tap(
      find.byKey(const ValueKey('preview-conversion-refresh-button')),
    );
    await pumpPreviewFrames(tester, frames: 15);
    expect(api.manifestCalls, 2);
  });

  testWidgets('conversion queued 与 failed 分支渲染', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      supported: true,
      conversion: const PreviewConversionModel(
        state: PreviewConversionState.queued,
      ),
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 12);
    expect(find.text('已排队，正在准备转换…'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);

    // failed 且 supported=true 的转换失败卡。
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      supported: true,
      conversion: const PreviewConversionModel(
        state: PreviewConversionState.failed,
        error: PreviewConversionErrorModel(code: 'E_CONV', message: '转换器崩溃了'),
      ),
    );
    await controller.load(forceReload: true);
    await pumpPreviewFrames(tester, frames: 12);
    expect(find.text('转换器崩溃了'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preview-conversion-refresh-button')),
      findsOneWidget,
    );

    // failed 且 supported=false 走不支持下载占位卡（对齐 Gateway 当前 Office 返回）。
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      suggestedAction: PreviewSuggestedAction.download,
      conversion: const PreviewConversionModel(
        state: PreviewConversionState.failed,
        error: PreviewConversionErrorModel(code: 'NOT_IMPLEMENTED'),
      ),
    );
    await controller.load(forceReload: true);
    await pumpPreviewFrames(tester, frames: 12);
    expect(
      find.byKey(const ValueKey('preview-unsupported-card')),
      findsOneWidget,
    );
  });

  testWidgets('未知 kind / 未安装插件 renderer 不崩溃走占位卡', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async {
      return PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'future_video',
        'renderer': 'builtin',
        'supported': true,
        'size': 100,
        'artifacts': <String, dynamic>{},
      });
    };
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'clip.mp4'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 12);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('preview-unsupported-card')),
      findsOneWidget,
    );
    expect(find.text('当前版本暂未支持此类文件的在线预览'), findsOneWidget);

    api.onManifest = (target, callIndex) async => PreviewManifestModel(
      kind: PreviewKind.officeDoc,
      renderer: 'plugin:office',
      supported: true,
      mime: 'application/msword',
      size: 1234,
      artifacts: const PreviewArtifactsModel(
        download: PreviewArtifactUrlModel(
          url: '/api/v1/preview/file?ticket=dl',
        ),
      ),
    );
    await controller.load(forceReload: true);
    await pumpPreviewFrames(tester, frames: 12);
    expect(
      find.byKey(const ValueKey('preview-unsupported-card')),
      findsOneWidget,
    );
    expect(find.textContaining('未安装对应的预览插件'), findsOneWidget);
  });

  testWidgets('注册插件后 renderer 非 builtin 委托插件渲染', (tester) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => PreviewManifestModel(
      kind: PreviewKind.officeDoc,
      renderer: 'plugin:office',
      supported: true,
      mime: 'application/msword',
      size: 1234,
      artifacts: const PreviewArtifactsModel(),
    );
    final plugin = _RecordingPlugin();
    final registry = PreviewRendererRegistry(
      plugins: <PreviewRendererPlugin>[plugin],
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPreview(
        CodexPreviewSidebar(controller: controller, rendererRegistry: registry),
      ),
    );
    await pumpPreviewFrames(tester, frames: 12);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('fake-plugin-renderer')), findsOneWidget);
    expect(find.text('PLUGIN:plugin:office'), findsOneWidget);
    expect(plugin.buildCalls, 1);
    expect(plugin.lastContext!.manifest.renderer, 'plugin:office');
    expect(plugin.lastContext!.manifest.kind, PreviewKind.officeDoc);
    const builtinManifest = PreviewManifestModel(
      kind: PreviewKind.markdown,
      renderer: 'builtin',
      supported: true,
    );
    expect(registry.resolve(builtinManifest), isNull);
    const officeManifest = PreviewManifestModel(
      kind: PreviewKind.officeDoc,
      renderer: 'plugin:office',
      supported: true,
    );
    expect(registry.resolve(officeManifest), same(plugin));
    const wrongKindManifest = PreviewManifestModel(
      kind: PreviewKind.markdown,
      renderer: 'plugin:office',
      supported: true,
    );
    expect(registry.resolve(wrongKindManifest), isNull);
  });
}
