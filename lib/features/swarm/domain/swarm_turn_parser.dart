/// 子 agent 历史轮次（只读 REST turns）容错解析。
library;

class SwarmTurnPreview {
  const SwarmTurnPreview({
    required this.turnId,
    this.ordinal,
    this.status,
    this.userText = '',
    this.assistantText = '',
  });

  final String turnId;
  final int? ordinal;
  final String? status;
  final String userText;
  final String assistantText;

  bool get isEmpty => userText.isEmpty && assistantText.isEmpty;
}

String _stringOf(Object? value) {
  if (value is String) return value;
  return '';
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String _extractText(Object? value) {
  if (value is String) return value;
  if (value is List) {
    final parts = <String>[];
    for (final entry in value) {
      final part = _extractText(entry);
      if (part.isNotEmpty) parts.add(part);
    }
    return parts.join('\n');
  }
  if (value is Map) {
    for (final key in const <String>['text', 'content', 'body', 'markdown']) {
      if (value.containsKey(key)) {
        final extracted = _extractText(value[key]);
        if (extracted.isNotEmpty) return extracted;
      }
    }
  }
  return '';
}

String _extractItemText(Map<dynamic, dynamic> item) {
  for (final key in const <String>[
    'text',
    'content',
    'title',
    'summary',
    'message',
  ]) {
    final extracted = _extractText(item[key]);
    if (extracted.isNotEmpty) return extracted;
  }
  final payload = item['payload'];
  if (payload is Map) {
    return _extractItemText(payload);
  }
  return '';
}

String _itemKind(Map<dynamic, dynamic> item) {
  final type = _stringOf(item['type']).toLowerCase();
  if (type.isNotEmpty) return type;
  final kind = _stringOf(item['kind']).toLowerCase();
  if (kind.isNotEmpty) return kind;
  return _stringOf(item['role']).toLowerCase();
}

bool _isUserKind(String kind) {
  return kind.contains('user') || kind == 'prompt' || kind == 'input';
}

bool _isAssistantKind(String kind) {
  return kind.contains('assistant') ||
      kind == 'text' ||
      kind == 'message' ||
      kind == 'response' ||
      kind == 'output';
}

/// 把上游 `GET .../turns` 返回的轮次列表解析为只读展示预览。
List<SwarmTurnPreview> parseSwarmTurns(List<Map<String, dynamic>> turns) {
  final result = <SwarmTurnPreview>[];
  for (var i = 0; i < turns.length; i++) {
    final turn = turns[i];
    final turnId = _stringOf(turn['turn_id']).isNotEmpty
        ? _stringOf(turn['turn_id'])
        : (_stringOf(turn['id']).isNotEmpty
              ? _stringOf(turn['id'])
              : 'turn-$i');
    final ordinal = _intOf(turn['ordinal']);
    final status = _stringOf(turn['status']);

    final userParts = <String>[];
    final assistantParts = <String>[];

    final items = turn['items'];
    if (items is List) {
      for (final entry in items) {
        if (entry is! Map) continue;
        final kind = _itemKind(entry);
        final text = _extractItemText(entry);
        if (text.isEmpty) continue;
        if (_isUserKind(kind)) {
          userParts.add(text);
        } else if (_isAssistantKind(kind) || kind.isEmpty) {
          assistantParts.add(text);
        }
      }
    }

    if (userParts.isEmpty) {
      for (final key in const <String>['prompt', 'user_text', 'input']) {
        final text = _extractText(turn[key]);
        if (text.isNotEmpty) {
          userParts.add(text);
          break;
        }
      }
    }
    if (assistantParts.isEmpty) {
      for (final key in const <String>[
        'assistant_text',
        'output',
        'result',
        'text',
        'title',
        'summary',
      ]) {
        final text = _extractText(turn[key]);
        if (text.isNotEmpty) {
          assistantParts.add(text);
          break;
        }
      }
    }

    result.add(
      SwarmTurnPreview(
        turnId: turnId,
        ordinal: ordinal,
        status: status.isEmpty ? null : status,
        userText: userParts.join('\n'),
        assistantText: assistantParts.join('\n'),
      ),
    );
  }
  return result;
}
