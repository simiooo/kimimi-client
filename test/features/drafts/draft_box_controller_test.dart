import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/drafts/drafts_feature.dart';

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
      roomKey: 'personal:u1:$scopeKey',
      plainTextPreview: preview,
      nowMs: nowMs,
      mode: mode,
      stagedAttachmentsJson: stagedAttachmentsJson,
      stagedConfigJson: stagedConfigJson,
      archivedBoundSessionId: archivedBoundSessionId,
    );
  }

  group('DraftBoxController 本地仓库', () {
    test('load 按 updatedAtMs 倒序并默认过滤已绑定归档记录', () async {
      await seedDraft(
        scopeKey: 's:sess-old:a:main',
        preview: '旧会话草稿',
        nowMs: 1000,
        stagedAttachmentsJson: jsonEncode([
          {'attId': 'a1', 'kind': 'image', 'name': 'p.png'},
          {'attId': 'a2', 'kind': 'file', 'name': 'd.pdf'},
        ]),
        stagedConfigJson: jsonEncode({'model': 'kimi-k2'}),
      );
      await seedDraft(
        scopeKey: 'n:ws-1:draft-new',
        preview: '新草稿',
        nowMs: 3000,
      );
      await seedDraft(
        scopeKey: 'n:ws-1:draft-archived',
        preview: '已绑定草稿',
        nowMs: 2000,
        archivedBoundSessionId: 'sess-bound-9',
      );

      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
      );
      await controller.load();
      expect(controller.hasLoaded, isTrue);
      expect(controller.loadError, isNull);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        'n:ws-1:draft-new',
        's:sess-old:a:main',
      ]);
      final old = controller.items.last;
      expect(old.preview, '旧会话草稿');
      expect(old.attachmentCount, 2);
      expect(old.attachmentSummary.imageCount, 1);
      expect(old.configLabel, 'kimi-k2');

      controller.setIncludeArchived(true);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        'n:ws-1:draft-new',
        'n:ws-1:draft-archived',
        's:sess-old:a:main',
      ]);
      expect(controller.items[1].isArchivedBound, isTrue);
      controller.dispose();
    });

    test('deleteDraft 显式删除后清除 composer_states 与本地增量日志', () async {
      await seedDraft(
        scopeKey: 's:sess-del:a:main',
        preview: '待删除',
        nowMs: 1000,
      );
      await seedDraft(
        scopeKey: 's:sess-keep:a:main',
        preview: '保留',
        nowMs: 2000,
      );
      await repo.appendLocalUpdates(
        hostId: 'h1',
        ownerUserKey: 'u1',
        scopeKey: 's:sess-del:a:main',
        updates: [
          [1, 2, 3],
          [4, 5],
        ],
        nowMs: 1100,
      );
      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
      );
      await controller.load();
      final target = controller.items.firstWhere(
        (e) => e.scopeKey == 's:sess-del:a:main',
      );

      final results = await Future.wait<bool>([
        controller.deleteDraft(target),
        controller.deleteDraft(target),
      ]);
      expect(results.where((ok) => ok).length, 1);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        's:sess-keep:a:main',
      ]);
      expect(
        await repo.getDraftState(
          hostId: 'h1',
          ownerUserKey: 'u1',
          scopeKey: 's:sess-del:a:main',
        ),
        isNull,
      );
      expect(
        await repo.loadLocalUpdates(
          hostId: 'h1',
          ownerUserKey: 'u1',
          scopeKey: 's:sess-del:a:main',
        ),
        isEmpty,
      );
      final states = await db.select(db.composerStates).get();
      expect(states.map((row) => row.scopeKey).toList(), <String>[
        's:sess-keep:a:main',
      ]);
      final updates = await db.select(db.composerLocalUpdates).get();
      expect(updates, isEmpty);
      controller.dispose();
    });

    test('云端独有条目删除只移除本地列表并回调 cleanup，不触碰本地仓库', () async {
      await seedDraft(
        scopeKey: 's:sess-local:a:main',
        preview: '本地',
        nowMs: 1000,
      );
      final cleaned = <String>[];
      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
        cloudDraftsLoader: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'scope_key': 'n:ws-1:cloud-only',
            'scope_type': 'new_session',
            'workspace_id': 'ws-1',
            'draft_ulid': 'cloud-only',
            'preview_text': '仅有云端',
            'updated_at_ms': 5000,
            'shared': false,
          },
        ],
        onCloudRoomCleanup: (scopeKey) async => cleaned.add(scopeKey),
      );
      await controller.load();
      expect(controller.items, hasLength(2));
      final cloudOnly = controller.items.firstWhere((e) => e.isCloudOnly);
      expect(await controller.deleteDraft(cloudOnly), isTrue);
      expect(cleaned, <String>['n:ws-1:cloud-only']);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        's:sess-local:a:main',
      ]);
      expect(
        await repo.getDraftState(
          hostId: 'h1',
          ownerUserKey: 'u1',
          scopeKey: 's:sess-local:a:main',
        ),
        isNotNull,
      );
      controller.dispose();
    });
  });

  group('DraftBoxController 云端摘要合并', () {
    test('本地 2 条 + 云端 1 重叠 1 独有：无重复 scope、本地预览优先、云端独有标记来源', () async {
      await seedDraft(
        scopeKey: 's:sess-a:a:main',
        preview: '本地 A',
        nowMs: 1000,
      );
      await seedDraft(scopeKey: 's:sess-b:a:main', preview: '', nowMs: 800);
      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
        cloudDraftsLoader: () async => <Map<String, dynamic>>[
          <String, dynamic>{
            'draft_key': 'personal:u1:s:sess-a:a:main',
            'scope_key': 's:sess-a:a:main',
            'scope_type': 'session',
            'session_id': 'sess-a',
            'preview_text': '云端 A',
            'updated_at_ms': 9000,
            'shared': false,
          },
          <String, dynamic>{
            'draft_key': 'shared:s:sess-b:a:main',
            'scope_key': 's:sess-b:a:main',
            'scope_type': 'session',
            'session_id': 'sess-b',
            'preview_text': '云端补充 B',
            'updated_at_ms': 2000,
            'shared': false,
          },
          <String, dynamic>{
            'draft_key': 'shared:n:ws-9:cloud-1',
            'scope_key': 'n:ws-9:cloud-1',
            'scope_type': 'new_session',
            'workspace_id': 'ws-9',
            'draft_ulid': 'cloud-1',
            'preview_text': '云端独有',
            'attachment_count': 1,
            'updated_at_ms': 4000,
            'shared': true,
          },
        ],
      );
      await controller.load();
      expect(controller.items, hasLength(3));
      expect(controller.items.map((e) => e.scopeKey).toSet(), <String>{
        's:sess-a:a:main',
        's:sess-b:a:main',
        'n:ws-9:cloud-1',
      });
      final a = controller.items.firstWhere(
        (e) => e.scopeKey == 's:sess-a:a:main',
      );
      expect(a.preview, '本地 A');
      expect(a.updatedAtMs, 1000);
      expect(a.origin, DraftBoxOrigin.local);
      final b = controller.items.firstWhere(
        (e) => e.scopeKey == 's:sess-b:a:main',
      );
      expect(b.preview, '云端补充 B');
      expect(b.updatedAtMs, 800);
      expect(b.origin, DraftBoxOrigin.local);
      final cloudOnly = controller.items.firstWhere((e) => e.isCloudOnly);
      expect(cloudOnly.scopeKey, 'n:ws-9:cloud-1');
      expect(cloudOnly.isShared, isTrue);
      expect(cloudOnly.origin, DraftBoxOrigin.cloud);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        'n:ws-9:cloud-1',
        's:sess-a:a:main',
        's:sess-b:a:main',
      ]);
      controller.dispose();
    });

    test('云端 loader 抛网络异常：本地草稿仍完整显示并记录 cloudError', () async {
      await seedDraft(
        scopeKey: 's:sess-a:a:main',
        preview: '离线也能看',
        nowMs: 1000,
      );
      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
        cloudDraftsLoader: () async => throw Exception('network down'),
      );
      await controller.load();
      expect(controller.items, hasLength(1));
      expect(controller.items.single.preview, '离线也能看');
      expect(controller.loadError, isNull);
      expect(controller.cloudError, '云端草稿摘要暂不可用，显示本机草稿');
      expect(controller.isLoading, isFalse);
      controller.dispose();
    });

    test('refresh 静默刷新保留列表且不显示 loading', () async {
      await seedDraft(scopeKey: 's:sess-a:a:main', preview: '第一版', nowMs: 1000);
      final controller = DraftBoxController(
        draftsRepo: repo,
        hostId: 'h1',
        ownerUserKey: 'u1',
      );
      await controller.load();
      await seedDraft(scopeKey: 's:sess-b:a:main', preview: '第二版', nowMs: 2000);
      var loadingNotified = false;
      controller.addListener(() {
        if (controller.isLoading) loadingNotified = true;
      });
      await controller.refresh();
      expect(loadingNotified, isFalse);
      expect(controller.items.map((e) => e.scopeKey).toList(), <String>[
        's:sess-b:a:main',
        's:sess-a:a:main',
      ]);
      controller.dispose();
    });
  });
}
