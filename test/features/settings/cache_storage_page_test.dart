import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  late AppDatabase db;
  late MaintenanceRepository maintenance;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    maintenance = MaintenanceRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedDrafts(String hostId, {int count = 1}) async {
    for (var i = 0; i < count; i++) {
      await db
          .into(db.composerStates)
          .insert(
            ComposerStatesCompanion.insert(
              hostId: hostId,
              ownerUserKey: 'u1',
              scopeKey: 's:$hostId:$i:a:main',
              snapshotBlob: Uint8List.fromList(<int>[1, 2, 3]),
              plainTextPreview: Value('草稿-$hostId-$i'),
              createdAtMs: 1000,
              updatedAtMs: 1000,
            ),
          );
    }
  }

  Future<void> seedOutbox(String hostId, {int count = 1}) async {
    for (var i = 0; i < count; i++) {
      await db
          .into(db.localOutbox)
          .insert(
            LocalOutboxCompanion.insert(
              hostId: hostId,
              promptId: '$hostId-outbox-$i',
              ownerUserKey: 'u1',
              scopeKey: 's:$hostId:$i:a:main',
              firstPayloadSource: 'fixed_payload',
              frozenPayloadJson: '{"content":"hi"}',
              deliveryState: OutboxDeliveryStates.queuedLocal,
              createdAtMs: 1000,
              updatedAtMs: 1000,
            ),
          );
    }
  }

  Future<void> seedAttachment(String hostId) async {
    await db
        .into(db.draftAttachmentFiles)
        .insert(
          DraftAttachmentFilesCompanion.insert(
            hostId: hostId,
            ownerUserKey: 'u1',
            scopeKey: 's:$hostId:0:a:main',
            attId: 'att-1',
            originalLocalPath: 'draft_attachments/a.png',
            kind: 'image',
            name: 'a.png',
            mimeType: 'image/png',
            size: 128,
            clientFileId: 'client-file-1',
            uploadState: 'local_only',
            updatedAtMs: 1000,
          ),
        );
  }

  Future<void> seedBCache(String hostId) async {
    await db
        .into(db.cachedProjects)
        .insert(
          CachedProjectsCompanion.insert(
            hostId: hostId,
            workspaceId: 'ws-$hostId',
            payloadJson: '{"id":"ws-$hostId"}',
            updatedAtMs: 1000,
          ),
        );
    await db
        .into(db.cachedSessions)
        .insert(
          CachedSessionsCompanion.insert(
            hostId: hostId,
            sessionId: 'sess-$hostId',
            workspaceId: Value('ws-$hostId'),
            payloadJson: '{"id":"sess-$hostId"}',
            updatedAtMs: 1000,
          ),
        );
    await db
        .into(db.cachedTurns)
        .insert(
          CachedTurnsCompanion.insert(
            hostId: hostId,
            sessionId: 'sess-$hostId',
            agentId: 'main',
            turnId: 'turn-1',
            ordinal: 1,
            payloadJson: '{"turn":1}',
            updatedAtMs: 1000,
          ),
        );
  }

  testWidgets(
    'clears all-host rebuildable cache and preserves A-class assets',
    (tester) async {
      setTestSurface(tester, const Size(390, 844));
      await seedDrafts('host-a');
      await seedDrafts('host-b');
      await seedOutbox('host-a');
      await seedOutbox('host-b');
      await seedAttachment('host-a');
      await seedBCache('host-a');
      await seedBCache('host-b');

      var resetCalls = 0;
      await tester.pumpWidget(
        buildTestApp(
          CacheStoragePage(
            maintenance: RepositoryCacheMaintenanceGateway(maintenance),
            database: db,
            onResetAllData: () async {
              resetCalls++;
            },
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('清理范围：全部电脑'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('cache-unsynced-drafts-value')),
            )
            .data,
        '2',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('cache-pending-outbox-value')),
            )
            .data,
        '2',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('cache-attachments-value')))
            .data,
        '1',
      );

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('clear-cache-button')),
      );
      await pumpFrames(tester);
      expect(find.byKey(const ValueKey('clear-cache-confirm')), findsOneWidget);
      expect(await db.select(db.cachedProjects).get(), isNotEmpty);

      await tester.tap(find.byKey(const ValueKey('clear-cache-confirm')));
      await pumpFrames(tester);

      expect(await db.select(db.cachedProjects).get(), isEmpty);
      expect(await db.select(db.cachedSessions).get(), isEmpty);
      expect(await db.select(db.cachedTurns).get(), isEmpty);

      expect(await db.select(db.composerStates).get(), hasLength(2));
      expect(await db.select(db.localOutbox).get(), hasLength(2));
      expect(await db.select(db.draftAttachmentFiles).get(), hasLength(1));
      final counts = await maintenance.countUnsyncedAssets();
      expect(counts.unsyncedDrafts, 2);
      expect(counts.pendingOutbox, 2);
      expect(resetCalls, 0);
      expect(find.text('缓存已清理，草稿与待发消息已完整保留'), findsOneWidget);

      await disposeTree(tester);
    },
  );

  testWidgets('host-scoped clear only removes that host cache', (tester) async {
    setTestSurface(tester, const Size(390, 844));
    await seedDrafts('host-a');
    await seedDrafts('host-b');
    await seedOutbox('host-a');
    await seedOutbox('host-b');
    await seedBCache('host-a');
    await seedBCache('host-b');

    await tester.pumpWidget(
      buildTestApp(
        CacheStoragePage(
          maintenance: RepositoryCacheMaintenanceGateway(maintenance),
          database: db,
          hostId: 'host-a',
          onResetAllData: () async {},
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('清理范围：当前电脑'), findsOneWidget);
    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('clear-cache-button')),
    );
    await pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('clear-cache-confirm')));
    await pumpFrames(tester);

    final projects = await db.select(db.cachedProjects).get();
    expect(projects, hasLength(1));
    expect(projects.single.hostId, 'host-b');
    final sessions = await db.select(db.cachedSessions).get();
    expect(sessions, hasLength(1));
    expect(sessions.single.hostId, 'host-b');
    final turns = await db.select(db.cachedTurns).get();
    expect(turns, hasLength(1));
    expect(turns.single.hostId, 'host-b');

    expect(await db.select(db.composerStates).get(), hasLength(2));
    expect(await db.select(db.localOutbox).get(), hasLength(2));
    await disposeTree(tester);
  });

  testWidgets(
    'reset dialog shows real unsynced counts and gates confirmation',
    (tester) async {
      setTestSurface(tester, const Size(390, 844));
      await seedDrafts('host-a', count: 2);
      await seedOutbox('host-a');
      await seedBCache('host-a');

      var resetCalls = 0;
      final release = Completer<void>();
      await tester.pumpWidget(
        buildTestApp(
          CacheStoragePage(
            maintenance: RepositoryCacheMaintenanceGateway(maintenance),
            database: db,
            onResetAllData: () async {
              resetCalls++;
              await release.future;
            },
          ),
        ),
      );
      await pumpFrames(tester);

      await scrollToAndTap(
        tester,
        find.byKey(const ValueKey('reset-all-data-button')),
      );
      await pumpFrames(tester);

      expect(find.byType(ResetAllDataDialog), findsOneWidget);
      expect(find.textContaining('本机还有 2 份未发送草稿、1 条待发送消息'), findsOneWidget);
      expect(find.textContaining('重置将永久删除这些数据且无法恢复'), findsOneWidget);

      final confirmFinder = find.byKey(const ValueKey('reset-confirm-button'));
      expect(
        buttonEnabled(tester, const ValueKey('reset-confirm-button')),
        isFalse,
      );

      await tester.enterText(
        find.byKey(const ValueKey('reset-confirm-input')),
        '确认',
      );
      await tester.pump();
      expect(
        buttonEnabled(tester, const ValueKey('reset-confirm-button')),
        isFalse,
      );

      await tester.enterText(
        find.byKey(const ValueKey('reset-confirm-input')),
        '确认重置吧',
      );
      await tester.pump();
      expect(
        buttonEnabled(tester, const ValueKey('reset-confirm-button')),
        isFalse,
      );
      await tester.tap(confirmFinder, warnIfMissed: false);
      await tester.pump();
      expect(resetCalls, 0);
      expect(find.byType(ResetAllDataDialog), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('reset-confirm-input')),
        '  确认重置  ',
      );
      await tester.pump();
      expect(
        buttonEnabled(tester, const ValueKey('reset-confirm-button')),
        isTrue,
      );

      await tester.tap(confirmFinder);
      await tester.tap(confirmFinder, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);

      expect(resetCalls, 1);
      expect(find.byType(ResetAllDataDialog), findsNothing);

      release.complete();
      await pumpFrames(tester);
      expect(resetCalls, 1);
      expect(find.text('本机数据已重置'), findsOneWidget);
      await disposeTree(tester);
    },
  );

  testWidgets('reset dialog handles zero unsynced assets with warning', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    var resetCalls = 0;
    await tester.pumpWidget(
      buildTestApp(
        CacheStoragePage(
          maintenance: RepositoryCacheMaintenanceGateway(maintenance),
          database: db,
          onResetAllData: () async {
            resetCalls++;
          },
        ),
      ),
    );
    await pumpFrames(tester);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('reset-all-data-button')),
    );
    await pumpFrames(tester);

    expect(find.textContaining('当前没有未发送的草稿或消息'), findsOneWidget);
    expect(find.textContaining('重置仍会永久清空本机所有草稿'), findsOneWidget);
    expect(
      buttonEnabled(tester, const ValueKey('reset-confirm-button')),
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('reset-cancel-button')));
    await pumpFrames(tester, frames: 25);
    expect(find.byType(ResetAllDataDialog), findsNothing);
    expect(resetCalls, 0);
    await disposeTree(tester);
  });

  testWidgets('clear cache cancel keeps all cached data untouched', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await seedBCache('host-a');
    await tester.pumpWidget(
      buildTestApp(
        CacheStoragePage(
          maintenance: RepositoryCacheMaintenanceGateway(maintenance),
          database: db,
          onResetAllData: () async {},
        ),
      ),
    );
    await pumpFrames(tester, frames: 20);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('clear-cache-button')),
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('clear-cache-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('clear-cache-cancel')));
    await pumpFrames(tester, frames: 20);

    expect(await db.select(db.cachedProjects).get(), isNotEmpty);
    expect(await db.select(db.cachedTurns).get(), isNotEmpty);
    await disposeTree(tester);
  });
}
