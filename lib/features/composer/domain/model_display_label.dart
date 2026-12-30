import 'composer_models.dart';

/// 解析模型展示名：优先模型目录中配置的展示名称，缺失时才回退到模型 ID。
String resolveModelDisplayLabel({
  required String modelId,
  List<ComposerModelOption> models = const <ComposerModelOption>[],
  String? fallbackLabel,
}) {
  final id = modelId.trim();
  if (id.isEmpty) {
    final fallback = fallbackLabel?.trim() ?? '';
    return fallback;
  }
  for (final option in models) {
    if (option.modelId == id) return option.displayLabel;
  }
  final shortId = id.contains('/') ? id.substring(id.lastIndexOf('/') + 1) : id;
  if (shortId.isNotEmpty) {
    for (final option in models) {
      final candidate = option.modelId;
      final candidateShort = candidate.contains('/')
          ? candidate.substring(candidate.lastIndexOf('/') + 1)
          : candidate;
      if (candidateShort == shortId &&
          (option.label?.trim().isNotEmpty ?? false)) {
        return option.displayLabel;
      }
    }
  }
  final fallback = fallbackLabel?.trim() ?? '';
  if (fallback.isNotEmpty && fallback != id) return fallback;
  return shortId.isNotEmpty ? shortId : id;
}
