import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/assembly_support.dart';

final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('快速连续两次系统返回只关闭大图预览，第二次不穿透退出会话路由', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createTestHarness(onboardingCompleted: true);
    addTearDown(harness.dispose);
    await tester.pumpWidget(KimimiApp(services: harness.services));
    await pumpUntil(
      tester,
      () =>
          find.byKey(const ValueKey('shell-bottom-nav')).evaluate().isNotEmpty,
      reason: 'Shell 可见',
    );

    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/session/s_img_guard?host_id=h1&workspace_id=ws1');
    for (var i = 0; i < 35; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    final sessionUriBefore = router.state.uri.toString();
    expect(sessionUriBefore, contains('/session/s_img_guard'));

    unawaited(
      openChatImagePreview(
        tester.element(find.byType(Scaffold).last),
        bytes: _tinyPng,
        isSvg: false,
        fileName: 'demo.png',
        sourceRect: const Rect.fromLTWH(20, 300, 112, 112),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);

    // 第一次返回弹出预览，第二次在退出动画尚未结束时紧随而来，应被 PopScope 拦截。
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    expect(find.byType(ChatMarkdownImageViewer), findsNothing);
    expect(router.state.uri.path, '/session/s_img_guard');
    expect(tester.takeException(), isNull);
  });
}
