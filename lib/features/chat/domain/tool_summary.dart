import 'dart:convert';

import '../../../l10n/l10n.dart';

import 'item_model.dart';
import 'json_read.dart';

final RegExp _toolNameNoise = RegExp(r'[_\-\s]');

/// Bash/Shell 类工具归一化名集合（后台任务识别与摘要映射共用）。
const Set<String> bashToolNames = <String>{
  'bash',
  'shell',
  'exec',
  'terminal',
  'runcommand',
};

/// 归一化工具名：小写并去除下划线/连字符/空白（对齐官方 `normalizeToolName`）。
String normalizeToolName(String name) {
  return name.toLowerCase().replaceAll(_toolNameNoise, '');
}

/// 取文本首行（去除首尾空白）；`skipBlankLines` 为 true 时跳过前导空行。
///
/// 用 `indexOf` 逐行扫描，避免为整段文本分配 `split('\n')` 列表。
String firstLineOf(String text, {bool skipBlankLines = true}) {
  if (text.isEmpty) return '';
  if (!skipBlankLines) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    final newline = trimmed.indexOf('\n');
    final line = newline < 0 ? trimmed : trimmed.substring(0, newline);
    return line.trim();
  }
  var start = 0;
  while (start < text.length) {
    final newline = text.indexOf('\n', start);
    final end = newline < 0 ? text.length : newline;
    final line = text.substring(start, end).trim();
    if (line.isNotEmpty) return line;
    if (newline < 0) break;
    start = newline + 1;
  }
  return '';
}

/// 工具一行摘要（§7.2(C) 工具卡片渲染映射）。
String toolSummaryOf(ToolCallItem item, AppLocalizations l10n) {
  final input = _ToolInput(item);
  final normalized = normalizeToolName(item.name);
  final fallbackName = item.name.isEmpty ? 'tool' : item.name;

  if (normalized.startsWith('mcp')) {
    final parts = item.name.split('__');
    if (parts.length >= 3) {
      return '${parts[1]} · ${parts.sublist(2).join('__')}';
    }
    return item.name;
  }

  if (bashToolNames.contains(normalized)) {
    final command = input.string(['command', 'cmd', 'script']);
    if (command != null) return '\$ ${firstLineOf(command)}';
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    final inputLine = firstLineOf(item.inputText);
    if (inputLine.isNotEmpty) return '\$ $inputLine';
    return fallbackName;
  }

  if (normalized == 'read' || normalized == 'readfile') {
    final path = input.string(['file_path', 'path', 'filePath', 'file']);
    if (path != null) {
      final range = _readRange(input);
      return range == null ? path : '$path:$range';
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return fallbackName;
  }

  if (normalized == 'edit' ||
      normalized == 'write' ||
      normalized == 'multiedit' ||
      normalized == 'create' ||
      normalized == 'strreplace') {
    final path = input.string(['file_path', 'path', 'filePath', 'file']);
    final stats = _diffStats(input);
    if (path != null) {
      return stats == null ? path : '$path $stats';
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return fallbackName;
  }

  if (normalized == 'grep' ||
      normalized == 'search' ||
      normalized == 'glob' ||
      normalized == 'find' ||
      normalized == 'rg') {
    final pattern = input.string(['pattern', 'query', 'glob', 'regex']);
    final hits = _hitCount(input);
    if (pattern != null) {
      return hits == null ? pattern : l10n.chatToolMatches(hits, pattern);
    }
    if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
    return hits == null
        ? fallbackName
        : l10n.chatToolMatches(hits, fallbackName);
  }

  if (normalized == 'agent' ||
      normalized == 'task' ||
      normalized == 'swarm' ||
      normalized == 'subagent') {
    final description = input.string([
      'description',
      'prompt',
      'task',
      'subagent_type',
      'title',
    ]);
    if (description != null) return description;
    final refs = item.agentRefs.length;
    if (refs > 0) {
      return refs == 1
          ? l10n.chatToolDispatchOne
          : l10n.chatToolDispatchMany(refs);
    }
    return fallbackName;
  }

  if (normalized == 'plan' ||
      normalized == 'plantool' ||
      normalized == 'exitplanmode' ||
      normalized == 'planreview') {
    final display = item.display;
    if (display is Map) {
      final review = display['review'];
      if (review is Map) {
        final state = readString(review['state']);
        if (state != null) return l10n.chatToolPlanReviewWithState(state);
      }
    }
    return l10n.chatToolPlanReview;
  }

  if (normalized == 'todo' ||
      normalized == 'todowrite' ||
      normalized == 'updateplan' ||
      normalized == 'updatetodos') {
    final progress = _todoProgress(input, l10n);
    return progress ?? l10n.chatToolUpdateTodos;
  }

  if (normalized == 'goal' || normalized == 'updategoal') {
    final objective = input.string(['objective', 'title', 'goal']);
    final label = l10n.chatToolGoal;
    return objective == null ? label : '$label · $objective';
  }

  if (normalized == 'askquestion' ||
      normalized == 'askuserquestion' ||
      normalized == 'question' ||
      normalized == 'ask') {
    final question = _askQuestionSummary(input);
    final label = l10n.chatToolAskQuestion;
    return question == null ? label : '$label · $question';
  }

  if (normalized == 'skill' || normalized == 'skillactivate') {
    final name = input.string(['name', 'skill', 'skill_name']);
    final label = l10n.chatToolSkill;
    return name == null ? label : '$label · $name';
  }

  if (normalized == 'backgroundtask' ||
      normalized == 'waitfor' ||
      normalized == 'cron') {
    final command = input.string(['command', 'description', 'title']);
    if (command != null) return firstLineOf(command);
    return fallbackName;
  }

  final scalar = _firstScalar(input);
  if (scalar != null) return '$fallbackName · $scalar';
  if (item.isInputStage) return l10n.chatToolPreparing(fallbackName);
  return fallbackName;
}

/// 单次摘要计算内共享的参数视图：`inputText` 最多只 `jsonDecode` 一次。
class _ToolInput {
  _ToolInput(this.item);

  final ToolCallItem item;
  Map<String, dynamic>? _parsed;
  bool _parseAttempted = false;

  Map<String, dynamic>? get parsed {
    if (!_parseAttempted) {
      _parseAttempted = true;
      _parsed = _tryParseObject(item.inputText);
    }
    return _parsed;
  }

  String? string(List<String> keys) {
    final fromFields = _mapString(item.fields, keys);
    if (fromFields != null) return fromFields;
    final input = item.input;
    if (input is Map) {
      final fromInput = _mapString(Map<String, dynamic>.from(input), keys);
      if (fromInput != null) return fromInput;
    }
    final decoded = parsed;
    if (decoded != null) {
      final fromParsed = _mapString(decoded, keys);
      if (fromParsed != null) return fromParsed;
    }
    for (final key in keys) {
      final partial = _partialJsonString(item.inputText, key);
      if (partial != null) return partial;
    }
    return null;
  }

  int? intValue(List<String> keys) {
    final fromFields = _mapInt(item.fields, keys);
    if (fromFields != null) return fromFields;
    final input = item.input;
    if (input is Map) {
      final fromInput = _mapInt(Map<String, dynamic>.from(input), keys);
      if (fromInput != null) return fromInput;
    }
    final decoded = parsed;
    if (decoded != null) {
      final fromParsed = _mapInt(decoded, keys);
      if (fromParsed != null) return fromParsed;
    }
    return null;
  }
}

String? _mapString(Map<String, dynamic>? map, List<String> keys) {
  if (map == null) return null;
  for (final key in keys) {
    final value = map[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

int? _mapInt(Map<String, dynamic>? map, List<String> keys) {
  if (map == null) return null;
  for (final key in keys) {
    final value = readInt(map[key]);
    if (value != null) return value;
  }
  return null;
}

Map<String, dynamic>? _tryParseObject(String inputText) {
  final trimmed = inputText.trim();
  if (trimmed.isEmpty) return null;
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
  return null;
}

class _PartialKeyPatterns {
  _PartialKeyPatterns(String key)
    : closed = RegExp(
        '"${RegExp.escape(key)}"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)"',
      ),
      open = RegExp('"${RegExp.escape(key)}"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)');

  final RegExp closed;
  final RegExp open;
}

final Map<String, _PartialKeyPatterns> _partialKeyPatterns =
    <String, _PartialKeyPatterns>{};

_PartialKeyPatterns _partialPatternsFor(String key) {
  final cached = _partialKeyPatterns[key];
  if (cached != null) return cached;
  final patterns = _PartialKeyPatterns(key);
  _partialKeyPatterns[key] = patterns;
  return patterns;
}

String? _partialJsonString(String text, String key) {
  if (text.isEmpty) return null;
  final patterns = _partialPatternsFor(key);
  // 流式参数尚未闭合（例如 `{"command":"echo hi`）：回退到吞到文本末尾的容错提取。
  final match =
      patterns.closed.firstMatch(text) ?? patterns.open.firstMatch(text);
  if (match == null) return null;
  final raw = match.group(1)!;
  try {
    final decoded = jsonDecode('"$raw"');
    if (decoded is String && decoded.trim().isNotEmpty) return decoded.trim();
  } catch (_) {
    if (raw.trim().isNotEmpty) return raw.trim();
  }
  return null;
}

String? _readRange(_ToolInput input) {
  final explicit = input.string(['line_range', 'lineRange']);
  if (explicit != null) return explicit;
  final offset = input.intValue(['offset', 'start_line', 'startLine']);
  final limit = input.intValue(['limit', 'line_count', 'lineCount']);
  if (offset == null && limit == null) return null;
  if (offset != null && limit != null && limit > 0) {
    return '$offset-${offset + limit - 1}';
  }
  if (offset != null) return '$offset';
  return limit == null ? null : '$limit';
}

String? _diffStats(_ToolInput input) {
  final added = input.intValue([
    'lines_added',
    'linesAdded',
    'added_lines',
    'added',
    'insertions',
  ]);
  final removed = input.intValue([
    'lines_removed',
    'linesRemoved',
    'removed_lines',
    'removed',
    'deletions',
  ]);
  if (added == null && removed == null) return null;
  final buffer = StringBuffer();
  if (added != null) buffer.write('+$added');
  if (removed != null) {
    if (buffer.isNotEmpty) buffer.write(' ');
    buffer.write('-$removed');
  }
  return buffer.toString();
}

int? _hitCount(_ToolInput input) {
  final direct = input.intValue(['count', 'total_matches', 'total', 'hits']);
  if (direct != null) return direct;
  final fields = input.item.fields;
  final matches = fields?['matches'] ?? fields?['results'];
  if (matches is List) return matches.length;
  final rawInput = input.item.input;
  if (rawInput is Map) {
    final inputMatches = rawInput['matches'];
    if (inputMatches is List) return inputMatches.length;
  }
  return null;
}

String? _todoProgress(_ToolInput input, AppLocalizations l10n) {
  final lists = <dynamic>[];
  final fields = input.item.fields;
  if (fields != null) {
    if (fields['items'] is List) lists.add(fields['items']);
    if (fields['todos'] is List) lists.add(fields['todos']);
  }
  final rawInput = input.item.input;
  if (rawInput is Map) {
    if (rawInput['items'] is List) lists.add(rawInput['items']);
    if (rawInput['todos'] is List) lists.add(rawInput['todos']);
  }
  final parsed = input.parsed;
  if (parsed != null && parsed['items'] is List) lists.add(parsed['items']);
  for (final list in lists) {
    final entries = readMapList(list);
    if (entries.isEmpty) continue;
    var done = 0;
    String? current;
    for (final entry in entries) {
      final status = readString(entry['status']);
      if (status == 'done') done++;
      if (status == 'in_progress' && current == null) {
        current = readString(entry['title']) ?? readString(entry['content']);
      }
    }
    final total = entries.length;
    final base = l10n.chatToolTodoProgress(done, total);
    return current == null ? base : '$base · $current';
  }
  return null;
}

String? _askQuestionSummary(_ToolInput input) {
  final sources = <Map<String, dynamic>>[];
  final fields = input.item.fields;
  if (fields != null) sources.add(fields);
  final rawInput = input.item.input;
  if (rawInput is Map) sources.add(Map<String, dynamic>.from(rawInput));
  final parsed = input.parsed;
  if (parsed != null) sources.add(parsed);
  for (final source in sources) {
    final questions = readMapList(source['questions']);
    if (questions.isNotEmpty) {
      final first = questions.first;
      final text =
          readString(first['question']) ??
          readString(first['header']) ??
          readString(first['prompt']);
      if (text != null && text.trim().isNotEmpty) {
        return firstLineOf(text);
      }
    }
    final single =
        readString(source['question']) ?? readString(source['prompt']);
    if (single != null && single.trim().isNotEmpty) {
      return firstLineOf(single);
    }
  }
  return null;
}

String? _firstScalar(_ToolInput input) {
  final fromFields = _firstScalarOf(input.item.fields);
  if (fromFields != null) return fromFields;
  final rawInput = input.item.input;
  if (rawInput is Map) {
    final fromInput = _firstScalarOf(Map<String, dynamic>.from(rawInput));
    if (fromInput != null) return fromInput;
  }
  final parsed = input.parsed;
  if (parsed != null) {
    final fromParsed = _firstScalarOf(parsed);
    if (fromParsed != null) return fromParsed;
  }
  return null;
}

String? _firstScalarOf(Map<String, dynamic>? map) {
  if (map == null) return null;
  for (final entry in map.entries) {
    final value = entry.value;
    if (value is String && value.trim().isNotEmpty) {
      return _clip(value.trim(), 80);
    }
    if (value is num || value is bool) {
      return value.toString();
    }
  }
  return null;
}

String _clip(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  return '${text.substring(0, maxChars)}…';
}
