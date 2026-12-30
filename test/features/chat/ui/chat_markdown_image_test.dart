import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/chat/ui/chat_image_source.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/fake_http_client_adapter.dart';
import 'ui_test_support.dart';

/// 48x32 有效 PNG（纯色），供解码/缩放行为测试使用。
final Uint8List testPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAADAAAAAgCAIAAADbtmxLAAAANklEQVR4nO3OQQ0AMAgEMFwg'
  'GOGbC45Hkwpo9bxTKj4QEhISSg+EhISE0gMhISGh9EBISGjZBxkxlojvuIkRAAAAAElFTkSu'
  'QmCC',
);

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 30; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('pure image source helpers', () {
    test('isSameOriginUrl 判定同源/端口/协议/域名差异', () {
      expect(
        isSameOriginUrl(
          'http://192.168.1.5:8080/api/v1/a',
          'http://192.168.1.5:8080/other',
        ),
        isTrue,
      );
      expect(isSameOriginUrl('http://a.com/x', 'http://a.com:80/y'), isTrue);
      expect(isSameOriginUrl('https://a.com/x', 'https://a.com:443/y'), isTrue);
      expect(isSameOriginUrl('http://a.com/x', 'http://a.com:8080/y'), isFalse);
      expect(isSameOriginUrl('https://a.com/x', 'http://a.com/x'), isFalse);
      expect(isSameOriginUrl('http://a.com/x', 'http://b.com/x'), isFalse);
      expect(isSameOriginUrl('not a url', 'http://a.com'), isFalse);
    });

    test('cleanChatImageSrc 剥尖括号、解码 %20、保留 data URL', () {
      expect(
        cleanChatImageSrc('  <C:\\Users\\a\\p.png>  '),
        'C:\\Users\\a\\p.png',
      );
      expect(cleanChatImageSrc('images/my%20pic.png'), 'images/my pic.png');
      expect(cleanChatImageSrc('bad%zz.png'), 'bad%zz.png');
      const dataUrl = 'data:image/png;base64,AAAA';
      expect(cleanChatImageSrc(dataUrl), dataUrl);
      expect(cleanChatImageSrc('   '), '');
    });

    test('classifyChatImageSource 分流到正确通道', () {
      expect(
        classifyChatImageSource('data:image/png;base64,AAAA').kind,
        ChatImageSourceKind.data,
      );
      expect(
        classifyChatImageSource(
          'http://192.168.1.5:8080/api/v1/files/x',
          baseUrl: 'http://192.168.1.5:8080',
        ).kind,
        ChatImageSourceKind.sameOriginHttp,
      );
      expect(
        classifyChatImageSource(
          'https://cdn.example.com/a.png',
          baseUrl: 'http://192.168.1.5:8080',
        ).kind,
        ChatImageSourceKind.remoteHttp,
      );
      expect(
        classifyChatImageSource(
          'http://192.168.1.5:8080/prefix/',
          baseUrl: 'http://192.168.1.5:8080',
        ).kind,
        ChatImageSourceKind.sameOriginHttp,
      );
      expect(
        classifyChatImageSource('/api/v1/files/abc').kind,
        ChatImageSourceKind.apiPath,
      );
      expect(
        classifyChatImageSource('/api/v1/sessions/s1/media/f1').kind,
        ChatImageSourceKind.apiPath,
      );
      expect(
        classifyChatImageSource('/files/f1').kind,
        ChatImageSourceKind.apiPath,
      );
      for (final path in <String>[
        'C:\\Users\\a\\p.png',
        'C:/Users/a/p.png',
        'D:\\shots\\x.jpg',
        '/home/a/p.png',
        '/Users/a/p.png',
        './a.png',
        'images/a.png',
      ]) {
        expect(
          classifyChatImageSource(path).kind,
          ChatImageSourceKind.hostPath,
          reason: path,
        );
      }
    });

    test('SVG 识别与 data URL 解码', () {
      expect(isSvgChatImageSrc('a/b.svg'), isTrue);
      expect(isSvgChatImageSrc('a/b.SVG?x=1'), isTrue);
      expect(isSvgChatImageSrc('data:image/svg+xml;base64,AAAA'), isTrue);
      expect(isSvgChatImageSrc('a/b.png'), isFalse);
      expect(
        looksLikeSvgBytes(Uint8List.fromList(utf8.encode('<svg />'))),
        isTrue,
      );
      expect(looksLikeSvgBytes(testPngBytes), isFalse);

      final pngDataUrl = 'data:image/png;base64,${base64Encode(testPngBytes)}';
      expect(decodeChatDataUrl(pngDataUrl), testPngBytes);
      expect(
        () => decodeChatDataUrl('data:image/png;base64,%%%'),
        throwsA(anything),
      );
      expect(
        () => decodeChatDataUrl('data:image/png;base64,'),
        throwsA(anything),
      );
    });

    test('chatImageFileName 提取文件名', () {
      expect(chatImageFileName('C:\\Users\\a\\p.png'), 'p.png');
      expect(chatImageFileName('C:/Users/a/p.png'), 'p.png');
      expect(chatImageFileName('https://x.com/a/b.png?t=1'), 'b.png');
      expect(chatImageFileName('data:image/png;base64,AAAA'), '');
    });
  });

  group('HttpChatImageBytesLoader', () {
    late FakeHttpClientAdapter hostAdapter;
    late FakeHttpClientAdapter streamAdapter;
    late HostApiClient hostClient;
    late HttpChatImageBytesLoader loader;

    setUp(() {
      hostAdapter = FakeHttpClientAdapter();
      streamAdapter = FakeHttpClientAdapter();
      hostClient = HostApiClient(
        baseUrl: 'http://host.example:8080',
        accessTokenProvider: () => 'test-token',
        httpClientAdapter: hostAdapter,
      );
      loader = HttpChatImageBytesLoader(
        hostApiClient: hostClient,
        baseUrl: 'http://host.example:8080',
        hostKey: 'host-1',
        previewStreamAdapter: streamAdapter,
      );
    });

    tearDown(() {
      hostClient.close();
    });

    test('data URL 本地解码不发请求', () async {
      final bytes = await loader.load(
        'data:image/png;base64,${base64Encode(testPngBytes)}',
      );
      expect(bytes, testPngBytes);
      expect(hostAdapter.requestCount, 0);
      expect(streamAdapter.requestCount, 0);
    });

    test('同源 /api 路径用带鉴权的 rawDio 拉 bytes', () async {
      hostAdapter.enqueue(
        (_) => ResponseBody.fromBytes(
          testPngBytes,
          200,
          headers: {
            'content-type': <String>['image/png'],
          },
        ),
      );
      final bytes = await loader.load('/api/v1/files/f1');
      expect(bytes, testPngBytes);
      final req = hostAdapter.lastRequest;
      expect(req.uri.toString(), 'http://host.example:8080/api/v1/files/f1');
      expect(req.authorization, 'Bearer test-token');
    });

    test('同源绝对 URL 也走鉴权通道', () async {
      hostAdapter.enqueue(
        (_) => ResponseBody.fromBytes(
          testPngBytes,
          200,
          headers: {
            'content-type': <String>['image/png'],
          },
        ),
      );
      final bytes = await loader.load(
        'http://host.example:8080/api/v1/sessions/s1/media/f2',
      );
      expect(bytes, testPngBytes);
      expect(hostAdapter.lastRequest.authorization, 'Bearer test-token');
    });

    test('同源接口 403 抛多带访问受限标记的错误', () async {
      hostAdapter.enqueue(
        (_) => FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 42007,
          'msg': 'path forbidden by policy',
        }, statusCode: 403),
      );
      await expectLater(
        loader.load('/api/v1/files/f1'),
        throwsA(
          isA<ChatImageLoadException>().having(
            (e) => e.isAccessDenied,
            'isAccessDenied',
            isTrue,
          ),
        ),
      );
    });

    test('宿主路径走 preview manifest + 票据流，票据过期自动重试一次', () async {
      hostAdapter.enqueue(
        (_) => FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{
            'kind': 'image',
            'supported': true,
            'artifacts': <String, dynamic>{
              'image_preview': <String, dynamic>{
                'url': '/api/v1/preview/stream?ticket=t1',
              },
            },
          },
        }),
      );
      hostAdapter.enqueue(
        (_) => FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 0,
          'msg': 'ok',
          'data': <String, dynamic>{
            'kind': 'image',
            'supported': true,
            'artifacts': <String, dynamic>{
              'image_preview': <String, dynamic>{
                'url': '/api/v1/preview/stream?ticket=t2',
              },
            },
          },
        }),
      );
      streamAdapter.enqueue(
        (_) => FakeHttpClientAdapter.responseJson(<String, dynamic>{
          'code': 40101,
          'msg': 'ticket expired',
          'details': <String, dynamic>{'reason': 'ticket_expired'},
        }, statusCode: 401),
      );
      streamAdapter.enqueue(
        (_) => ResponseBody.fromBytes(
          testPngBytes,
          200,
          headers: {
            'content-type': <String>['image/png'],
          },
        ),
      );

      final bytes = await loader.load(
        'C:\\Users\\a\\p.png',
        sessionId: 'sid-1',
      );
      expect(bytes, testPngBytes);

      expect(hostAdapter.requestCount, 2);
      final manifestBody = jsonDecode(
        hostAdapter.requests.first.bodyText,
      ) as Map<String, dynamic>;
      final target = manifestBody['target'] as Map<String, dynamic>;
      expect(target['kind'], 'image');
      final source = target['source'] as Map<String, dynamic>;
      expect(source['kind'], 'session_path');
      expect(source['session_id'], 'sid-1');
      expect(source['path'], 'C:\\Users\\a\\p.png');

      expect(streamAdapter.requestCount, 2);
      expect(
        streamAdapter.requests.first.uri.toString(),
        'http://host.example:8080/api/v1/preview/stream?ticket=t1',
      );
      expect(streamAdapter.requests.first.authorization, isNull);
      expect(streamAdapter.requests.last.uri.queryParameters['ticket'], 't2');
    });

    test('无 session/workspace 上下文的宿主路径明确失败', () async {
      await expectLater(
        loader.load('C:\\Users\\a\\p.png'),
        throwsA(isA<ChatImageLoadException>()),
      );
      expect(hostAdapter.requestCount, 0);
    });
  });

  group('ChatMarkdown + ChatMarkdownImage widget', () {
    testWidgets('ChatMarkdown 内联图片走自定义组件：先紧凑占位再压缩缩略图', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final completer = Completer<Uint8List>();
      String? receivedSrc;
      String? receivedSession;
      await tester.pumpWidget(
        wrapTestApp(
          Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChatMarkdown(
                  '![qr](C:/Users/a/kimimi-pair-qr.png)',
                  sessionId: 'sid-1',
                  imageBytesLoader: (src, {sessionId, workspaceId}) {
                    receivedSrc = src;
                    receivedSession = sessionId;
                    return completer.future;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final gptMarkdown = tester.widget<GptMarkdown>(find.byType(GptMarkdown));
      expect(gptMarkdown.imageBuilder, isNotNull);

      final loading = find.byKey(const Key('chat-md-image-loading'));
      expect(loading, findsOneWidget);
      final loadingSize = tester.getSize(loading);
      expect(loadingSize.height, lessThanOrEqualTo(160));
      expect(loadingSize.width, lessThanOrEqualTo(280));
      expect(receivedSrc, 'C:/Users/a/kimimi-pair-qr.png');
      expect(receivedSession, 'sid-1');

      completer.complete(testPngBytes);
      await tester.pump();
      await _pumpUntil(tester, find.byKey(const Key('chat-md-image-loaded')));
      expect(find.byKey(const Key('chat-md-image-loaded')), findsOneWidget);

      final image = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('chat-md-image-loaded')),
          matching: find.byType(Image),
        ),
      );
      expect(image.image, isA<ResizeImage>());
      expect((image.image as ResizeImage).width, isNotNull);
      expect(image.image, isNot(isA<NetworkImage>()));
      expect(tester.takeException(), isNull);
    });

    testWidgets('点击缩略图打开全屏查看器，原图不做下采样且可返回', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChatMarkdown(
                  '![qr](C:/Users/a/q.png)',
                  imageBytesLoader: (src, {sessionId, workspaceId}) async =>
                      testPngBytes,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _pumpUntil(tester, find.byKey(const Key('chat-md-image-loaded')));

      await tester.tap(find.byKey(const Key('chat-md-image-loaded')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('chat-md-image-viewer')), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      final viewerImage = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('chat-md-image-viewer')),
          matching: find.byType(Image),
        ),
      );
      expect(viewerImage.image, isA<MemoryImage>());
      expect(viewerImage.image, isNot(isA<ResizeImage>()));

      await tester.tap(find.byKey(const Key('chat-md-image-viewer-back')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('chat-md-image-viewer')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('加载失败显示紧凑失败卡，点击重试成功后展示图片', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      var calls = 0;
      await tester.pumpWidget(
        wrapTestApp(
          Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChatMarkdown(
                  '![qr](C:/Users/qq651/Desktop/kimimi-pair-qr.png)',
                  imageBytesLoader: (src, {sessionId, workspaceId}) async {
                    calls++;
                    if (calls == 1) {
                      throw const ChatImageLoadException(
                        'path forbidden by policy',
                        isAccessDenied: true,
                      );
                    }
                    return testPngBytes;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _pumpUntil(tester, find.byKey(const Key('chat-md-image-error')));

      final errorCard = find.byKey(const Key('chat-md-image-error'));
      expect(errorCard, findsOneWidget);
      final errorSize = tester.getSize(errorCard);
      expect(errorSize.height, lessThan(120));
      expect(errorSize.height, greaterThanOrEqualTo(72));
      expect(errorSize.height, lessThanOrEqualTo(100));
      expect(find.textContaining('图片不在可访问目录内'), findsOneWidget);
      expect(find.textContaining('kimimi-pair-qr.png'), findsOneWidget);
      final retry = find.byKey(const Key('chat-md-image-retry'));
      expect(retry, findsOneWidget);

      await tester.tap(retry);
      await tester.pump();
      await _pumpUntil(tester, find.byKey(const Key('chat-md-image-loaded')));
      expect(calls, 2);
      expect(find.byKey(const Key('chat-md-image-loaded')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('返回非图片字节时走解码失败紧凑卡且不抛异常', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChatMarkdown(
                  '![bad](C:/Users/a/bad.png)',
                  imageBytesLoader: (src, {sessionId, workspaceId}) async =>
                      Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await _pumpUntil(tester, find.byKey(const Key('chat-md-image-error')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      final errorCard = find.byKey(const Key('chat-md-image-error'));
      expect(errorCard, findsOneWidget);
      expect(tester.getSize(errorCard).height, lessThan(120));
      expect(find.byKey(const Key('chat-md-image-retry')), findsOneWidget);
      expect(find.textContaining('图片暂时无法显示'), findsOneWidget);
    });
  });
}
