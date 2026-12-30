import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/mention_data_source.dart';
import '../domain/composer_models.dart';

/// 命令面板选中结果（内置动作或技能）。
class CommandPanelSelection {
  const CommandPanelSelection.builtin(this.builtin) : skill = null;
  const CommandPanelSelection.skill(this.skill) : builtin = null;

  final ComposerBuiltinCommand? builtin;
  final MentionCandidate? skill;
}

/// 弹出 `/` 命令与技能选择面板。
Future<CommandPanelSelection?> showCommandPanel(
  BuildContext context, {
  MentionDataSource? dataSource,
  List<ComposerBuiltinCommand> builtins = kComposerBuiltinCommands,
}) {
  return showModalBottomSheet<CommandPanelSelection>(
    context: context,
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
          child: CommandPanel(dataSource: dataSource, builtins: builtins),
        ),
      );
    },
  );
}

class CommandPanel extends StatefulWidget {
  const CommandPanel({
    super.key,
    this.dataSource,
    this.builtins = kComposerBuiltinCommands,
  });

  final MentionDataSource? dataSource;
  final List<ComposerBuiltinCommand> builtins;

  @override
  State<CommandPanel> createState() => _CommandPanelState();
}

class _CommandPanelState extends State<CommandPanel> {
  late final TextEditingController _queryController;
  List<MentionCandidate> _skills = const <MentionCandidate>[];
  bool _loadingSkills = false;
  int _skillSeq = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
    _searchSkills();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), _searchSkills);
  }

  Future<void> _searchSkills() async {
    final dataSource = widget.dataSource;
    if (dataSource == null) return;
    final seq = ++_skillSeq;
    setState(() => _loadingSkills = true);
    try {
      final skills = await dataSource.searchSkills(_queryController.text);
      if (!mounted || seq != _skillSeq) return;
      setState(() {
        _skills = skills;
        _loadingSkills = false;
      });
    } catch (_) {
      if (!mounted || seq != _skillSeq) return;
      setState(() {
        _skills = const <MentionCandidate>[];
        _loadingSkills = false;
      });
    }
  }

  List<ComposerBuiltinCommand> _visibleBuiltins(AppLocalizations l10n) {
    final query = _queryController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.builtins;
    return widget.builtins
        .where(
          (cmd) =>
              cmd.command.toLowerCase().contains(query) ||
              cmd.title.toLowerCase().contains(query) ||
              cmd.descriptionFor(l10n).toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final builtins = _visibleBuiltins(l10n);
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
            key: const Key('command-search-field'),
            controller: _queryController,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              hintText: l10n.compCommandSearchHint,
              prefixIcon: const Icon(Icons.terminal, size: 18),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            key: const Key('command-list'),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  l10n.compBuiltinCommandsTitle,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final cmd in builtins)
                ListTile(
                  key: Key('command-item-${cmd.action}'),
                  dense: true,
                  leading: const Icon(Icons.bolt, size: 20),
                  title: Text(cmd.title),
                  subtitle: Text(
                    cmd.descriptionFor(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () =>
                      Navigator.of(context)
                          .pop(CommandPanelSelection.builtin(cmd)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: <Widget>[
                    Text(
                      l10n.compSkillsTitle,
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.textTertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_loadingSkills)
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                  ],
                ),
              ),
              if (_skills.isEmpty && !_loadingSkills)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    l10n.compNoSkills,
                    key: const Key('command-skills-empty'),
                    style: TextStyle(color: tokens.textTertiary),
                  ),
                ),
              for (var i = 0; i < _skills.length; i++)
                ListTile(
                  key: Key('command-skill-$i'),
                  dense: true,
                  leading: const Icon(Icons.auto_awesome_outlined, size: 20),
                  title: Text(_skills[i].name),
                  subtitle: Text(
                    (_skills[i].description?.isNotEmpty ?? false)
                        ? '${_skills[i].path} · ${_skills[i].description}'
                        : _skills[i].path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () =>
                      Navigator.of(context)
                          .pop(CommandPanelSelection.skill(_skills[i])),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
