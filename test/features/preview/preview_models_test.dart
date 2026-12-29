import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';

void main() {
  group('PreviewManifestModel 解析', () {
    test('完整字段解析且未知字段容错', () {
      final manifest = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'markdown',
        'renderer': 'builtin',
        'mime': 'text/markdown',
        'size': 2048,
        'etag': '"e-1"',
        'modified_at': '2026-12-29T10:00:00Z',
        'encoding': 'utf-8',
        'language_id': 'markdown',
        'is_binary': false,
        'supported': true,
        'modes': ['rendered', 'source'],
        'limits': {
          'loaded_bytes_cap': 1024,
          'total_bytes': 2048,
          'truncated_by_cap': true,
          'highlight_enabled': false,
          'max_line_chars': 1500,
        },
        'artifacts': {
          'text': {
            'url': '/api/v1/preview/file?ticket=t1',
            'chunk_size': 1024,
            'total_bytes': 2048,
            'etag': '"e-1"',
          },
          'image_preview': {
            'url': '/api/v1/preview/file?ticket=img-preview',
            'thumb_url': '/api/v1/preview/file?ticket=img-thumb',
            'mime': 'image/png',
            'etag': '"img-e"',
            'size': 100,
            'width': 320,
            'height': 240,
          },
          'image_original': {
            'url': '/api/v1/preview/file?ticket=img-orig',
            'size': 1000,
          },
          'download': {'url': '/api/v1/preview/file?ticket=dl'},
          'pages': {
            'count': 1,
            'items': [
              {
                'page': 1,
                'width': 800,
                'height': 1100,
                'thumb_url': '/t',
                'image_url': '/i',
                'svg_url': '/s',
              },
            ],
          },
          'tiles': {
            'max_zoom': 12,
            'tile_size': 256,
            'url_template': '/tiles/{z}/{x}/{y}.png',
          },
          'layers': [
            {
              'id': 'l1',
              'name': 'Layer 1',
              'visible': false,
              'color': '#ff0000',
            },
          ],
        },
        'conversion': {
          'state': 'converting',
          'progress': 42,
          'engine': 'libreoffice',
          'poll_after_ms': 2500,
          'error': {'code': 'X', 'message': 'oops'},
        },
        'expires_at_ms': 999999,
        'future_extra_field': {'ignored': true},
      });

      expect(manifest.kind, PreviewKind.markdown);
      expect(manifest.renderer, 'builtin');
      expect(manifest.isBuiltinRenderer, isTrue);
      expect(manifest.mime, 'text/markdown');
      expect(manifest.size, 2048);
      expect(manifest.etag, '"e-1"');
      expect(manifest.languageId, 'markdown');
      expect(manifest.isBinary, isFalse);
      expect(manifest.supported, isTrue);
      expect(manifest.modes, ['rendered', 'source']);
      expect(manifest.limits!.loadedBytesCap, 1024);
      expect(manifest.limits!.totalBytes, 2048);
      expect(manifest.limits!.truncatedByCap, isTrue);
      expect(manifest.limits!.highlightEnabled, isFalse);
      expect(manifest.limits!.maxLineChars, 1500);
      expect(manifest.maxLineChars, 1500);
      expect(manifest.artifacts.text!.url, '/api/v1/preview/file?ticket=t1');
      expect(manifest.artifacts.text!.chunkSize, 1024);
      expect(manifest.artifacts.imagePreview!.width, 320);
      expect(manifest.artifacts.imagePreview!.height, 240);
      expect(manifest.artifacts.primaryImage!.url, contains('img-preview'));
      expect(manifest.artifacts.imageOriginal!.url, contains('img-orig'));
      expect(manifest.artifacts.download!.url, contains('dl'));
      expect(manifest.artifacts.pages!.items.single.page, 1);
      expect(manifest.artifacts.tiles!.maxZoom, 12);
      expect(manifest.artifacts.layers.single.visible, isFalse);
      expect(manifest.conversion!.state, PreviewConversionState.converting);
      expect(manifest.conversion!.progress, 42);
      expect(manifest.conversion!.engine, 'libreoffice');
      expect(manifest.conversion!.effectivePollAfterMs, 2500);
      expect(manifest.conversion!.error!.message, 'oops');
      expect(manifest.hasConversionInProgress, isTrue);
      expect(manifest.expiresAtMs, 999999);
      expect(manifest.shouldShowUnsupportedCard, isFalse);
    });

    test('未知 kind 不抛异常，走 unsupported 占位', () {
      final manifest = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'future_video',
        'renderer': 'plugin:video',
        'supported': true,
        'artifacts': <String, dynamic>{},
      });
      expect(manifest.kind, PreviewKind.unknown);
      expect(manifest.kindWireName, 'future_video');
      expect(manifest.isBuiltinRenderer, isFalse);
      expect(manifest.shouldShowUnsupportedCard, isTrue);
    });

    test('unknown renderer 与缺失 supported 字段容错', () {
      final manifest = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'office_doc',
        'renderer': 'plugin:office',
        'artifacts': <String, dynamic>{},
      });
      expect(manifest.supported, isFalse);
      expect(manifest.renderer, 'plugin:office');
      expect(manifest.isBuiltinRenderer, isFalse);
      expect(manifest.shouldShowUnsupportedCard, isTrue);
    });

    test('图片 is_binary 正常显示；非图片 is_binary 走不支持占位', () {
      final image = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'image',
        'supported': true,
        'is_binary': true,
        'artifacts': <String, dynamic>{},
      });
      expect(image.shouldShowUnsupportedCard, isFalse);

      final binarySource = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'source',
        'supported': true,
        'is_binary': true,
        'artifacts': <String, dynamic>{},
      });
      expect(binarySource.shouldShowUnsupportedCard, isTrue);
    });

    test('unsupported 与 conversion 枚举解析', () {
      final manifest = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'cad_drawing',
        'supported': false,
        'unsupported': {
          'code': 'UNSUPPORTED_TYPE',
          'message': 'not now',
          'suggested_action': 'open_external',
        },
        'conversion': {'state': 'queued'},
        'artifacts': <String, dynamic>{},
      });
      expect(manifest.kind, PreviewKind.cadDrawing);
      expect(
        manifest.unsupported!.suggestedAction,
        PreviewSuggestedAction.openExternal,
      );
      expect(manifest.conversion!.state, PreviewConversionState.queued);
      expect(manifest.conversion!.progress, isNull);
      expect(manifest.conversion!.effectivePollAfterMs, 2000);
      expect(manifest.hasConversionInProgress, isTrue);

      final failed = PreviewConversionModel.fromJson(<String, dynamic>{
        'state': 'failed',
      });
      expect(failed.state, PreviewConversionState.failed);
      expect(failed.isInProgress, isFalse);
    });

    test('toJson 输出契约字段名', () {
      final manifest = PreviewManifestModel.fromJson(<String, dynamic>{
        'kind': 'source',
        'supported': true,
        'size': 10,
        'artifacts': {
          'text': {'url': '/x', 'chunk_size': 1024, 'total_bytes': 10},
        },
        'limits': {'max_line_chars': 2000},
      });
      final json = manifest.toJson();
      expect(json['kind'], 'source');
      expect((json['artifacts'] as Map)['text'], isA<Map>());
      expect((json['limits'] as Map)['max_line_chars'], 2000);
      expect(json.containsKey('supported'), isTrue);
    });
  });

  group('PreviewTargetModel 解析', () {
    test('fromJson/toJson 与 line 非正容错', () {
      final target = PreviewTargetModel.fromJson(<String, dynamic>{
        'kind': 'image',
        'source': {
          'kind': 'workspace_abs_path',
          'workspace_id': 'ws1',
          'path': '/tmp/a.png',
          'name': 'a.png',
        },
        'line': 0,
        'url_suffix': '#page=2',
        'client_caps': {
          'supported_kinds': ['markdown', 'image', 'source'],
          'device_pixel_ratio': 2.0,
        },
        'extra': 1,
      });
      expect(target.kind, PreviewKind.image);
      expect(target.line, isNull);
      expect(target.urlSuffix, '#page=2');
      expect(target.source.workspaceId, 'ws1');
      expect(target.clientCaps!.devicePixelRatio, 2.0);
      final json = target.toJson();
      expect(json['kind'], 'image');
      expect(json.containsKey('line'), isFalse);
      expect((json['source'] as Map)['kind'], 'workspace_abs_path');
      expect((json['client_caps'] as Map)['supported_kinds'], hasLength(3));
    });

    test('未知 source kind 容错', () {
      final source = PreviewSourceModel.fromJson(<String, dynamic>{
        'kind': 'future_source',
        'path': 'a.bin',
      });
      expect(source.kind, PreviewSourceKind.unknown);
      expect(source.kindWireName, 'future_source');
      expect(source.toJson()['kind'], 'future_source');
    });
  });
}
