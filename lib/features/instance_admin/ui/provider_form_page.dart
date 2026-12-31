import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../application/instance_admin_providers.dart';
import '../data/instance_admin_api.dart';
import '../domain/provider_form_models.dart';
import 'admin_common.dart';
import 'model_advanced_dialog.dart';
import 'model_row_editor_card.dart';
import 'models_dev_catalog_sheet.dart';

class _EditableRow {
  _EditableRow(this.uid, this.draft);

  final int uid;
  ModelRowDraft draft;
}

class ProviderFormPage extends ConsumerStatefulWidget {
  const ProviderFormPage({
    super.key,
    required this.hostId,
    this.providerId,
    this.initialPresetKey = 'kimi-for-coding',
    this.onSaved,
    this.onOpenKimiAccount,
  });

  final String hostId;
  final String? providerId;
  final String initialPresetKey;
  final ValueChanged<String>? onSaved;
  final VoidCallback? onOpenKimiAccount;

  bool get isEdit => providerId != null && providerId!.isNotEmpty;

  @override
  ConsumerState<ProviderFormPage> createState() => _ProviderFormPageState();
}

class _ProviderFormPageState extends ConsumerState<ProviderFormPage> {
  final ScrollController _scrollCtrl = ScrollController();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _idCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _baseUrlCtrl;

  bool _syncingForm = false;
  bool _contentTouched = false;
  bool _dirty = false;
  bool _loading = false;
  String? _loadError;
  ProviderSummary? _existing;
  String? _baseRev;
  String _selectedType = 'openai';
  String _sourceValue = 'manual';
  String? _activeCatalogName;
  bool _showApiKey = false;
  List<_EditableRow> _rows = <_EditableRow>[];
  int _nextUid = 1;
  Set<String> _takenIds = <String>{};
  List<CatalogModelInfo> _catalogPool = <CatalogModelInfo>[];

  String? _initialGlobalDefaultAlias;
  String? _selectedGlobalDefaultAlias;
  String _providerDefaultBare = '';

  String? _formErrorText;
  ProviderValidationIssue? _validationIssue;
  bool _remoteChanged = false;
  bool _pollingRev = false;
  bool _saving = false;
  bool _defaultAliasOnlyPending = false;
  bool _deleting = false;
  bool _fetchingModels = false;
  int _fetchSeq = 0;
  Map<String, dynamic>? _lastCreateBody;
  Timer? _remoteSyncTimer;

  bool get _readOnly =>
      _existing != null &&
      (_existing!.isManagedOAuth || _existing!.registry != null);

  InstanceAdminApi get _api =>
      ref.read(instanceAdminApiProvider(widget.hostId));

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _idCtrl = TextEditingController();
    _apiKeyCtrl = TextEditingController();
    _baseUrlCtrl = TextEditingController();
    _nameCtrl.addListener(_markDirty);
    _idCtrl.addListener(_markDirty);
    _apiKeyCtrl.addListener(_markDirty);
    _baseUrlCtrl.addListener(_markDirty);

    if (widget.isEdit) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadExisting());
      });
      _remoteSyncTimer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => unawaited(_pollRemoteRev()),
      );
    } else {
      final presetKey = _validInitialPreset(widget.initialPresetKey);
      _sourceValue = 'preset:$presetKey';
      _applyPreset(presetKey, fetchDetail: true);
      unawaited(_loadTakenIds());
      unawaited(_loadCatalogPoolQuietly());
    }
  }

  String _validInitialPreset(String key) {
    for (final p in kProviderPresets) {
      if (p.key == key) return p.key;
    }
    return 'kimi-for-coding';
  }

  @override
  void dispose() {
    _remoteSyncTimer?.cancel();
    _fetchSeq++;
    _nameCtrl.dispose();
    _idCtrl.dispose();
    _apiKeyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (_syncingForm || _contentTouched) return;
    if (mounted) {
      setState(() {
        _contentTouched = true;
        _dirty = true;
      });
    }
  }

  void _markDirtyStateOnly() {
    _contentTouched = true;
    _dirty = true;
    if (mounted) setState(() {});
  }

  Set<String> get _otherTakenIds {
    if (!widget.isEdit) return _takenIds;
    return <String>{..._takenIds.where((id) => id != widget.providerId)};
  }

  Future<void> _loadTakenIds() async {
    try {
      final list = await _api.listProviders();
      if (!mounted) return;
      setState(() {
        _takenIds = <String>{for (final p in list) p.id};
      });
    } catch (_) {}
  }

  Future<void> _loadCatalogPoolQuietly() async {
    try {
      final items = await _api.listCatalogProviders();
      if (!mounted) return;
      final merged = <String, CatalogModelInfo>{};
      for (final m in _catalogPool) {
        merged[m.id] = m;
      }
      for (final p in items) {
        for (final m in p.models) {
          merged[m.id] = m;
        }
      }
      setState(() => _catalogPool = merged.values.toList(growable: false));
    } catch (_) {}
  }

  Future<void> _loadExisting() async {
    if (!mounted) return;
    setState(() {
      if (_existing == null) _loading = true;
      _loadError = null;
    });
    try {
      final snap = await _api.loadProviderSnapshot(widget.providerId!);
      if (!mounted) return;
      _applySnapshot(snap);
      setState(() {
        _loading = false;
        _remoteChanged = false;
      });
      if (_existing != null && !_existing!.isManagedOAuth) {
        unawaited(_loadCatalogPoolQuietly());
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = friendlyInstanceAdminError(L10n.of(context), error);
      });
    }
  }

  void _applySnapshot(ProviderDetailSnapshot snap) {
    _syncingForm = true;
    try {
      final p = snap.provider;
      _existing = p;
      _baseRev = snap.rev;
      _nameCtrl.text = (p.displayName?.trim().isNotEmpty ?? false)
          ? p.displayName!.trim()
          : p.id;
      _idCtrl.text = p.id;
      _apiKeyCtrl.text = '';
      _baseUrlCtrl.text = p.baseUrl ?? '';
      _selectedType = p.type;
      final rows = providerModelRowsFor(
        p.id,
        snap.configModels,
        fallbackModels: p.models,
      );
      _rows = <_EditableRow>[for (final r in rows) _EditableRow(_nextUid++, r)];
      if (_rows.isEmpty) {
        _rows = <_EditableRow>[_EditableRow(_nextUid++, ModelRowDraft.empty())];
      }
      _providerDefaultBare = p.providerDefaultBareModel;
      _initialGlobalDefaultAlias = snap.defaultModelAlias;
      _selectedGlobalDefaultAlias =
          (snap.defaultModelAlias != null &&
              snap.defaultModelAlias!.startsWith('${p.id}/'))
          ? snap.defaultModelAlias
          : null;
      _dirty = false;
      _contentTouched = false;
      _validationIssue = null;
      _formErrorText = null;
    } finally {
      _syncingForm = false;
    }
  }

  Future<void> _pollRemoteRev() async {
    if (!mounted || _pollingRev || _saving || _loading || _readOnly) return;
    if (_baseRev == null || widget.providerId == null) return;
    _pollingRev = true;
    try {
      final snap = await _api.loadProviderSnapshot(widget.providerId!);
      if (!mounted) return;
      if (snap.rev != null && snap.rev != _baseRev) {
        if (!_dirty) {
          setState(() => _applySnapshot(snap));
        } else {
          setState(() => _remoteChanged = true);
        }
      }
    } catch (_) {
      // 后台同步失败保持现状，不弹错不闪屏。
    } finally {
      _pollingRev = false;
    }
  }

  ProviderPreset _presetByKey(String key) {
    for (final p in kProviderPresets) {
      if (p.key == key) return p;
    }
    return kProviderPresets.first;
  }

  void _applyPreset(String presetKey, {bool fetchDetail = false}) {
    final preset = _presetByKey(presetKey);
    final override = kimiCodingProviderFor(preset.catalogId);
    _syncingForm = true;
    try {
      _nameCtrl.text = preset.name;
      _idCtrl.text = uniqueProviderId(preset.providerId, _takenIds);
      _apiKeyCtrl.text = '';
      _selectedType = override?.type ?? 'openai';
      _baseUrlCtrl.text = override?.baseUrl ?? '';
      _rows = <_EditableRow>[_EditableRow(_nextUid++, ModelRowDraft.empty())];
      _providerDefaultBare = '';
      _contentTouched = false;
      _dirty = false;
      _validationIssue = null;
      _formErrorText = null;
    } finally {
      _syncingForm = false;
    }

    if (fetchDetail) {
      unawaited(_fillPresetFromCatalog(preset, override));
    }
  }

  int _presetFillSeq = 0;

  Future<void> _fillPresetFromCatalog(
    ProviderPreset preset,
    ({String type, String baseUrl})? override,
  ) async {
    final mySeq = ++_presetFillSeq;
    try {
      CatalogProviderInfo? entry;
      for (final cid in preset.catalogIds) {
        try {
          entry = await _api.getCatalogProvider(cid);
          if (entry.models.isNotEmpty) break;
        } catch (_) {}
      }
      if (!mounted || mySeq != _presetFillSeq) return;
      if (entry == null) return;
      if (_sourceValue != 'preset:${preset.key}') return;
      if (_contentTouched) return;
      _catalogPool = _mergePool(_catalogPool, entry.models);
      _syncingForm = true;
      try {
        _selectedType =
            override?.type ??
            (entry.wireType != null &&
                    kProviderWireTypes.contains(entry.wireType)
                ? entry.wireType!
                : _selectedType);
        final b = override?.baseUrl ?? entry.baseUrl ?? '';
        if (b.isNotEmpty) {
          _baseUrlCtrl.text = adaptBaseUrlForType(b, _selectedType);
        }
        if (entry.models.isNotEmpty) {
          _rows = <_EditableRow>[
            for (final m in entry.models)
              _EditableRow(_nextUid++, catalogModelToRow(m)),
          ];
        }
      } finally {
        _syncingForm = false;
      }
      setState(() {});
    } catch (_) {}
  }

  List<CatalogModelInfo> _mergePool(
    List<CatalogModelInfo> base,
    List<CatalogModelInfo> extra,
  ) {
    final map = <String, CatalogModelInfo>{for (final m in base) m.id: m};
    for (final m in extra) {
      map[m.id] = m;
    }
    return map.values.toList(growable: false);
  }

  void _onSourceChanged(String? value) {
    if (value == null || _readOnly) return;
    if (value == 'catalog') {
      unawaited(_pickFromModelsDev());
      return;
    }
    if (value == 'registry') {
      unawaited(_showRegistryImportDialog());
      return;
    }
    setState(() {
      _sourceValue = value;
      _activeCatalogName = null;
    });
    if (value.startsWith('preset:')) {
      final key = value.substring(7);
      _applyPreset(key, fetchDetail: true);
      setState(() {});
    }
  }

  Future<void> _pickFromModelsDev() async {
    final picked = await showModelsDevCatalogSheet(
      context,
      loadCatalog: () => _api.listCatalogProviders(),
    );
    if (!mounted || picked == null) return;
    var entry = picked;
    try {
      entry = await _api.getCatalogProvider(picked.id);
    } catch (_) {
      if (picked.models.isEmpty) return;
    }
    if (!mounted) return;

    final hasExistingModels = _rows.any((r) => r.draft.model.trim().isNotEmpty);
    if (hasExistingModels) {
      final ok = await confirmAdminAction(
        context,
        title: L10n.of(context).providerCatalogApplyConfirm,
        body:
            '${entry.name} · ${L10n.of(context).providerModelCount(entry.models.length)}',
        confirmLabel: L10n.of(context).commonConfirm,
      );
      if (!mounted || !ok) return;
    }

    final pool = _mergePool(_catalogPool, entry.models);
    _syncingForm = true;
    try {
      final wire =
          entry.wireType != null && kProviderWireTypes.contains(entry.wireType)
          ? entry.wireType!
          : 'openai';
      _sourceValue = 'catalog';
      _activeCatalogName = entry.name;
      _nameCtrl.text = entry.name;
      _idCtrl.text = providerIdFromName(entry.id, _takenIds);
      _selectedType = wire;
      _baseUrlCtrl.text = adaptBaseUrlForType(entry.baseUrl ?? '', wire);
      _rows = <_EditableRow>[
        for (final m in entry.models)
          _EditableRow(_nextUid++, catalogModelToRow(m)),
      ];
      if (_rows.isEmpty) {
        _rows = <_EditableRow>[_EditableRow(_nextUid++, ModelRowDraft.empty())];
      }
      _catalogPool = pool;
      _providerDefaultBare = _rows.first.draft.model.trim();
      _contentTouched = false;
      _dirty = true;
      _validationIssue = null;
      _formErrorText = null;
    } finally {
      _syncingForm = false;
    }
    setState(() {});
  }

  Future<void> _showRegistryImportDialog() async {
    final imported = await showDialog<int>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _RegistryImportDialog(api: _api),
    );
    if (!mounted || imported == null) return;
    ref.read(modelCatalogEpochProvider.notifier).bump();
    showAdminSnack(
      context,
      L10n.of(context).providerRegistryImportedToast(imported),
    );
    Navigator.of(context).pop(true);
  }

  List<ModelRowDraft> get _draftRows => <ModelRowDraft>[
    for (final r in _rows) r.draft,
  ];

  String? get _selectedProviderDefaultBare {
    final models = _draftRows
        .map((r) => r.model.trim())
        .where((m) => m.isNotEmpty)
        .toSet();
    if (_providerDefaultBare.isNotEmpty &&
        models.contains(_providerDefaultBare)) {
      return _providerDefaultBare;
    }
    return _rows.isEmpty ? null : _rows.first.draft.model.trim();
  }

  Future<void> _runFetchModels() async {
    final l10n = L10n.of(context);
    if (_fetchingModels || _readOnly) return;
    if (_selectedType == 'vertexai') {
      showAdminSnack(context, l10n.providerFetchModelsUnsupported);
      return;
    }
    final baseUrl = _baseUrlCtrl.text.trim();
    if (baseUrl.isEmpty) {
      showAdminSnack(context, l10n.providerErrorBaseUrlRequired);
      return;
    }
    final seq = ++_fetchSeq;
    setState(() {
      _fetchingModels = true;
      _formErrorText = null;
    });
    try {
      final result = await _api.fetchProviderModels(
        type: _selectedType,
        baseUrl: baseUrl,
        apiKey: _apiKeyCtrl.text.trim(),
        providerId: widget.isEdit ? widget.providerId : null,
      );
      if (!mounted || seq != _fetchSeq) return;
      if (!result.ok) {
        setState(() {
          _formErrorText = fetchModelsErrorMessage(l10n, result);
          _fetchingModels = false;
        });
        return;
      }
      if (result.models.isEmpty) {
        setState(() => _fetchingModels = false);
        showAdminSnack(context, l10n.providerFetchModelsEmpty);
        return;
      }
      final existingIds = <String>{for (final r in _rows) r.draft.model.trim()}
        ..remove('');
      final adding = <ModelRowDraft>[
        for (final m in result.models)
          if (!existingIds.contains(m.id)) _buildFetchedRow(m.id),
      ];
      final kept = <_EditableRow>[
        for (final r in _rows)
          if (r.draft.model.trim().isNotEmpty ||
              r.draft.maxContextSize.trim().isNotEmpty ||
              r.draft.displayName.trim().isNotEmpty)
            r,
      ];
      setState(() {
        _rows = <_EditableRow>[
          ...kept,
          for (final d in adding) _EditableRow(_nextUid++, d),
        ];
        _fetchingModels = false;
      });
      _markDirtyStateOnly();
      showAdminSnack(
        context,
        adding.isEmpty
            ? l10n.providerFetchModelsNoNew
            : l10n.providerFetchModelsDone(adding.length),
      );
    } catch (error) {
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _formErrorText = friendlyInstanceAdminError(l10n, error);
        _fetchingModels = false;
      });
    }
  }

  ModelRowDraft _buildFetchedRow(String modelId) {
    var row = ModelRowDraft.empty().copyWith(model: modelId);
    final match = findCatalogModel(_catalogPool, modelId);
    if (match != null) {
      row = applyCatalogDefaults(row, match, capabilities: true);
    }
    if (row.maxContextSize.isEmpty) {
      row = row.copyWith(maxContextSize: kDefaultFetchedContextSize);
    }
    return row;
  }

  void _addModelRow() {
    setState(() {
      _rows = <_EditableRow>[
        ..._rows,
        _EditableRow(_nextUid++, ModelRowDraft.empty()),
      ];
    });
  }

  void _removeModelRow(int index) {
    setState(() {
      _rows = <_EditableRow>[..._rows]..removeAt(index);
    });
    _markDirtyStateOnly();
  }

  Future<void> _openAdvanced(int index) async {
    final row = _rows[index].draft;
    final updated = await showModelAdvancedDialog(context, initial: row);
    if (!mounted || updated == null) return;
    setState(() {
      _rows[index].draft = updated;
    });
    _markDirtyStateOnly();
  }

  void _onModelRowCommitted(int index, String modelId) {
    final trimmed = modelId.trim();
    if (trimmed.isEmpty || index >= _rows.length) return;
    final match = findCatalogModel(_catalogPool, trimmed);
    if (match == null) return;
    final next = applyCatalogDefaults(
      _rows[index].draft,
      match,
      capabilities: true,
    );
    setState(() {
      _rows[index].draft = next;
    });
  }

  String? _validationMessage(
    AppLocalizations l10n,
    ProviderValidationIssue issue,
  ) {
    final modelId = issue.code == 'modelDuplicate' && issue.rowIndex != null
        ? _rows[issue.rowIndex!].draft.model.trim()
        : null;
    return validationErrorMessage(l10n, issue, modelId: modelId);
  }

  Future<void> _submit({bool useLastBody = false}) async {
    if (_saving || _readOnly) return;
    final l10n = L10n.of(context);

    if (!useLastBody) {
      final issue = validateProviderForm(
        displayName: _nameCtrl.text,
        id: _idCtrl.text,
        apiKey: _apiKeyCtrl.text,
        baseUrl: _baseUrlCtrl.text,
        models: _draftRows,
        editing: widget.isEdit,
        requireApiKey: !widget.isEdit,
        requireBaseUrl: true,
        takenIds: widget.isEdit ? const <String>{} : _otherTakenIds,
      );
      if (issue != null) {
        setState(() {
          _validationIssue = issue;
          _formErrorText = _validationMessage(l10n, issue);
        });
        return;
      }
    }

    // 同步闩锁：在第一个 await 之前置位，防连点。
    _saving = true;
    final frozenBody = _lastCreateBody != null && useLastBody
        ? _lastCreateBody!
        : null;
    final body =
        frozenBody ??
        (widget.isEdit
            ? buildReplaceProviderBody(
                id: widget.providerId!,
                displayName: _nameCtrl.text,
                type: _selectedType,
                apiKey: _apiKeyCtrl.text,
                baseUrl: _baseUrlCtrl.text,
                models: _draftRows,
                defaultModel: _selectedProviderDefaultBare ?? '',
              )
            : buildCreateProviderBody(
                id: _idCtrl.text,
                displayName: _nameCtrl.text,
                type: _selectedType,
                apiKey: _apiKeyCtrl.text,
                baseUrl: _baseUrlCtrl.text,
                models: _draftRows,
                defaultModel: _selectedProviderDefaultBare ?? '',
              ));
    _lastCreateBody = body;

    setState(() {
      _validationIssue = null;
      _formErrorText = null;
    });

    try {
      if (widget.isEdit && useLastBody && _defaultAliasOnlyPending) {
        final alias = _selectedGlobalDefaultAlias ?? '';
        await _api.setDefaultModel(alias);
        _initialGlobalDefaultAlias = alias;
        _defaultAliasOnlyPending = false;
        ref.read(modelCatalogEpochProvider.notifier).bump();
        if (!mounted) return;
        Navigator.of(context).pop(true);
        return;
      }
      if (widget.isEdit) {
        var ifMatch = _baseRev;
        try {
          await _api.replaceProvider(
            widget.providerId!,
            body,
            ifMatch: ifMatch,
          );
        } catch (error) {
          if (!isProviderConflictError(error) || !mounted) rethrow;
          final action = await _showConflictDialog();
          if (!mounted || action == null || action == 'cancel') {
            if (mounted) {
              setState(() {
                _saving = false;
                _formErrorText = l10n.providerErrorConflictTitle;
              });
            }
            return;
          }
          if (action == 'reload') {
            await _loadExisting();
            if (mounted) {
              setState(() {
                _saving = false;
                _remoteChanged = false;
              });
            }
            return;
          }
          // overwrite：仅取最新 rev 保护其他并发覆盖，保留用户当前表单输入。
          final fresh = await _api.loadProviderSnapshot(widget.providerId!);
          ifMatch = fresh.rev;
          await _api.replaceProvider(
            widget.providerId!,
            body,
            ifMatch: ifMatch,
          );
        }
        final targetAlias = _selectedGlobalDefaultAlias;
        if (targetAlias != null &&
            targetAlias.isNotEmpty &&
            targetAlias != _initialGlobalDefaultAlias) {
          try {
            await _api.setDefaultModel(targetAlias);
          } catch (error) {
            // 供应商已保存成功，默认模型单独报错；重试只补默认模型，不重复改供应商。
            ref.read(modelCatalogEpochProvider.notifier).bump();
            if (!mounted) return;
            setState(() {
              _saving = false;
              _defaultAliasOnlyPending = true;
              _formErrorText = l10n.providerSavedDefaultPartialError(
                cleanErrorText(error.toString()),
              );
            });
            return;
          }
          _initialGlobalDefaultAlias = targetAlias;
          _defaultAliasOnlyPending = false;
        }
        ref.read(modelCatalogEpochProvider.notifier).bump();
        if (!mounted) return;
        if (widget.onSaved != null) {
          widget.onSaved!(widget.providerId!);
        }
        showAdminSnack(context, l10n.providerSavedToast);
        Navigator.of(context).pop(true);
      } else {
        await _api.createProvider(body);
        ref.read(modelCatalogEpochProvider.notifier).bump();
        if (!mounted) return;
        final newId = _idCtrl.text.trim();
        if (widget.onSaved != null) widget.onSaved!(newId);
        showAdminSnack(context, l10n.providerAddedToast);
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formErrorText = friendlyInstanceAdminError(l10n, error);
      });
    }
  }

  Future<String?> _showConflictDialog() {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        title: Text(l10n.providerErrorConflictTitle),
        content: Text(l10n.providerErrorConflictBody),
        actions: [
          TextButton(
            key: const Key('provider-conflict-cancel'),
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const Key('provider-conflict-reload'),
            onPressed: () => Navigator.of(ctx).pop('reload'),
            child: Text(l10n.providerErrorConflictReload),
          ),
          FilledButton(
            key: const Key('provider-conflict-overwrite'),
            onPressed: () => Navigator.of(ctx).pop('overwrite'),
            style: adminDarkButtonStyle(tokens),
            child: Text(l10n.providerErrorConflictOverwrite),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final p = _existing;
    if (p == null || _deleting || p.isManagedOAuth) return;
    final l10n = L10n.of(context);
    final count = _rows.length;
    final defaultAlias = _initialGlobalDefaultAlias ?? '';
    final affectsDefault = defaultAlias.startsWith('${p.id}/');
    final ok = await confirmAdminAction(
      context,
      title: l10n.providerDeleteConfirmTitle(p.effectiveName),
      body: l10n.providerDeleteConfirmBody(count),
      extraWarning: affectsDefault ? l10n.providerDeleteDefaultWarning : null,
      confirmLabel: l10n.providerDeleteConfirmAction,
      danger: true,
    );
    if (!mounted || !ok) return;
    setState(() => _deleting = true);
    try {
      await _api.deleteProvider(p.id, ifMatch: _baseRev);
      ref.read(modelCatalogEpochProvider.notifier).bump();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _formErrorText = friendlyInstanceAdminError(l10n, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final isAdd = !widget.isEdit;

    return MuseScaffold(
      showBackWhenCanPop: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null && _existing == null
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                AdminLockState(
                  title: l10n.providersOverviewTitle,
                  message: _loadError,
                  onAction: _loadExisting,
                ),
              ],
            )
          : _readOnly
          ? _buildReadOnlyView(context, tokens, l10n)
          : ListView(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        adminPageTitle(
                          context,
                          isAdd
                              ? l10n.providerAddTitle
                              : _existing!.effectiveName,
                          subtitle: isAdd
                              ? '${l10n.providerBreadcrumbParent} / ${l10n.providerAddTitle}'
                              : '${l10n.providerEditTitle} · ${providerTypeLabel(_selectedType)}',
                        ),
                        if (_remoteChanged)
                          _buildRemoteChangedBanner(tokens, l10n),
                        if (_formErrorText != null)
                          AdminInlineError(
                            message: _formErrorText!,
                            onRetry: _saving
                                ? null
                                : () => _submit(useLastBody: true),
                          ),
                        _buildFormCard(context, tokens, l10n),
                        const SizedBox(height: 18),
                        _buildModelsSection(context, tokens, l10n),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                key: const Key('provider-form-cancel'),
                                onPressed: _saving
                                    ? null
                                    : () => Navigator.of(context).maybePop(),
                                style: TextButton.styleFrom(
                                  backgroundColor: tokens.bgSurface,
                                  foregroundColor: tokens.textPrimary,
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(l10n.commonCancel),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton(
                                key: const Key('provider-form-save'),
                                onPressed: _saving ? null : () => _submit(),
                                style: adminDarkButtonStyle(tokens).copyWith(
                                  minimumSize: const WidgetStatePropertyAll(
                                    Size(0, 48),
                                  ),
                                ),
                                child: _saving
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(l10n.providerSaveAction),
                              ),
                            ),
                          ],
                        ),
                        if (widget.isEdit && _existing!.registry == null) ...[
                          const SizedBox(height: 24),
                          TextButton.icon(
                            key: const Key('provider-form-delete'),
                            onPressed: _deleting || _saving
                                ? null
                                : _confirmDelete,
                            style: TextButton.styleFrom(
                              foregroundColor: tokens.danger,
                              minimumSize: const Size(0, 48),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                            ),
                            label: Text(l10n.providerDeleteAction),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRemoteChangedBanner(KimiTokens tokens, AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: ShapeDecoration(
        color: tokens.warning.withValues(alpha: 0.1),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.providerRemoteUpdatedNotice,
              style: TextStyle(fontSize: 12.5, color: tokens.textPrimary),
            ),
          ),
          TextButton(
            key: const Key('provider-remote-load'),
            onPressed: _loadExisting,
            child: Text(l10n.providerErrorConflictReload),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final idError =
        _validationIssue != null &&
        (_validationIssue!.code == 'idRequired' ||
            _validationIssue!.code == 'idInvalid' ||
            _validationIssue!.code == 'idDuplicate');
    return MuseGroupCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.isEdit) ...[
            adminFieldLabel(context, l10n.providerFieldSource),
            DropdownButtonFormField<String>(
              key: const Key('provider-source-dropdown'),
              initialValue: _sourceValue,
              isExpanded: true,
              dropdownColor: tokens.bgElevated,
              icon: Icon(Icons.expand_more, color: tokens.textSecondary),
              decoration: adminInputDecoration(context),
              style: TextStyle(fontSize: 14.5, color: tokens.textPrimary),
              items: <DropdownMenuItem<String>>[
                for (final p in kProviderPresets)
                  DropdownMenuItem<String>(
                    value: 'preset:${p.key}',
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                DropdownMenuItem<String>(
                  value: 'manual',
                  child: Text(l10n.providerSourceManual),
                ),
                DropdownMenuItem<String>(
                  value: 'catalog',
                  child: Text(
                    _activeCatalogName != null
                        ? '${l10n.providerSourceCatalog} · $_activeCatalogName'
                        : l10n.providerSourceCatalog,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownMenuItem<String>(
                  value: 'registry',
                  child: Text(l10n.providerSourceRegistry),
                ),
              ],
              onChanged: _onSourceChanged,
            ),
            const SizedBox(height: 10),
            InkWell(
              key: const Key('provider-catalog-quickfill'),
              onTap: _pickFromModelsDev,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: ShapeDecoration(
                  color: tokens.bgSurface,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_download_outlined,
                      size: 20,
                      color: tokens.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.providerCatalogCardTitle,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: tokens.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          adminFieldLabel(context, l10n.providerFieldName, required: true),
          TextField(
            key: const Key('provider-name-field'),
            controller: _nameCtrl,
            onChanged: (v) {
              _markDirty();
              if (!widget.isEdit) {
                _syncingForm = true;
                try {
                  _idCtrl.text = providerIdFromName(v, _takenIds);
                } finally {
                  _syncingForm = false;
                }
              }
            },
            style: TextStyle(color: tokens.textPrimary),
            decoration: adminInputDecoration(context, hintText: 'My OpenAI'),
          ),
          const SizedBox(height: 16),
          adminFieldLabel(
            context,
            l10n.providerFieldIdLabel,
            required: !widget.isEdit,
          ),
          TextField(
            key: const Key('provider-id-field'),
            controller: _idCtrl,
            enabled: !widget.isEdit,
            onChanged: (_) => _markDirty(),
            style: TextStyle(color: tokens.textPrimary),
            decoration: adminInputDecoration(context, hintText: 'my-provider'),
          ),
          if (idError) ...[
            const SizedBox(height: 6),
            Text(
              validationErrorMessage(l10n, _validationIssue) ?? '',
              style: TextStyle(fontSize: 12.5, color: tokens.danger),
            ),
          ],
          const SizedBox(height: 16),
          adminFieldLabel(context, l10n.providerFieldType, required: true),
          DropdownButtonFormField<String>(
            key: const Key('provider-type-dropdown'),
            initialValue: kProviderWireTypes.contains(_selectedType)
                ? _selectedType
                : (_selectedType.isNotEmpty ? _selectedType : 'openai'),
            isExpanded: true,
            dropdownColor: tokens.bgElevated,
            icon: Icon(Icons.expand_more, color: tokens.textSecondary),
            decoration: adminInputDecoration(context),
            style: TextStyle(fontSize: 14.5, color: tokens.textPrimary),
            items: <DropdownMenuItem<String>>[
              for (final t in <String>{
                ...kProviderWireTypes,
                if (_selectedType.isNotEmpty) _selectedType,
              })
                DropdownMenuItem<String>(
                  value: t,
                  child: Text(providerTypeLabel(t)),
                ),
            ],
            onChanged: (v) {
              if (v == null) return;
              _markDirtyStateOnly();
              setState(() {
                _selectedType = v;
                _baseUrlCtrl.text = adaptBaseUrlForType(
                  _baseUrlCtrl.text.trim(),
                  v,
                );
              });
            },
          ),
          const SizedBox(height: 16),
          adminFieldLabel(context, 'API Key', required: !widget.isEdit),
          TextField(
            key: const Key('provider-apikey-field'),
            controller: _apiKeyCtrl,
            obscureText: !_showApiKey,
            autocorrect: false,
            enableSuggestions: false,
            style: TextStyle(color: tokens.textPrimary),
            decoration: adminInputDecoration(
              context,
              hintText: widget.isEdit && _existing?.hasApiKey == true
                  ? l10n.providerApiKeySetPlaceholder
                  : 'sk-…',
              suffixIcon: IconButton(
                key: const Key('provider-apikey-eye'),
                onPressed: () => setState(() => _showApiKey = !_showApiKey),
                icon: Icon(
                  _showApiKey
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          adminFieldLabel(context, 'Base URL', required: true),
          TextField(
            key: const Key('provider-baseurl-field'),
            controller: _baseUrlCtrl,
            keyboardType: TextInputType.url,
            style: TextStyle(color: tokens.textPrimary),
            decoration: adminInputDecoration(
              context,
              hintText: 'https://api.example.com/v1',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelsSection(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final issue = _validationIssue;
    final rowIdx = issue?.rowIndex;
    final modelSectionError =
        issue != null &&
        (issue.code == 'modelRequired' ||
            issue.code == 'contextSizeRequired' ||
            issue.code == 'contextSizeInvalid' ||
            issue.code == 'maxOutputSizeInvalid' ||
            issue.code == 'modelDuplicate');
    final defaultOptions = <String>{
      for (final d in _draftRows)
        if (d.model.trim().isNotEmpty)
          '${_effectiveProviderId()}/${d.model.trim()}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: adminFieldLabel(
                context,
                l10n.providerModelsLabel,
                required: true,
                trailing: null,
              ),
            ),
            Text(
              l10n.providerModelCount(_rows.length),
              style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
            ),
            const SizedBox(width: 12),
            InkWell(
              key: const Key('provider-fetch-models-button'),
              onTap: _fetchingModels ? null : _runFetchModels,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: _fetchingModels
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        l10n.providerFetchModels,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (modelSectionError) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 4),
            child: Text(
              validationErrorMessage(
                    l10n,
                    issue,
                    modelId: rowIdx != null
                        ? _rows[rowIdx].draft.model.trim()
                        : '',
                  ) ??
                  '',
              style: TextStyle(fontSize: 12.5, color: tokens.danger),
            ),
          ),
        ],
        for (var i = 0; i < _rows.length; i++) ...[
          ModelRowEditorCard(
            key: ValueKey('model-row-widget-${_rows[i].uid}'),
            uid: _rows[i].uid,
            value: _rows[i].draft,
            modelHasError: issue?.rowIndex == i && issue?.field == 'model',
            contextHasError: issue?.rowIndex == i && issue?.field == 'context',
            onChanged: (d) {
              _rows[i].draft = d;
              _markDirtyStateOnly();
            },
            onModelCommitted: (m) => _onModelRowCommitted(i, m),
            onOpenAdvanced: () => _openAdvanced(i),
            onRemove: () => _removeModelRow(i),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          key: const Key('provider-add-model-button'),
          onPressed: _addModelRow,
          icon: const Icon(Icons.add, size: 18),
          label: Text(l10n.providerAddModel),
          style: OutlinedButton.styleFrom(
            foregroundColor: tokens.textPrimary,
            backgroundColor: tokens.bgElevated,
            side: BorderSide.none,
            minimumSize: const Size(0, 46),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 16),
        MuseGroupCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              adminFieldLabel(context, l10n.providerGlobalDefaultModelLabel),
              DropdownButtonFormField<String>(
                key: const Key('provider-global-default-dropdown'),
                initialValue:
                    _selectedGlobalDefaultAlias != null &&
                        defaultOptions.contains(_selectedGlobalDefaultAlias)
                    ? _selectedGlobalDefaultAlias
                    : null,
                hint: Text(
                  l10n.providerDefaultModelLabel,
                  style: TextStyle(color: tokens.textTertiary),
                ),
                isExpanded: true,
                dropdownColor: tokens.bgElevated,
                icon: Icon(Icons.expand_more, color: tokens.textSecondary),
                decoration: adminInputDecoration(context),
                items: <DropdownMenuItem<String>>[
                  for (final alias in defaultOptions)
                    DropdownMenuItem<String>(
                      value: alias,
                      child: Text(
                        alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) =>
                    setState(() => _selectedGlobalDefaultAlias = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _effectiveProviderId() {
    return widget.isEdit ? widget.providerId! : _idCtrl.text.trim();
  }

  Widget _buildReadOnlyView(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
  ) {
    final p = _existing!;
    final registryLocked = p.registry != null && !p.isManagedOAuth;
    final drafts = <ModelRowDraft>[for (final r in _rows) r.draft];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                adminPageTitle(
                  context,
                  p.isManagedOAuth
                      ? l10n.providerKimiSubscriptionName
                      : p.effectiveName,
                ),
                MuseGroupCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (p.isManagedOAuth)
                            kimiKAvatar(size: 44)
                          else
                            _initialAvatar(context, p.effectiveName),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  p.effectiveName,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                if (p.isManagedOAuth)
                                  adminTag(context, l10n.providerBuiltinTag),
                                if (p.isManagedOAuth)
                                  adminTag(context, l10n.providerOauthTag),
                                adminTag(context, providerTypeLabel(p.type)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        registryLocked
                            ? l10n.providerRegistryReadonlyHint(
                                p.registry!.host,
                              )
                            : l10n.providerManagedReadonly,
                        style: TextStyle(
                          fontSize: 13,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('provider-readonly-refresh'),
                              onPressed: _fetchingModels
                                  ? null
                                  : _refreshReadOnlyModels,
                              style: adminDarkButtonStyle(tokens),
                              icon: _fetchingModels
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh, size: 18),
                              label: Text(l10n.providerFetchModels),
                            ),
                          ),
                        ],
                      ),
                      if (p.isManagedOAuth &&
                          widget.onOpenKimiAccount != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: widget.onOpenKimiAccount,
                          child: Text(l10n.kimiAccountSectionEntry),
                        ),
                      ] else if (p.isManagedOAuth &&
                          GoRouter.maybeOf(context) != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => context.push(
                            '/hosts/detail/${widget.hostId}/kimi-account',
                          ),
                          child: Text(l10n.kimiAccountSectionEntry),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                adminFieldLabel(
                  context,
                  '${l10n.providerModelsLabel} · ${l10n.providerModelCount(drafts.length)}',
                ),
                const SizedBox(height: 8),
                for (final row in drafts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: MuseGroupCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.displayName.trim().isNotEmpty
                                  ? row.displayName
                                  : row.model,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            row.maxContextSize,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _refreshReadOnlyModels() async {
    if (_fetchingModels || _existing == null) return;
    setState(() => _fetchingModels = true);
    try {
      await _api.refreshProvider(_existing!.id);
      await _loadExisting();
      if (mounted) {
        showAdminSnack(context, L10n.of(context).providerRefreshModelsDone);
      }
    } catch (error) {
      if (mounted) {
        showAdminSnack(
          context,
          L10n.of(context)
              .providerRefreshModelsFailed(cleanErrorText(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  Widget _initialAvatar(BuildContext context, String name) {
    final tokens = KimiTokens.of(context);
    final letter = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(13),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
    );
  }
}

class _RegistryImportDialog extends StatefulWidget {
  const _RegistryImportDialog({required this.api});

  final InstanceAdminApi api;

  @override
  State<_RegistryImportDialog> createState() => _RegistryImportDialogState();
}

class _RegistryImportDialogState extends State<_RegistryImportDialog> {
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _keyCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_busy) return;
    final url = _urlCtrl.text.trim();
    if (url.isEmpty || Uri.tryParse(url) == null) {
      setState(() => _error = L10n.current.providerErrorBaseUrlInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final count = await widget.api.importRegistry(
        url: url,
        apiKey: _keyCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(count);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyInstanceAdminError(L10n.of(context), error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return AlertDialog(
      backgroundColor: tokens.bgElevated,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(l10n.providerImportRegistryTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('registry-url-field'),
            controller: _urlCtrl,
            decoration: adminInputDecoration(
              context,
              hintText: 'https://example.com/api.json',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('registry-key-field'),
            controller: _keyCtrl,
            obscureText: true,
            decoration: adminInputDecoration(
              context,
              hintText: l10n.providerRegistryApiKeyLabel,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: tokens.danger, fontSize: 12.5),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('registry-import-confirm'),
          onPressed: _busy ? null : _import,
          style: adminDarkButtonStyle(tokens),
          child: Text(_busy ? '…' : l10n.providerRegistryImportAction),
        ),
      ],
    );
  }
}
