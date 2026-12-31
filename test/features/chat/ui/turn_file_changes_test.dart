import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/data/file_history_data_source.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_link_handler.dart';
import 'package:kimi_client/features/chat/ui/file_diff_preview_page.dart';
import 'package:kimi_client/features/chat/ui/turn_file_changes_card.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

class FakeFileHistoryDataSource implements FileHistoryDataSource {
  FileHistoryChangesResult result = const FileHistoryChangesResult();
  Object? changesError;
  int changesCalls = 0;
  int failContentCalls = 0;
  final List<({String sessionId, int turnNumber})> changesRequests =
      <({String sessionId, int turnNumber})>[];
  final Map<String, FileHistoryContent?> contents =
      <String, FileHistoryContent?>{};
  int contentCalls = 0;

  @override
  Future<FileHistoryChangesResult> fetchChanges({
    required String sessionId,
    required int turnNumber,
  }) async {
    changesCalls++;
    changesRequests.add((sessionId: sessionId, turnNumber: turnNumber));
    final error = changesError;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<FileHistoryContent?> fetchContent({
    required String sessionId,
    required int turnNumber,
    required String path,
    String? phase,
  }) async {
    contentCalls++;
    if (failContentCalls > 0) {
      failContentCalls--;
      throw Exception('load failed');
    }
    return contents['$phase|$path'];
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Widget _scope({
  required FakeFileHistoryDataSource dataSource,
  required Widget child,
  List<({PreviewTargetModel target, String hostId})>? opened,
}) {
  return ProviderScope(
    overrides: [
      fileHistoryDataSourceForHostProvider.overrideWith(
        (ref, hostId) => dataSource,
      ),
      chatPreviewTargetOpenerProvider.overrideWithValue((
        context,
        target,
        hostId,
      ) async {
        opened?.add((target: target, hostId: hostId));
      }),
    ],
    child: MaterialApp(theme: KimiTheme.light(), home: child),
  );
}

Widget _cardPage(FakeFileHistoryDataSource dataSource, {int turnNumber = 3}) {
  return Scaffold(
    body: Center(
      child: TurnFileChangesCard(
        hostId: 'h1',
        sessionId: 'sess-1',
        turnNumber: turnNumber,
      ),
    ),
  );
}

void main() {
  group('computeLineDiff', () {
    test('新增、删除、混合修改行与公共前后缀保留', () {
      final added = computeLineDiff('', 'a\nb');
      expect(
        added.map((line) => '${line.kind.name}:${line.text}').toList(),
        <String>['add:a', 'add:b'],
      );

      final deleted = computeLineDiff('a\nb', '');
      expect(deleted.map((line) => line.kind).toList(), <DiffLineKind>[
        DiffLineKind.delete,
        DiffLineKind.delete,
      ]);

      final mixed = computeLineDiff('a\nb\nc', 'a\nx\nc');
      expect(
        mixed.map((line) => '${line.kind.name}:${line.text}').toList(),
        <String>['context:a', 'delete:b', 'add:x', 'context:c'],
      );
      expect(mixed.any((line) => line.isMarker), isFalse);
    });

    test('相同输入只保留上下文行', () {
      final same = computeLineDiff('a\nb\nc', 'a\nb\nc');
      expect(same.every((line) => line.kind == DiffLineKind.context), isTrue);
      expect(same.map((line) => line.text), <String>['a', 'b', 'c']);
    });

    test('大输入走线性退化并正确附截断标记', () {
      final before = List<String>.generate(400, (i) => 'old-$i').join('\n');
      final after = List<String>.generate(400, (i) => 'new-$i').join('\n');
      final lines = computeLineDiff(before, after, maxLines: 50);
      expect(lines.length, lessThanOrEqualTo(50));
      expect(lines.last.isMarker, isTrue);
      expect(lines.last.kind, DiffLineKind.context);
      expect(lines.take(49).every((line) => !line.isMarker), isTrue);
    });

    test('超过 maxLines 的普通 diff 也会截断并保留标记', () {
      final before = List<String>.generate(30, (i) => 'a$i').join('\n');
      final after = List<String>.generate(30, (i) => 'b$i').join('\n');
      final lines = computeLineDiff(before, after, maxLines: 20);
      expect(lines.length, 20);
      expect(lines.last.isMarker, isTrue);
    });
  });

  group('TurnFileChangesCard', () {
    testWidgets('渲染文件变动标题、文件行与增删统计', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource()
        ..result = const FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            FileHistoryChangeItem(
              path: 'lib/a.dart',
              status: 'modified',
              additions: 3,
              deletions: 1,
            ),
            FileHistoryChangeItem(
              path: 'docs/notes.md',
              status: 'added',
              additions: 2,
            ),
          ],
        );
      await tester.pumpWidget(_scope(dataSource: fake, child: _cardPage(fake)));
      await _pumpFrames(tester);

      expect(find.text('文件变动'), findsOneWidget);
      expect(find.text('2 个文件'), findsOneWidget);
      expect(find.text('修改'), findsOneWidget);
      expect(find.text('新增'), findsOneWidget);
      expect(find.text('+3'), findsOneWidget);
      expect(find.text('-1'), findsWidgets);
      expect(find.text('+2'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.textContaining('a.dart'), findsWidgets);
      expect(find.textContaining('notes.md'), findsWidgets);
      final headerIconBox = find
          .ancestor(
            of: find.byIcon(Icons.edit_note_rounded),
            matching: find.byType(Container),
          )
          .first;
      final firstCapsuleBox = find
          .ancestor(of: find.text('修改'), matching: find.byType(Container))
          .first;
      expect(
        (tester.getTopLeft(firstCapsuleBox).dx -
                tester.getTopLeft(headerIconBox).dx)
            .abs(),
        lessThan(0.5),
      );
      expect(find.byKey(const ValueKey('file-change-row-3-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('file-change-row-3-1')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('超过 4 个文件默认折叠，可展开全部并收起', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource()
        ..result = FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            for (var i = 0; i < 6; i++)
              FileHistoryChangeItem(
                path: 'file$i.txt',
                status: 'modified',
                additions: 1,
                deletions: 1,
              ),
          ],
        );
      await tester.pumpWidget(_scope(dataSource: fake, child: _cardPage(fake)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('file-change-row-3-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('file-change-row-3-4')), findsNothing);
      expect(
        find.byKey(const ValueKey('file-changes-show-all-3')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('file-changes-show-all-3')));
      await _pumpFrames(tester, frames: 3);
      expect(find.byKey(const ValueKey('file-change-row-3-5')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('file-changes-toggle-3')));
      await _pumpFrames(tester, frames: 3);
      expect(find.byKey(const ValueKey('file-change-row-3-4')), findsNothing);
    });

    testWidgets('空列表 / recorded=false / 404 错误均静默不渲染卡片', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource();
      await tester.pumpWidget(_scope(dataSource: fake, child: _cardPage(fake)));
      await _pumpFrames(tester);
      expect(find.byKey(const ValueKey('turn-file-changes-3')), findsNothing);

      fake.result = const FileHistoryChangesResult(
        recorded: false,
        changes: <FileHistoryChangeItem>[
          FileHistoryChangeItem(path: 'a.txt', status: 'added', additions: 1),
        ],
      );
      await tester.pumpWidget(
        _scope(
          dataSource: FakeFileHistoryDataSource()..result = fake.result,
          child: _cardPage(fake, turnNumber: 4),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byKey(const ValueKey('turn-file-changes-4')), findsNothing);

      final failing = FakeFileHistoryDataSource()
        ..changesError = Exception('404');
      await tester.pumpWidget(
        _scope(dataSource: failing, child: _cardPage(failing, turnNumber: 5)),
      );
      await _pumpFrames(tester);
      expect(find.byKey(const ValueKey('turn-file-changes-5')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('点击文件行进入差异页，切换修改前/修改后并打开当前文件预览', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final opened = <({PreviewTargetModel target, String hostId})>[];
      final fake = FakeFileHistoryDataSource()
        ..result = const FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            FileHistoryChangeItem(
              path: 'lib/calc.dart',
              status: 'modified',
              additions: 1,
              deletions: 1,
            ),
          ],
        )
        ..contents['start|lib/calc.dart'] = const FileHistoryContent(
          version: 1,
          content: 'a\nb\nc',
        )
        ..contents['end|lib/calc.dart'] = const FileHistoryContent(
          version: 2,
          content: 'a\nx\nc',
        );
      await tester.pumpWidget(
        _scope(dataSource: fake, child: _cardPage(fake), opened: opened),
      );
      await _pumpFrames(tester);

      await tester.tap(find.byKey(const ValueKey('file-change-row-3-0')));
      await _pumpFrames(tester, frames: 20);

      expect(find.byType(FileDiffPreviewPage), findsOneWidget);
      expect(find.text('差异'), findsOneWidget);
      expect(find.text('-b'), findsOneWidget);
      expect(find.text('+x'), findsOneWidget);
      expect(find.text(' a'), findsOneWidget);

      await tester.tap(find.byKey(const Key('file-diff-tab-before')));
      await _pumpFrames(tester, frames: 3);
      expect(find.text('a\nb\nc'), findsOneWidget);

      await tester.tap(find.byKey(const Key('file-diff-tab-after')));
      await _pumpFrames(tester, frames: 3);
      expect(find.text('a\nx\nc'), findsOneWidget);

      await tester.tap(find.byKey(const Key('file-diff-view-current')));
      await _pumpFrames(tester, frames: 5);
      expect(opened, hasLength(1));
      expect(opened.single.hostId, 'h1');
      expect(opened.single.target.source.kind, PreviewSourceKind.sessionPath);
      expect(opened.single.target.source.sessionId, 'sess-1');
      expect(opened.single.target.source.path, 'lib/calc.dart');
      expect(tester.takeException(), isNull);
    });

    testWidgets('二进制文件显示二进制提示且不拉文本内容', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource()
        ..result = const FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            FileHistoryChangeItem(
              path: 'assets/logo.png',
              status: 'added',
              isBinary: true,
            ),
          ],
        );
      await tester.pumpWidget(
        _scope(dataSource: fake, child: _cardPage(fake, turnNumber: 6)),
      );
      await _pumpFrames(tester);
      expect(find.text('二进制'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('file-change-row-6-0')));
      await _pumpFrames(tester, frames: 20);
      expect(find.text('二进制文件暂不支持文本差异'), findsOneWidget);
      expect(fake.contentCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('版本内容加载失败显示重试并可恢复', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource()
        ..result = const FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            FileHistoryChangeItem(
              path: 'lib/a.dart',
              status: 'modified',
              additions: 1,
              deletions: 1,
            ),
          ],
        )
        ..failContentCalls = 1
        ..contents['start|lib/a.dart'] = const FileHistoryContent(
          version: 1,
          content: 'old',
        )
        ..contents['end|lib/a.dart'] = const FileHistoryContent(
          version: 2,
          content: 'new',
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fileHistoryDataSourceForHostProvider.overrideWith(
              (ref, hostId) => fake,
            ),
          ],
          child: MaterialApp(
            theme: KimiTheme.light(),
            home: FileDiffPreviewPage(
              dataSource: fake,
              sessionId: 'sess-1',
              turnNumber: 3,
              change: fake.result.changes.single,
            ),
          ),
        ),
      );
      await _pumpFrames(tester, frames: 5);
      expect(find.byKey(const Key('file-diff-error')), findsOneWidget);
      await tester.tap(find.byKey(const Key('file-diff-retry')));
      await _pumpFrames(tester, frames: 10);
      expect(find.byKey(const Key('file-diff-error')), findsNothing);
      expect(find.text('-old'), findsOneWidget);
      expect(find.text('+new'), findsOneWidget);
    });
  });

  group('ChatDetailPage 文件变动卡插入', () {
    testWidgets('已完成轮次末尾插入卡片，运行中轮次不插入且无异常', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final fake = FakeFileHistoryDataSource()
        ..result = const FileHistoryChangesResult(
          recorded: true,
          changes: <FileHistoryChangeItem>[
            FileHistoryChangeItem(
              path: 'README.md',
              status: 'modified',
              additions: 1,
              deletions: 1,
            ),
          ],
        );
      final state = ConversationState(
        agentStatus: 'idle',
        turns: <ChatTurn>[
          ChatTurn(
            turnId: 'turn-9',
            ordinal: 1,
            turnNumber: 9,
            status: 'ended',
            outcome: 'completed',
            items: <ChatItem>[
              userItem(itemId: 'u-9', text: '改一下'),
              assistantItem(itemId: 'a-9', text: '已完成'),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        _scope(
          dataSource: fake,
          child: ChatDetailPage(
            hostId: 'h1',
            sessionId: 'sess-1',
            title: 'T',
            state: state,
          ),
        ),
      );
      await _pumpFrames(tester, frames: 20);
      expect(find.byType(TurnFileChangesCard), findsOneWidget);
      expect(fake.changesRequests.single.turnNumber, 9);
      expect(find.text('文件变动'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final runningState = ConversationState(
        agentStatus: 'running',
        turns: <ChatTurn>[
          ChatTurn(
            turnId: 'turn-10',
            ordinal: 2,
            turnNumber: 10,
            status: 'running',
            items: <ChatItem>[userItem(itemId: 'u-10', text: '进行中')],
          ),
        ],
      );
      final fake2 = FakeFileHistoryDataSource();
      await tester.pumpWidget(
        _scope(
          dataSource: fake2,
          child: ChatDetailPage(
            hostId: 'h1',
            sessionId: 'sess-1',
            title: 'T',
            state: runningState,
          ),
        ),
      );
      await _pumpFrames(tester, frames: 10);
      expect(find.byType(TurnFileChangesCard), findsNothing);
      expect(fake2.changesCalls, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
