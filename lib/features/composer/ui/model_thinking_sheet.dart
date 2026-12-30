import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/composer_models.dart';

/// 弹出模型与思考等级选择 BottomSheet，返回选择结果（取消返回 null）。
Future<ModelThinkingSelection?> showModelThinkingSheet(
  BuildContext context, {
  required List<ComposerModelOption> models,
  String? currentModel,
  String? currentThinking,
}) {
  return showModalBottomSheet<ModelThinkingSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: ModelThinkingSheet(
          models: models,
          currentModel: currentModel,
          currentThinking: currentThinking,
        ),
      );
    },
  );
}

class ModelThinkingSheet extends StatefulWidget {
  const ModelThinkingSheet({
    super.key,
    required this.models,
    this.currentModel,
    this.currentThinking,
  });

  final List<ComposerModelOption> models;
  final String? currentModel;
  final String? currentThinking;

  @override
  State<ModelThinkingSheet> createState() => _ModelThinkingSheetState();
}

class _ModelThinkingSheetState extends State<ModelThinkingSheet> {
  String? _modelId;
  String _thinking = 'high';

  @override
  void initState() {
    super.initState();
    _modelId = widget.currentModel;
    if (_modelId == null && widget.models.isNotEmpty) {
      _modelId = widget.models.first.modelId;
    }
    _thinking = widget.currentThinking ?? _defaultThinking(_modelId);
  }

  String _defaultThinking(String? modelId) {
    for (final model in widget.models) {
      if (model.modelId == modelId && model.thinkingLevels.isNotEmpty) {
        return model.thinkingLevels.last;
      }
    }
    return 'high';
  }

  List<String> get _thinkingLevels {
    for (final model in widget.models) {
      if (model.modelId == _modelId) return model.thinkingLevels;
    }
    return const <String>['off', 'low', 'medium', 'high'];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.borderStrong,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.compModelThinkingTitle,
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (widget.models.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l10n.compSelectModel,
                key: const Key('model-thinking-empty'),
                style: TextStyle(color: tokens.textTertiary),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final model in widget.models)
                    ListTile(
                      key: Key('model-option-${model.modelId}'),
                      dense: true,
                      selected: _modelId == model.modelId,
                      title: Text(model.displayLabel),
                      trailing: _modelId == model.modelId
                          ? Icon(Icons.check, size: 18, color: tokens.brand)
                          : null,
                      onTap: () {
                        setState(() {
                          _modelId = model.modelId;
                          final levels = model.thinkingLevels;
                          if (!levels.contains(_thinking) &&
                              levels.isNotEmpty) {
                            _thinking = levels.last;
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.compThinkingLevelTitle,
            style: TextStyle(
              fontSize: tokens.fontSm,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final level in _thinkingLevels)
                ChoiceChip(
                  key: Key('thinking-option-$level'),
                  label: Text(level),
                  selected: _thinking == level,
                  onSelected: (_) => setState(() => _thinking = level),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('model-thinking-confirm'),
            onPressed: _modelId == null
                ? null
                : () => Navigator.of(context).pop(
                    ModelThinkingSelection(
                      modelId: _modelId!,
                      thinking: _thinking,
                    ),
                  ),
            child: Text(l10n.compConfirm),
          ),
        ],
      ),
    );
  }
}
