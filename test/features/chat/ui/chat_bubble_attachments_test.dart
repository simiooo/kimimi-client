import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_bubble_attachments.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  test('上游 kind=file_id 附件图片识别与媒体代理地址解析', () {
    final image = <String, dynamic>{
      'kind': 'image',
      'file_id': 'f_c0708781',
      'name': '1000050141.jpg',
      'ordinal': 1,
    };
    expect(bubbleAttachmentIsImage(image), isTrue);
    expect(
      bubbleAttachmentImageSrc(image, sessionId: 's1'),
      '/api/v1/sessions/s1/media/f_c0708781',
    );
    final pdf = <String, dynamic>{
      'kind': 'file',
      'file_id': 'f_pdf1',
      'name': '报告.pdf',
    };
    expect(bubbleAttachmentIsImage(pdf), isFalse);
  });

  testWidgets('用户消息气泡内图片显示缩略图，点击查看大图查看器；附件点击弹详情且可管理', (tester) async {
    await setTestSurface(tester, const Size(390, 844));
    final imageSrcs = <String>[];
    Future<Uint8List> fakeLoader(
      String src, {
      String? sessionId,
      String? workspaceId,
    }) async {
      imageSrcs.add(src);
      return _tinyPng;
    }

    final state = ConversationState(
      turns: <ChatTurn>[
        makeTurn(
          turnId: 't1',
          ordinal: 1,
          items: <ChatItem>[
            userItem(
              itemId: 'u1',
              text: '帮我看看这张图和这个附件',
              attachments: const <Map<String, dynamic>>[
                <String, dynamic>{
                  'kind': 'image',
                  'file_id': 'f_img1',
                  'name': 'photo-100005.jpg',
                },
                <String, dynamic>{
                  'kind': 'file',
                  'file_id': 'f_pdf1',
                  'name': '季度汇总报表-2026-final.pdf',
                  'size': 264365,
                },
              ],
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      wrapTestApp(
        ChatDetailPage(
          sessionId: 's1',
          hostId: 'h1',
          title: 'T',
          state: state,
          imageBytesLoader: fakeLoader,
          attachmentMetaLoader: (a) async => const BubbleAttachmentMeta(
            sizeBytes: 264365,
            mimeType: 'application/pdf',
          ),
        ),
      ),
    );
    await pumpFrames(
      tester,
      frames: 20,
      step: const Duration(milliseconds: 30),
    );

    expect(imageSrcs, contains('/api/v1/sessions/s1/media/f_img1'));
    expect(find.byKey(const Key('bubble-image-thumb')), findsOneWidget);
    // 图片缩略图内部显示真实 Image，而不是只有文件名胶囊。
    expect(find.byType(Image), findsWidgets);
    final thumbImage = tester.widget<Image>(
      find.descendant(
        of: find.byKey(const Key('bubble-image-thumb')),
        matching: find.byType(Image),
      ),
    );
    expect(thumbImage.fit, BoxFit.cover);
    expect(
      tester.getSize(find.byKey(const Key('bubble-image-thumb'))).width,
      lessThanOrEqualTo(120.0),
    );

    // 非图片附件仍是单行省略胶囊，禁止换行。
    final fileText = find.text('季度汇总报表-2026-final.pdf');
    expect(fileText, findsOneWidget);
    final tw = tester.widget<Text>(fileText);
    expect(tw.softWrap, isFalse);
    expect(tw.maxLines, 1);

    // 图片点击查看大图。
    await tester.tap(find.byKey(const Key('bubble-image-thumb')));
    await pumpFrames(
      tester,
      frames: 25,
      step: const Duration(milliseconds: 30),
    );
    expect(find.byType(ChatMarkdownImageViewer), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat-md-image-viewer-back')));
    await pumpFrames(
      tester,
      frames: 25,
      step: const Duration(milliseconds: 30),
    );
    expect(find.byType(ChatMarkdownImageViewer), findsNothing);

    // 附件点击查看完整名称与元信息详情。
    await tester.tap(fileText);
    await pumpFrames(
      tester,
      frames: 25,
      step: const Duration(milliseconds: 30),
    );
    expect(
      find.byKey(const Key('bubble-attachment-full-name')),
      findsOneWidget,
    );
    expect(find.text('季度汇总报表-2026-final.pdf'), findsWidgets);
    expect(find.text('258.2 KB'), findsOneWidget);
    expect(find.byKey(const Key('bubble-att-clear-cache')), findsOneWidget);

    await tester.tap(find.byKey(const Key('bubble-att-clear-cache')));
    await pumpFrames(
      tester,
      frames: 25,
      step: const Duration(milliseconds: 30),
    );
    expect(find.byKey(const Key('bubble-attachment-full-name')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('图片与附件混合时 Wrap 自适应换行并受最大宽度约束且不溢出', (tester) async {
    await setTestSurface(tester, const Size(360, 780));
    final gallery = BubbleAttachmentGallery(
      sessionId: 's1',
      loadBytes: (src, {sessionId, workspaceId}) async => _tinyPng,
      attachments: const <Map<String, dynamic>>[
        {'kind': 'image', 'file_id': 'f1', 'name': 'a.jpg'},
        {'kind': 'image', 'file_id': 'f2', 'name': 'b.jpg'},
        {'kind': 'image', 'file_id': 'f3', 'name': 'c.jpg'},
        {'kind': 'file', 'file_id': 'd1', 'name': '非常长的压缩包名称测试自动换行布局.zip'},
        {'kind': 'file', 'file_id': 'd2', 'name': '另一个长文档说明文件.docx'},
      ],
    );
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: gallery),
        ),
      ),
    );
    await pumpFrames(
      tester,
      frames: 15,
      step: const Duration(milliseconds: 20),
    );

    final rect = tester.getRect(find.byType(BubbleAttachmentGallery));
    expect(rect.width, lessThanOrEqualTo(264.0));
    expect(find.byKey(const Key('bubble-image-thumb')), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
