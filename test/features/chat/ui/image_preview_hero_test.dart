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
  testWidgets('用户气泡缩略图与大图查看器通过 Hero 配对并在返回时还原', (tester) async {
    final router = GoRouter(
      initialLocation: '/session/s1',
      routes: <RouteBase>[
        GoRoute(
          path: '/session/:id',
          builder: (context, state) => Scaffold(
            body: BubbleAttachmentGallery(
              sessionId: 's1',
              heroScope: 'msg-1',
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

    final thumbHero = find.byType(Hero);
    expect(thumbHero, findsWidgets);
    final sourceHero = tester.widget<Hero>(thumbHero.first);
    final tag = sourceHero.tag;
    expect(tag, isA<String>());
    expect((tag as String).startsWith('bubble-img-hero-msg-1-'), isTrue);

    await tester.tap(find.byKey(const Key('bubble-image-thumb')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    // 转场飞行中源 Hero 与目标 Hero 同 tag 共存。
    final flightHeroes = tester
        .widgetList<Hero>(find.byType(Hero))
        .where((h) => h.tag == tag)
        .toList();
    expect(flightHeroes.length, greaterThanOrEqualTo(2));

    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);
    final viewerHeroes = tester
        .widgetList<Hero>(find.byType(Hero))
        .where((h) => h.tag == tag)
        .toList();
    expect(viewerHeroes, isNotEmpty);

    await tester.tap(find.byKey(const ValueKey('chat-md-image-viewer-back')));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsNothing);
    expect(router.state.uri.path, '/session/s1');
    expect(tester.takeException(), isNull);
  });
}
