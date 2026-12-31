import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/provider_form_models.dart';
import 'admin_common.dart';

Future<ModelRowDraft?> showModelAdvancedDialog(
  BuildContext context, {
  required ModelRowDraft initial,
}) {
  return showDialog<ModelRowDraft>(
    context: context,
    useRootNavigator: true,
    builder: (_) => ModelAdvancedDialog(initial: initial),
  );
}

class ModelAdvancedDialog extends StatefulWidget {
  const ModelAdvancedDialog({super.key, required this.initial});

  final ModelRowDraft initial;

  @override
  State<ModelAdvancedDialog> createState() => _ModelAdvancedDialogState();
}

class _ModelAdvancedDialogState extends State<ModelAdvancedDialog> {
  late final TextEditingController _modelCtrl;
  late final TextEditingController _ctxCtrl;
  late final TextEditingController _outCtrl;
  late final List<TextEditingController> _effortCtrls;
  late final Set<String> _enabledCaps;
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.initial;
    _modelCtrl = TextEditingController(text: row.model);
    _ctxCtrl = TextEditingController(text: row.maxContextSize);
    _outCtrl = TextEditingController(text: row.maxOutputSize);
    _effortCtrls = <TextEditingController>[
      for (final e in row.supportEfforts) TextEditingController(text: e),
    ];
    _enabledCaps = <String>{
      for (final c in row.capabilities)
        if (kManagedModelCapabilities.contains(c)) c,
    };
  }

  @override
  void dispose() {
    _modelCtrl.dispose();
    _ctxCtrl.dispose();
    _outCtrl.dispose();
    for (final c in _effortCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    final l10n = L10n.of(context);
    final efforts = normalizeEfforts(<String>[
      for (final c in _effortCtrls) c.text,
    ]);
    final row = widget.initial.copyWith(
      model: _modelCtrl.text.trim(),
      maxContextSize: _ctxCtrl.text.trim(),
      maxOutputSize: _outCtrl.text.trim(),
      supportEfforts: efforts,
      capabilities: setManagedCapabilities(
        widget.initial.capabilities,
        _enabledCaps,
      ),
    );
    final issue = validateProviderForm(
      displayName: 'm',
      id: 'm',
      apiKey: '',
      baseUrl: 'https://example.com',
      models: <ModelRowDraft>[row],
      editing: true,
      requireApiKey: false,
      requireBaseUrl: false,
    );
    if (issue != null) {
      setState(() => _error = validationErrorMessage(l10n, issue));
      return;
    }
    Navigator.of(context).pop(row);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.86;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: Dialog(
        key: const Key('model-advanced-dialog'),
        backgroundColor: tokens.bgElevated,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.providerAdvancedTitle,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('model-advanced-close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: tokens.textSecondary),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        adminFieldLabel(context, l10n.providerColModelId),
                        TextField(
                          key: const Key('model-advanced-id'),
                          controller: _modelCtrl,
                          decoration: adminInputDecoration(context),
                          style: TextStyle(color: tokens.textPrimary),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  adminFieldLabel(
                                    context,
                                    l10n.providerColContext,
                                    required: true,
                                  ),
                                  TextField(
                                    key: const Key('model-advanced-context'),
                                    controller: _ctxCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: adminInputDecoration(context),
                                    style: TextStyle(color: tokens.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  adminFieldLabel(
                                    context,
                                    l10n.providerMaxOutputLabel,
                                  ),
                                  TextField(
                                    key: const Key('model-advanced-max-output'),
                                    controller: _outCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: adminInputDecoration(context),
                                    style: TextStyle(color: tokens.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        adminFieldLabel(
                          context,
                          l10n.providerEffortsLabel,
                          trailing: InkWell(
                            key: const Key('model-effort-add'),
                            onTap: () => setState(() {
                              _effortCtrls.add(TextEditingController());
                            }),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.add,
                                size: 20,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _effortCtrls.length; i++)
                              Container(
                                key: ValueKey('model-effort-chip-$i'),
                                width: 108,
                                padding: const EdgeInsets.only(
                                  left: 10,
                                  right: 4,
                                ),
                                decoration: ShapeDecoration(
                                  color: tokens.bgSurface,
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _effortCtrls[i],
                                        textCapitalization:
                                            TextCapitalization.none,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: tokens.textPrimary,
                                        ),
                                        decoration: const InputDecoration(
                                          filled: false,
                                          isDense: true,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      key: Key('model-effort-remove-$i'),
                                      onTap: () {
                                        final removed = _effortCtrls.removeAt(
                                          i,
                                        );
                                        setState(() {});
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              removed.dispose();
                                            });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.close,
                                          size: 14,
                                          color: tokens.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n.providerCapabilitiesLabel,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _capSwitch(
                          tokens,
                          l10n.providerCapImageIn,
                          'image_in',
                          key: const Key('model-cap-image_in'),
                        ),
                        _capSwitch(
                          tokens,
                          l10n.providerCapVideoIn,
                          'video_in',
                          key: const Key('model-cap-video_in'),
                        ),
                        _capSwitch(
                          tokens,
                          l10n.providerCapDynamicTools,
                          'dynamically_loaded_tools',
                          key: const Key('model-cap-dynamically_loaded_tools'),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            key: const Key('model-advanced-error'),
                            style: TextStyle(
                              fontSize: 13,
                              color: tokens.danger,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const Key('model-advanced-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        backgroundColor: tokens.bgSurface,
                        foregroundColor: tokens.textPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 12,
                        ),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(l10n.commonCancel),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      key: const Key('model-advanced-confirm'),
                      onPressed: _confirm,
                      style: adminDarkButtonStyle(tokens).copyWith(
                        minimumSize: const WidgetStatePropertyAll(Size(96, 46)),
                      ),
                      child: Text(l10n.commonConfirm),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _capSwitch(
    KimiTokens tokens,
    String label,
    String cap, {
    required Key key,
  }) {
    final enabled = _enabledCaps.contains(cap);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14.5, color: tokens.textPrimary),
            ),
          ),
          Switch(
            key: key,
            value: enabled,
            onChanged: (v) => setState(() {
              if (v) {
                _enabledCaps.add(cap);
              } else {
                _enabledCaps.remove(cap);
              }
            }),
          ),
        ],
      ),
    );
  }
}
