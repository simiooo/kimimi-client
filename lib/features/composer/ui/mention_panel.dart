import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../core/api/exceptions.dart';
import '../../../l10n/l10n.dart';
import '../data/mention_data_source.dart';
import '../domain/composer_models.dart';

/// 弹出 mention 选择面板（四 Tab：文件 / 文件夹 / 技能 / 会话）。
Future<MentionCandidate?> showMentionPanel(
  BuildContext context, {
  required MentionDataSource dataSource,
  String initialQuery = '',
}) {
  return showModalBottomSheet<MentionCandidate>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: SizedBox(
          height: 460,
          child: MentionPanel(
            dataSource: dataSource,
            initialQuery: initialQuery,
          ),
        ),
      );
    },
  );
}

class MentionPanel extends StatefulWidget {
  const MentionPanel({
    super.key,
    required this.dataSource,
    this.initialQuery = '',
  });

  final MentionDataSource dataSource;
  final String initialQuery;

  @override
  State<MentionPanel> createState() => _MentionPanelState();
}

class _MentionPanelState extends State<MentionPanel> {
  static const List<String> _tabKinds = <String>[
    'file',
    'folder',
    'skill',
    'session',
  ];

  String _tabLabel(AppLocalizations l10n, String kind) {
    switch (kind) {
      case 'folder':
        return l10n.compMentionTabFolder;
      case 'skill':
        return l10n.compSkillsTitle;
      case 'session':
        return l10n.compMentionTabSession;
      default:
        return l10n.compMentionTabFile;
    }
  }

  late final TextEditingController _queryController;
  String _kind = 'file';
  List<MentionCandidate> _items = const <MentionCandidate>[];
  bool _loading = false;
  String? _error;
  int _requestSeq = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), _search);
  }

  void _selectTab(String kind) {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _items = const <MentionCandidate>[];
      _error = null;
    });
    _search();
  }

  Future<void> _search() async {
    final seq = ++_requestSeq;
    final query = _queryController.text;
    final kind = _kind;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await widget.dataSource.search(kind, query);
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _items = results;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _items = const <MentionCandidate>[];
        _loading = false;
        final detail = error is GatewayApiException ? error.msg : '$error';
        _error = L10n.of(context).compMentionSearchFailed(detail);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 10),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            key: const Key('mention-search-field'),
            controller: _queryController,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              hintText: l10n.compMentionSearchHint,
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: <Widget>[
              for (final kind in _tabKinds)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Material(
                      color: _kind == kind ? tokens.brandSoft : tokens.bgMuted,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        key: Key('mention-tab-$kind'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _selectTab(kind),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          child: Text(
                            _tabLabel(l10n, kind),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: tokens.fontSm,
                              fontWeight: _kind == kind
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: _kind == kind
                                  ? tokens.brand
                                  : tokens.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildBody(tokens)),
      ],
    );
  }

  Widget _buildBody(KimiTokens tokens) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_error!, style: TextStyle(color: tokens.danger)),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          L10n.of(context).compMentionEmpty,
          key: const Key('mention-empty'),
          style: TextStyle(color: tokens.textTertiary),
        ),
      );
    }
    return ListView.builder(
      key: const Key('mention-results'),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final candidate = _items[index];
        return ListTile(
          key: Key('mention-candidate-$index'),
          dense: true,
          leading: Icon(switch (candidate.kind) {
            'folder' => Icons.folder_outlined,
            'skill' => Icons.auto_awesome_outlined,
            'session' => Icons.chat_bubble_outline,
            _ => Icons.insert_drive_file_outlined,
          }, size: 20),
          title: Text(
            candidate.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            (candidate.description?.isNotEmpty ?? false)
                ? '${candidate.path} · ${candidate.description}'
                : candidate.path,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => Navigator.of(context).pop(candidate),
        );
      },
    );
  }
}
