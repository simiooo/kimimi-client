import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:kimi_client/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/assembly_support.dart';

Future<void> _sendBackGesture(
  WidgetTester tester,
  String method,
  Map<String, Object?> args,
) async {
  final completer = Completer<void>();
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
    (ByteData? data) {
      completer.complete();
    },
  );
  await completer.future;
}

Future<void> _swipeEdgeBack(WidgetTester tester) async {
  await _sendBackGesture(tester, 'startBackGesture', <String, Object?>{
    'touchOffset': <Object?>[0.0, 400.0],
    'progress': 0.0,
    'swipeEdge': 0,
  });
  await tester.pump(const Duration(milliseconds: 30));
  await _sendBackGesture(tester, 'updateBackGestureProgress', <String, Object?>{
    'touchOffset': <Object?>[80.0, 400.0],
    'progress': 0.5,
    'swipeEdge': 0,
  });
  await tester.pump(const Duration(milliseconds: 30));
  await _sendBackGesture(tester, 'commitBackGesture', <String, Object?>{});
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

void main() {
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );

  testWidgets('全面屏边缘滑动预测返回只关闭大图预览回到会话，回到会话后再次边缘滑动正常退到项目页', (tester) async {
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
    router.push('/session/s_edge_back?host_id=h1&workspace_id=ws1');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(router.state.uri.path, '/session/s_edge_back');

    unawaited(
      openChatImagePreview(
        tester.element(find.byType(ChatDetailPage, skipOffstage: false).first),
        bytes: png,
        isSvg: false,
        fileName: 'demo.png',
      ),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);

    // 第一次边缘滑动：关预览回到会话。
    await _swipeEdgeBack(tester);
    expect(find.byType(ChatMarkdownImageViewer), findsNothing);
    expect(router.state.uri.path, '/session/s_edge_back');
    expect(find.byType(ChatDetailPage), findsOneWidget);

    // 回到会话后内层预测返回恢复可用：再次边缘滑动正常关闭会话回到项目列表。
    await _swipeEdgeBack(tester);
    expect(router.state.uri.path, '/projects');
    expect(find.byType(ChatDetailPage, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
