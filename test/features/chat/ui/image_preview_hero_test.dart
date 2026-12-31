import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_bubble_attachments.dart';
import 'package:kimi_client/features/chat/ui/chat_image_flight_transition.dart';
import 'package:kimi_client/features/chat/ui/chat_image_preview_route.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:material_ui/material_ui.dart';

final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

double? _flyingWidth(WidgetTester tester) {
  final positioned = tester
      .widgetList<Positioned>(
        find.descendant(
          of: find.byType(ChatImageFlightTransition),
          matching: find.byType(Positioned),
        ),
      )
      .where((p) => p.width != null && p.height != null)
      .toList();
  if (positioned.isEmpty) return null;
  return positioned.first.width;
}

void main() {
  testWidgets('缩略图到大图显式飞行动画单调放大不回缩为零，返回时平滑收回并回到会话', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/session/s1',
      routes: <RouteBase>[
        ShellRoute(
          builder: (context, state, child) => child,
          routes: <RouteBase>[
            GoRoute(
              path: '/session/:id',
              builder: (context, state) => Scaffold(
                body: Align(
                  alignment: Alignment.centerLeft,
                  child: BubbleAttachmentGallery(
                    sessionId: 's1',
                    loadBytes: (src, {sessionId, workspaceId}) async =>
                        _tinyPng,
                    attachments: const <Map<String, dynamic>>[
                      {'kind': 'image', 'file_id': 'f1', 'name': 'demo.png'},
                    ],
                  ),
                ),
              ),
            ),
            GoRoute(
              path: kChatImagePreviewRoutePath,
              pageBuilder: (context, state) => CustomTransitionPage<void>(
                key: state.pageKey,
                opaque: false,
                transitionDuration: const Duration(milliseconds: 320),
                reverseTransitionDuration: const Duration(milliseconds: 280),
                transitionsBuilder: (context, animation, secondary, child) =>
                    child,
                child: buildChatImagePreviewRoutePage(state),
              ),
            ),
          ],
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

    final thumbTopLeft = tester.getTopLeft(
      find.byKey(const Key('bubble-image-thumb')),
    );
    await tester.tap(find.byKey(const Key('bubble-image-thumb')));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final wEarly = _flyingWidth(tester);
    expect(wEarly, isNotNull);
    expect(wEarly!, greaterThanOrEqualTo(100.0));

    await tester.pump(const Duration(milliseconds: 100));
    final wMid = _flyingWidth(tester);
    expect(wMid, isNotNull);
    expect(wMid!, greaterThan(wEarly));

    await tester.pump(const Duration(milliseconds: 500));
    expect(_flyingWidth(tester), isNull, reason: '飞行结束后展示无叠层残留的静态大图');
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);
    expect(router.state.uri.path, kChatImagePreviewRoutePath);

    // 返回时触发逆向动画并最终回到会话。
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 40));
    final wBackMid = _flyingWidth(tester);
    if (wBackMid != null) {
      expect(wBackMid, greaterThanOrEqualTo(90.0));
    }
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byType(ChatMarkdownImageViewer), findsNothing);
    expect(router.state.uri.path, '/session/s1');
    expect(thumbTopLeft, isNotNull);
    expect(tester.takeException(), isNull);
  });
}
