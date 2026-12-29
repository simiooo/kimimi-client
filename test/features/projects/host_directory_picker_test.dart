import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

Widget _wrapPicker(FakeProjectsDataSource dataSource, {String? initialPath}) {
  return MaterialApp(
    home: Scaffold(
      body: HostDirectoryPickerSheet(
        dataSource: dataSource,
        initialPath: initialPath,
      ),
    ),
  );
}

void main() {
  group('validateDirectoryName', () {
    test('拒绝空名、斜杠、反斜杠与 ..，接受合法名称', () {
      expect(validateDirectoryName(''), '文件夹名称不能为空');
      expect(validateDirectoryName('   '), '文件夹名称不能为空');
      expect(validateDirectoryName('a/b'), contains('/'));
      expect(validateDirectoryName(r'a\b'), contains('\\'));
      expect(validateDirectoryName('../x'), contains('..'));
      expect(validateDirectoryName('ok-name_1'), isNull);
    });
  });

  group('HostDirectoryPickerSheet', () {
    testWidgets('加载目录并展示文件夹、灰显文件与上级 .. 入口', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..browseHandler = (path) async => const DirectoryBrowseResult(
          path: '/home/u/projects',
          parent: '/home/u',
          entries: [
            FsDirectoryEntry(
              name: 'alpha',
              path: '/home/u/projects/alpha',
              isDir: true,
            ),
            FsDirectoryEntry(
              name: 'readme.txt',
              path: '/home/u/projects/readme.txt',
              isDir: false,
            ),
          ],
        );
      await tester.pumpWidget(_wrapPicker(dataSource, initialPath: '/home/u'));
      await tester.pumpAndSettle();
      expect(dataSource.browseCalls, ['/home/u']);
      expect(find.text('/home/u/projects'), findsOneWidget);
      expect(find.byKey(const Key('picker-parent-entry')), findsOneWidget);
      expect(find.text('..'), findsOneWidget);
      expect(find.text('alpha'), findsOneWidget);
      expect(find.text('readme.txt'), findsOneWidget);

      final fileTile = tester.widget<ListTile>(
        find.byKey(const ValueKey('picker-entry-/home/u/projects/readme.txt')),
      );
      expect(fileTile.enabled, isFalse);
      expect(fileTile.onTap, isNull);

      await tester.tap(find.text('alpha'));
      await tester.pumpAndSettle();
      expect(dataSource.browseCalls.last, '/home/u/projects/alpha');

      await tester.tap(find.byKey(const Key('picker-parent-entry')));
      await tester.pumpAndSettle();
      expect(dataSource.browseCalls.last, '/home/u');
    });

    testWidgets('空目录显示提示文案', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..browseHandler = (path) async =>
            DirectoryBrowseResult(path: path ?? '/empty');
      await tester.pumpWidget(_wrapPicker(dataSource));
      await tester.pumpAndSettle();
      expect(find.text('此文件夹为空'), findsOneWidget);
    });

    testWidgets('首次 403 42007 显示范围错误与重试按钮，重试成功加载列表', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..failBrowseTimes = 1
        ..browseError = const ProjectsApiException(
          code: 42007,
          msg: 'path forbidden by policy',
          httpStatus: 403,
          details: {'reason': 'PATH_FORBIDDEN'},
        );
      dataSource.browseHandler = (path) async => const DirectoryBrowseResult(
        path: '/home/u/projects',
        entries: [
          FsDirectoryEntry(
            name: 'allowed',
            path: '/home/u/projects/allowed',
            isDir: true,
          ),
        ],
      );
      await tester.pumpWidget(_wrapPicker(dataSource, initialPath: '/etc'));
      await tester.pumpAndSettle();
      expect(find.textContaining('该目录不在允许访问范围内'), findsOneWidget);
      expect(find.byKey(const Key('picker-retry-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('picker-retry-button')));
      await tester.pumpAndSettle();
      expect(find.text('allowed'), findsOneWidget);
      expect(dataSource.browseCalls, ['/etc', '/etc']);
    });

    testWidgets('错误态可展开手动输入路径并校验/回传路径', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..failBrowseTimes = 1
        ..browseError = const ProjectsApiException(
          code: 42007,
          msg: 'forbidden',
        );
      dataSource.browseHandler = (path) async => DirectoryBrowseResult(
        path: path ?? '/fallback',
        entries: const [
          FsDirectoryEntry(name: 'target', path: '/tmp/target', isDir: true),
        ],
      );
      await tester.pumpWidget(_wrapPicker(dataSource, initialPath: '/etc'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('picker-manual-field')), findsNothing);
      await tester.tap(find.byKey(const Key('picker-manual-toggle')));
      await tester.pump();
      expect(find.byKey(const Key('picker-manual-field')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('picker-manual-field')),
        '/home/u/custom',
      );
      await tester.tap(find.byKey(const Key('picker-manual-go')));
      await tester.pumpAndSettle();
      expect(dataSource.browseCalls.last, '/home/u/custom');
      expect(find.text('target'), findsOneWidget);
    });

    testWidgets('新建文件夹客户端校验非法名称不调用接口', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..browseHandler = (path) async =>
            DirectoryBrowseResult(path: path ?? '/home/u/projects');
      await tester.pumpWidget(_wrapPicker(dataSource));
      await tester.pumpAndSettle();

      Future<void> attempt(String name) async {
        await tester.tap(find.byKey(const Key('picker-new-folder-button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('new-folder-name-field')),
          name,
        );
        await tester.tap(find.byKey(const Key('new-folder-confirm-button')));
        await tester.pump();
        expect(find.byKey(const Key('new-folder-name-error')), findsOneWidget);
        expect(dataSource.createDirectoryCalls, isEmpty);
        await tester.tap(find.byKey(const Key('new-folder-cancel-button')));
        await tester.pumpAndSettle();
      }

      await attempt('a/b');
      await attempt('../x');
    });

    testWidgets('新建合法文件夹调用 createDirectory 并刷新当前目录列表', (tester) async {
      final dataSource = FakeProjectsDataSource();
      dataSource.browseHandler = (path) async => DirectoryBrowseResult(
        path: path ?? '/home/u/projects',
        entries: [
          if (dataSource.createDirectoryCalls.isNotEmpty)
            const FsDirectoryEntry(
              name: 'newdir',
              path: '/home/u/projects/newdir',
              isDir: true,
            ),
        ],
      );
      await tester.pumpWidget(_wrapPicker(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker-new-folder-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('new-folder-name-field')),
        'newdir',
      );
      await tester.tap(find.byKey(const Key('new-folder-confirm-button')));
      await tester.pumpAndSettle();
      expect(
        dataSource.createDirectoryCalls.single.parentPath,
        '/home/u/projects',
      );
      expect(dataSource.createDirectoryCalls.single.name, 'newdir');
      expect(dataSource.browseCalls.length, 2);
      expect(find.text('newdir'), findsOneWidget);
    });

    testWidgets('新建文件夹接口失败显示 Snackbar', (tester) async {
      final dataSource = FakeProjectsDataSource();
      dataSource.browseHandler = (path) async =>
          DirectoryBrowseResult(path: path ?? '/home/u/projects');
      dataSource.createDirectoryError = const ProjectsApiException(
        code: 40001,
        msg: 'invalid directory name',
      );
      await tester.pumpWidget(_wrapPicker(dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker-new-folder-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('new-folder-name-field')),
        'bad',
      );
      await tester.tap(find.byKey(const Key('new-folder-confirm-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('新建文件夹失败'), findsOneWidget);
    });

    testWidgets('回到允许根目录按钮加载 fs::home 返回的 home', (tester) async {
      final dataSource = FakeProjectsDataSource()
        ..homeResult = const FsHomeResult(home: '/home/u/projects')
        ..browseHandler = (path) async =>
            DirectoryBrowseResult(path: path ?? '/home/u/projects');
      await tester.pumpWidget(_wrapPicker(dataSource));
      await tester.pumpAndSettle();
      expect(dataSource.homeCalls, 1);
      await tester.tap(find.byKey(const Key('picker-home-button')));
      await tester.pumpAndSettle();
      expect(dataSource.browseCalls.last, '/home/u/projects');
    });

    testWidgets('选择当前文件夹确认后通过 showHostDirectoryPickerSheet 返回路径', (
      tester,
    ) async {
      final dataSource = FakeProjectsDataSource()
        ..browseHandler = (path) async => DirectoryBrowseResult(
          path: path ?? '/home/u/projects',
          entries: const [
            FsDirectoryEntry(
              name: 'alpha',
              path: '/home/u/projects/alpha',
              isDir: true,
            ),
          ],
        );
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open-picker'),
                onPressed: () async {
                  selected = await showHostDirectoryPickerSheet(
                    context,
                    dataSource: dataSource,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker-confirm-button')));
      await tester.pumpAndSettle();
      expect(selected, '/home/u/projects/alpha');
    });
  });
}
