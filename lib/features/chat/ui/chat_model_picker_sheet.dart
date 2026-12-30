import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import 'chat_models.dart';

/// 弹出模型与思考等级选择 BottomSheet，返回选择结果；取消返回 null。
Future<ModelThinkingSelection?> showModelThinkingPickerSheet(
  BuildContext context, {
  required List<ModelOption> models,
  ModelThinkingSelection? initialSelection,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<ModelThinkingSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.8),
        child: ModelThinkingPickerSheet(
          models: models,
          initialSelection: initialSelection,
        ),
      );
    },
  );
}

/// 模型与 thinking 档位选择面板。
class ModelThinkingPickerSheet extends StatefulWidget {
  const ModelThinkingPickerSheet({
    super.key,
    required this.models,
    this.initialSelection,
  });

  final List<ModelOption> models;
  final ModelThinkingSelection? initialSelection;

  @override
  State<ModelThinkingPickerSheet> createState() =>
      _ModelThinkingPickerSheetState();
}

class _ModelThinkingPickerSheetState extends State<ModelThinkingPickerSheet> {
  String? _selectedModelId;
  String _selectedThinking = 'medium';

  @override
  void initState() {
    super.initState();
    _selectInitial();
  }

  void _selectInitial() {
    if (widget.models.isEmpty) {
      _selectedModelId = null;
      _selectedThinking = 'medium';
      return;
    }
    final initial = widget.initialSelection;
    final matched = initial == null
        ? null
        : widget.models.cast<ModelOption?>().firstWhere(
            (model) => model?.id == initial.modelId,
            orElse: () => null,
          );
    final model = matched ?? widget.models.first;
    _selectedModelId = model.id;
    final efforts = model.supportEfforts.isEmpty
        ? ModelOption.defaultEfforts
        : model.supportEfforts;
    final preferred = initial?.thinking;
    if (preferred != null && efforts.contains(preferred)) {
      _selectedThinking = preferred;
    } else if (efforts.contains(model.defaultEffort)) {
      _selectedThinking = model.defaultEffort;
    } else {
      _selectedThinking = efforts.first;
    }
  }

  ModelOption? get _selectedModel {
    final id = _selectedModelId;
    if (id == null) return null;
    for (final model in widget.models) {
      if (model.id == id) return model;
    }
    return widget.models.isEmpty ? null : widget.models.first;
  }

  void _selectModel(ModelOption model) {
    final efforts = model.supportEfforts.isEmpty
        ? ModelOption.defaultEfforts
        : model.supportEfforts;
    setState(() {
      _selectedModelId = model.id;
      if (!efforts.contains(_selectedThinking)) {
        _selectedThinking = efforts.contains(model.defaultEffort)
            ? model.defaultEffort
            : efforts.first;
      }
    });
  }

  void _confirm() {
    final model = _selectedModel;
    if (model == null) return;
    Navigator.of(context).pop(
      ModelThinkingSelection(modelId: model.id, thinking: _selectedThinking),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final theme = Theme.of(context);
    final l10n = L10n.of(context);
    final selectedModel = _selectedModel;
    final efforts = selectedModel == null
        ? const <String>[]
        : (selectedModel.supportEfforts.isEmpty
              ? ModelOption.defaultEfforts
              : selectedModel.supportEfforts);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.chatModelPickerTitle,
                    key: const Key('model-picker-title'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('model-picker-close'),
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.models.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        l10n.chatNoModels,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                    ),
                  for (final model in widget.models)
                    InkWell(
                      key: ValueKey('model-option-${model.id}'),
                      borderRadius: BorderRadius.circular(tokens.radiusMd),
                      onTap: () => _selectModel(model),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: model.id == _selectedModelId
                              ? tokens.brandSoft
                              : tokens.bgSurface,
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                          border: Border.all(
                            color: model.id == _selectedModelId
                                ? tokens.brand
                                : tokens.borderSubtle,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              model.id == _selectedModelId
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              size: 18,
                              color: model.id == _selectedModelId
                                  ? tokens.brand
                                  : tokens.textTertiary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    model.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: tokens.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (model.label != model.id)
                                    Text(
                                      model.id,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: tokens.textTertiary,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.chatThinkingLevel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final effort in efforts)
                        InkWell(
                          key: ValueKey('thinking-option-$effort'),
                          borderRadius: BorderRadius.circular(999),
                          onTap: () =>
                              setState(() => _selectedThinking = effort),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: effort == _selectedThinking
                                  ? tokens.brandSoft
                                  : tokens.bgSurface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: effort == _selectedThinking
                                    ? tokens.brand
                                    : tokens.borderSubtle,
                              ),
                            ),
                            child: Text(
                              effort,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: effort == _selectedThinking
                                    ? tokens.brand
                                    : tokens.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: FilledButton(
              key: const Key('model-picker-confirm'),
              onPressed: selectedModel == null ? null : _confirm,
              child: Text(l10n.chatConfirm),
            ),
          ),
        ],
      ),
    );
  }
}
