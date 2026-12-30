import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_test_support.dart';

Widget _wrapEn(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('Preview sidebar renders English copy under en locale', (
    tester,
  ) async {
    setTestViewSize(tester, const Size(390, 844));
    const mdText = '# Title\n\nHello\n';
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => textManifest(
      textUrl: '/api/v1/preview/file?ticket=md',
      totalBytes: mdText.length,
      chunkSize: 1024,
    );
    api.onFetch = (call, callIndex) async =>
        bytesResult(mdText, totalSize: mdText.length);

    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/guide.md'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrapEn(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 20);

    expect(tester.takeException(), isNull);
    expect(find.text('guide.md'), findsWidgets);
    expect(find.text('Rendered'), findsOneWidget);
    expect(find.text('Source'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview-markdown-source-tab')));
    await pumpPreviewFrames(tester);
    expect(find.text('Wrap on'), findsOneWidget);
    expect(find.text('Highlight on'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('渲染'), findsNothing);
  });

  testWidgets('Preview unsupported card renders English fallback copy', (
    tester,
  ) async {
    setTestViewSize(tester, const Size(390, 844));
    final api = FakePreviewApiClient();
    api.onManifest = (target, callIndex) async => unsupportedManifest(
      kind: PreviewKind.officeDoc,
      suggestedAction: PreviewSuggestedAction.download,
      size: 20480,
    );
    final controller = PreviewSessionController(
      initialTarget: PreviewTargets.forSessionFile('s1', 'docs/report.docx'),
      api: api,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrapEn(CodexPreviewSidebar(controller: controller)),
    );
    await pumpPreviewFrames(tester, frames: 15);

    expect(tester.takeException(), isNull);
    expect(
      find.text("This file type can't be previewed online yet"),
      findsOneWidget,
    );
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('当前版本暂未支持此类文件的在线预览'), findsNothing);
  });
}
