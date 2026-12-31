import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/scope_picker_bar.dart';
import '../../../l10n/l10n.dart';
import '../domain/composer_config_scope.dart';
import '../domain/composer_models.dart';

/// 弹出模型与思考等级选择 BottomSheet，返回选择结果（取消返回 null）。
Future<ModelThinkingSelection?> showModelThinkingSheet(
  BuildContext context, {
  required List<ComposerModelOption> models,
  String? currentModel,
  String? currentThinking,
  bool enableScopePicker = false,
  String initialScope = 'session',
  Map<String, ModelThinkingSelection>? scopeValues,
  Set<String>? scopeHasOverride,
  Map<String, ComposerConfigScope?>? scopeInheritedFrom,
  void Function(String scope)? onClearScope,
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
        child: ModelThinkingSheet(
          models: models,
          currentModel: currentModel,
          currentThinking: currentThinking,
          enableScopePicker: enableScopePicker,
          initialScope: initialScope,
          scopeValues: scopeValues,
          scopeHasOverride: scopeHasOverride,
          scopeInheritedFrom: scopeInheritedFrom,
          onClearScope: onClearScope,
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
    this.enableScopePicker = false,
    this.initialScope = 'session',
    this.scopeValues,
    this.scopeHasOverride,
    this.scopeInheritedFrom,
    this.onClearScope,
  });

  final List<ComposerModelOption> models;
  final String? currentModel;
  final String? currentThinking;
  final bool enableScopePicker;
  final String initialScope;
  final Map<String, ModelThinkingSelection>? scopeValues;
  final Set<String>? scopeHasOverride;
  final Map<String, ComposerConfigScope?>? scopeInheritedFrom;
  final void Function(String scope)? onClearScope;

  @override
  State<ModelThinkingSheet> createState() => _ModelThinkingSheetState();
}

class _ModelThinkingSheetState extends State<ModelThinkingSheet> {
  late final TextEditingController _searchController;
  String? _modelId;
  String _thinking = 'high';
  String? _recentModelId;
  String? _providerFilter;
  bool _showThinkingOptions = false;
  bool _showProviderOptions = false;
  late String _scope;

  @override
  void initState() {
    super.initState();
    _scope = ComposerConfigScopeLabels.fromName(widget.initialScope).name;
    _searchController = TextEditingController();
    final models = _effectiveModels;
    final current = widget.currentModel;
    if (current != null &&
        current.isNotEmpty &&
        models.any((m) => m.modelId == current)) {
      _modelId = current;
    } else if (models.isNotEmpty) {
      _modelId = models.first.modelId;
    }
    _thinking = widget.currentThinking ?? _defaultThinking(_modelId);
    final scopeSaved = widget.scopeValues?[_scope];
    if (scopeSaved != null && scopeSaved.modelId.isNotEmpty) {
      _modelId = scopeSaved.modelId;
      _thinking = scopeSaved.thinking;
    }
    _recentModelId = _modelId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ComposerModelOption> get _effectiveModels {
    if (widget.models.isNotEmpty) return widget.models;
    final current = widget.currentModel?.trim() ?? '';
    if (current.isEmpty) return const <ComposerModelOption>[];
    return <ComposerModelOption>[ComposerModelOption(modelId: current)];
  }

  ComposerModelOption? get _selectedModel {
    final id = _modelId;
    if (id == null) return null;
    for (final model in _effectiveModels) {
      if (model.modelId == id) return model;
    }
    return _effectiveModels.isEmpty ? null : _effectiveModels.first;
  }

  String _defaultThinking(String? modelId) {
    for (final model in _effectiveModels) {
      if (model.modelId == modelId && model.thinkingLevels.isNotEmpty) {
        return model.thinkingLevels.last;
      }
    }
    return 'high';
  }

  List<String> get _thinkingLevels {
    for (final model in _effectiveModels) {
      if (model.modelId == _modelId) return model.thinkingLevels;
    }
    return const <String>['off', 'low', 'medium', 'high'];
  }

  List<String> get _providers {
    final providers = <String>{};
    for (final model in _effectiveModels) {
      final provider = model.providerLabel;
      if (provider.isNotEmpty) providers.add(provider);
    }
    final list = providers.toList()..sort();
    return list;
  }

  List<ComposerModelOption> get _filteredModels {
    final query = _searchController.text.trim().toLowerCase();
    return _effectiveModels
        .where((model) {
          if (_providerFilter != null &&
              model.providerLabel != _providerFilter) {
            return false;
          }
          if (query.isEmpty) return true;
          return model.displayLabel.toLowerCase().contains(query) ||
              model.modelId.toLowerCase().contains(query) ||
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

  String _effortLabel(String level) {
    if (level.isEmpty) return level;
    return '${level[0].toUpperCase()}${level.substring(1)}';
  }

  void _selectModel(ComposerModelOption model) {
    setState(() {
      _modelId = model.modelId;
      final levels = model.thinkingLevels;
      if (!levels.contains(_thinking) && levels.isNotEmpty) {
        _thinking = levels.last;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final models = _filteredModels;
    final recent = models
        .where((model) => model.modelId == _recentModelId)
        .toList(growable: false);
    final others = models
        .where((model) => model.modelId != _recentModelId)
        .toList(growable: false);
    final hasAnyModels = _effectiveModels.isNotEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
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
            const SizedBox(height: 14),
            Text(
              l10n.modelSwitchTitle,
              key: const Key('model-switch-title'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: tokens.bgCanvas,
                borderRadius: BorderRadius.circular(28),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: <Widget>[
                  Icon(Icons.search, size: 18, color: tokens.textTertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('model-search-field'),
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontSize: 15, color: tokens.textPrimary),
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
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (widget.enableScopePicker)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ScopePickerBar(
                          key: const Key('model-scope-picker'),
                          selected: ComposerConfigScopeLabels.fromName(_scope),
                          hasOverride:
                              widget.scopeHasOverride?.contains(_scope) ??
                              false,
                          inheritedSource: widget.scopeInheritedFrom?[_scope],
                          onChanged: (scope) {
                            setState(() {
                              _scope = scope.name;
                              final saved = widget.scopeValues?[scope.name];
                              if (saved != null && saved.modelId.isNotEmpty) {
                                _modelId = saved.modelId;
                                _thinking = saved.thinking;
                              }
                            });
                          },
                          onClear: widget.onClearScope == null
                              ? null
                              : () {
                                  widget.onClearScope!(_scope);
                                  Navigator.of(context).pop();
                                },
                        ),
                      ),
                    if (!hasAnyModels)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.compSelectModel,
                          key: const Key('model-thinking-empty'),
                          style: TextStyle(color: tokens.textTertiary),
                        ),
                      )
                    else if (models.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.compMentionEmpty,
                          key: const Key('model-thinking-no-match'),
                          style: TextStyle(color: tokens.textTertiary),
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
            const SizedBox(height: 12),
            Container(
              decoration: ShapeDecoration(
                color: tokens.bgCanvas,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildMenuRow(
                    context,
                    key: const Key('model-provider-row'),
                    icon: Icons.hub_outlined,
                    title: l10n.modelProviderRow,
                    trailing: _providerLabel(l10n),
                    onTap: () => setState(
                      () => _showProviderOptions = !_showProviderOptions,
                    ),
                  ),
                  if (_showProviderOptions)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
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
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: ShapeDecoration(
                color: tokens.bgCanvas,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildMenuRow(
                    context,
                    key: const Key('model-thinking-row'),
                    icon: Icons.psychology_outlined,
                    title: l10n.modelThinkingRow,
                    trailing: _effortLabel(_thinking),
                    onTap: () => setState(
                      () => _showThinkingOptions = !_showThinkingOptions,
                    ),
                  ),
                  if (_showThinkingOptions)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final level in _thinkingLevels)
                            _filterChip(
                              context,
                              key: Key('thinking-option-$level'),
                              label: _effortLabel(level),
                              selected: _thinking == level,
                              onTap: () => setState(() {
                                _thinking = level;
                                _showThinkingOptions = false;
                              }),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('model-thinking-confirm'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: _modelId == null
                  ? null
                  : () => Navigator.of(context).pop(
                      ModelThinkingSelection(
                        modelId: _modelId!,
                        thinking: _thinking,
                        scope: _scope,
                      ),
                    ),
              child: Text(l10n.compConfirm),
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
    ComposerModelOption model,
  ) {
    final selected = model.modelId == _modelId;
    final provider = model.providerLabel;
    return InkWell(
      key: Key('model-option-${model.modelId}'),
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
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    model.displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (provider.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        provider,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: <Widget>[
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
          color: selected ? tokens.brandSoft : tokens.bgElevated,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.brand : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}
