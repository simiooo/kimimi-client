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
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: KimiTokens.of(context).bgElevated,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (sheetContext) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.82),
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
  late final TextEditingController _searchController;
  String? _selectedModelId;
  String _selectedThinking = 'medium';
  String? _recentModelId;
  String? _providerFilter;
  bool _showThinkingOptions = false;
  bool _showProviderOptions = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _selectInitial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectInitial() {
    if (widget.models.isEmpty) {
      _selectedModelId = null;
      _selectedThinking = 'medium';
      _recentModelId = null;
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
    _recentModelId = model.id;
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

  List<String> _effortsOf(ModelOption? model) {
    if (model == null) return const <String>[];
    return model.supportEfforts.isEmpty
        ? ModelOption.defaultEfforts
        : model.supportEfforts;
  }

  List<String> get _providers {
    final providers = <String>{};
    for (final model in widget.models) {
      if (model.providerLabel.isNotEmpty) providers.add(model.providerLabel);
    }
    final list = providers.toList()..sort();
    return list;
  }

  List<ModelOption> get _filteredModels {
    final query = _searchController.text.trim().toLowerCase();
    return widget.models
        .where((model) {
          if (_providerFilter != null &&
              model.providerLabel != _providerFilter) {
            return false;
          }
          if (query.isEmpty) return true;
          return model.label.toLowerCase().contains(query) ||
              model.id.toLowerCase().contains(query) ||
              model.providerLabel.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  String _providerLabel(AppLocalizations l10n) {
    final filter = _providerFilter;
    if (filter != null && filter.isNotEmpty) return filter;
    final selected = _selectedModel;
    if (selected != null && selected.providerLabel.isNotEmpty) {
      return selected.providerLabel;
    }
    return l10n.modelProviderDefault;
  }

  String _effortLabel(String effort) {
    if (effort.isEmpty) return effort;
    return '${effort[0].toUpperCase()}${effort.substring(1)}';
  }

  void _selectModel(ModelOption model) {
    final efforts = _effortsOf(model);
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
    final l10n = L10n.of(context);
    final selectedModel = _selectedModel;
    final efforts = _effortsOf(selectedModel);
    final filtered = _filteredModels;
    final recent = filtered
        .where((model) => model.id == _recentModelId)
        .toList(growable: false);
    final others = filtered
        .where((model) => model.id != _recentModelId)
        .toList(growable: false);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.modelSwitchTitle,
                      key: const Key('model-picker-title'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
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
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: tokens.bgCanvas,
                  borderRadius: BorderRadius.circular(28),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 18, color: tokens.textTertiary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('model-search-field'),
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 15,
                          color: tokens.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.modelSearchHint,
                          hintStyle: TextStyle(
                            color: tokens.textTertiary,
                            fontSize: 15,
                          ),
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(right: 8, top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.models.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          l10n.chatNoModels,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.textTertiary,
                          ),
                        ),
                      )
                    else if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.compMentionEmpty,
                          key: const Key('model-picker-no-match'),
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.textTertiary,
                          ),
                        ),
                      )
                    else ...[
                      if (recent.isNotEmpty) ...[
                        _sectionLabel(tokens, l10n.modelRecentlyUsed),
                        for (final model in recent)
                          _buildModelRow(context, tokens, model),
                      ],
                      if (others.isNotEmpty) ...[
                        if (recent.isNotEmpty) const SizedBox(height: 8),
                        _sectionLabel(tokens, l10n.modelAllModels),
                        for (final model in others)
                          _buildModelRow(context, tokens, model),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(height: 1, color: tokens.borderSubtle),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMenuRow(
                    context,
                    key: const Key('model-picker-provider-row'),
                    icon: Icons.hub_outlined,
                    title: l10n.modelProviderRow,
                    trailing: _providerLabel(l10n),
                    onTap: () => setState(
                      () => _showProviderOptions = !_showProviderOptions,
                    ),
                  ),
                  if (_showProviderOptions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _filterChip(
                            context,
                            key: const Key('model-provider-option-all'),
                            label: l10n.modelProviderAll,
                            selected: _providerFilter == null,
                            onTap: () => setState(() {
                              _providerFilter = null;
                              _showProviderOptions = false;
                            }),
                          ),
                          for (var i = 0; i < _providers.length; i++)
                            _filterChip(
                              context,
                              key: Key('model-provider-option-$i'),
                              label: _providers[i],
                              selected: _providerFilter == _providers[i],
                              onTap: () => setState(() {
                                _providerFilter = _providers[i];
                                _showProviderOptions = false;
                              }),
                            ),
                        ],
                      ),
                    ),
                  _buildMenuRow(
                    context,
                    key: const Key('model-picker-thinking-row'),
                    icon: Icons.psychology_outlined,
                    title: l10n.modelThinkingRow,
                    trailing: _effortLabel(_selectedThinking),
                    onTap: () => setState(
                      () => _showThinkingOptions = !_showThinkingOptions,
                    ),
                  ),
                  if (_showThinkingOptions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final effort in efforts)
                            _filterChip(
                              context,
                              key: ValueKey('thinking-option-$effort'),
                              label: _effortLabel(effort),
                              selected: effort == _selectedThinking,
                              onTap: () => setState(() {
                                _selectedThinking = effort;
                                _showThinkingOptions = false;
                              }),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                key: const Key('model-picker-confirm'),
                onPressed: selectedModel == null ? null : _confirm,
                child: Text(l10n.chatConfirm),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(KimiTokens tokens, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: tokens.textTertiary,
        ),
      ),
    );
  }

  Widget _buildModelRow(
    BuildContext context,
    KimiTokens tokens,
    ModelOption model,
  ) {
    final selected = model.id == _selectedModelId;
    final provider = model.providerLabel;
    return InkWell(
      key: ValueKey('model-option-${model.id}'),
      borderRadius: BorderRadius.circular(20),
      onTap: () => _selectModel(model),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? kimiSelectedFill(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    model.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (model.label != model.id || provider.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        provider.isNotEmpty
                            ? (model.label == model.id
                                  ? provider
                                  : '$provider · ${model.id}')
                            : model.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (selected)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.check, size: 20, color: tokens.brand),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuRow(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String title,
    required String trailing,
    required VoidCallback onTap,
  }) {
    final tokens = KimiTokens.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 20, color: tokens.textSecondary),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: tokens.textPrimary,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  trailing,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: tokens.textSecondary),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: tokens.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tokens = KimiTokens.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? kimiSelectedFill(context) : tokens.bgCanvas,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.textPrimary : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}
