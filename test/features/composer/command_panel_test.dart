import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

MentionDataSource _emptySkillsDataSource() {
  return CallbackMentionDataSource(
    onSearchFiles: (_, _) async => const <MentionCandidate>[],
    onSearchSkills: (_) async => const <MentionCandidate>[],
    onSearchSessions: (_) async => const <MentionCandidate>[],
  );
}

MentionDataSource _skillsDataSource(List<MentionCandidate> skills) {
  return CallbackMentionDataSource(
    onSearchFiles: (_, _) async => const <MentionCandidate>[],
    onSearchSkills: (_) async => skills,
    onSearchSessions: (_) async => const <MentionCandidate>[],
  );
}

Widget _wrapPanel(CommandPanel panel) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(body: panel),
  );
}

void main() {
  group('斜杠命令互斥判定纯函数', () {
    final skill = ComposerSkillItem(name: 'review', path: 'skills/review');
    final skillState = ComposerCommandState(
      mode: ComposerCommandModes.skill,
      selectedSkills: <ComposerSkillItem>[skill],
    );
    final builtinState = const ComposerCommandState(
      mode: ComposerCommandModes.builtinAction,
      builtinAction: 'compact',
    );

    test('已选技能时拒绝内置命令；已选内置命令时拒绝其他内置命令与技能', () {
      expect(
        builtinCommandRejection(current: skillState, action: 'compact'),
        ComposerCommandRejection.builtinBlockedBySkills,
      );
      expect(
        builtinCommandRejection(current: builtinState, action: 'goal'),
        ComposerCommandRejection.builtinConflict,
      );
      expect(
        builtinCommandRejection(current: builtinState, action: 'compact'),
        isNull,
      );
      expect(
        skillSelectionRejection(
          current: builtinState,
          name: 'review',
          path: 'skills/review',
        ),
        ComposerCommandRejection.skillBlockedByBuiltin,
      );
    });

    test('技能之间不互斥，同名同路径视为已添加，同名不同路径可并存', () {
      expect(
        skillSelectionRejection(
          current: skillState,
          name: 'review',
          path: 'skills/review',
        ),
        ComposerCommandRejection.skillDuplicate,
      );
      expect(
        skillSelectionRejection(
          current: skillState,
          name: 'explain',
          path: 'skills/explain',
        ),
        isNull,
      );
      expect(
        skillSelectionRejection(
          current: skillState,
          name: 'review',
          path: 'skills/other-review',
        ),
        isNull,
      );
    });

    test('冲突提示文案自然且包含关键信息', () {
      final zh = L10n.forCode('zh');
      expect(
        composerCommandRejectionMessage(
          zh,
          ComposerCommandRejection.builtinConflict,
          attemptedBuiltinLabel: '设置目标',
        ),
        contains('「设置目标」与已选命令互斥'),
      );
      expect(
        composerCommandRejectionMessage(
          zh,
          ComposerCommandRejection.builtinBlockedBySkills,
        ),
        contains('先移除已选技能'),
      );
      expect(
        composerCommandRejectionMessage(
          zh,
          ComposerCommandRejection.skillBlockedByBuiltin,
        ),
        contains('先移除当前命令'),
      );
      expect(
        composerCommandRejectionMessage(
          zh,
          ComposerCommandRejection.skillDuplicate,
          attemptedSkillName: 'review',
        ),
        contains('「review」已添加'),
      );
    });
  });

  group('CommandPanel 流式多候选与冲突拦截', () {
    testWidgets('内置命令以 Wrap 流式展示友好标题并支持按友好标题搜索', (tester) async {
      await tester.pumpWidget(
        _wrapPanel(CommandPanel(dataSource: _emptySkillsDataSource())),
      );
      await tester.pump();
      expect(find.byKey(const Key('command-list')), findsOneWidget);
      expect(find.byKey(const Key('command-search-field')), findsOneWidget);
      for (final action in const [
        'compact',
        'goal',
        'plan',
        'swarm',
        'undo',
        'fork',
        'reload',
      ]) {
        expect(find.byKey(Key('command-item-$action')), findsOneWidget);
      }
      expect(find.text('压缩上下文'), findsOneWidget);
      expect(find.text('设置目标'), findsOneWidget);
      expect(find.text('/compact'), findsNothing);
      final compactWrap = find.ancestor(
        of: find.byKey(const Key('command-item-compact')),
        matching: find.byType(Wrap),
      );
      expect(compactWrap, findsWidgets);
      final compactTop = tester.getTopLeft(
        find.byKey(const Key('command-item-compact')),
      );
      final goalTop = tester.getTopLeft(
        find.byKey(const Key('command-item-goal')),
      );
      expect(compactTop.dy, goalTop.dy);
      expect(goalTop.dx, greaterThan(compactTop.dx));
      expect(find.byKey(const Key('command-skills-empty')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('command-search-field')),
        '压缩',
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('command-item-compact')), findsOneWidget);
      expect(find.byKey(const Key('command-item-goal')), findsNothing);
    });

    testWidgets('互斥内置命令（技能 vs compact）降权并提示，工作模式命令可自动切换', (tester) async {
      await tester.pumpWidget(
        _wrapPanel(
          CommandPanel(
            dataSource: _emptySkillsDataSource(),
            currentCommandState: const ComposerCommandState(
              mode: ComposerCommandModes.skill,
              selectedSkills: <ComposerSkillItem>[
                ComposerSkillItem(name: 'review', path: 'skills/review'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final compactOpacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const Key('command-item-compact')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(compactOpacity.opacity, 0.5);
      await tester.tap(find.byKey(const Key('command-item-compact')));
      await tester.pump();
      expect(find.byKey(const Key('command-conflict-notice')), findsOneWidget);
      expect(find.byType(CommandPanel), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        _wrapPanel(
          CommandPanel(
            dataSource: _emptySkillsDataSource(),
            currentCommandState: const ComposerCommandState(
              mode: ComposerCommandModes.builtinAction,
              builtinAction: 'compact',
            ),
          ),
        ),
      );
      await tester.pump();
      final goalOpacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const Key('command-item-goal')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(goalOpacity.opacity, 1.0);
      await tester.tap(find.byKey(const Key('command-item-goal')));
      await tester.pump();
      expect(find.byKey(const Key('command-conflict-notice')), findsNothing);
    });

    testWidgets('已选内置命令时技能候选降权且点击只提示不添加', (tester) async {
      final skills = <MentionCandidate>[
        const MentionCandidate(
          kind: 'skill',
          name: 'review',
          path: 'skills/review',
        ),
      ];
      await tester.pumpWidget(
        _wrapPanel(
          CommandPanel(
            dataSource: _skillsDataSource(skills),
            currentCommandState: const ComposerCommandState(
              mode: ComposerCommandModes.builtinAction,
              builtinAction: 'compact',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('command-skill-0')), findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const Key('command-skill-0')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, 0.5);
      await tester.tap(find.byKey(const Key('command-skill-0')));
      await tester.pump();
      expect(find.textContaining('先移除当前命令'), findsOneWidget);
      expect(find.byType(CommandPanel), findsOneWidget);
    });

    testWidgets('已添加的同名同路径技能提示已添加且不重复', (tester) async {
      final skills = <MentionCandidate>[
        const MentionCandidate(
          kind: 'skill',
          name: 'review',
          path: 'skills/review',
        ),
      ];
      await tester.pumpWidget(
        _wrapPanel(
          CommandPanel(
            dataSource: _skillsDataSource(skills),
            currentCommandState: const ComposerCommandState(
              mode: ComposerCommandModes.skill,
              selectedSkills: <ComposerSkillItem>[
                ComposerSkillItem(name: 'review', path: 'skills/review'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('command-skill-0')));
      await tester.pump();
      expect(find.textContaining('「review」已添加'), findsOneWidget);
      expect(find.byType(CommandPanel), findsOneWidget);
    });
  });
}
