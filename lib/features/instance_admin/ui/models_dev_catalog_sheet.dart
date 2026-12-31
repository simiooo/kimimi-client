import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/provider_form_models.dart';
import 'admin_common.dart';

Future<CatalogProviderInfo?> showModelsDevCatalogSheet(
  BuildContext context, {
  required Future<List<CatalogProviderInfo>> Function() loadCatalog,
  String? initialQuery,
}) {
  final tokens = KimiTokens.of(context);
  final height = MediaQuery.sizeOf(context).height * 0.86;
  return showModalBottomSheet<CatalogProviderInfo>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: tokens.bgElevated,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SizedBox(
          height: height,
          child: ModelsDevCatalogSheet(
            loadCatalog: loadCatalog,
            initialQuery: initialQuery,
          ),
        ),
      );
    },
  );
}

class ModelsDevCatalogSheet extends StatefulWidget {
  const ModelsDevCatalogSheet({
    super.key,
    required this.loadCatalog,
    this.initialQuery,
  });

  final Future<List<CatalogProviderInfo>> Function() loadCatalog;
  final String? initialQuery;

  @override
  State<ModelsDevCatalogSheet> createState() => _ModelsDevCatalogSheetState();
}

class _ModelsDevCatalogSheetState extends State<ModelsDevCatalogSheet> {
  late final TextEditingController _searchCtrl;
  Timer? _debounce;
  List<CatalogProviderInfo> _items = const <CatalogProviderInfo>[];
  bool _loading = true;
  String? _error;
  String _query = '';
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery ?? '');
    _query = (widget.initialQuery ?? '').trim().toLowerCase();
    _searchCtrl.addListener(_onSearchChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted) {
        setState(() => _query = _searchCtrl.text.trim().toLowerCase());
      }
    });
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.loadCatalog();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<CatalogProviderInfo> get _filtered {
    final q = _query;
    if (q.isEmpty) return _items;
    return <CatalogProviderInfo>[
      for (final p in _items)
        if (p.name.toLowerCase().contains(q) ||
            p.id.toLowerCase().contains(q) ||
            p.models.any(
              (m) =>
                  m.id.toLowerCase().contains(q) ||
                  (m.name?.toLowerCase().contains(q) ?? false),
            ))
          p,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final filtered = _filtered;
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.borderStrong,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.providerCatalogSheetTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('models-dev-close'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    Icons.close,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              key: const Key('models-dev-search'),
              controller: _searchCtrl,
              style: TextStyle(color: tokens.textPrimary),
              decoration: adminInputDecoration(
                context,
                hintText: l10n.providerCatalogSearchHint,
                suffixIcon: const Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: SizedBox(
                      key: Key('models-dev-loading'),
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.providerCatalogLoadError,
                            key: const Key('models-dev-error'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: tokens.danger),
                          ),
                          const SizedBox(height: 14),
                          TextButton(
                            key: const Key('models-dev-retry'),
                            onPressed: _load,
                            child: Text(l10n.commonRetry),
                          ),
                        ],
                      ),
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Text(
                      l10n.providerCatalogEmpty,
                      key: const Key('models-dev-empty'),
                      style: TextStyle(color: tokens.textTertiary),
                    ),
                  )
                : ListView.builder(
                    key: const Key('models-dev-list'),
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final p = filtered[index];
                      final initial = p.name.isEmpty
                          ? '?'
                          : p.name.substring(0, 1).toUpperCase();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: tokens.bgSurface,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Opacity(
                            opacity: p.rejected ? 0.55 : 1,
                            child: InkWell(
                              key: Key('models-dev-item-${p.id}'),
                              onTap: p.rejected
                                  ? null
                                  : () => Navigator.of(context).pop(p),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: tokens.bgElevated,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initial,
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  p.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    color: tokens.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (p.needsBaseUrl) ...[
                                                const SizedBox(width: 6),
                                                adminTag(
                                                  context,
                                                  l10n.providerCatalogNeedsUrlTag,
                                                ),
                                              ],
                                              if (p.rejected) ...[
                                                const SizedBox(width: 6),
                                                adminTag(
                                                  context,
                                                  l10n.providerCatalogRejectedTag,
                                                  color: tokens.danger,
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            p.wireType != null
                                                ? '${p.id} · ${providerTypeLabel(p.wireType!)} · ${l10n.providerModelCount(p.models.length)}'
                                                : '${p.id} · ${l10n.providerModelCount(p.models.length)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: tokens.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!p.rejected)
                                      Icon(
                                        Icons.chevron_right,
                                        size: 20,
                                        color: tokens.textTertiary,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
