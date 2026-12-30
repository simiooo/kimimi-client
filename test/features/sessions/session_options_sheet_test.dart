import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/sessions/sessions_feature.dart';
import 'package:kimi_client/l10n/l10n.dart';

import 'fakes.dart';

const _session = SessionListItem(
  id: 's1',
  workspaceId: 'ws1',
  title: 'Original Title',
  lastTurnId: 'turn-7',
);

Widget _sheetWrap({
  SessionListItem session = _session,
  required SessionOptionsCallbacks callbacks,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(
      body: SessionOptionsSheet(session: session, callbacks: callbacks),
    ),
  );
}

SessionOptionsCallbacks _counters(Map<String, int> counters) {
  return SessionOptionsCallbacks(
    onPin: () => counters['pin'] = (counters['pin'] ?? 0) + 1,
    onRename: () => counters['rename'] = (counters['rename'] ?? 0) + 1,
    onFork: () => counters['fork'] = (counters['fork'] ?? 0) + 1,
    onSideChat: () => counters['sideChat'] = (counters['sideChat'] ?? 0) + 1,
    onArchive: () => counters['archive'] = (counters['archive'] ?? 0) + 1,
    onRestore: () => counters['restore'] = (counters['restore'] ?? 0) + 1,
    onDelete: () => counters['delete'] = (counters['delete'] ?? 0) + 1,
  );
}

List<String> _labelsInOrder(WidgetTester tester) {
  const keys = <Key>[
    Key('options-label-pin'),
    Key('options-label-rename'),
    Key('options-label-fork'),
    Key('options-label-side-chat'),
    Key('options-label-archive'),
    Key('options-label-delete'),
  ];
  final entries = <({double y, String label})>[];
  for (final key in keys) {
    final widget = tester.widget<Text>(find.byKey(key));
    entries.add((
      y: tester.getTopLeft(find.byKey(key)).dy,
      label: widget.data ?? '',
    ));
  }
  entries.sort((a, b) => a.y.compareTo(b.y));
  return [for (final entry in entries) entry.label];
}

void main() {
  group('SessionOptionsSheet 截图对齐', () {
    testWidgets('标题为 Options 且六个菜单项顺序严格对齐截图', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(_sheetWrap(callbacks: _counters(counters)));
      expect(find.text('Options'), findsOneWidget);
      expect(_labelsInOrder(tester), [
        'Pin',
        'Rename',
        'Fork session',
        'Side Chat',
        'Archive',
        'Delete',
      ]);
    });

    testWidgets('pinned=true 首项为 Unpin；archived=true 归档项为 Unarchive', (
      tester,
    ) async {
      final counters = <String, int>{};
      await tester.pumpWidget(
        _sheetWrap(
          session: const SessionListItem(
            id: 's1',
            workspaceId: 'ws1',
            pinned: true,
            isArchived: true,
          ),
          callbacks: _counters(counters),
        ),
      );
      expect(_labelsInOrder(tester), [
        'Unpin',
        'Rename',
        'Fork session',
        'Side Chat',
        'Unarchive',
        'Delete',
      ]);
    });

    testWidgets('Delete 文本与图标为红色（colorScheme.error）', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(_sheetWrap(callbacks: _counters(counters)));
      final deleteText = tester.widget<Text>(
        find.byKey(const Key('options-label-delete')),
      );
      final context = tester.element(
        find.byKey(const Key('options-label-delete')),
      );
      final errorColor = Theme.of(context).colorScheme.error;
      expect(deleteText.style?.color, errorColor);
      final deleteIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('options-item-delete')),
          matching: find.byType(Icon),
        ),
      );
      expect(deleteIcon.color, errorColor);

      final pinText = tester.widget<Text>(
        find.byKey(const Key('options-label-pin')),
      );
      expect(pinText.style?.color, isNot(errorColor));
    });

    testWidgets('每行点击区域高度 >= 50dp', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(_sheetWrap(callbacks: _counters(counters)));
      for (final key in const [
        Key('options-item-pin'),
        Key('options-item-rename'),
        Key('options-item-fork'),
        Key('options-item-side-chat'),
        Key('options-item-archive'),
        Key('options-item-delete'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.height, greaterThanOrEqualTo(50));
      }
    });

    testWidgets('逐项点击触发对应回调（归档未归档调用 onArchive）', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(_sheetWrap(callbacks: _counters(counters)));
      for (final entry in const [
        (Key('options-item-pin'), 'pin'),
        (Key('options-item-rename'), 'rename'),
        (Key('options-item-fork'), 'fork'),
        (Key('options-item-side-chat'), 'sideChat'),
        (Key('options-item-archive'), 'archive'),
        (Key('options-item-delete'), 'delete'),
      ]) {
        await tester.tap(find.byKey(entry.$1));
        await tester.pump();
        expect(counters[entry.$2], 1, reason: 'tap ${entry.$2}');
      }
      expect(counters['restore'], isNull);
    });

    testWidgets('已归档会话点击归档项触发 onRestore 而不是 onArchive', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(
        _sheetWrap(
          session: const SessionListItem(
            id: 's1',
            workspaceId: 'ws1',
            isArchived: true,
          ),
          callbacks: _counters(counters),
        ),
      );
      await tester.tap(find.byKey(const Key('options-item-archive')));
      await tester.pump();
      expect(counters['restore'], 1);
      expect(counters['archive'], isNull);
    });

    testWidgets('showSessionOptionsSheet 弹出并通过 pop 关闭后触发回调', (tester) async {
      final counters = <String, int>{};
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open-sheet'),
                onPressed: () {
                  showSessionOptionsSheet(
                    context,
                    session: _session,
                    callbacks: _counters(counters),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-sheet')));
      await tester.pumpAndSettle();
      expect(find.text('Options'), findsOneWidget);
      await tester.tap(find.byKey(const Key('options-item-rename')));
      await tester.pumpAndSettle();
      expect(find.text('Options'), findsNothing);
      expect(counters['rename'], 1);
    });
  });

  group('RenameSessionDialog', () {
    testWidgets('预填原标题且空标题禁用保存', (tester) async {
      final port = FakeSessionCommandPort();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () {
                  showRenameSessionDialog(
                    context,
                    session: _session,
                    commandPort: port,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const Key('rename-title-field')),
      );
      expect(field.controller!.text, 'Original Title');
      expect(field.autofocus, isTrue);

      await tester.enterText(
        find.byKey(const Key('rename-title-field')),
        '   ',
      );
      await tester.pump();
      final saveButton = tester.widget<FilledButton>(
        find.byKey(const Key('rename-save-button')),
      );
      expect(saveButton.onPressed, isNull);
    });

    testWidgets('保存成功调用 renameSession 并返回新标题', (tester) async {
      final port = FakeSessionCommandPort();
      late Future<String?> future;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  future = showRenameSessionDialog(
                    context,
                    session: _session,
                    commandPort: port,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('rename-title-field')),
        '  New Title  ',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('rename-save-button')));
      await tester.pumpAndSettle();
      expect(await future, 'New Title');
      expect(port.renameCalls, ['New Title']);
      expect(port.renameIdempotencyKeys.single, isNotNull);
      expect(find.text('重命名'), findsNothing);
    });

    testWidgets('失败时 Snackbar 提示且对话框保留用户输入', (tester) async {
      final port = FakeSessionCommandPort()
        ..renameError = const CommandException(
          code: 40401,
          message: 'session gone',
        );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  showRenameSessionDialog(
                    context,
                    session: _session,
                    commandPort: port,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('rename-title-field')),
        'Keep Me',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('rename-save-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('重命名失败'), findsOneWidget);
      expect(find.text('重命名'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('rename-title-field')),
      );
      expect(field.controller!.text, 'Keep Me');
    });
  });

  group('ForkSessionDialog', () {
    Future<void> openFork(
      WidgetTester tester, {
      required SessionListItem session,
      required SessionCommandPort port,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open-fork'),
                onPressed: () {
                  showForkSessionDialog(
                    context,
                    session: session,
                    commandPort: port,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-fork')));
      await tester.pumpAndSettle();
    }

    testWidgets('展示三个 Fork 模式选项文案', (tester) async {
      final port = FakeSessionCommandPort();
      await openFork(tester, session: _session, port: port);
      expect(find.text('保留到此轮结束（继续干别的）'), findsOneWidget);
      expect(find.text('修改这条问题重新问（推荐）'), findsOneWidget);
      expect(find.text('克隆当前进度为新会话'), findsOneWidget);
      expect(find.byKey(const Key('fork-turn-hint')), findsNothing);
    });

    testWidgets('选择 fork_after 并填写标题后调用 forkSession 传 turnId', (tester) async {
      final port = FakeSessionCommandPort();
      late Future<ForkResult?> future;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  future = showForkSessionDialog(
                    context,
                    session: _session,
                    commandPort: port,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fork-mode-fork_after')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('fork-title-field')), '分支标题');
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      final result = await future;
      expect(result, isNotNull);
      final input = port.forkInputs.single;
      expect(input.mode, ForkMode.forkAfter);
      expect(input.turnId, 'turn-7');
      expect(input.title, '分支标题');
      expect(input.idempotencyKey, isNotNull);
    });

    testWidgets('无 lastTurnId 时默认 clone 并提示，点击按轮模式提示不乱传 turnId', (
      tester,
    ) async {
      final port = FakeSessionCommandPort();
      await openFork(
        tester,
        session: const SessionListItem(id: 's1', workspaceId: 'ws1'),
        port: port,
      );
      expect(find.byKey(const Key('fork-turn-hint')), findsOneWidget);
      await tester.tap(find.byKey(const Key('fork-mode-fork_to_edit')));
      await tester.pump();
      expect(find.text('请在会话内选择具体轮次分叉'), findsOneWidget);
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      final input = port.forkInputs.single;
      expect(input.mode, ForkMode.clone);
      expect(input.turnId, isNull);
    });

    testWidgets('onForkRequested 优先于内置 commandPort', (tester) async {
      final port = FakeSessionCommandPort();
      ForkMode? requestedMode;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  showForkSessionDialog(
                    context,
                    session: _session,
                    commandPort: port,
                    onForkRequested: (mode) async {
                      requestedMode = mode;
                    },
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fork-confirm-button')));
      await tester.pumpAndSettle();
      expect(requestedMode, ForkMode.forkToEdit);
      expect(port.forkInputs, isEmpty);
    });
  });

  group('DeleteSessionConfirmDialog', () {
    testWidgets('显示红色删除确认按钮与危险说明，取消返回 false，确认返回 true', (tester) async {
      Future<bool?>? future;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    key: const Key('open-delete'),
                    onPressed: () {
                      future = showDeleteSessionConfirmDialog(
                        context,
                        sessionTitle: '危险会话',
                      );
                    },
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-delete')));
      await tester.pumpAndSettle();
      expect(find.text('删除会话？'), findsOneWidget);
      expect(
        find.textContaining('删除后将移除会话记录（磁盘文件不会被自动删除），确认删除会话 危险会话？'),
        findsOneWidget,
      );
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('delete-confirm-button')),
      );
      final context = tester.element(
        find.byKey(const Key('delete-confirm-button')),
      );
      expect(
        button.style?.backgroundColor?.resolve({}),
        Theme.of(context).colorScheme.error,
      );
      await tester.tap(find.byKey(const Key('delete-cancel-button')));
      await tester.pumpAndSettle();
      expect(await future, false);

      await tester.tap(find.byKey(const Key('open-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm-button')));
      await tester.pumpAndSettle();
      expect(await future, true);
    });
  });
}
