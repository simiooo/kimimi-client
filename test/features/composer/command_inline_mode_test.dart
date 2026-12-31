import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/composer_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

class _InlineHost extends StatefulWidget {
  const _InlineHost({
    required this.draft,
    required this.onSubmit,
    this.onBuiltin,
    this.initialMode,
  });

  final ComposerDraftController draft;
  final PromptSubmitHandler onSubmit;
  final BuiltinActionSubmitHandler? onBuiltin;
  final String? initialMode;

  @override
  State<_InlineHost> createState() => _InlineHostState();
}

class _InlineHostState extends State<_InlineHost> {
  String? mode;
  int clearCalls = 0;

  @override
  void initState() {
    super.initState();
    mode = widget.initialMode;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: KimiTheme.light(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: ComposerBar(
            draftController: widget.draft,
            onSubmit: widget.onSubmit,
            onBuiltinAction: widget.onBuiltin,
            armedWorkMode: mode,
            onSelectWorkMode: (m) async {
              if (m == 'goal' && mode == 'plan') {
                // 模拟父级互斥切换：目标替换计划
              }
              if (mode != m) {
                setState(() => mode = m);
              }
              return null;
            },
            onClearWorkMode: (_) {
              clearCalls++;
              setState(() => mode = null);
            },
            onSubmitWorkMode: (m, request) async {
              if (m == 'plan') {
                return widget.onSubmit(request);
              }
              return ComposerSubmitResult.success();
            },
          ),
        ),
      ),
    );
  }
}

void main() {
  configureTestDrift();

  late Directory tempDir;
  late AppDatabase db;
  late ComposerDraftController draft;

  Future<void> setup(
    WidgetTester tester, {
    Size size = const Size(360, 780),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tempDir = Directory.systemTemp.createTempSync('inline_cmd_test_');
    db = createMemoryDbSync();
    draft = ComposerDraftController(
      scope: sessionScope(),
      database: db,
      fileStore: tempFileStore(tempDir),
      throttle: const Duration(milliseconds: 10),
      selectionDebounce: const Duration(milliseconds: 5),
    );
    await draft.load();
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    if (!draft.isDisposed) draft.dispose();
    await draft.awaitPersistence();
    await db.close();
    if (tempDir.existsSync()) deleteTempDirSync(tempDir);
  }

  Future<void> openAndTap(WidgetTester tester, String action) async {
    final barState = tester.state<ComposerBarState>(find.byType(ComposerBar));
    // ignore: unawaited_futures
    barState.openCommandPicker();
    await pumpFrames(tester);
    final item = find.byKey(Key('command-item-$action'));
    expect(item, findsOneWidget);
    await tester.tap(item);
    await pumpFrames(tester);
  }

  testWidgets('goal 工作模式：内联目标徽章+同行占位提示、空文本禁发、重复选择幂等、发送成功清除', (tester) async {
    await setup(tester);
    final submitRequests = <ComposerSubmitRequest>[];
    await tester.pumpWidget(
      _InlineHost(
        draft: draft,
        onSubmit: (r) async {
          submitRequests.add(r);
          return ComposerSubmitResult.success();
        },
      ),
    );
    await tester.pump();

    await openAndTap(tester, 'goal');
    final chipFinder = find.byKey(const Key('composer-command-chip'));
    expect(chipFinder, findsOneWidget);
    final chipText = tester.widget<Text>(chipFinder);
    expect(chipText.data, '目标');
    expect(chipText.data, isNot(contains('/')));
    final tokens = KimiTokens.of(tester.element(chipFinder));
    expect(chipText.style?.color, tokens.textPrimary);
    expect(chipText.style?.fontFamily, isNull);
    expect(find.text('让智能体完成什么目标？'), findsOneWidget);
    expect(find.byKey(const Key('composer-command-arg-field')), findsNothing);

    // 徽章与 hint 同一首行（顶部距离 < 6px），不在独立行。
    final hintTop = tester.getTopLeft(find.text('让智能体完成什么目标？')).dy;
    final chipTop = tester.getTopLeft(chipFinder).dy;
    expect((hintTop - chipTop).abs(), lessThan(6));

    // 空文本禁止发送目标。
    final sendBtn = find.byKey(const Key('composer-send-button'));
    expect(tester.widget<IconButton>(sendBtn).onPressed, isNull);

    // 重复加入相同指令：仍只有一颗徽章。
    await openAndTap(tester, 'goal');
    expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);

    // 输入目标内容后可发送。
    await tester.enterText(
      find.byKey(const Key('composer-text-field')),
      '完成全链路自动化验收',
    );
    await tester.pump();
    expect(tester.widget<IconButton>(sendBtn).onPressed, isNotNull);
    await tester.tap(sendBtn);
    await pumpFrames(tester);
    expect(find.byKey(const Key('composer-command-chip')), findsNothing);
    expect(draft.displayText, isEmpty);
    expect(submitRequests, isEmpty);
    await teardown(tester);
  });

  testWidgets('互斥与切换：goal -> plan 自动替换；goal -> compact 自动切换；workMode 与技能共存', (
    tester,
  ) async {
    await setup(tester);
    await tester.pumpWidget(
      _InlineHost(
        draft: draft,
        onSubmit: (r) async => ComposerSubmitResult.success(),
      ),
    );
    await tester.pump();

    await openAndTap(tester, 'goal');
    expect(
      tester.widget<Text>(find.byKey(const Key('composer-command-chip'))).data,
      '目标',
    );

    await openAndTap(tester, 'plan');
    expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('composer-command-chip'))).data,
      '计划',
    );
    expect(find.text('让智能体先规划什么？'), findsOneWidget);

    // 切回 goal 并选技能：工作模式与技能胶囊同时可见。
    await openAndTap(tester, 'goal');
    expect(draft.trySelectSkill(name: 'review', path: 'skills/review'), isTrue);
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('composer-command-chip'))).data,
      '目标',
    );
    expect(find.byKey(const Key('composer-skill-chip-review')), findsOneWidget);

    // 有技能时面板保持打开并提示互斥，且不误清当前 goal 工作模式。
    final barState = tester.state<ComposerBarState>(find.byType(ComposerBar));
    // ignore: unawaited_futures
    barState.openCommandPicker();
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('command-item-compact')));
    await pumpFrames(tester);
    expect(find.byKey(const Key('command-conflict-notice')), findsOneWidget);
    expect(find.byType(CommandPanel), findsOneWidget);
    expect(draft.commandState.selectedSkills, hasLength(1));

    // 弹层打开期间技能被移除（本地或远端同步）：面板实时解除置灰，再点 compact 成功切换。
    draft.removeSkill('review');
    await tester.pump();
    expect(find.byKey(const Key('command-conflict-notice')), findsNothing);
    await tester.tap(find.byKey(const Key('command-item-compact')));
    await pumpFrames(tester);
    expect(find.byType(CommandPanel), findsNothing);
    expect(draft.commandState.selectedSkills, isEmpty);
    expect(
      tester.widget<Text>(find.byKey(const Key('composer-command-chip'))).data,
      '压缩上下文',
    );
    expect(find.text('可选的压缩指令'), findsOneWidget);
    expect(find.text('目标'), findsNothing);
    await teardown(tester);
  });

  testWidgets('plan 工作模式发送先提交计划模式并走普通 prompt 通道', (tester) async {
    await setup(tester);
    final submitted = <ComposerSubmitRequest>[];
    final hostState = <_InlineHostState>[];
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          final w = _InlineHost(
            draft: draft,
            onSubmit: (r) async {
              submitted.add(r);
              return ComposerSubmitResult.success();
            },
          );
          return w;
        },
      ),
    );
    hostState.add(tester.state<_InlineHostState>(find.byType(_InlineHost)));
    await tester.pump();

    await openAndTap(tester, 'plan');
    await tester.enterText(
      find.byKey(const Key('composer-text-field')),
      '规划一下目录重构步骤',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-send-button')));
    await pumpFrames(tester);
    expect(submitted, hasLength(1));
    expect(submitted.single.displayText, '规划一下目录重构步骤');
    expect(hostState.first.mode, isNull);
    expect(draft.displayText, isEmpty);
    await teardown(tester);
  });

  testWidgets('无参命令（swarm/undo）选中立即执行且不清空草稿或改变 command_state', (tester) async {
    await setup(tester);
    final builtinCalls = <({String action, String arg})>[];
    await tester.pumpWidget(
      _InlineHost(
        draft: draft,
        onSubmit: (r) async => ComposerSubmitResult.success(),
        onBuiltin: (action, arg, request) async {
          builtinCalls.add((action: action, arg: arg));
          return ComposerSubmitResult.success();
        },
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('composer-text-field')),
      '未发送的正文',
    );
    await tester.pump();

    await openAndTap(tester, 'swarm');
    expect(builtinCalls, hasLength(1));
    expect(builtinCalls.single.action, 'swarm');
    expect(draft.displayText, '未发送的正文');
    expect(draft.commandState.isActive, isFalse);
    expect(find.byKey(const Key('composer-command-chip')), findsNothing);

    await openAndTap(tester, 'undo');
    expect(builtinCalls, hasLength(2));
    expect(builtinCalls.last.action, 'undo');
    expect(draft.displayText, '未发送的正文');
    await teardown(tester);
  });

  testWidgets('× 移除按钮与光标在 0 处 Backspace 都能退出工作模式且不删正文', (tester) async {
    await setup(tester);
    await tester.pumpWidget(
      _InlineHost(
        draft: draft,
        initialMode: 'goal',
        onSubmit: (r) async => ComposerSubmitResult.success(),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('composer-text-field')),
      '保留的正文',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-command-clear')));
    await tester.pump();
    expect(find.byKey(const Key('composer-command-chip')), findsNothing);
    expect(draft.displayText, '保留的正文');

    // 重新激活目标后用 Backspace（光标 0）退出模式，正文不丢。
    await openAndTap(tester, 'goal');
    expect(find.byKey(const Key('composer-command-chip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('composer-text-field')));
    await tester.pump();
    final tf = tester.widget<TextField>(
      find.byKey(const Key('composer-text-field')),
    );
    tf.controller!.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.byKey(const Key('composer-command-chip')), findsNothing);
    expect(draft.displayText, '保留的正文');
    await teardown(tester);
  });
}
