import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_bubble_attachments.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:material_ui/material_ui.dart';

final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('图片预览注册在 GoRouter 路由中：进入路由变化，系统返回只关预览不回退底层会话页', (tester) async {
    final router = GoRouter(
      initialLocation: '/session/s1',
      routes: <RouteBase>[
        GoRoute(
          path: '/session/:id',
          builder: (context, state) => Scaffold(
            body: BubbleAttachmentGallery(
              sessionId: 's1',
              loadBytes: (src, {sessionId, workspaceId}) async => _tinyPng,
              attachments: const <Map<String, dynamic>>[
                {'kind': 'image', 'file_id': 'f1', 'name': 'demo.jpg'},
              ],
            ),
          ),
        ),
        GoRoute(
          path: kChatImagePreviewRoutePath,
          builder: (context, state) => buildChatImagePreviewRoutePage(state),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: KimiTheme.light(), routerConfig: router),
    );
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    await tester.tap(find.byKey(const Key('bubble-image-thumb')));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(router.state.uri.path, kChatImagePreviewRoutePath);
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);

    // 模拟 Android 系统返回手势。
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsNothing);
    expect(router.state.uri.path, '/session/s1');
    expect(tester.takeException(), isNull);
  });
}
