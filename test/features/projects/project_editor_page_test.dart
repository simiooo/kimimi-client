import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/projects/projects_feature.dart';

import 'fakes.dart';

Widget _wrapEditor({
  required FakeProjectsDataSource dataSource,
  ProjectItem? project,
  ValueChanged<ProjectItem>? onSaved,
}) {
  return ProviderScope(
    overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
    child: MaterialApp(
      home: ProjectEditorPage(project: project, onSaved: onSaved),
    ),
  );
}

FakeProjectsDataSource _dirSource() {
  final dataSource = FakeProjectsDataSource();
  dataSource.browseHandler = (path) async => DirectoryBrowseResult(
    path: path ?? '/home/u/projects',
    entries: const [
      FsDirectoryEntry(
        name: 'extra1',
        path: '/home/u/projects/extra1',
        isDir: true,
      ),
      FsDirectoryEntry(
        name: 'extra2',
        path: '/home/u/projects/extra2',
        isDir: true,
      ),
    ],
  );
  return dataSource;
}

Future<void> _pickRootCurrent(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('pick-root-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('picker-confirm-button')));
  await tester.pumpAndSettle();
}

Future<void> _pickAdditional(WidgetTester tester, String path) async {
  await tester.tap(find.byKey(const Key('add-additional-dir-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('picker-entry-$path')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('picker-confirm-button')));
  await tester.pumpAndSettle();
}

void main() {
  group('ProjectEditorPage', () {
    testWidgets('新建模式：主目录必填校验与选择宿主文件夹', (tester) async {
      final dataSource = _dirSource();
      await tester.pumpWidget(_wrapEditor(dataSource: dataSource));
      expect(find.text('新建项目'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pump();
      expect(find.text('请选择默认文件夹'), findsOneWidget);
      expect(dataSource.createCalls, 0);

      await _pickRootCurrent(tester);
      expect(find.text('/home/u/projects'), findsOneWidget);
      expect(find.byKey(const Key('primary-dir-notice')), findsNothing);
    });

    testWidgets('添加附加目录、重复目录提示且不新增项', (tester) async {
      final dataSource = _dirSource();
      await tester.pumpWidget(_wrapEditor(dataSource: dataSource));
      await _pickRootCurrent(tester);
      await _pickAdditional(tester, '/home/u/projects/extra1');
      expect(find.byKey(const ValueKey('additional-dir-0')), findsOneWidget);
      expect(find.text('/home/u/projects/extra1'), findsOneWidget);

      await _pickAdditional(tester, '/home/u/projects/extra1');
      expect(find.text('该目录已在列表中'), findsOneWidget);
      expect(find.byKey(const ValueKey('additional-dir-1')), findsNothing);
      expect(find.text('其他文件夹（1）'), findsOneWidget);
    });

    testWidgets('重复添加主目录也提示已在列表中', (tester) async {
      final dataSource = _dirSource();
      await tester.pumpWidget(_wrapEditor(dataSource: dataSource));
      await _pickRootCurrent(tester);
      await tester.tap(find.byKey(const Key('add-additional-dir-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker-confirm-button')));
      await tester.pumpAndSettle();
      expect(find.text('该目录已在列表中'), findsOneWidget);
      expect(find.byKey(const ValueKey('additional-dir-0')), findsNothing);
    });

    testWidgets('设为主目录本地交换主目录与附加目录；删除附加目录', (tester) async {
      final dataSource = _dirSource();
      await tester.pumpWidget(_wrapEditor(dataSource: dataSource));
      await _pickRootCurrent(tester);
      await _pickAdditional(tester, '/home/u/projects/extra1');
      await _pickAdditional(tester, '/home/u/projects/extra2');

      await tester.tap(find.byKey(const ValueKey('set-primary-0')));
      await tester.pump();
      final rootText = tester.widget<Text>(
        find.byKey(const Key('project-root-path')),
      );
      expect(rootText.data, '/home/u/projects/extra1');
      final firstAdditional = tester.widget<Text>(
        find.byKey(const ValueKey('additional-dir-path-0')),
      );
      expect(firstAdditional.data, '/home/u/projects');
      final secondAdditional = tester.widget<Text>(
        find.byKey(const ValueKey('additional-dir-path-1')),
      );
      expect(secondAdditional.data, '/home/u/projects/extra2');

      await tester.tap(find.byKey(const ValueKey('remove-additional-0')));
      await tester.pump();
      expect(find.byKey(const ValueKey('additional-dir-1')), findsNothing);
      final remaining = tester.widget<Text>(
        find.byKey(const ValueKey('additional-dir-path-0')),
      );
      expect(remaining.data, '/home/u/projects/extra2');
    });

    testWidgets('保存防连点同步闩锁：Future 挂起时连续点击只调用一次 createProject', (tester) async {
      final dataSource = _dirSource()..createGate = Completer<void>();
      ProjectItem? saved;
      await tester.pumpWidget(
        _wrapEditor(dataSource: dataSource, onSaved: (item) => saved = item),
      );
      await _pickRootCurrent(tester);
      await _pickAdditional(tester, '/home/u/projects/extra1');
      await tester.enterText(
        find.byKey(const Key('project-name-field')),
        'My New',
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pump();
      expect(dataSource.createCalls, 1);
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pump();
      expect(dataSource.createCalls, 1);

      dataSource.createGate!.complete();
      await tester.pumpAndSettle();
      expect(dataSource.createCalls, 1);
      expect(saved, isNotNull);
      expect(saved!.name, 'My New');
      expect(dataSource.createArgs.single.root, '/home/u/projects');
      expect(dataSource.createArgs.single.additionalDirs, [
        '/home/u/projects/extra1',
      ]);
      expect(dataSource.createArgs.single.idempotencyKey, isNotNull);
    });

    testWidgets('保存失败保留同一幂等键供重试并显示行内错误；40006/42007 文案映射', (tester) async {
      final dataSource = _dirSource()
        ..createError = const ProjectsApiException(
          code: 40006,
          msg: 'Duplicate source folder',
        );
      await tester.pumpWidget(_wrapEditor(dataSource: dataSource));
      await _pickRootCurrent(tester);

      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('project-form-error')), findsOneWidget);
      expect(find.text('存在重复目录'), findsOneWidget);

      dataSource.createError = const ProjectsApiException(
        code: 42007,
        msg: 'path forbidden',
      );
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(find.text('目录不在允许范围内'), findsOneWidget);

      expect(dataSource.createCalls, 2);
      expect(
        dataSource.createArgs[0].idempotencyKey,
        dataSource.createArgs[1].idempotencyKey,
      );
    });

    testWidgets('编辑模式显示主目录说明；更换主目录先 setPrimaryDir 再按需 updateProject', (
      tester,
    ) async {
      final dataSource = _dirSource()
        ..projects = [
          const ProjectItem(
            workspaceId: 'ws1',
            name: 'Alpha',
            root: '/home/u/projects',
            additionalDirs: ['/home/u/projects/extra1'],
            myRole: 'owner',
            claimed: true,
            isMember: true,
          ),
        ];
      ProjectItem? saved;
      await tester.pumpWidget(
        _wrapEditor(
          dataSource: dataSource,
          project: dataSource.projects.single,
          onSaved: (item) => saved = item,
        ),
      );
      expect(find.text('编辑项目'), findsOneWidget);
      expect(find.text('修改默认文件夹只影响新会话，已有会话的工作目录保持不变'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('set-primary-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(dataSource.setPrimaryCalls.single.workspaceId, 'ws1');
      expect(dataSource.setPrimaryCalls.single.path, '/home/u/projects/extra1');
      expect(dataSource.updateCalls, 0);
      expect(saved?.root, '/home/u/projects/extra1');
    });

    testWidgets('编辑模式修改名称与附加目录会调 updateProject', (tester) async {
      final dataSource = _dirSource()
        ..projects = [
          const ProjectItem(
            workspaceId: 'ws1',
            name: 'Alpha',
            root: '/home/u/projects',
            additionalDirs: ['/home/u/projects/extra1'],
            myRole: 'owner',
            claimed: true,
            isMember: true,
          ),
        ];
      await tester.pumpWidget(
        _wrapEditor(
          dataSource: dataSource,
          project: dataSource.projects.single,
        ),
      );
      await tester.enterText(
        find.byKey(const Key('project-name-field')),
        'Renamed',
      );
      await tester.tap(find.byKey(const ValueKey('remove-additional-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(dataSource.setPrimaryCalls, isEmpty);
      final update = dataSource.updateArgs.single;
      expect(update.workspaceId, 'ws1');
      expect(update.name, 'Renamed');
      expect(update.additionalDirs, isEmpty);
      expect(update.idempotencyKey, isNotNull);
    });

    testWidgets('本地调整默认文件夹与移除文件夹不写库，保存时才提交一次', (tester) async {
      final dataSource = _dirSource()
        ..projects = [
          const ProjectItem(
            workspaceId: 'ws1',
            name: 'Alpha',
            root: '/home/u/projects',
            additionalDirs: ['/home/u/projects/extra1'],
            myRole: 'owner',
            claimed: true,
            isMember: true,
          ),
        ];
      await tester.pumpWidget(
        _wrapEditor(
          dataSource: dataSource,
          project: dataSource.projects.single,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('set-primary-0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('remove-additional-0')));
      await tester.pump();
      expect(dataSource.setPrimaryCalls, isEmpty);
      expect(dataSource.updateCalls, 0);
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(dataSource.setPrimaryCalls, hasLength(1));
      final update = dataSource.updateArgs.single;
      expect(update.additionalDirs, isEmpty);
    });

    testWidgets('编辑模式保存失败回滚表单并显示错误', (tester) async {
      final dataSource = _dirSource()
        ..projects = [
          const ProjectItem(
            workspaceId: 'ws1',
            name: 'Alpha',
            root: '/home/u/projects',
            additionalDirs: ['/home/u/projects/extra1'],
            myRole: 'owner',
            claimed: true,
            isMember: true,
          ),
        ]
        ..updateError = const ProjectsApiException(
          code: 42003,
          msg: 'metadata conflict',
          details: {'reason': 'METADATA_CONFLICT'},
        );
      await tester.pumpWidget(
        _wrapEditor(
          dataSource: dataSource,
          project: dataSource.projects.single,
        ),
      );
      await tester.enterText(
        find.byKey(const Key('project-name-field')),
        'Changed',
      );
      await tester.tap(find.byKey(const Key('save-project-button')));
      await tester.pumpAndSettle();
      expect(find.text('metadata conflict'), findsOneWidget);
      expect(find.text('Changed'), findsOneWidget);
    });

    testWidgets('手机宽度 390x844 编辑页无 overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final dataSource = _dirSource()
        ..projects = [
          const ProjectItem(
            workspaceId: 'ws1',
            name: 'A very long project name that should ellipsize',
            root: '/home/user/very/long/path/for/primary/directory/check',
            additionalDirs: [
              '/home/user/very/long/path/for/additional/directory/one',
              '/home/user/very/long/path/for/additional/directory/two',
            ],
            myRole: 'owner',
            claimed: true,
            isMember: true,
          ),
        ];
      await tester.pumpWidget(
        _wrapEditor(
          dataSource: dataSource,
          project: dataSource.projects.single,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('save-project-button')), findsOneWidget);
    });
  });
}
