/// 将撤回成功的排队消息文本合并回当前输入框草稿：保留已有草稿不覆盖，
/// 追加在末尾并以单换行分隔多条消息。
String mergeWithdrawnTextsIntoDraft(
  String currentDraftText,
  List<String> withdrawnTexts,
) {
  final cleaned = <String>[
    for (final text in withdrawnTexts)
      if (text.trim().isNotEmpty) text.trim(),
  ];
  if (cleaned.isEmpty) return currentDraftText;
  final existing = currentDraftText.trimRight();
  final incoming = cleaned.join('\n');
  return existing.isEmpty ? incoming : '$existing\n$incoming';
}
