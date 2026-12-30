import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/composer/domain/draft_scope.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DraftRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DraftRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedDraft({
    String scopeKey = 's:sess-1:a:main',
    String preview = '',
    required int nowMs,
    String mode = DraftModes.personal,
    String? stagedAttachmentsJson,
    String? stagedConfigJson,
    String? archivedBoundSessionId,
  }) {
    return repo.saveDraftSnapshot(
      hostId: 'h1',
      ownerUserKey: 'u1',
      scopeKey: scopeKey,
      roomKey: DraftScopeKeys.roomKey(
        mode: mode,
        ownerUserKey: 'u1',
        scopeKey: scopeKey,
      ),
      plainTextPreview: preview,
      nowMs: nowMs,
      mode: mode,
      stagedAttachmentsJson: stagedAttachmentsJson,
      stagedConfigJson: stagedConfigJson,
      archivedBoundSessionId: archivedBoundSessionId,
    );
  }

  Future<void> pumpFrames(WidgetTester tester, {int frames = 12}) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition, {
    int maxSteps = 80,
    String reason = 'condition',
  }) async {
    for (var i = 0; i < maxSteps; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (condition()) return;
    }
    fail('Timed out waiting for: $reason');
  }

  Widget wrapPage(
    DraftBoxController controller, {
    void Function(DraftBoxItem item, DraftScope draftScope)? onOpenDraft,
    VoidCallback? onNewDraft,
    String? Function(String sessionId)? sessionTitleResolver,
  }) {
    return MaterialApp(
      theme: KimiTheme.light(),
      home: DraftBoxPage(
        controller: controller,
        onOpenDraft: onOpenDraft ?? (_, _) {},
        onNewDraft: onNewDraft,
        sessionTitleResolver: sessionTitleResolver,
      ),
    );
  }

  testWidgets('卡片渲染预览、附件数、共享草稿与未发送标签及侧聊标签', (tester) async {
    await seedDraft(
      scopeKey: 's:sess-1:a:main',
      preview: '帮我重构登录流程',
      nowMs: DateTime(2026, 12, 30, 9, 5).millisecondsSinceEpoch,
      mode: DraftModes.shared,
      stagedAttachmentsJson: jsonEncode([
        {'attId': 'a1', 'kind': 'image', 'name': 'p.png'},
        {'attId': 'a2', 'kind': 'file', 'name': 'd.pdf'},
      ]),
      stagedConfigJson: jsonEncode({'command_label': '/review'}),
    );
    await seedDraft(
      scopeKey: 'n:ws-1:01NEWDRAFT',
      preview: '',
      nowMs: DateTime(2026, 12, 30, 10, 0).millisecondsSinceEpoch,
    );
    await seedDraft(
      scopeKey: 's:sess-2:a:btw-9',
      preview: '侧聊内容',
      nowMs: DateTime(2026, 12, 30, 8, 0).millisecondsSinceEpoch,
    );
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
      clock: () => DateTime(2026, 12, 30, 12, 0),
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPage(
        controller,
        sessionTitleResolver: (sessionId) =>
            sessionId == 'sess-1' ? '登录修复' : null,
      ),
    );
    await pumpFrames(tester);

    expect(find.byKey(const Key('draft-box-refresh')), findsOneWidget);
    expect(find.text('帮我重构登录流程'), findsOneWidget);
    expect(find.text('登录修复'), findsOneWidget);
    expect(find.text('共享草稿'), findsOneWidget);
    expect(
      find.byKey(const Key('draft-attachment-count-s:sess-1:a:main')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('draft-attachment-count-s:sess-1:a:main')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(find.text('/review'), findsOneWidget);
    expect(find.text('今天 09:05'), findsOneWidget);

    expect(find.text('未发送'), findsOneWidget);
    expect(find.text('新建会话草稿 · ws-1'), findsOneWidget);
    expect(find.text('（空草稿 · 含附件或命令）'), findsOneWidget);

    expect(find.text('侧聊'), findsOneWidget);
    expect(find.text('会话草稿 · sess-2'), findsOneWidget);
    expect(find.text('侧聊内容'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('左滑弹确认框点取消：行不消失且 DB 记录仍在；点删除确认后行与 DB 记录移除', (tester) async {
    const scopeKey = 's:sess-del:a:main';
    await seedDraft(scopeKey: scopeKey, preview: '待删除草稿', nowMs: 1000);
    await repo.appendLocalUpdates(
      hostId: 'h1',
      ownerUserKey: 'u1',
      scopeKey: scopeKey,
      updates: [
        [1, 2, 3],
      ],
      nowMs: 1100,
    );
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('draft-card-$scopeKey')), findsOneWidget);

    // 左滑触发确认框并点取消。
    await tester.drag(
      find.byKey(const ValueKey('draft-dismissible-$scopeKey')),
      const Offset(-420, 0),
    );
    await pumpUntil(
      tester,
      () => find.byKey(const Key('draft-delete-cancel')).evaluate().isNotEmpty,
      reason: 'delete confirm dialog from swipe',
    );
    expect(find.text('删除草稿？'), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-delete-cancel')));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('draft-card-$scopeKey')), findsOneWidget);
    expect(
      await repo.getDraftState(
        hostId: 'h1',
        ownerUserKey: 'u1',
        scopeKey: scopeKey,
      ),
      isNotNull,
    );

    // 尾部删除按钮 → 确认删除。
    await tester.tap(find.byKey(const ValueKey('draft-delete-$scopeKey')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('draft-delete-confirm')).evaluate().isNotEmpty,
      reason: 'delete confirm dialog from button',
    );
    await tester.tap(find.byKey(const Key('draft-delete-confirm')));
    await pumpUntil(
      tester,
      () => controller.items.isEmpty,
      reason: 'controller item removed after confirm',
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('draft-card-$scopeKey')), findsNothing);
    expect(
      await repo.getDraftState(
        hostId: 'h1',
        ownerUserKey: 'u1',
        scopeKey: scopeKey,
      ),
      isNull,
    );
    expect(
      await repo.loadLocalUpdates(
        hostId: 'h1',
        ownerUserKey: 'u1',
        scopeKey: scopeKey,
      ),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('共享草稿删除确认框显示仅移除本机记录说明', (tester) async {
    const scopeKey = 's:sess-shared:a:main';
    await seedDraft(
      scopeKey: scopeKey,
      preview: '共享内容',
      nowMs: 1000,
      mode: DraftModes.shared,
    );
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('draft-delete-$scopeKey')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('draft-delete-confirm')).evaluate().isNotEmpty,
      reason: 'shared delete confirm dialog',
    );
    expect(find.text('移除共享草稿？'), findsOneWidget);
    expect(find.textContaining('仅从本机移除草稿记录，不影响共享协作者'), findsOneWidget);
    expect(find.text('仅移除本机记录'), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-delete-cancel')));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('draft-card-$scopeKey')), findsOneWidget);
  });

  testWidgets('点击条目回调收到正确 DraftScope（会话/侧聊/新建）', (tester) async {
    final opened = <({DraftBoxItem item, DraftScope scope})>[];
    const sessionScopeKey = 's:sess-open:a:main';
    const sideScopeKey = 's:sess-open:a:btw-2';
    const newScopeKey = 'n:ws-open:01NEWDRAFT';
    await seedDraft(
      scopeKey: sessionScopeKey,
      preview: '会话',
      nowMs: 3000,
      mode: DraftModes.shared,
    );
    await seedDraft(scopeKey: sideScopeKey, preview: '侧聊', nowMs: 2000);
    await seedDraft(scopeKey: newScopeKey, preview: '新建', nowMs: 1000);
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPage(
        controller,
        onOpenDraft: (item, scope) => opened.add((item: item, scope: scope)),
      ),
    );
    await pumpFrames(tester);

    await tester.tap(find.byKey(const ValueKey('draft-open-$sessionScopeKey')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('draft-open-$sideScopeKey')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('draft-open-$newScopeKey')));
    await pumpFrames(tester);

    expect(opened, hasLength(3));
    expect(opened[0].scope.isNewDraft, isFalse);
    expect(opened[0].scope.sessionId, 'sess-open');
    expect(opened[0].scope.agentId, 'main');
    expect(opened[0].scope.mode, DraftModes.shared);
    expect(opened[0].item.scopeKey, sessionScopeKey);

    expect(opened[1].scope.sessionId, 'sess-open');
    expect(opened[1].scope.agentId, 'btw-2');

    expect(opened[2].scope.isNewDraft, isTrue);
    expect(opened[2].scope.workspaceId, 'ws-open');
    expect(opened[2].scope.draftUlid, '01NEWDRAFT');
    expect(opened[2].scope.scopeKey, newScopeKey);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空态文案与新建草稿按钮回调', (tester) async {
    var newDraftCalls = 0;
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapPage(controller, onNewDraft: () => newDraftCalls++),
    );
    await pumpFrames(tester);
    expect(find.text('草稿箱空空如也'), findsOneWidget);
    expect(find.text('未发送的文字、图片与命令会自动保存在这里'), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-box-new-draft')));
    await tester.pump();
    expect(newDraftCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('云端摘要失败提示不阻塞本地草稿显示，刷新按钮可用', (tester) async {
    await seedDraft(scopeKey: 's:sess-1:a:main', preview: '本地还在', nowMs: 1000);
    var cloudCalls = 0;
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
      cloudDraftsLoader: () async {
        cloudCalls++;
        throw Exception('offline');
      },
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    expect(find.text('云端草稿摘要暂不可用，显示本机草稿'), findsOneWidget);
    expect(find.text('本地还在'), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-box-refresh')));
    await pumpUntil(tester, () => cloudCalls == 2, reason: 'refresh reload');
    await pumpFrames(tester);
    expect(find.text('本地还在'), findsOneWidget);
  });

  testWidgets('加载异常显示错误与重试恢复', (tester) async {
    await seedDraft(
      scopeKey: 's:sess-1:a:main',
      preview: '恢复后的草稿',
      nowMs: 1000,
    );
    var fail = true;
    final fakeRepo = _FlakyDraftRepository(db, () => fail);
    final controller = DraftBoxController(
      draftsRepo: fakeRepo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    expect(find.byKey(const Key('draft-box-error')), findsOneWidget);
    expect(find.byKey(const Key('draft-box-retry')), findsOneWidget);

    fail = false;
    await tester.tap(find.byKey(const Key('draft-box-retry')));
    await pumpUntil(
      tester,
      () => find.text('恢复后的草稿').evaluate().isNotEmpty,
      reason: 'retry recovers list',
    );
    expect(find.byKey(const Key('draft-box-error')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('「显示已绑定记录」开关切换后展示/隐藏已绑定归档草稿', (tester) async {
    await seedDraft(
      scopeKey: 'n:ws-1:draft-archived',
      preview: '已绑定历史草稿',
      nowMs: 2000,
      archivedBoundSessionId: 'sess-bound-1',
    );
    await seedDraft(scopeKey: 's:sess-1:a:main', preview: '普通草稿', nowMs: 1000);
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    expect(find.text('已绑定历史草稿'), findsNothing);
    expect(find.text('普通草稿'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('draft-box-include-archived-switch')),
    );
    await pumpFrames(tester);
    expect(find.text('已绑定历史草稿'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('draft-tag-archived-n:ws-1:draft-archived')),
      findsOneWidget,
    );
  });

  testWidgets('手机 390×844 与平板 1400×1000 无 overflow 且平板限制最大宽 900', (
    tester,
  ) async {
    for (var i = 0; i < 4; i++) {
      await seedDraft(
        scopeKey: i.isEven
            ? 's:sess-long-session-$i:a:main'
            : 'n:ws-long-$i:01DRAFT$i',
        preview: '很长的草稿预览' * 8,
        nowMs: 1000 + i * 100,
        mode: i.isEven ? DraftModes.shared : DraftModes.personal,
        stagedAttachmentsJson: jsonEncode([
          {'attId': 'a$i', 'kind': 'image'},
        ]),
      );
    }
    final controller = DraftBoxController(
      draftsRepo: repo,
      hostId: 'h1',
      ownerUserKey: 'u1',
    );
    await controller.load();
    addTearDown(controller.dispose);

    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(wrapPage(controller));
    await pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('draft-card-s:sess-long-session-0:a:main')),
      findsOneWidget,
    );

    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    await pumpFrames(tester);
    expect(tester.takeException(), isNull);
    final cardSize = tester.getSize(
      find.byKey(const ValueKey('draft-card-s:sess-long-session-0:a:main')),
    );
    expect(cardSize.width, lessThanOrEqualTo(900));
    expect(cardSize.width, greaterThan(400));
  });
}

class _FlakyDraftRepository extends DraftRepository {
  _FlakyDraftRepository(super.db, this.shouldFail);

  final bool Function() shouldFail;

  @override
  Future<List<StoredDraftMeta>> listDraftsForUser({
    required String hostId,
    required String ownerUserKey,
    bool includeArchived = false,
  }) {
    if (shouldFail()) {
      return Future<List<StoredDraftMeta>>.error(Exception('disk busy'));
    }
    return super.listDraftsForUser(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      includeArchived: includeArchived,
    );
  }
}
