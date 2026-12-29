import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/models.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';

import 'preview_test_support.dart';

void main() {
  group('ticket 过期自动重签一次重试', () {
    test('401 ticket_expired → 重签 manifest → 第二次 fetch 新 ticket 成功', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        return textManifest(
          textUrl: '/api/v1/preview/file?ticket=t${callIndex + 1}',
          totalBytes: 4,
          chunkSize: 1024,
          etag: '"etag-${callIndex + 1}"',
        );
      };
      api.onFetch = (call, callIndex) async {
        if (callIndex == 0) {
          expect(call.url, contains('ticket=t1'));
          throw const PreviewStreamException(
            statusCode: 401,
            reason: 'ticket_expired',
            message: 'ticket expired',
          );
        }
        expect(call.url, contains('ticket=t2'));
        return bytesResult('# hi', totalSize: 4, etag: '"etag-2"');
      };

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'docs/a.md'),
        api: api,
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 2);
      expect(api.fetchCalls[0].url, contains('ticket=t1'));
      expect(api.fetchCalls[1].url, contains('ticket=t2'));
      expect(controller.manifest!.etag, '"etag-2"');
      expect(controller.viewState!.text, '# hi');
      expect(controller.viewState!.contentLoaded, isTrue);
      expect(controller.error, isNull);
    });

    test('重签后仍 401：不无限重试，显示可手动重试错误页', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        return textManifest(
          textUrl: '/api/v1/preview/file?ticket=t${callIndex + 1}',
          totalBytes: 4,
          chunkSize: 1024,
        );
      };
      api.onFetch = (call, callIndex) async {
        throw const PreviewStreamException(
          statusCode: 401,
          reason: 'ticket_expired',
          message: 'ticket expired',
        );
      };

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'docs/a.md'),
        api: api,
      );
      addTearDown(controller.dispose);

      await controller.load();
      await pumpEventQueue();
      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 2);
      expect(controller.error, isNotNull);
      expect(controller.error!.message, contains('票据'));
      expect(controller.error!.retryable, isTrue);
      expect(controller.error!.code, 'preview_ticket_expired');

      // 手动重试仍只做有限次请求（manifest + 一次自动重签）。
      await controller.load(forceReload: true);
      await pumpEventQueue();
      expect(api.manifestCalls, 4);
      expect(api.fetchCallsCount, 4);
      expect(controller.error, isNotNull);
    });
  });

  group('竞态与并发', () {
    test('A 慢响应晚到不覆盖后打开的 B（manifest 与内容）', () async {
      final slowA = Completer<PreviewManifestModel>();
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) {
        if (target.source.path == 'a.md') return slowA.future;
        return Future<PreviewManifestModel>.value(
          textManifest(
            textUrl: '/api/v1/preview/file?ticket=b',
            etag: '"etag-b"',
            totalBytes: 5,
            chunkSize: 1024,
          ),
        );
      };
      api.onFetch = (call, callIndex) async {
        if (call.url.contains('ticket=b')) {
          return bytesResult('B BODY', totalSize: 5, etag: '"etag-b"');
        }
        return bytesResult('A BODY', totalSize: 5, etag: '"etag-a"');
      };

      final targetA = PreviewTargets.forSessionFile('s1', 'a.md');
      final targetB = PreviewTargets.forSessionFile('s1', 'b.md');
      final controller = PreviewSessionController(
        initialTarget: targetA,
        api: api,
      );
      addTearDown(controller.dispose);

      final loadA = controller.load();
      final loadB = controller.openTarget(targetB);
      await loadB;
      expect(controller.activeTarget, targetB);
      expect(controller.tabs.length, 2);
      expect(controller.manifest!.etag, '"etag-b"');
      expect(controller.viewState!.text, 'B BODY');

      slowA.complete(
        textManifest(
          textUrl: '/api/v1/preview/file?ticket=a',
          etag: '"etag-a"',
          totalBytes: 5,
          chunkSize: 1024,
        ),
      );
      await loadA;
      await pumpEventQueue();

      expect(controller.activeTarget, targetB);
      expect(controller.manifest!.etag, '"etag-b"');
      expect(controller.viewState!.text, 'B BODY');
      expect(controller.tabs[0].manifest!.etag, '"etag-a"');
      expect(controller.tabs[0].viewState.text, 'A BODY');
    });

    test('连续点击重试/加载不叠加请求（in-flight 合并）', () async {
      final api = FakePreviewApiClient();
      var completer = Completer<PreviewManifestModel>();
      api.onManifest = (target, callIndex) => completer.future;
      api.onFetch = (call, callIndex) async =>
          bytesResult('hello', totalSize: 5);

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'a.md'),
        api: api,
      );
      addTearDown(controller.dispose);

      final f1 = controller.load();
      final f2 = controller.load();
      final f3 = controller.retry();
      await pumpEventQueue();
      expect(api.manifestCalls, 1);
      completer.completeError(Exception('network down'));
      await Future.wait(<Future<void>>[f1, f2, f3]);
      expect(controller.error, isNotNull);
      expect(api.manifestCalls, 1);

      completer = Completer<PreviewManifestModel>();
      final r1 = controller.retry();
      final r2 = controller.retry();
      final r3 = controller.retry();
      await pumpEventQueue();
      expect(api.manifestCalls, 2);
      completer.complete(textManifest(totalBytes: 5, chunkSize: 1024));
      await Future.wait(<Future<void>>[r1, r2, r3]);
      expect(controller.error, isNull);
      expect(controller.viewState!.text, 'hello');
      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 1);
    });
  });

  group('分块 Range、ETag/304 与错误映射', () {
    test('首块 Range 按 min(chunk_size, total_bytes) 发送，加载更多追加下一块', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        return textManifest(
          chunkSize: 1024,
          totalBytes: 4096,
          loadedBytesCap: 1024,
          truncatedByCap: true,
          etag: '"chunk-etag"',
        );
      };
      api.onFetch = (call, callIndex) async {
        if (callIndex == 0) {
          expect(call.rangeStart, 0);
          expect(call.rangeEnd, 1023);
          expect(call.ifNoneMatch, isNull);
          return bytesResult(
            'A' * 1024,
            statusCode: 206,
            totalSize: 4096,
            etag: '"chunk-etag"',
            contentRange: 'bytes 0-1023/4096',
          );
        }
        expect(call.rangeStart, 1024);
        expect(call.rangeEnd, 2047);
        return bytesResult(
          'B' * 1024,
          statusCode: 206,
          totalSize: 4096,
          etag: '"chunk-etag"',
          contentRange: 'bytes 1024-2047/4096',
        );
      };

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'docs/big.md'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();

      final vs = controller.viewState!;
      expect(api.fetchCallsCount, 1);
      expect(vs.loadedBytes, 1024);
      expect(vs.totalSize, 4096);
      expect(vs.truncatedByCap, isTrue);
      expect(vs.canLoadMore, isTrue);
      expect(vs.text.length, 1024);

      await controller.loadMore();
      expect(api.fetchCallsCount, 2);
      expect(vs.loadedBytes, 2048);
      expect(vs.text.length, 2048);
      expect(vs.text.startsWith('A' * 16), isTrue);
      expect(vs.text.endsWith('B' * 16), isTrue);
      expect(vs.canLoadMore, isTrue);
    });

    test('total_bytes 未知时不发 Range；刷新带 If-None-Match，304 保留内容', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        return PreviewManifestModel(
          kind: PreviewKind.source,
          mime: 'text/plain',
          etag: '"etag-src"',
          languageId: 'dart',
          isBinary: false,
          supported: true,
          modes: const <String>['source'],
          limits: const PreviewLimitsModel(
            truncatedByCap: false,
            highlightEnabled: true,
            maxLineChars: 2000,
          ),
          artifacts: const PreviewArtifactsModel(
            text: PreviewTextArtifactModel(
              url: '/api/v1/preview/file?ticket=src',
              chunkSize: 1024,
              etag: '"etag-src"',
            ),
          ),
        );
      };
      api.onFetch = (call, callIndex) async {
        if (callIndex == 0) {
          expect(call.rangeStart, isNull);
          expect(call.rangeEnd, isNull);
          expect(call.ifNoneMatch, isNull);
          return bytesResult('void main() {}', etag: '"etag-src"');
        }
        expect(call.ifNoneMatch, '"etag-src"');
        expect(call.rangeStart, isNull);
        expect(call.rangeEnd, isNull);
        return PreviewBytesResult(
          statusCode: 304,
          bytes: Uint8List(0),
          etag: '"etag-src"',
        );
      };

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'main.dart'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.viewState!.text, 'void main() {}');
      expect(controller.viewState!.loadedBytes, 14);

      // 第二次加载使用 forceReload → 发 If-None-Match 并处理 304。
      await controller.load(forceReload: true);
      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 2);
      expect(controller.viewState!.text, 'void main() {}');
      expect(controller.error, isNull);
    });

    test('空文件不报错：size == 0 直接空占位不发请求', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async =>
          textManifest(size: 0, totalBytes: 0, chunkSize: 1024);
      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'empty.md'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(api.fetchCallsCount, 0);
      expect(controller.error, isNull);
      expect(controller.viewState!.isEmptyText, isTrue);
      expect(controller.viewState!.totalSize, 0);
    });

    test('错误映射：403/42007 与 404/40404 中文文案', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        throw GatewayApiException(
          ApiError.fromEnvelope(
            code: 42007,
            msg: 'forbidden path',
            httpStatus: 403,
            details: const <String, dynamic>{
              'reason': 'PATH_FORBIDDEN_BY_POLICY',
            },
          ),
        );
      };
      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', '.env'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.error!.message, '无权限预览此文件或路径不在白名单内');
      expect(controller.error!.code, 'preview_forbidden');

      api.onManifest = (target, callIndex) async {
        throw GatewayApiException(
          ApiError.fromEnvelope(code: 40404, msg: 'not found', httpStatus: 404),
        );
      };
      await controller.load(forceReload: true);
      expect(controller.error!.message, '文件不存在或已被移动');
      expect(controller.error!.code, 'preview_not_found');
    });
  });

  group('图片加载与重试', () {
    test('image_preview 缺失时回退 image_original，失败后 retryContent 成功', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async =>
          imageManifest(url: '/api/v1/preview/file?ticket=orig');
      api.onFetch = (call, callIndex) async {
        if (callIndex == 0) {
          throw const PreviewStreamException(statusCode: 500, message: 'boom');
        }
        return rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);
      };

      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'pic.png'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(controller.viewState!.imageBytes, isNull);
      expect(controller.viewState!.imageError, contains('boom'));
      expect(api.manifestCalls, 1);

      await controller.retryContent();
      expect(api.manifestCalls, 1);
      expect(api.fetchCallsCount, 2);
      expect(controller.viewState!.imageBytes, tinyPngBytes);
      expect(controller.viewState!.imageError, isNull);
      expect(controller.viewState!.imageWidth, 2);
      expect(controller.viewState!.imageHeight, 2);
    });

    test('image_preview 存在时优先加载 preview URL', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async => imageManifest(
        url: '/api/v1/preview/file?ticket=preview',
        originalUrl: '/api/v1/preview/file?ticket=original',
        width: 320,
        height: 240,
      );
      api.onFetch = (call, callIndex) async {
        expect(call.url, contains('ticket=preview'));
        return rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);
      };
      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forSessionFile('s1', 'pic.png'),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.viewState!.imageBytes, tinyPngBytes);
      expect(controller.viewState!.imageWidth, 320);
      expect(controller.viewState!.imageHeight, 240);
    });
  });

  group('多 Tab 视图状态与关闭', () {
    test('切 Tab 保留模式/换行/高亮/滚动，关闭清理', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async {
        if (target.source.path == 'b.md') {
          return textManifest(
            kind: PreviewKind.markdown,
            textUrl: '/api/v1/preview/file?ticket=b',
            totalBytes: 2,
            chunkSize: 1024,
          );
        }
        return textManifest(
          kind: PreviewKind.markdown,
          textUrl: '/api/v1/preview/file?ticket=a',
          totalBytes: 4,
          chunkSize: 1024,
        );
      };
      api.onFetch = (call, callIndex) async {
        if (call.url.contains('ticket=b')) {
          return bytesResult('B!', totalSize: 2);
        }
        return bytesResult('# A\n', totalSize: 4);
      };

      final targetA = PreviewTargets.forSessionFile('s1', 'a.md');
      final targetB = PreviewTargets.forSessionFile('s1', 'b.md');
      final controller = PreviewSessionController(
        initialTarget: targetA,
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      controller.setMarkdownMode(PreviewMarkdownMode.source);
      controller.setWordWrap(false);
      controller.setHighlightEnabled(false);
      controller.updateScrollOffset(128.5);
      expect(controller.viewState!.markdownMode, PreviewMarkdownMode.source);

      await controller.openTarget(targetB);
      expect(controller.activeTarget, targetB);
      expect(controller.tabs.length, 2);
      expect(controller.viewState!.markdownMode, PreviewMarkdownMode.rendered);

      controller.activateTab(0);
      expect(controller.activeTarget, targetA);
      final vsA = controller.viewState!;
      expect(vsA.markdownMode, PreviewMarkdownMode.source);
      expect(vsA.wordWrap, isFalse);
      expect(vsA.highlightEnabled, isFalse);
      expect(vsA.scrollOffset, 128.5);

      controller.closeTab(0);
      expect(controller.tabs.length, 1);
      expect(controller.activeTarget, targetB);
      controller.closeTab(0);
      expect(controller.tabs, isEmpty);
      expect(controller.activeTab, isNull);
      expect(controller.manifest, isNull);
    });

    test('重复打开同一路径不堆叠 Tab，带新行号时更新跳转请求', () async {
      final api = FakePreviewApiClient();
      api.onManifest = (target, callIndex) async => textManifest(
        kind: PreviewKind.source,
        textUrl: '/api/v1/preview/file?ticket=src',
        totalBytes: 10,
        chunkSize: 1024,
      );
      api.onFetch = (call, callIndex) async =>
          bytesResult('a\nb\nc\nd\ne', totalSize: 9);
      final controller = PreviewSessionController(
        initialTarget: PreviewTargets.forWorkspaceFile(
          'ws1',
          '/w/a.dart',
          line: 2,
        ),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.tabs.length, 1);
      expect(controller.viewState!.pendingJumpLine, 2);

      await controller.openTarget(
        PreviewTargets.forWorkspaceFile('ws1', '/w/a.dart', line: 4),
      );
      expect(controller.tabs.length, 1);
      expect(controller.viewState!.pendingJumpLine, 4);
    });
  });

  group('Markdown 相对图片解析', () {
    test('基于主文件目录调 image manifest 并缓存结果，401 重签一次', () async {
      final api = FakePreviewApiClient();
      var ticketCounter = 0;
      api.onManifest = (target, callIndex) async {
        expect(target.kind, PreviewKind.image);
        expect(target.source.kind, PreviewSourceKind.sessionPath);
        expect(target.source.sessionId, 's1');
        expect(target.source.path, 'docs/images/a.png');
        expect(target.source.name, 'a.png');
        ticketCounter++;
        return imageManifest(
          url: '/api/v1/preview/file?ticket=img$ticketCounter',
        );
      };
      api.onFetch = (call, callIndex) async {
        if (callIndex == 0) {
          throw const PreviewStreamException(
            statusCode: 401,
            reason: 'ticket_expired',
            message: 'expired',
          );
        }
        return rawBytesResult(tinyPngBytes, totalSize: tinyPngBytes.length);
      };
      final target = PreviewTargets.forSessionFile('s1', 'docs/guide.md');
      final controller = PreviewSessionController(
        initialTarget: target,
        api: api,
      );
      addTearDown(controller.dispose);

      final bytes = await controller.loadMarkdownImage(target, 'images/a.png');
      expect(bytes, tinyPngBytes);
      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 2);
      expect(api.fetchCalls[0].url, contains('img1'));
      expect(api.fetchCalls[1].url, contains('img2'));

      final cached = await controller.loadMarkdownImage(target, 'images/a.png');
      expect(cached, tinyPngBytes);
      expect(api.manifestCalls, 2);
      expect(api.fetchCallsCount, 2);
    });
  });
}
