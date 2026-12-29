import 'package:material_ui/material_ui.dart';

const int previewHighlightMaxLineChars = 5000;

enum PreviewCodeLanguage {
  dart,
  python,
  javascript,
  typescript,
  go,
  json,
  yaml,
  sql,
  shell,
  generic,
}

PreviewCodeLanguage detectPreviewCodeLanguage({
  String? languageId,
  String? path,
}) {
  final id = (languageId ?? '').trim().toLowerCase();
  final ext = _extensionOf(path ?? '');
  final key = id.isNotEmpty ? id : ext;
  switch (key) {
    case 'dart':
      return PreviewCodeLanguage.dart;
    case 'python':
    case 'py':
      return PreviewCodeLanguage.python;
    case 'javascript':
    case 'js':
    case 'jsx':
    case 'mjs':
    case 'cjs':
      return PreviewCodeLanguage.javascript;
    case 'typescript':
    case 'ts':
    case 'tsx':
      return PreviewCodeLanguage.typescript;
    case 'go':
    case 'golang':
      return PreviewCodeLanguage.go;
    case 'json':
    case 'jsonc':
      return PreviewCodeLanguage.json;
    case 'yaml':
    case 'yml':
    case 'toml':
      return PreviewCodeLanguage.yaml;
    case 'sql':
      return PreviewCodeLanguage.sql;
    case 'shell':
    case 'bash':
    case 'sh':
    case 'zsh':
      return PreviewCodeLanguage.shell;
    default:
      return id == 'dart' || ext == 'dart'
          ? PreviewCodeLanguage.dart
          : PreviewCodeLanguage.generic;
  }
}

String _extensionOf(String path) {
  final normalized = path.replaceAll('\\', '/');
  final slash = normalized.lastIndexOf('/');
  final base = slash >= 0 ? normalized.substring(slash + 1) : normalized;
  final dot = base.lastIndexOf('.');
  if (dot <= 0 || dot == base.length - 1) return '';
  return base.substring(dot + 1).toLowerCase();
}

const Set<String> _dartKeywords = <String>{
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
  'int',
  'double',
  'num',
  'bool',
  'String',
  'List',
  'Map',
  'Set',
  'Future',
  'Stream',
  'Object',
};

const Set<String> _pythonKeywords = <String>{
  'False',
  'None',
  'True',
  'and',
  'as',
  'assert',
  'async',
  'await',
  'break',
  'class',
  'continue',
  'def',
  'del',
  'elif',
  'else',
  'except',
  'finally',
  'for',
  'from',
  'global',
  'if',
  'import',
  'in',
  'is',
  'lambda',
  'nonlocal',
  'not',
  'or',
  'pass',
  'raise',
  'return',
  'try',
  'while',
  'with',
  'yield',
  'self',
  'int',
  'str',
  'float',
  'list',
  'dict',
  'set',
  'bool',
};

const Set<String> _jsKeywords = <String>{
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'debugger',
  'default',
  'delete',
  'do',
  'else',
  'enum',
  'export',
  'extends',
  'false',
  'finally',
  'for',
  'function',
  'if',
  'import',
  'in',
  'instanceof',
  'let',
  'new',
  'null',
  'return',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'typeof',
  'var',
  'void',
  'while',
  'with',
  'yield',
  'async',
  'await',
  'of',
  'static',
  'get',
  'set',
};

const Set<String> _tsKeywords = <String>{
  ..._jsKeywords,
  'interface',
  'type',
  'implements',
  'private',
  'public',
  'protected',
  'readonly',
  'abstract',
  'declare',
  'namespace',
  'keyof',
  'number',
  'string',
  'boolean',
  'any',
  'unknown',
  'never',
};

const Set<String> _goKeywords = <String>{
  'break',
  'case',
  'chan',
  'const',
  'continue',
  'default',
  'defer',
  'else',
  'fallthrough',
  'for',
  'func',
  'go',
  'goto',
  'if',
  'import',
  'interface',
  'map',
  'package',
  'range',
  'return',
  'select',
  'struct',
  'switch',
  'type',
  'var',
  'nil',
  'true',
  'false',
  'iota',
  'string',
  'int',
  'int64',
  'bool',
  'byte',
  'rune',
  'error',
};

const Set<String> _jsonKeywords = <String>{'true', 'false', 'null'};

const Set<String> _yamlKeywords = <String>{
  'true',
  'false',
  'null',
  'yes',
  'no',
  'on',
  'off',
  '~',
};

const Set<String> _sqlKeywords = <String>{
  'select',
  'from',
  'where',
  'insert',
  'into',
  'values',
  'update',
  'set',
  'delete',
  'create',
  'table',
  'alter',
  'drop',
  'join',
  'left',
  'right',
  'inner',
  'outer',
  'on',
  'group',
  'by',
  'order',
  'limit',
  'offset',
  'and',
  'or',
  'not',
  'null',
  'as',
  'distinct',
  'having',
  'union',
  'all',
  'case',
  'when',
  'then',
  'else',
  'end',
};

const Set<String> _shellKeywords = <String>{
  'if',
  'then',
  'else',
  'elif',
  'fi',
  'for',
  'in',
  'do',
  'done',
  'while',
  'case',
  'esac',
  'function',
  'return',
  'export',
  'local',
  'echo',
  'cd',
  'exit',
  'true',
  'false',
  'set',
  'unset',
};

final Set<String> _genericKeywords = <String>{
  ..._dartKeywords,
  ..._pythonKeywords,
  ..._jsKeywords,
  ..._goKeywords,
};

Set<String> _keywordsFor(PreviewCodeLanguage language) {
  switch (language) {
    case PreviewCodeLanguage.dart:
      return _dartKeywords;
    case PreviewCodeLanguage.python:
      return _pythonKeywords;
    case PreviewCodeLanguage.javascript:
      return _jsKeywords;
    case PreviewCodeLanguage.typescript:
      return _tsKeywords;
    case PreviewCodeLanguage.go:
      return _goKeywords;
    case PreviewCodeLanguage.json:
      return _jsonKeywords;
    case PreviewCodeLanguage.yaml:
      return _yamlKeywords;
    case PreviewCodeLanguage.sql:
      return _sqlKeywords;
    case PreviewCodeLanguage.shell:
      return _shellKeywords;
    case PreviewCodeLanguage.generic:
      return _genericKeywords;
  }
}

String? _lineCommentMarker(PreviewCodeLanguage language) {
  switch (language) {
    case PreviewCodeLanguage.dart:
    case PreviewCodeLanguage.javascript:
    case PreviewCodeLanguage.typescript:
    case PreviewCodeLanguage.go:
      return '//';
    case PreviewCodeLanguage.python:
    case PreviewCodeLanguage.yaml:
    case PreviewCodeLanguage.shell:
      return '#';
    case PreviewCodeLanguage.sql:
      return '--';
    case PreviewCodeLanguage.json:
    case PreviewCodeLanguage.generic:
      return null;
  }
}

class PreviewCodePalette {
  const PreviewCodePalette({
    required this.base,
    required this.keyword,
    required this.string,
    required this.comment,
    required this.number,
    required this.punctuation,
  });

  final Color base;
  final Color keyword;
  final Color string;
  final Color comment;
  final Color number;
  final Color punctuation;
}

/// 轻量、线性扫描的安全代码高亮器：
/// - 不做嵌套指数回溯正则，按字符线性扫描；
/// - 单行超过 [previewHighlightMaxLineChars] 或高亮关闭时返回纯文本 span；
/// - 支持 Dart/Python/JS/TS/Go/JSON/YAML/SQL/Shell 的关键字、字符串、注释、
///   数字着色。
abstract final class PreviewCodeHighlighter {
  static TextSpan buildLineSpan(
    String line, {
    required TextStyle baseStyle,
    required PreviewCodePalette palette,
    String? languageId,
    String? path,
    bool highlight = true,
  }) {
    if (!highlight ||
        line.isEmpty ||
        line.length > previewHighlightMaxLineChars) {
      return TextSpan(
        text: line,
        style: baseStyle.copyWith(color: palette.base),
      );
    }
    final language = detectPreviewCodeLanguage(
      languageId: languageId,
      path: path,
    );
    final keywords = _keywordsFor(language);
    final commentMarker = _lineCommentMarker(language);
    final spans = <TextSpan>[];
    var index = 0;
    final length = line.length;

    void addPlain(int start, int end, {Color? color, FontStyle? fontStyle}) {
      if (end <= start) return;
      spans.add(
        TextSpan(
          text: line.substring(start, end),
          style: baseStyle.copyWith(
            color: color ?? palette.base,
            fontStyle: fontStyle,
          ),
        ),
      );
    }

    while (index < length) {
      final ch = line[index];

      if (commentMarker != null && line.startsWith(commentMarker, index)) {
        addPlain(
          index,
          length,
          color: palette.comment,
          fontStyle: FontStyle.italic,
        );
        break;
      }

      if (ch == '"' || ch == "'" || ch == '`') {
        final quote = ch;
        var end = index + 1;
        while (end < length) {
          final current = line[end];
          if (current == '\\' && end + 1 < length) {
            end += 2;
            continue;
          }
          if (current == quote) {
            end++;
            break;
          }
          end++;
        }
        addPlain(index, end, color: palette.string);
        index = end;
        continue;
      }

      if (_isDigit(ch) ||
          (ch == '.' && index + 1 < length && _isDigit(line[index + 1]))) {
        var end = index + 1;
        while (end < length) {
          final c = line[end];
          if (_isDigit(c) ||
              _isHexLetter(c) ||
              c == '.' ||
              c == '_' ||
              c == 'x' ||
              c == 'X') {
            end++;
          } else {
            break;
          }
        }
        addPlain(index, end, color: palette.number);
        index = end;
        continue;
      }

      if (_isIdentifierStart(ch)) {
        var end = index + 1;
        while (end < length && _isIdentifierPart(line[end])) {
          end++;
        }
        final word = line.substring(index, end);
        final isKeyword = keywords.contains(word);
        addPlain(index, end, color: isKeyword ? palette.keyword : palette.base);
        index = end;
        continue;
      }

      if (ch == ' ' || ch == '\t') {
        var end = index + 1;
        while (end < length && (line[end] == ' ' || line[end] == '\t')) {
          end++;
        }
        addPlain(index, end);
        index = end;
        continue;
      }

      addPlain(index, index + 1, color: palette.punctuation);
      index++;
    }
    if (spans.isEmpty) {
      return TextSpan(
        text: line,
        style: baseStyle.copyWith(color: palette.base),
      );
    }
    return TextSpan(style: baseStyle, children: spans);
  }
}

bool _isDigit(String c) {
  final code = c.codeUnitAt(0);
  return code >= 0x30 && code <= 0x39;
}

bool _isHexLetter(String c) {
  final code = c.codeUnitAt(0);
  return (code >= 0x41 && code <= 0x46) || (code >= 0x61 && code <= 0x66);
}

bool _isIdentifierStart(String c) {
  final code = c.codeUnitAt(0);
  return (code >= 0x41 && code <= 0x5A) ||
      (code >= 0x61 && code <= 0x7A) ||
      code == 0x5F ||
      code == 0x24;
}

bool _isIdentifierPart(String c) {
  final code = c.codeUnitAt(0);
  return _isIdentifierStart(c) || (code >= 0x30 && code <= 0x39);
}
