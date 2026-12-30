import '../../../l10n/l10n.dart';
import 'preview_models.dart';

/// 首版默认识别为图片的后缀白名单。
const Set<String> previewImageExtensions = <String>{
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'bmp',
  'svg',
  'avif',
  'heic',
  'ico',
};

/// 首版按源码/文本处理的常见后缀。
const Set<String> previewSourceExtensions = <String>{
  'txt',
  'log',
  'go',
  'dart',
  'ts',
  'tsx',
  'js',
  'jsx',
  'mjs',
  'cjs',
  'py',
  'rb',
  'java',
  'kt',
  'swift',
  'c',
  'h',
  'cc',
  'cpp',
  'hpp',
  'cs',
  'rs',
  'php',
  'sh',
  'bash',
  'zsh',
  'fish',
  'ps1',
  'json',
  'jsonc',
  'yaml',
  'yml',
  'toml',
  'ini',
  'conf',
  'xml',
  'html',
  'htm',
  'css',
  'scss',
  'less',
  'sql',
  'graphql',
  'proto',
  'csv',
  'tsv',
  'env',
  'gitignore',
  'dockerfile',
  'makefile',
};

String _normalizeSlashes(String value) => value.replaceAll('\\', '/');

String _extensionOf(String path) {
  final normalized = _normalizeSlashes(path);
  final withoutQuery = _stripQueryAndFragment(normalized);
  final slash = withoutQuery.lastIndexOf('/');
  final base = slash >= 0 ? withoutQuery.substring(slash + 1) : withoutQuery;
  final dot = base.lastIndexOf('.');
  if (dot <= 0 || dot == base.length - 1) return '';
  return base.substring(dot + 1).toLowerCase();
}

String _stripQueryAndFragment(String value) {
  var cut = value.length;
  final hash = value.indexOf('#');
  if (hash >= 0 && hash < cut) cut = hash;
  final query = value.indexOf('?');
  if (query >= 0 && query < cut) cut = query;
  return value.substring(0, cut);
}

/// 根据路径/MIME 推断首版预览类别；未知后缀默认 `source`
/// （后端会通过 `is_binary` 拦截真正的二进制文件并走不支持占位）。
PreviewKind inferPreviewKindFromPath(String path, {String? mime}) {
  final ext = _extensionOf(path);
  final lowerMime = (mime ?? '').trim().toLowerCase();
  if (ext == 'md' || ext == 'markdown' || ext == 'mdx') {
    return PreviewKind.markdown;
  }
  if (previewImageExtensions.contains(ext)) return PreviewKind.image;
  if (lowerMime.startsWith('image/') && lowerMime != 'image/svg+xml') {
    return PreviewKind.image;
  }
  if (ext == 'pdf' || lowerMime == 'application/pdf') return PreviewKind.pdf;
  if (ext == 'doc' || ext == 'docx') return PreviewKind.officeDoc;
  if (ext == 'xls' || ext == 'xlsx') return PreviewKind.officeSheet;
  if (ext == 'ppt' || ext == 'pptx') return PreviewKind.officeSlide;
  if (ext == 'dwg' || ext == 'dxf' || ext == 'dwf') {
    return PreviewKind.cadDrawing;
  }
  if (lowerMime.startsWith('text/')) return PreviewKind.source;
  if (lowerMime == 'application/json' ||
      lowerMime == 'application/xml' ||
      lowerMime == 'application/javascript') {
    return PreviewKind.source;
  }
  if (previewSourceExtensions.contains(ext)) return PreviewKind.source;
  return PreviewKind.source;
}

/// 提取路径所在目录：`docs/guide.md` → `docs`；`/a/b/c.md` → `/a/b`。
String baseDirectoryOf(String filePath) {
  final normalized = _normalizeSlashes(filePath.trim());
  if (normalized.isEmpty) return '';
  final absolute = normalized.startsWith('/');
  final segments = normalized
      .split('/')
      .where((segment) => segment.isNotEmpty)
      .toList();
  if (!normalized.endsWith('/') && segments.isNotEmpty) {
    segments.removeLast();
  }
  final joined = segments.join('/');
  if (absolute) return '/$joined';
  return joined;
}

String previewFileNameFromPath(String? path) {
  if (path == null) return '';
  final normalized = _normalizeSlashes(path.trim());
  if (normalized.isEmpty) return '';
  final withoutTrailing = normalized.endsWith('/')
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
  final slash = withoutTrailing.lastIndexOf('/');
  final name = slash >= 0
      ? withoutTrailing.substring(slash + 1)
      : withoutTrailing;
  return name.isEmpty ? withoutTrailing : name;
}

String previewDisplayName(PreviewSourceModel source, {String? fallback}) {
  final named = source.name?.trim();
  if (named != null && named.isNotEmpty) return named;
  final fromPath = previewFileNameFromPath(source.path);
  if (fromPath.isNotEmpty) return fromPath;
  final fromUrl = previewFileNameFromPath(source.url);
  if (fromUrl.isNotEmpty) return fromUrl;
  return fallback ?? L10n.current.prevUntitledFile;
}

String previewFileNameForTarget(PreviewTargetModel target, {String? fallback}) {
  return previewDisplayName(target.source, fallback: fallback);
}

bool isExternalPreviewUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return false;
  final lower = trimmed.toLowerCase();
  return lower.startsWith('http://') ||
      lower.startsWith('https://') ||
      lower.startsWith('data:') ||
      lower.startsWith('//');
}

/// 把 Markdown 里的相对资源路径解析为基于当前文件所在目录的路径。
///
/// - 已是 `http://`/`https://`/`data:` 或其他带 scheme 的 URL 原样返回；
/// - 支持 `.` / `..` 归一化、中文路径、带空格路径（含 `%20` 解码）；
/// - 以 `/` 开头视为绝对路径并归一化；
/// - 不会把 `..` 弹出到绝对根之外。
String resolveRelativePath(String baseFilePath, String relativeUrl) {
  final raw = relativeUrl.trim();
  if (raw.isEmpty) return raw;
  if (isExternalPreviewUrl(raw)) return raw;
  // 任意带 scheme（mailto/tel/file 等）都视为外部/绝对 URL，不改写。
  if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*:').hasMatch(raw)) return raw;

  var stripped = _stripQueryAndFragment(raw);
  if (stripped.contains('%')) {
    try {
      stripped = Uri.decodeComponent(stripped);
    } catch (_) {
      // 非法百分号编码保留原文本。
    }
  }
  stripped = _normalizeSlashes(stripped);
  if (stripped.isEmpty) return stripped;

  final absolute = stripped.startsWith('/');
  final baseDir = absolute ? '' : baseDirectoryOf(baseFilePath);
  final baseAbsolute = baseDir.startsWith('/');
  final segments = <String>[];
  if (baseDir.isNotEmpty) {
    for (final segment in baseDir.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (segments.isNotEmpty && segments.last != '..') {
          segments.removeLast();
        } else if (!baseAbsolute && !absolute) {
          segments.add('..');
        }
      } else {
        segments.add(segment);
      }
    }
  }
  for (final segment in stripped.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      if (segments.isNotEmpty && segments.last != '..') {
        segments.removeLast();
      } else if (!absolute && !baseAbsolute) {
        segments.add('..');
      }
    } else {
      segments.add(segment);
    }
  }
  final joined = segments.join('/');
  if (absolute || baseAbsolute) return '/$joined';
  return joined;
}

/// 目标文件相对当前 Markdown 文件解析出的图片目标（用于相对图片预览）。
PreviewTargetModel relativeMarkdownImageTarget(
  PreviewTargetModel baseTarget,
  String relativeUrl,
) {
  final basePath = baseTarget.source.path ?? '';
  final resolved = resolveRelativePath(basePath, relativeUrl);
  return PreviewTargets.relativeImageTarget(baseTarget, resolved);
}

String baseNameOfPath(String path) => previewFileNameFromPath(path);

abstract final class PreviewTargets {
  static PreviewTargetModel forSessionFile(
    String sessionId,
    String path, {
    int? line,
    String? urlSuffix,
    PreviewKind? kind,
    PreviewClientCapsModel? clientCaps,
  }) {
    return PreviewTargetModel(
      kind: kind ?? inferPreviewKindFromPath(path),
      source: PreviewSourceModel(
        kind: PreviewSourceKind.sessionPath,
        sessionId: sessionId,
        path: path,
        name: previewFileNameFromPath(path),
      ),
      line: line,
      urlSuffix: urlSuffix,
      clientCaps: clientCaps,
    );
  }

  static PreviewTargetModel forWorkspaceFile(
    String workspaceId,
    String path, {
    int? line,
    String? urlSuffix,
    PreviewKind? kind,
    PreviewClientCapsModel? clientCaps,
  }) {
    return PreviewTargetModel(
      kind: kind ?? inferPreviewKindFromPath(path),
      source: PreviewSourceModel(
        kind: PreviewSourceKind.workspaceAbsPath,
        workspaceId: workspaceId,
        path: path,
        name: previewFileNameFromPath(path),
      ),
      line: line,
      urlSuffix: urlSuffix,
      clientCaps: clientCaps,
    );
  }

  static PreviewTargetModel forHistoryFile(
    String sessionId,
    String path, {
    required int turnNumber,
    required String phase,
    int? line,
    PreviewKind? kind,
  }) {
    return PreviewTargetModel(
      kind: kind ?? inferPreviewKindFromPath(path),
      source: PreviewSourceModel(
        kind: PreviewSourceKind.fileHistory,
        sessionId: sessionId,
        path: path,
        turnNumber: turnNumber,
        phase: phase,
        name: previewFileNameFromPath(path),
      ),
      line: line,
    );
  }

  static PreviewTargetModel forFileId(
    String fileId, {
    String? sessionId,
    String? name,
    String? mime,
    int? line,
    PreviewKind? kind,
  }) {
    final resolvedKind =
        kind ?? inferPreviewKindFromPath(name ?? '', mime: mime);
    return PreviewTargetModel(
      kind: resolvedKind,
      source: PreviewSourceModel(
        kind: PreviewSourceKind.fileId,
        fileId: fileId,
        sessionId: sessionId,
        name: name,
        mime: mime,
        path: name,
      ),
      line: line,
    );
  }

  static PreviewTargetModel forExternalUrl(String url, {PreviewKind? kind}) {
    return PreviewTargetModel(
      kind: kind ?? PreviewKind.source,
      source: PreviewSourceModel(
        kind: PreviewSourceKind.externalUrl,
        url: url,
        name: previewFileNameFromPath(url),
      ),
    );
  }

  /// 保留主目标 source 的 kind/会话上下文，仅替换为本目录解析后的图片路径。
  static PreviewTargetModel relativeImageTarget(
    PreviewTargetModel baseTarget,
    String resolvedPath,
  ) {
    final base = baseTarget.source;
    return PreviewTargetModel(
      kind: PreviewKind.image,
      source: PreviewSourceModel(
        kind: base.kind,
        sessionId: base.sessionId,
        workspaceId: base.workspaceId,
        path: resolvedPath,
        turnNumber: base.turnNumber,
        phase: base.phase,
        name: previewFileNameFromPath(resolvedPath),
        rawKind: base.rawKind,
      ),
    );
  }
}

/// 纯函数入口：按路径推断类别并构造 `PreviewTargetModel`。
///
/// 未显式传 [source] 时默认构造 `workspace_abs_path`（适合已知绝对路径场景）；
/// 会话内相对路径请使用 [PreviewTargets.forSessionFile]。
PreviewTargetModel previewTargetForPath(
  String path, {
  PreviewSourceModel? source,
  int? line,
  String? urlSuffix,
  PreviewKind? kind,
  PreviewClientCapsModel? clientCaps,
}) {
  final resolvedSource =
      source ??
      PreviewSourceModel(
        kind: PreviewSourceKind.workspaceAbsPath,
        path: path,
        name: previewFileNameFromPath(path),
      );
  final effectiveSource = source == null
      ? resolvedSource
      : source.copyWith(
          path: path,
          name: source.name ?? previewFileNameFromPath(path),
        );
  return PreviewTargetModel(
    kind: kind ?? inferPreviewKindFromPath(path, mime: source?.mime),
    source: effectiveSource,
    line: line,
    urlSuffix: urlSuffix,
    clientCaps: clientCaps,
  );
}

const Map<String, String> _languageLabels = <String, String>{
  'dart': 'Dart',
  'python': 'Python',
  'py': 'Python',
  'javascript': 'JavaScript',
  'js': 'JavaScript',
  'jsx': 'JavaScript',
  'typescript': 'TypeScript',
  'ts': 'TypeScript',
  'tsx': 'TypeScript',
  'go': 'Go',
  'golang': 'Go',
  'json': 'JSON',
  'jsonc': 'JSON',
  'yaml': 'YAML',
  'yml': 'YAML',
  'toml': 'TOML',
  'markdown': 'Markdown',
  'md': 'Markdown',
  'mdx': 'MDX',
  'html': 'HTML',
  'css': 'CSS',
  'scss': 'SCSS',
  'sql': 'SQL',
  'shell': 'Shell',
  'bash': 'Shell',
  'sh': 'Shell',
  'zsh': 'Shell',
  'java': 'Java',
  'kotlin': 'Kotlin',
  'swift': 'Swift',
  'c': 'C',
  'cpp': 'C++',
  'c++': 'C++',
  'csharp': 'C#',
  'cs': 'C#',
  'rust': 'Rust',
  'rs': 'Rust',
  'ruby': 'Ruby',
  'rb': 'Ruby',
  'php': 'PHP',
  'plaintext': 'Text',
  'text': 'Text',
  'txt': 'Text',
};

String previewLanguageLabel({String? languageId, String? path}) {
  final id = (languageId ?? '').trim().toLowerCase();
  if (id.isNotEmpty && _languageLabels.containsKey(id)) {
    return _languageLabels[id]!;
  }
  final ext = _extensionOf(path ?? '');
  if (ext.isNotEmpty && _languageLabels.containsKey(ext)) {
    return _languageLabels[ext]!;
  }
  if (id.isNotEmpty) {
    return id[0].toUpperCase() + id.substring(1);
  }
  if (ext.isNotEmpty) return ext.toUpperCase();
  return 'Text';
}

/// 人类可读的字节大小格式化（纯函数，便于测试）。
String formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) return '0 B';
  const units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  if (unitIndex == 0) return '$bytes B';
  final fixed = value >= 100
      ? value.toStringAsFixed(0)
      : value >= 10
      ? value.toStringAsFixed(1)
      : value.toStringAsFixed(2);
  // 去掉多余尾零但保留至少一位小数：1.50 → 1.5，2.00 → 2.0
  var text = fixed;
  if (text.contains('.')) {
    while (text.endsWith('0') && !text.endsWith('.0')) {
      text = text.substring(0, text.length - 1);
    }
  }
  final unit = units[unitIndex];
  return '$text $unit';
}

/// 从文本中截取行号列宽（至少 2 位，随行数增长）。
double sourceLineNumberWidth(int lineCount) {
  final digits = lineCount < 10 ? 2 : lineCount.toString().length;
  return (digits * 8.0) + 18.0;
}
