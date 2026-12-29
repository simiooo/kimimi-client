import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';

void main() {
  group('inferPreviewKindFromPath', () {
    test('Markdown 后缀', () {
      expect(inferPreviewKindFromPath('README.md'), PreviewKind.markdown);
      expect(
        inferPreviewKindFromPath('docs/guide.markdown'),
        PreviewKind.markdown,
      );
      expect(inferPreviewKindFromPath('docs/page.mdx'), PreviewKind.markdown);
    });

    test('图片后缀', () {
      for (final name in <String>[
        'a.png',
        'b.JPG',
        'c.jpeg',
        'd.gif',
        'e.webp',
        'f.bmp',
      ]) {
        expect(inferPreviewKindFromPath(name), PreviewKind.image, reason: name);
      }
    });

    test('Office / CAD / PDF 预留类型', () {
      expect(inferPreviewKindFromPath('a.pdf'), PreviewKind.pdf);
      expect(inferPreviewKindFromPath('a.doc'), PreviewKind.officeDoc);
      expect(inferPreviewKindFromPath('a.docx'), PreviewKind.officeDoc);
      expect(inferPreviewKindFromPath('a.xls'), PreviewKind.officeSheet);
      expect(inferPreviewKindFromPath('a.xlsx'), PreviewKind.officeSheet);
      expect(inferPreviewKindFromPath('a.ppt'), PreviewKind.officeSlide);
      expect(inferPreviewKindFromPath('a.pptx'), PreviewKind.officeSlide);
      expect(inferPreviewKindFromPath('a.dwg'), PreviewKind.cadDrawing);
      expect(inferPreviewKindFromPath('a.dxf'), PreviewKind.cadDrawing);
    });

    test('源码与未知后缀默认 source，csv 按源码处理', () {
      for (final name in <String>[
        'main.go',
        'main.dart',
        'app.ts',
        'script.py',
        'index.js',
        'data.json',
        'config.yaml',
        'Cargo.toml',
        'notes.txt',
        'server.log',
        'data.csv',
        'mystery.unknownext',
      ]) {
        expect(
          inferPreviewKindFromPath(name),
          PreviewKind.source,
          reason: name,
        );
      }
    });
  });

  group('resolveRelativePath', () {
    test('常规同目录与子目录', () {
      expect(
        resolveRelativePath('docs/guide.md', 'images/a.png'),
        'docs/images/a.png',
      );
      expect(
        resolveRelativePath('docs/guide.md', './images/a.png'),
        'docs/images/a.png',
      );
      expect(
        resolveRelativePath('docs/sub/guide.md', '../assets/a.png'),
        'docs/assets/a.png',
      );
      expect(
        resolveRelativePath('/home/u/proj/readme.md', '../img/a.png'),
        '/home/u/img/a.png',
      );
    });

    test('中文路径与带空格路径（含百分号编码）', () {
      expect(
        resolveRelativePath('文档/指南/说明.md', '../图片/截图 1.png'),
        '文档/图片/截图 1.png',
      );
      expect(
        resolveRelativePath('docs/my guide.md', 'images/a b.png'),
        'docs/images/a b.png',
      );
      expect(
        resolveRelativePath('docs/my guide.md', 'images/a%20b.png'),
        'docs/images/a b.png',
      );
    });

    test('已是 http(s)/data/协议相对/其他 scheme 不改写', () {
      expect(
        resolveRelativePath('docs/a.md', 'https://cdn.example.com/a.png'),
        'https://cdn.example.com/a.png',
      );
      expect(
        resolveRelativePath('docs/a.md', 'http://example.com/a.png'),
        'http://example.com/a.png',
      );
      expect(
        resolveRelativePath('docs/a.md', 'data:image/png;base64,AAAA'),
        'data:image/png;base64,AAAA',
      );
      expect(
        resolveRelativePath('docs/a.md', '//cdn.example.com/a.png'),
        '//cdn.example.com/a.png',
      );
      expect(
        resolveRelativePath('docs/a.md', 'mailto:a@b.com'),
        'mailto:a@b.com',
      );
    });

    test('绝对路径与父目录越界保护', () {
      expect(
        resolveRelativePath('docs/a.md', '/assets/logo.png'),
        '/assets/logo.png',
      );
      expect(
        resolveRelativePath('/a/b/c.md', '../../../outside.png'),
        '/outside.png',
      );
      expect(resolveRelativePath('', 'images/a.png'), 'images/a.png');
    });
  });

  group('PreviewTargets / previewTargetForPath', () {
    test('forSessionFile 按后缀推断 kind 并带 line', () {
      final target = PreviewTargets.forSessionFile(
        'sess-1',
        'docs/README.md',
        line: 12,
      );
      expect(target.kind, PreviewKind.markdown);
      expect(target.source.kind, PreviewSourceKind.sessionPath);
      expect(target.source.sessionId, 'sess-1');
      expect(target.source.path, 'docs/README.md');
      expect(target.source.name, 'README.md');
      expect(target.line, 12);
      final json = target.toJson();
      expect(json['kind'], 'markdown');
      expect(json['line'], 12);
      expect((json['source'] as Map)['kind'], 'session_path');
      expect((json['source'] as Map)['session_id'], 'sess-1');
    });

    test('forWorkspaceFile / forFileId / forHistoryFile / forExternalUrl', () {
      final ws = PreviewTargets.forWorkspaceFile('ws-1', '/tmp/a/b.png');
      expect(ws.kind, PreviewKind.image);
      expect(ws.source.kind, PreviewSourceKind.workspaceAbsPath);
      expect(ws.source.workspaceId, 'ws-1');

      final fileId = PreviewTargets.forFileId(
        'file-1',
        name: 'report.docx',
        sessionId: 'sess-1',
      );
      expect(fileId.kind, PreviewKind.officeDoc);
      expect(fileId.source.fileId, 'file-1');
      expect(fileId.source.name, 'report.docx');

      final history = PreviewTargets.forHistoryFile(
        'sess-1',
        'lib/a.dart',
        turnNumber: 3,
        phase: 'start',
      );
      expect(history.kind, PreviewKind.source);
      expect(history.source.kind, PreviewSourceKind.fileHistory);
      expect(history.source.turnNumber, 3);
      expect(history.source.phase, 'start');

      final external = PreviewTargets.forExternalUrl('https://example.com');
      expect(external.kind, PreviewKind.source);
      expect(external.source.kind, PreviewSourceKind.externalUrl);
      expect(external.source.url, 'https://example.com');
    });

    test('previewTargetForPath 保留传入 source 并覆盖 path', () {
      final source = const PreviewSourceModel(
        kind: PreviewSourceKind.sessionPath,
        sessionId: 's1',
        path: 'old.md',
      );
      final target = previewTargetForPath('docs/a.py', source: source, line: 4);
      expect(target.kind, PreviewKind.source);
      expect(target.source.sessionId, 's1');
      expect(target.source.path, 'docs/a.py');
      expect(target.source.name, 'a.py');
      expect(target.line, 4);
    });

    test('relativeMarkdownImageTarget 保留 source kind 并解析路径', () {
      final base = PreviewTargets.forSessionFile('s1', 'docs/guide.md');
      final imageTarget = relativeMarkdownImageTarget(base, '../assets/a.png');
      expect(imageTarget.kind, PreviewKind.image);
      expect(imageTarget.source.kind, PreviewSourceKind.sessionPath);
      expect(imageTarget.source.sessionId, 's1');
      expect(imageTarget.source.path, 'assets/a.png');
      expect(imageTarget.source.name, 'a.png');
    });
  });

  group('展示辅助', () {
    test('previewLanguageLabel 与 formatFileSize', () {
      expect(previewLanguageLabel(languageId: 'dart'), 'Dart');
      expect(
        previewLanguageLabel(languageId: null, path: 'src/a.ts'),
        'TypeScript',
      );
      expect(
        previewLanguageLabel(languageId: null, path: 'x.unknown'),
        'UNKNOWN',
      );
      expect(formatFileSize(null), '0 B');
      expect(formatFileSize(0), '0 B');
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(1024), '1.0 KB');
      expect(formatFileSize(1536), '1.5 KB');
      expect(formatFileSize(1024 * 1024), '1.0 MB');
      expect(formatFileSize(2 * 1024 * 1024), '2.0 MB');
    });

    test('previewFileNameFromPath / baseDirectoryOf', () {
      expect(previewFileNameFromPath('/a/b/c.md'), 'c.md');
      expect(previewFileNameFromPath('docs/'), 'docs');
      expect(baseDirectoryOf('docs/sub/guide.md'), 'docs/sub');
      expect(baseDirectoryOf('/a/b.md'), '/a');
      expect(baseDirectoryOf('README.md'), '');
    });
  });
}
