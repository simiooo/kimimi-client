import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/provider_form_models.dart';
import 'admin_common.dart';

class ModelRowEditorCard extends StatefulWidget {
  const ModelRowEditorCard({
    super.key,
    required this.uid,
    required this.value,
    required this.modelHasError,
    required this.contextHasError,
    required this.onChanged,
    required this.onModelCommitted,
    required this.onOpenAdvanced,
    required this.onRemove,
  });

  final int uid;
  final ModelRowDraft value;
  final bool modelHasError;
  final bool contextHasError;
  final ValueChanged<ModelRowDraft> onChanged;
  final ValueChanged<String> onModelCommitted;
  final VoidCallback onOpenAdvanced;
  final VoidCallback onRemove;

  @override
  State<ModelRowEditorCard> createState() => _ModelRowEditorCardState();
}

class _ModelRowEditorCardState extends State<ModelRowEditorCard> {
  late final TextEditingController _modelCtrl;
  late final TextEditingController _ctxCtrl;
  late final TextEditingController _nameCtrl;
  late final FocusNode _modelFocus;

  @override
  void initState() {
    super.initState();
    _modelCtrl = TextEditingController(text: widget.value.model);
    _ctxCtrl = TextEditingController(text: widget.value.maxContextSize);
    _nameCtrl = TextEditingController(text: widget.value.displayName);
    _modelFocus = FocusNode();
    _modelFocus.addListener(_onModelFocusChanged);
  }

  @override
  void didUpdateWidget(covariant ModelRowEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIfDifferent(_modelCtrl, widget.value.model);
    _syncIfDifferent(_ctxCtrl, widget.value.maxContextSize);
    _syncIfDifferent(_nameCtrl, widget.value.displayName);
  }

  void _syncIfDifferent(TextEditingController ctrl, String next) {
    if (ctrl.text == next) return;
    ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _onModelFocusChanged() {
    if (!_modelFocus.hasFocus) {
      widget.onModelCommitted(_modelCtrl.text.trim());
    }
  }

  @override
  void dispose() {
    _modelFocus.removeListener(_onModelFocusChanged);
    _modelFocus.dispose();
    _modelCtrl.dispose();
    _ctxCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _emit() {
    widget.onChanged(
      widget.value.copyWith(
        model: _modelCtrl.text,
        maxContextSize: _ctxCtrl.text,
        displayName: _nameCtrl.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.current;
    return Material(
      key: Key('model-row-card-${widget.uid}'),
      color: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    key: Key('model-row-id-${widget.uid}'),
                    controller: _modelCtrl,
                    focusNode: _modelFocus,
                    onChanged: (_) => _emit(),
                    onSubmitted: (v) => widget.onModelCommitted(v.trim()),
                    style: TextStyle(fontSize: 14.5, color: tokens.textPrimary),
                    decoration:
                        adminInputDecoration(
                          context,
                          hintText: l10n.providerColModelId,
                        ).copyWith(
                          prefixIcon: _modelCtrl.text.isEmpty
                              ? null
                              : Icon(
                                  Icons.smart_toy_outlined,
                                  size: 17,
                                  color: tokens.textTertiary,
                                ),
                        ),
                  ),
                ),
                IconButton(
                  key: Key('model-row-advanced-${widget.uid}'),
                  tooltip: l10n.providerAdvancedTitle,
                  onPressed: widget.onOpenAdvanced,
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
                IconButton(
                  key: Key('model-row-remove-${widget.uid}'),
                  tooltip: l10n.providerRemoveModel,
                  onPressed: widget.onRemove,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 460;
                final ctxField = TextField(
                  key: Key('model-row-context-${widget.uid}'),
                  controller: _ctxCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _emit(),
                  style: TextStyle(fontSize: 14, color: tokens.textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    hintText: l10n.providerColContext,
                    compact: true,
                  ),
                );
                final nameField = TextField(
                  key: Key('model-row-name-${widget.uid}'),
                  controller: _nameCtrl,
                  onChanged: (_) => _emit(),
                  style: TextStyle(fontSize: 14, color: tokens.textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    hintText: l10n.providerColDisplayName,
                    compact: true,
                  ),
                );
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: ctxField),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: nameField),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: ctxField),
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: nameField),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
