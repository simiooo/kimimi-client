import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/connection/connection_state.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/projects/projects_feature.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import '../projects/fakes.dart';
import 'host_test_support.dart';

Future<void> _pumpBounded(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<List<String>> _collectVisibleText(WidgetTester tester) async {
  final texts = <String>[];
  for (final text in tester.widgetList<Text>(find.byType(Text))) {
    final value = text.data ?? text.textSpan?.toPlainText() ?? '';
    if (value.trim().isNotEmpty) texts.add(value);
  }
  for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
    final decoration = field.decoration;
    final hint = decoration?.hintText;
    if (hint != null && hint.trim().isNotEmpty) texts.add(hint);
    final label = decoration?.labelText;
    if (label != null && label.trim().isNotEmpty) texts.add(label);
  }
  for (final field in tester.widgetList<DropdownButton<String>>(
    find.byType(DropdownButton<String>),
  )) {
    for (final item in field.items ?? const <DropdownMenuItem<String>>[]) {
      final child = item.child;
      if (child is Text) {
        final value = child.data ?? '';
        if (value.trim().isNotEmpty) texts.add(value);
      }
    }
  }
  return texts;
}

void _expectNoJargon(Iterable<String> texts, String page) {
  final patterns = <String, RegExp>{
    'gateway': RegExp(r'gateway', caseSensitive: false),
    'token': RegExp(r'token', caseSensitive: false),
    'baseurl': RegExp(r'baseurl', caseSensitive: false),
    'crdt': RegExp(r'crdt', caseSensitive: false),
    'acl': RegExp(r'\bacl\b', caseSensitive: false),
    'A/B 类': RegExp(r'(^|[^a-z])[ab]\s*类', caseSensitive: false),
    'host': RegExp(r'\bhost\b', caseSensitive: false),
    'url': RegExp(r'\burl\b', caseSensitive: false),
    '上游': RegExp('上游'),
    '包络': RegExp('包络'),
    '游标': RegExp('游标'),
    '网关': RegExp('网关'),
    '主机': RegExp('主机'),
    'CLI': RegExp(r'\bcli\b', caseSensitive: false),
    'API': RegExp(r'\bapi\b', caseSensitive: false),
    'Direct': RegExp(r'\bdirect\b', caseSensitive: false),
    'LAN': RegExp(r'\blan\b', caseSensitive: false),
  };
  final violations = <String>[];
  for (final text in texts.toSet()) {
    patterns.forEach((name, pattern) {
      if (pattern.hasMatch(text)) {
        violations.add('[$page] 命中「$name」：$text');
      }
    });
  }
  expect(violations, isEmpty, reason: violations.join('\n'));
}

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository hostRepo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;
  late HostService hostService;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    hostRepo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
    hostService = HostService(
      repository: hostRepo,
      credentialStore: credentials,
      probeClient: probe,
      nowMs: () => 1000,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget hostScope(Widget child) {
    return ProviderScope(
      overrides: [
        hostRepositoryProvider.overrideWithValue(hostRepo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
      ],
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Widget projectScope(Widget child, FakeProjectsDataSource dataSource) {
    return ProviderScope(
      overrides: [projectsDataSourceProvider.overrideWithValue(dataSource)],
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  testWidgets('主要页面用户可见文案不含技术黑话（含输入框提示）', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Hosts 主页
    await hostRepo.upsertHost(
      hostId: 'h1',
      name: '家里电脑',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      activeBaseUrl: 'http://192.168.31.47:18800',
      gatewayInstanceId: 'gw-instance-123456',
      nowMs: 100,
    );
    await hostRepo.upsertHost(
      hostId: 'h2',
      name: '书房电脑',
      mode: HostModes.direct,
      lanBaseUrl: 'http://192.168.1.20:58627',
      activeBaseUrl: 'http://192.168.1.20:58627',
      nowMs: 100,
    );
    await tester.pumpWidget(hostScope(const HostsPage(autoLoad: false)));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostsPage)),
    );
    await container.read(hostsNotifierProvider.notifier).load();
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), 'hosts 主页');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 添加页（切换到直连并展开更多选项与文本导入）
    await tester.pumpWidget(
      hostScope(
        AddOrEditHostPage(
          service: hostService,
          readClipboard: () async => 'http://192.168.1.9:18800',
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('host-mode-direct')));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(const ValueKey('host-import-text-toggle')));
    await tester.pump(const Duration(milliseconds: 260));
    _expectNoJargon(await _collectVisibleText(tester), '添加电脑页');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 项目列表
    final projectData = FakeProjectsDataSource()
      ..projects = const [
        ProjectItem(
          workspaceId: 'ws1',
          projectId: 'ws1',
          name: 'Alpha Project',
          root: '/home/u/alpha',
          additionalDirs: ['/home/u/alpha-extra'],
          myRole: 'editor',
          claimed: true,
          isMember: true,
          sessionCount: 3,
        ),
      ];
    await tester.pumpWidget(
      projectScope(ProjectsListPage(onOpenProject: (_) {}), projectData),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '项目列表');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 项目编辑页
    final editorData = FakeProjectsDataSource()
      ..projects = const [
        ProjectItem(
          workspaceId: 'ws1',
          projectId: 'ws1',
          name: 'Alpha Project',
          root: '/home/u/alpha',
          additionalDirs: ['/home/u/alpha-extra'],
          myRole: 'owner',
          claimed: true,
          isMember: true,
        ),
      ];
    await tester.pumpWidget(
      projectScope(
        ProjectEditorPage(project: editorData.projects.single),
        editorData,
      ),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '项目编辑');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 成员页（成员与加入申请两个 Tab）
    final memberData = FakeProjectsDataSource()
      ..members = const [
        ProjectMemberItem(
          workspaceId: 'ws1',
          userId: 'u1',
          username: 'alice',
          displayName: 'Alice',
          role: 'owner',
        ),
        ProjectMemberItem(
          workspaceId: 'ws1',
          userId: 'u2',
          username: 'bob',
          role: 'viewer',
        ),
      ]
      ..joinRequests = const [
        JoinRequestItem(
          id: 'req1',
          workspaceId: 'ws1',
          requesterUserId: 'u9',
          username: 'carol',
          requestedRole: 'editor',
          message: '想一起协作',
          status: 'pending',
          createdAtMs: 1760000000000,
        ),
      ];
    await tester.pumpWidget(
      projectScope(
        ProjectMembersPage(project: editorData.projects.single),
        memberData,
      ),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '成员页');
    await tester.tap(find.byKey(const Key('join-requests-tab')));
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '加入申请页');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 设置主页
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: SettingsPage(
          userName: 'alice',
          systemRole: 'admin',
          hostName: 'Mac mini',
          gatewayUrl: 'http://192.168.31.47:18800',
          gatewayVersion: '1.4.0',
          appVersion: '1.2.3',
          isAdmin: true,
          connectionSnapshot: const ConnectionSnapshot(
            phase: ConnectionPhase.reconnecting,
            attempt: 2,
            isWeakNetwork: true,
          ),
        ),
      ),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '设置主页');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 存储与缓存页 + 重置确认对话框
    await db
        .into(db.composerStates)
        .insert(
          ComposerStatesCompanion.insert(
            hostId: 'host-a',
            ownerUserKey: 'u1',
            scopeKey: 's:sess-1:a:main',
            snapshotBlob: Uint8List.fromList(const [1, 2, 3]),
            plainTextPreview: const Value('未发送草稿'),
            createdAtMs: 1000,
            updatedAtMs: 1000,
          ),
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: CacheStoragePage(
          maintenance: RepositoryCacheMaintenanceGateway(
            MaintenanceRepository(db),
          ),
          database: db,
          onResetAllData: () async {},
        ),
      ),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '存储与缓存页');
    final resetFinder = find.byKey(const ValueKey('reset-all-data-button'));
    await tester.ensureVisible(resetFinder);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(resetFinder);
    await _pumpBounded(tester);
    expect(find.byType(ResetAllDataDialog), findsOneWidget);
    _expectNoJargon(await _collectVisibleText(tester), '重置确认对话框');
    await tester.tap(find.byKey(const ValueKey('reset-cancel-button')));
    await _pumpBounded(tester, frames: 25);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 连接状态页
    final now = DateTime.now().millisecondsSinceEpoch;
    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: ConnectionDiagnosticsPage(
          initialSnapshot: ConnectionSnapshot(
            phase: ConnectionPhase.reconnecting,
            attempt: 2,
            isWeakNetwork: true,
            upstreamDegraded: true,
            authRequired: true,
            rttMs: 320,
            nextRetryAtMs: now + 8000,
          ),
          hostUrl: 'http://192.168.31.47:18800',
          gatewayInstanceId: 'inst-1',
        ),
      ),
    );
    await _pumpBounded(tester);
    _expectNoJargon(await _collectVisibleText(tester), '连接状态页');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('主要页面在 390x844 与 1400x1000 无 RenderFlex overflow', (
    tester,
  ) async {
    await hostRepo.upsertHost(
      hostId: 'h1',
      name: '一个很长很长很长的电脑名称用于检查布局溢出',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800/very/long/path/prefix',
      activeBaseUrl: 'http://192.168.31.47:18800/very/long/path/prefix',
      gatewayInstanceId: 'gw-instance-123456',
      nowMs: 100,
    );
    final project = const ProjectItem(
      workspaceId: 'ws1',
      projectId: 'ws1',
      name: '一个很长很长很长很长的项目名称用于检查布局溢出',
      root: '/home/user/very/long/path/for/default/directory/check',
      additionalDirs: [
        '/home/user/very/long/path/for/additional/directory/one',
        '/home/user/very/long/path/for/additional/directory/two',
      ],
      myRole: 'owner',
      claimed: true,
      isMember: true,
    );
    final projectData = FakeProjectsDataSource()
      ..projects = [project]
      ..members = const [
        ProjectMemberItem(
          workspaceId: 'ws1',
          userId: 'a-very-long-user-id-1234567890',
          username: 'a_very_long_username_for_testing',
          displayName: '很长的成员显示名称用于测试布局',
          role: 'owner',
        ),
      ];

    for (final size in const [Size(390, 844), Size(1400, 1000)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(hostScope(const HostsPage(autoLoad: false)));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostsPage)),
      );
      await container.read(hostsNotifierProvider.notifier).load();
      await _pumpBounded(tester);
      expect(tester.takeException(), isNull, reason: 'HostsPage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        hostScope(AddOrEditHostPage(service: hostService)),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('host-mode-direct')));
      await tester.pump(const Duration(milliseconds: 260));
      expect(tester.takeException(), isNull, reason: 'AddOrEditHostPage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        projectScope(ProjectsListPage(onOpenProject: (_) {}), projectData),
      );
      await _pumpBounded(tester);
      expect(tester.takeException(), isNull, reason: 'ProjectsListPage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        projectScope(ProjectEditorPage(project: project), projectData),
      );
      await _pumpBounded(tester);
      expect(tester.takeException(), isNull, reason: 'ProjectEditorPage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        projectScope(ProjectMembersPage(project: project), projectData),
      );
      await _pumpBounded(tester);
      expect(
        tester.takeException(),
        isNull,
        reason: 'ProjectMembersPage $size',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: SettingsPage(
            userName: 'alice with a very long display name for overflow check',
            systemRole: 'admin',
            hostName: 'Mac mini M4 Pro 很长的电脑名称用于检测布局',
            gatewayUrl: 'http://192.168.31.47:18800/api/v1/very/long/path',
            gatewayVersion: '1.4.0-beta.1',
            isAdmin: true,
            connectionSnapshot: const ConnectionSnapshot(
              phase: ConnectionPhase.reconnecting,
              attempt: 3,
              isWeakNetwork: true,
              rttMs: 320,
            ),
          ),
        ),
      );
      await _pumpBounded(tester);
      expect(tester.takeException(), isNull, reason: 'SettingsPage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: CacheStoragePage(
            maintenance: RepositoryCacheMaintenanceGateway(
              MaintenanceRepository(db),
            ),
            database: db,
            onResetAllData: () async {},
          ),
        ),
      );
      await _pumpBounded(tester);
      expect(tester.takeException(), isNull, reason: 'CacheStoragePage $size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          theme: KimiTheme.light(),
          home: ConnectionDiagnosticsPage(
            initialSnapshot: const ConnectionSnapshot(
              phase: ConnectionPhase.offline,
              isWeakNetwork: true,
              upstreamDegraded: true,
              authRequired: true,
              rttMs: 420,
              attempt: 4,
              lastError:
                  'connection reset by peer while reading websocket frame',
            ),
            hostUrl: 'http://192.168.31.47:18800',
            gatewayInstanceId: 'instance-very-long-identifier-0000',
          ),
        ),
      );
      await _pumpBounded(tester);
      expect(
        tester.takeException(),
        isNull,
        reason: 'ConnectionDiagnosticsPage $size',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
    tester.view.reset();
  });
}
