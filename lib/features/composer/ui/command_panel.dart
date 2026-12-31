import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/mention_data_source.dart';
import '../domain/composer_models.dart';

/// 选中即执行、不写入输入框 `command_state` 的无参命令（对齐官方 slash 交互）。
const Set<String> kImmediateBuiltinCommandActions = <String>{
  'swarm',
  'undo',
  'fork',
  'reload',
};

bool isImmediateBuiltinCommand(String action) =>
    kImmediateBuiltinCommandActions.contains(action);

/// 官方「工作模式」命令（目标 / 计划），本地内联徽章与技能可并存，二者互斥自动切换。
bool isWorkModeBuiltinCommand(String action) =>
    action == 'goal' || action == 'plan';

IconData composerCommandIcon(String action) {
  switch (action) {
    case 'compact':
      return Icons.compress;
    case 'goal':
      return Icons.track_changes;
    case 'plan':
      return Icons.edit_note;
    case 'swarm':
      return Icons.hub_outlined;
    case 'undo':
      return Icons.undo;
    case 'fork':
      return Icons.call_split;
    case 'reload':
      return Icons.refresh;
    default:
      return Icons.bolt_outlined;
  }
}

ComposerCommandRejection? commandPanelBuiltinRejection({
  required ComposerCommandState current,
  required String action,
  String? armedWorkMode,
}) {
  if (isImmediateBuiltinCommand(action) || isWorkModeBuiltinCommand(action)) {
    return null;
  }
  if (action == 'compact' &&
      armedWorkMode != null &&
      !current.hasSelectedSkills) {
    return null;
  }
  return builtinCommandRejection(current: current, action: action);
}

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
  ComposerCommandState currentCommandState = ComposerCommandState.empty,
  String? armedWorkMode,
  Listenable? stateListenable,
  ComposerCommandState Function()? liveCommandState,
  String? Function()? liveArmedWorkMode,
}) {
  final maxHeight = math.max(
    280.0,
    math.min(560.0, MediaQuery.sizeOf(context).height * 0.78),
  );
  return showModalBottomSheet<CommandPanelSelection>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: KimiTokens.of(context).bgElevated,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide.none,
    ),
    builder: (sheetContext) {
      Widget buildPanel(BuildContext context) {
        return CommandPanel(
          dataSource: dataSource,
          builtins: builtins,
          currentCommandState: liveCommandState?.call() ?? currentCommandState,
          armedWorkMode: liveArmedWorkMode != null
              ? liveArmedWorkMode()
              : armedWorkMode,
        );
      }

      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: stateListenable != null
              ? AnimatedBuilder(
                  animation: stateListenable,
                  builder: (context, _) => buildPanel(context),
                )
              : buildPanel(sheetContext),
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
    this.currentCommandState = ComposerCommandState.empty,
    this.armedWorkMode,
  });

  final MentionDataSource? dataSource;
  final List<ComposerBuiltinCommand> builtins;

  /// 打开面板时的 `command_state`，用于展示互斥候选并拦截冲突点击。
  final ComposerCommandState currentCommandState;

  /// 当前已内联激活的工作模式（`goal` / `plan`）。
  final String? armedWorkMode;

  @override
  State<CommandPanel> createState() => _CommandPanelState();
}

class _CommandPanelState extends State<CommandPanel> {
  static const double _cardSpacing = 8;
  static const double _cardMaxWidth = 200;
  static const double _cardMinWidth = 140;

  late final TextEditingController _queryController;
  List<MentionCandidate> _skills = const <MentionCandidate>[];
  bool _loadingSkills = false;
  int _skillSeq = 0;
  String? _notice;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
    _searchSkills();
  }

  @override
  void didUpdateWidget(covariant CommandPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_notice != null &&
        widget.currentCommandState != oldWidget.currentCommandState) {
      setState(() => _notice = null);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String _) {
    if (_notice != null) setState(() => _notice = null);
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
              cmd.friendlyTitleFor(l10n).toLowerCase().contains(query) ||
              cmd.descriptionFor(l10n).toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  void _showNotice(String message) {
    if (!mounted) return;
    setState(() => _notice = message);
  }

  void _onBuiltinTap(ComposerBuiltinCommand cmd, AppLocalizations l10n) {
    final rejection = commandPanelBuiltinRejection(
      current: widget.currentCommandState,
      action: cmd.action,
      armedWorkMode: widget.armedWorkMode,
    );
    if (rejection != null) {
      _showNotice(
        composerCommandRejectionMessage(
          l10n,
          rejection,
          attemptedBuiltinLabel: cmd.friendlyTitleFor(l10n),
        ),
      );
      return;
    }
    Navigator.of(context).pop(CommandPanelSelection.builtin(cmd));
  }

  void _onSkillTap(MentionCandidate skill, AppLocalizations l10n) {
    final rejection = skillSelectionRejection(
      current: widget.currentCommandState,
      name: skill.name,
      path: skill.path,
    );
    if (rejection != null) {
      _showNotice(
        composerCommandRejectionMessage(
          l10n,
          rejection,
          attemptedSkillName: skill.name,
        ),
      );
      return;
    }
    Navigator.of(context).pop(CommandPanelSelection.skill(skill));
  }

  double _cardWidth(double maxWidth) {
    final twoColumn = (maxWidth - _cardSpacing) / 2;
    return twoColumn.clamp(_cardMinWidth, _cardMaxWidth).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final builtins = _visibleBuiltins(l10n);
    return Column(
      mainAxisSize: MainAxisSize.max,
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
              filled: true,
              fillColor: tokens.bgSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              key: const Key('command-conflict-notice'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: tokens.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.lock_outline, size: 16, color: tokens.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _notice!,
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.textPrimary,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            key: const Key('command-list'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _sectionTitle(tokens, l10n.compBuiltinCommandsTitle),
                const SizedBox(height: 8),
                if (builtins.isNotEmpty)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = _cardWidth(constraints.maxWidth);
                      return Wrap(
                        spacing: _cardSpacing,
                        runSpacing: _cardSpacing,
                        children: <Widget>[
                          for (final cmd in builtins)
                            SizedBox(
                              width: width,
                              child: _BuiltinCommandCard(
                                itemKey: Key('command-item-${cmd.action}'),
                                title: cmd.friendlyTitleFor(l10n),
                                description: cmd.descriptionFor(l10n),
                                icon: composerCommandIcon(cmd.action),
                                rejected:
                                    commandPanelBuiltinRejection(
                                      current: widget.currentCommandState,
                                      action: cmd.action,
                                      armedWorkMode: widget.armedWorkMode,
                                    ) !=
                                    null,
                                selected:
                                    !isImmediateBuiltinCommand(cmd.action) &&
                                    (isWorkModeBuiltinCommand(cmd.action)
                                        ? widget.armedWorkMode == cmd.action
                                        : widget
                                                  .currentCommandState
                                                  .isBuiltinActionMode &&
                                              widget
                                                      .currentCommandState
                                                      .builtinAction ==
                                                  cmd.action),
                                onTap: () => _onBuiltinTap(cmd, l10n),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    _sectionTitle(tokens, l10n.compSkillsTitle),
                    const SizedBox(width: 8),
                    if (_loadingSkills)
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_skills.isEmpty && !_loadingSkills)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      l10n.compNoSkills,
                      key: const Key('command-skills-empty'),
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.textTertiary,
                      ),
                    ),
                  )
                else if (_skills.isNotEmpty)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = _cardWidth(constraints.maxWidth);
                      return Wrap(
                        spacing: _cardSpacing,
                        runSpacing: _cardSpacing,
                        children: <Widget>[
                          for (var i = 0; i < _skills.length; i++)
                            SizedBox(
                              width: width,
                              child: _SkillCard(
                                itemKey: Key('command-skill-$i'),
                                skill: _skills[i],
                                rejection: skillSelectionRejection(
                                  current: widget.currentCommandState,
                                  name: _skills[i].name,
                                  path: _skills[i].path,
                                ),
                                onTap: () => _onSkillTap(_skills[i], l10n),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(KimiTokens tokens, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: tokens.fontXs,
        color: tokens.textTertiary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _BuiltinCommandCard extends StatelessWidget {
  const _BuiltinCommandCard({
    required this.itemKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.rejected,
    required this.selected,
    required this.onTap,
  });

  final Key itemKey;
  final IconData icon;
  final String title;
  final String description;
  final bool rejected;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Opacity(
      opacity: rejected ? 0.5 : 1,
      child: Material(
        color: tokens.bgSurface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: itemKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 16, color: tokens.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      if (description.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: tokens.fontXs,
                              color: tokens.textTertiary,
                              height: 1.2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (rejected)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Tooltip(
                      message: l10n.compCommandMutexTag,
                      child: Icon(
                        Icons.lock_outline,
                        size: 14,
                        color: tokens.textTertiary,
                      ),
                    ),
                  )
                else if (selected)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      Icons.check_circle_outline,
                      size: 15,
                      color: tokens.brand,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.itemKey,
    required this.skill,
    required this.rejection,
    required this.onTap,
  });

  final Key itemKey;
  final MentionCandidate skill;
  final ComposerCommandRejection? rejection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final blocked = rejection != null;
    final duplicate = rejection == ComposerCommandRejection.skillDuplicate;
    final description = (skill.description?.isNotEmpty ?? false)
        ? '${skill.path} · ${skill.description}'
        : skill.path;
    return Opacity(
      opacity: blocked ? 0.5 : 1,
      child: Material(
        color: tokens.bgSurface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: itemKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: <Widget>[
                Icon(
                  duplicate
                      ? Icons.check_circle_outline
                      : Icons.auto_awesome_outlined,
                  size: 16,
                  color: duplicate ? tokens.brand : tokens.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        skill.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: tokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      if (description.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: tokens.fontXs,
                              color: tokens.textTertiary,
                              height: 1.2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (blocked && !duplicate)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      Icons.lock_outline,
                      size: 14,
                      color: tokens.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
