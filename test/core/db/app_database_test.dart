import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/db/database.dart';

const hostId = 'host-1';
const owner = 'u_alice';
const scope = 's:sess-1:a:main';

void main() {
  late AppDatabase db;
  late DraftRepository drafts;
  late DraftAttachmentRepository attachments;
  late LocalOutboxRepository outbox;
  late HostProfileRepository hosts;
  late SettingsRepository settings;
  late LocalReadCursorRepository cursors;
  late MaintenanceRepository maintenance;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    drafts = DraftRepository(db);
    attachments = DraftAttachmentRepository(db);
    outbox = LocalOutboxRepository(db);
    hosts = HostProfileRepository(db);
    settings = SettingsRepository(db);
    cursors = LocalReadCursorRepository(db);
    maintenance = MaintenanceRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Uint8List bytesOf(List<int> values) => Uint8List.fromList(values);

  Future<void> seedDraft({
    String h = hostId,
    String o = owner,
    String s = scope,
    List<int>? snapshot,
  }) {
    return drafts.saveDraftSnapshot(
      hostId: h,
      ownerUserKey: o,
      scopeKey: s,
      roomKey: 'personal:$o:$s',
      plainTextPreview: 'preview',
      snapshotBlob: bytesOf(snapshot ?? const [1, 2, 3]),
      nowMs: 1000,
    );
  }

  DraftAttachmentFilesCompanion attachmentRow({
    String h = hostId,
    String o = owner,
    String s = scope,
    required String attId,
    String originalPath = 'draft_attachments/abc/att_01.jpg',
    String? editedPath,
    String uploadState = AttachmentUploadStates.localOnly,
    String? customName,
  }) {
    return DraftAttachmentFilesCompanion.insert(
      hostId: h,
      ownerUserKey: o,
      scopeKey: s,
      attId: attId,
      originalLocalPath: originalPath,
      editedLocalPath: Value(editedPath),
      thumbLocalPath: const Value('draft_attachments/abc/att_01_thumb.jpg'),
      kind: 'image',
      name: 'photo.jpg',
      customName: Value(customName),
      mimeType: 'image/jpeg',
      size: 12345,
      width: const Value(800),
      height: const Value(600),
      exifOriented: const Value(true),
      compressed: const Value(false),
      clientFileId: 'cf_$attId',
      uploadState: uploadState,
      upstreamFileId: const Value('file_upstream_1'),
      expiresAtMs: const Value(9999999999),
      updatedAtMs: 2000,
    );
  }

  group('DraftRepository: snapshot + local update log + compact', () {
    test(
      'saveDraftSnapshot inserts metadata and getDraftState reads it',
      () async {
        await seedDraft(snapshot: [9, 8, 7]);
        final row = await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(row, isNotNull);
        expect(row!.roomKey, 'personal:$owner:$scope');
        expect(row.plainTextPreview, 'preview');
        expect(row.snapshotBlob, [9, 8, 7]);
        expect(row.localRev, 1);
        expect(row.createdAtMs, 1000);
        expect(row.mode, DraftModes.personal);
        expect(row.pendingRemote, isFalse);
      },
    );

    test(
      'appendLocalUpdates appends 10 ordered rows and returns max seq',
      () async {
        await seedDraft();
        final maxSeq = await drafts.appendLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          updates: [
            for (var i = 1; i <= 10; i++) [i],
          ],
          nowMs: 2000,
        );
        expect(maxSeq, 10);
        final entries = await drafts.loadLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(entries.map((e) => e.seq).toList(), [
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
          9,
          10,
        ]);
        expect(entries.map((e) => e.updateBlob.single).toList(), [
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
          9,
          10,
        ]);
        final state = await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(state!.localRev, 2);
        expect(state.pendingRemote, isTrue);
        expect(state.updatedAtMs, 2000);
        // 快照未被覆盖。
        expect(state.snapshotBlob, [1, 2, 3]);
      },
    );

    test(
      'compact writes snapshot, clears seq <= maxSeq and returns 10',
      () async {
        await seedDraft();
        await drafts.appendLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          updates: [
            for (var i = 1; i <= 10; i++) [i],
          ],
          nowMs: 2000,
        );

        final maxSeq = await drafts.compactDraftWithSnapshot(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          exportSnapshot: () async => bytesOf([0xA1, 0xA2]),
          plainTextPreview: 'hello world',
          nowMs: 3000,
        );
        expect(maxSeq, 10);

        final state = await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(state!.snapshotBlob, [0xA1, 0xA2]);
        expect(state.plainTextPreview, 'hello world');
        expect(state.updatedAtMs, 3000);
        expect(
          await drafts.loadLocalUpdates(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isEmpty,
        );
      },
    );

    test(
      'updates appended after compact (seq 11..13) survive and replay',
      () async {
        await seedDraft();
        await drafts.appendLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          updates: [
            for (var i = 1; i <= 10; i++) [i],
          ],
          nowMs: 2000,
        );
        await drafts.compactDraftWithSnapshot(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          exportSnapshot: () => bytesOf([0x51]),
          plainTextPreview: 'S1',
          nowMs: 3000,
        );
        final newMax = await drafts.appendLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          updates: [
            [11, 11],
            [12, 12],
            [13, 13],
          ],
          nowMs: 4000,
        );
        expect(newMax, 13);

        final entries = await drafts.loadLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(entries.map((e) => e.seq).toList(), [11, 12, 13]);

        final state = await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        // 模拟冷启动重放：snapshot S1 + 顺序 apply 3 条增量。
        final replayed = <int>[...state!.snapshotBlob];
        for (final entry in entries) {
          replayed.addAll(entry.updateBlob);
        }
        expect(replayed, [0x51, 11, 11, 12, 12, 13, 13]);
      },
    );

    test('concurrent append during slow compact is not deleted', () async {
      await seedDraft();
      await drafts.appendLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
        updates: [
          for (var i = 1; i <= 5; i++) [i],
        ],
        nowMs: 2000,
      );

      final exportStarted = Completer<void>();
      final releaseExport = Completer<void>();

      final compactFuture = drafts.compactDraftWithSnapshot(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
        exportSnapshot: () async {
          exportStarted.complete();
          await releaseExport.future;
          return bytesOf([0x77]);
        },
        plainTextPreview: 'during compact',
        nowMs: 3000,
      );

      await exportStarted.future;

      // 在 compact 事务进行中发起并发追加；drift 同一连接会排队到事务提交后。
      final appendFuture = drafts.appendLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
        updates: [
          [6],
          [7],
        ],
        nowMs: 3500,
      );

      releaseExport.complete();
      final compactMaxSeq = await compactFuture;
      final newMaxSeq = await appendFuture;

      expect(compactMaxSeq, 5);
      expect(newMaxSeq, 7);

      final entries = await drafts.loadLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
      );
      // 事务提交后追加的 seq 6、7 必须保留。
      expect(entries.map((e) => e.seq).toList(), [6, 7]);
      expect(entries.map((e) => e.updateBlob.single).toList(), [6, 7]);

      final state = await drafts.getDraftState(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
      );
      expect(state!.snapshotBlob, [0x77]);
    });

    test('compact with no updates creates state row and returns 0', () async {
      final maxSeq = await drafts.compactDraftWithSnapshot(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
        exportSnapshot: () => Uint8List.fromList([42]),
        plainTextPreview: 'first',
        nowMs: 100,
      );
      expect(maxSeq, 0);
      final state = await drafts.getDraftState(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
      );
      expect(state, isNotNull);
      expect(state!.snapshotBlob, [42]);
      expect(state.plainTextPreview, 'first');
    });

    test(
      'appendLocalUpdates with empty list returns 0 and writes nothing',
      () async {
        await seedDraft();
        final result = await drafts.appendLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          updates: const [],
          nowMs: 2000,
        );
        expect(result, 0);
        expect(
          await drafts.loadLocalUpdates(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isEmpty,
        );
      },
    );

    test(
      'saveDraftSnapshot without blob preserves existing snapshot',
      () async {
        await seedDraft(snapshot: [5, 6, 7]);
        await drafts.saveDraftSnapshot(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          roomKey: 'personal:$owner:$scope',
          plainTextPreview: 'updated preview',
          nowMs: 1500,
        );
        final row = await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(row!.snapshotBlob, [5, 6, 7]);
        expect(row.plainTextPreview, 'updated preview');
        expect(row.createdAtMs, 1000);
        expect(row.updatedAtMs, 1500);
        expect(row.localRev, 2);
      },
    );

    test(
      'listDraftsForUser excludes archived and supports includeArchived',
      () async {
        await seedDraft(s: 's:a:a:main');
        await seedDraft(s: 'n:w1:draft1');
        await seedDraft(s: 'n:w1:draft2');
        await drafts.markDraftBound(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: 'n:w1:draft2',
          sessionId: 'sess-new',
          nowMs: 5000,
        );
        final active = await drafts.listDraftsForUser(
          hostId: hostId,
          ownerUserKey: owner,
        );
        expect(active.map((d) => d.scopeKey).toSet(), {
          's:a:a:main',
          'n:w1:draft1',
        });
        final all = await drafts.listDraftsForUser(
          hostId: hostId,
          ownerUserKey: owner,
          includeArchived: true,
        );
        expect(all.length, 3);
        final archived = all.firstWhere((d) => d.scopeKey == 'n:w1:draft2');
        expect(archived.archivedBoundSessionId, 'sess-new');
      },
    );

    test('markDraftBound sets archived column without deleting rows', () async {
      await seedDraft(s: 'n:w1:draft1');
      await drafts.appendLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: 'n:w1:draft1',
        updates: [
          [1],
        ],
        nowMs: 2000,
      );
      await drafts.markDraftBound(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: 'n:w1:draft1',
        sessionId: 'sess-9',
        nowMs: 3000,
      );
      final row = await drafts.getDraftState(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: 'n:w1:draft1',
      );
      expect(row, isNotNull);
      expect(row!.archivedBoundSessionId, 'sess-9');
      expect(row.updatedAtMs, 3000);
      final updates = await drafts.loadLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: 'n:w1:draft1',
      );
      expect(updates.length, 1);
    });

    test('deleteDraft removes state, updates and attachments', () async {
      await seedDraft();
      await drafts.appendLocalUpdates(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
        updates: [
          [1],
        ],
        nowMs: 2000,
      );
      await attachments.upsertAttachment(attachmentRow(attId: 'att_1'));
      await drafts.deleteDraft(
        hostId: hostId,
        ownerUserKey: owner,
        scopeKey: scope,
      );
      expect(
        await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        ),
        isNull,
      );
      expect(
        await drafts.loadLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        ),
        isEmpty,
      );
      expect(
        await attachments.listForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        ),
        isEmpty,
      );
    });
  });

  group('跨租户隔离', () {
    test(
      'same scope under different host and owner is fully isolated',
      () async {
        await drafts.saveDraftSnapshot(
          hostId: 'host-a',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
          roomKey: 'personal:u_alice:$scope',
          plainTextPreview: 'alice-a',
          snapshotBlob: bytesOf([1, 1]),
          nowMs: 100,
        );
        await drafts.saveDraftSnapshot(
          hostId: 'host-b',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
          roomKey: 'personal:u_alice:$scope',
          plainTextPreview: 'alice-b',
          snapshotBlob: bytesOf([2, 2]),
          nowMs: 200,
        );
        await drafts.saveDraftSnapshot(
          hostId: 'host-a',
          ownerUserKey: 'u_bob',
          scopeKey: scope,
          roomKey: 'personal:u_bob:$scope',
          plainTextPreview: 'bob-a',
          snapshotBlob: bytesOf([3, 3]),
          nowMs: 300,
        );

        await drafts.appendLocalUpdates(
          hostId: 'host-a',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
          updates: [
            [10],
            [11],
          ],
          nowMs: 400,
        );
        await drafts.appendLocalUpdates(
          hostId: 'host-a',
          ownerUserKey: 'u_bob',
          scopeKey: scope,
          updates: [
            [20],
          ],
          nowMs: 500,
        );

        // compact host-a / u_alice 不应影响 u_bob 的增量日志或 host-b 的数据。
        final compacted = await drafts.compactDraftWithSnapshot(
          hostId: 'host-a',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
          exportSnapshot: () => bytesOf([9, 9]),
          plainTextPreview: 'alice-a-compacted',
          nowMs: 600,
        );
        expect(compacted, 2);

        final aliceA = await drafts.getDraftState(
          hostId: 'host-a',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
        );
        final aliceB = await drafts.getDraftState(
          hostId: 'host-b',
          ownerUserKey: 'u_alice',
          scopeKey: scope,
        );
        final bobA = await drafts.getDraftState(
          hostId: 'host-a',
          ownerUserKey: 'u_bob',
          scopeKey: scope,
        );
        expect(aliceA!.plainTextPreview, 'alice-a-compacted');
        expect(aliceA.snapshotBlob, [9, 9]);
        expect(aliceB!.plainTextPreview, 'alice-b');
        expect(aliceB.snapshotBlob, [2, 2]);
        expect(bobA!.plainTextPreview, 'bob-a');
        expect(bobA.snapshotBlob, [3, 3]);

        expect(
          await drafts.loadLocalUpdates(
            hostId: 'host-a',
            ownerUserKey: 'u_alice',
            scopeKey: scope,
          ),
          isEmpty,
        );
        final bobUpdates = await drafts.loadLocalUpdates(
          hostId: 'host-a',
          ownerUserKey: 'u_bob',
          scopeKey: scope,
        );
        expect(bobUpdates.map((e) => e.updateBlob.single).toList(), [20]);
        expect(
          await drafts.loadLocalUpdates(
            hostId: 'host-b',
            ownerUserKey: 'u_alice',
            scopeKey: scope,
          ),
          isEmpty,
        );
      },
    );

    test('unknown tenant reads return null / empty', () async {
      await seedDraft();
      expect(
        await drafts.getDraftState(
          hostId: 'other-host',
          ownerUserKey: owner,
          scopeKey: scope,
        ),
        isNull,
      );
      expect(
        await drafts.loadLocalUpdates(
          hostId: hostId,
          ownerUserKey: 'u_other',
          scopeKey: scope,
        ),
        isEmpty,
      );
    });
  });

  group('LocalOutboxRepository: idempotency + CAS + restart recovery', () {
    Future<bool> enqueue(
      String promptId, {
      String h = hostId,
      String o = owner,
      int createdAtMs = 100,
      String state = OutboxDeliveryStates.queuedLocal,
    }) {
      return outbox.enqueue(
        hostId: h,
        promptId: promptId,
        ownerUserKey: o,
        scopeKey: scope,
        firstPayloadSource: OutboxPayloadSources.fixedPayload,
        frozenPayloadJson: '{"content":"hi-$promptId"}',
        delivery: 'queue',
        deliveryState: state,
        nowMs: createdAtMs,
      );
    }

    test('duplicate enqueue keeps the first row only', () async {
      final first = await enqueue('p1', createdAtMs: 100);
      final second = await outbox.enqueue(
        hostId: hostId,
        promptId: 'p1',
        ownerUserKey: owner,
        scopeKey: scope,
        firstPayloadSource: OutboxPayloadSources.consumeRoom,
        frozenPayloadJson: '{"content":"overwritten"}',
        nowMs: 999,
      );
      expect(first, isTrue);
      expect(second, isFalse);
      final rows = await db.select(db.localOutbox).get();
      expect(rows.length, 1);
      expect(rows.single.firstPayloadSource, OutboxPayloadSources.fixedPayload);
      expect(rows.single.frozenPayloadJson, '{"content":"hi-p1"}');
      expect(rows.single.createdAtMs, 100);
    });

    test(
      'listPendingForRecovery returns only queued/sending sorted by created_at',
      () async {
        await enqueue(
          'p-queued-late',
          createdAtMs: 300,
          state: OutboxDeliveryStates.queuedLocal,
        );
        await enqueue(
          'p-sending',
          createdAtMs: 100,
          state: OutboxDeliveryStates.sendingToGateway,
        );
        await enqueue(
          'p-accepted',
          createdAtMs: 150,
          state: OutboxDeliveryStates.acceptedByGateway,
        );
        await enqueue(
          'p-submitted',
          createdAtMs: 160,
          state: OutboxDeliveryStates.submitted,
        );
        await enqueue(
          'p-failed',
          createdAtMs: 170,
          state: OutboxDeliveryStates.failed,
        );
        await enqueue(
          'p-withdrawn',
          createdAtMs: 180,
          state: OutboxDeliveryStates.withdrawn,
        );
        await enqueue('p-other-host', h: 'host-other', createdAtMs: 50);

        final pending = await outbox.listPendingForRecovery(hostId: hostId);
        expect(pending.map((r) => r.promptId).toList(), [
          'p-sending',
          'p-queued-late',
        ]);
      },
    );

    test('transitionState CAS succeeds only from expected state', () async {
      await enqueue('p1');
      final ok = await outbox.transitionState(
        hostId: hostId,
        promptId: 'p1',
        fromState: OutboxDeliveryStates.queuedLocal,
        toState: OutboxDeliveryStates.sendingToGateway,
        nowMs: 200,
        jobId: 'job-1',
      );
      expect(ok, isTrue);
      var row = await outbox.getByPromptId(hostId: hostId, promptId: 'p1');
      expect(row!.deliveryState, OutboxDeliveryStates.sendingToGateway);
      expect(row.jobId, 'job-1');
      expect(row.updatedAtMs, 200);

      // 旧状态不匹配 -> false 且不覆盖。
      final stale = await outbox.transitionState(
        hostId: hostId,
        promptId: 'p1',
        fromState: OutboxDeliveryStates.queuedLocal,
        toState: OutboxDeliveryStates.failed,
        nowMs: 300,
        lastErrorCode: 50001,
      );
      expect(stale, isFalse);
      row = await outbox.getByPromptId(hostId: hostId, promptId: 'p1');
      expect(row!.deliveryState, OutboxDeliveryStates.sendingToGateway);
      expect(row.lastErrorCode, isNull);

      final accepted = await outbox.transitionState(
        hostId: hostId,
        promptId: 'p1',
        fromState: OutboxDeliveryStates.sendingToGateway,
        toState: OutboxDeliveryStates.acceptedByGateway,
        nowMs: 400,
      );
      expect(accepted, isTrue);
      row = await outbox.getByPromptId(hostId: hostId, promptId: 'p1');
      expect(row!.deliveryState, OutboxDeliveryStates.acceptedByGateway);
    });

    test(
      'countUnsyncedForUser counts only non-terminal rows of that user',
      () async {
        await enqueue('p1', createdAtMs: 1);
        await enqueue(
          'p2',
          createdAtMs: 2,
          state: OutboxDeliveryStates.sendingToGateway,
        );
        await enqueue(
          'p3',
          createdAtMs: 3,
          state: OutboxDeliveryStates.acceptedByGateway,
        );
        await enqueue(
          'p4',
          createdAtMs: 4,
          state: OutboxDeliveryStates.submitted,
        );
        await enqueue('p5', createdAtMs: 5, state: OutboxDeliveryStates.failed);
        await enqueue('p6', createdAtMs: 6, o: 'u_bob');
        expect(
          await outbox.countUnsyncedForUser(
            hostId: hostId,
            ownerUserKey: owner,
          ),
          3,
        );
      },
    );

    test(
      'reopen file-backed sqlite restores outbox and draft blobs/updates',
      () async {
        final dir = Directory.systemTemp.createTempSync('kimi_db_reopen_');
        final file = File('${dir.path}/app.sqlite');
        try {
          final db1 = AppDatabase(NativeDatabase(file));
          final repo1 = DraftRepository(db1);
          final outbox1 = LocalOutboxRepository(db1);
          await repo1.saveDraftSnapshot(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
            roomKey: 'personal:$owner:$scope',
            plainTextPreview: 'persisted',
            snapshotBlob: bytesOf([1, 2, 3, 4]),
            nowMs: 1000,
          );
          await repo1.appendLocalUpdates(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
            updates: [
              [5],
              [6],
            ],
            nowMs: 1100,
          );
          await outbox1.enqueue(
            hostId: hostId,
            promptId: 'p-persist',
            ownerUserKey: owner,
            scopeKey: scope,
            firstPayloadSource: OutboxPayloadSources.consumeRoom,
            frozenPayloadJson: '{"content":"persist"}',
            nowMs: 1200,
            deliveryState: OutboxDeliveryStates.sendingToGateway,
          );
          await db1.close();

          final db2 = AppDatabase(NativeDatabase(file));
          try {
            final repo2 = DraftRepository(db2);
            final outbox2 = LocalOutboxRepository(db2);
            final state = await repo2.getDraftState(
              hostId: hostId,
              ownerUserKey: owner,
              scopeKey: scope,
            );
            expect(state!.snapshotBlob, [1, 2, 3, 4]);
            expect(state.plainTextPreview, 'persisted');
            final updates = await repo2.loadLocalUpdates(
              hostId: hostId,
              ownerUserKey: owner,
              scopeKey: scope,
            );
            expect(updates.map((e) => e.updateBlob.single).toList(), [5, 6]);
            final pending = await outbox2.listPendingForRecovery(
              hostId: hostId,
            );
            expect(pending.map((r) => r.promptId).toList(), ['p-persist']);
            expect(pending.single.frozenPayloadJson, '{"content":"persist"}');
          } finally {
            await db2.close();
          }
        } finally {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        }
      },
    );
  });

  group('A/B 清理红线与主机删除', () {
    Future<void> seedAllATablesFor({
      required String h,
      required String o,
      required String s,
    }) async {
      await drafts.saveDraftSnapshot(
        hostId: h,
        ownerUserKey: o,
        scopeKey: s,
        roomKey: 'personal:$o:$s',
        plainTextPreview: 'draft-$h',
        snapshotBlob: bytesOf([1]),
        nowMs: 1000,
      );
      await drafts.appendLocalUpdates(
        hostId: h,
        ownerUserKey: o,
        scopeKey: s,
        updates: [
          [2],
        ],
        nowMs: 1100,
      );
      await attachments.upsertAttachment(
        attachmentRow(h: h, o: o, s: s, attId: 'att_$h'),
      );
      await outbox.enqueue(
        hostId: h,
        promptId: 'prompt_$h',
        ownerUserKey: o,
        scopeKey: s,
        firstPayloadSource: OutboxPayloadSources.fixedPayload,
        frozenPayloadJson: '{}',
        nowMs: 1200,
      );
      await hosts.upsertHost(
        hostId: h,
        name: 'Host $h',
        mode: HostModes.gateway,
        nowMs: 1000,
      );
      await settings.upsertSetting(
        key: 'theme',
        ownerUserKey: o,
        hostId: h,
        value: 'dark',
        nowMs: 1000,
      );
      await cursors.upsertCursor(
        hostId: h,
        ownerUserKey: o,
        sessionId: s,
        agentId: 'main',
        cursor: 'c1',
        nowMs: 1000,
      );
    }

    Future<void> seedBTablesFor(String h) async {
      await db
          .into(db.cachedProjects)
          .insert(
            CachedProjectsCompanion.insert(
              hostId: h,
              workspaceId: 'ws-$h',
              payloadJson: '{"id":"ws"}',
              updatedAtMs: 1000,
            ),
          );
      await db
          .into(db.cachedSessions)
          .insert(
            CachedSessionsCompanion.insert(
              hostId: h,
              sessionId: 's-$h',
              workspaceId: Value('ws-$h'),
              title: const Value('Session'),
              payloadJson: '{"id":"s"}',
              updatedAtMs: 1000,
            ),
          );
      await db
          .into(db.cachedTurns)
          .insert(
            CachedTurnsCompanion.insert(
              hostId: h,
              sessionId: 's-$h',
              agentId: 'main',
              turnId: 't-$h',
              ordinal: 1,
              payloadJson: '{"id":"t"}',
              updatedAtMs: 1000,
            ),
          );
    }

    test(
      'clearRebuildableCache wipes B tables and leaves all A tables intact',
      () async {
        await seedAllATablesFor(h: hostId, o: owner, s: scope);
        await seedBTablesFor(hostId);

        await maintenance.clearRebuildableCache();

        expect(await db.select(db.cachedProjects).get(), isEmpty);
        expect(await db.select(db.cachedSessions).get(), isEmpty);
        expect(await db.select(db.cachedTurns).get(), isEmpty);

        // A 类全部完好。
        expect(
          await drafts.getDraftState(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isNotNull,
        );
        expect(
          (await drafts.loadLocalUpdates(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          )).length,
          1,
        );
        expect(
          (await attachments.listForScope(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          )).length,
          1,
        );
        expect((await outbox.listPendingForRecovery(hostId: hostId)).length, 1);
        expect(await hosts.getHost(hostId), isNotNull);
        expect(
          await settings.getSetting(
            key: 'theme',
            ownerUserKey: owner,
            hostId: hostId,
          ),
          'dark',
        );
        expect(
          await cursors.getCursor(
            hostId: hostId,
            ownerUserKey: owner,
            sessionId: scope,
            agentId: 'main',
          ),
          isNotNull,
        );
      },
    );

    test(
      'clearRebuildableCache(hostId) only clears that host B cache',
      () async {
        await seedBTablesFor('host-a');
        await seedBTablesFor('host-b');
        await maintenance.clearRebuildableCache(hostId: 'host-a');
        final projects = await db.select(db.cachedProjects).get();
        expect(projects.map((p) => p.hostId).toList(), ['host-b']);
        expect(
          (await db.select(db.cachedSessions).get())
              .map((s) => s.hostId)
              .toList(),
          ['host-b'],
        );
        expect(
          (await db.select(db.cachedTurns).get()).map((t) => t.hostId).toList(),
          ['host-b'],
        );
      },
    );

    test('deleteHostProfile default keeps drafts/attachments/outbox, removes B cache', () async {
      await seedAllATablesFor(h: hostId, o: owner, s: scope);
      await seedBTablesFor(hostId);
      await hosts.upsertHost(
        hostId: 'other-host',
        name: 'Other',
        mode: HostModes.direct,
        nowMs: 1000,
      );

      final deleted = await hosts.deleteHostProfile(hostId);
      expect(deleted, isTrue);
      expect(await hosts.getHost(hostId), isNull);
      expect(await db.select(db.cachedProjects).get(), isEmpty);
      expect(await db.select(db.cachedSessions).get(), isEmpty);
      expect(await db.select(db.cachedTurns).get(), isEmpty);

      expect(
        await drafts.getDraftState(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        ),
        isNotNull,
      );
      expect(
        (await drafts.loadLocalUpdates(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        )).length,
        1,
      );
      expect(
        (await attachments.listForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        )).length,
        1,
      );
      expect((await outbox.listPendingForRecovery(hostId: hostId)).length, 1);
    });

    test(
      'deleteHostProfile purgeDrafts=true removes host A draft assets',
      () async {
        await seedAllATablesFor(h: hostId, o: owner, s: scope);
        await hosts.deleteHostProfile(hostId, purgeDrafts: true);
        expect(
          await drafts.getDraftState(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isNull,
        );
        expect(
          await drafts.loadLocalUpdates(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isEmpty,
        );
        expect(
          await attachments.listForScope(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isEmpty,
        );
        expect(await outbox.listPendingForRecovery(hostId: hostId), isEmpty);
      },
    );

    test(
      'countUnsyncedAssets counts active drafts and non-terminal outbox',
      () async {
        await seedDraft(s: 's1:a:main');
        await seedDraft(s: 's2:a:main');
        await seedDraft(s: 'n:w1:draft1');
        await drafts.markDraftBound(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: 'n:w1:draft1',
          sessionId: 'bound-session',
          nowMs: 5000,
        );
        await outbox.enqueue(
          hostId: hostId,
          promptId: 'p1',
          ownerUserKey: owner,
          scopeKey: 's1:a:main',
          firstPayloadSource: OutboxPayloadSources.fixedPayload,
          frozenPayloadJson: '{}',
          nowMs: 1,
        );
        await outbox.enqueue(
          hostId: hostId,
          promptId: 'p2',
          ownerUserKey: owner,
          scopeKey: 's1:a:main',
          firstPayloadSource: OutboxPayloadSources.fixedPayload,
          frozenPayloadJson: '{}',
          nowMs: 2,
          deliveryState: OutboxDeliveryStates.acceptedByGateway,
        );
        await outbox.enqueue(
          hostId: hostId,
          promptId: 'p3',
          ownerUserKey: owner,
          scopeKey: 's1:a:main',
          firstPayloadSource: OutboxPayloadSources.fixedPayload,
          frozenPayloadJson: '{}',
          nowMs: 3,
          deliveryState: OutboxDeliveryStates.submitted,
        );
        final counts = await maintenance.countUnsyncedAssets();
        expect(counts.unsyncedDrafts, 2);
        expect(counts.pendingOutbox, 2);
      },
    );
  });

  group('DraftAttachmentFiles 私有表', () {
    test(
      'upsert and read stores relative paths and private upload fields',
      () async {
        await attachments.upsertAttachment(
          attachmentRow(
            attId: 'att_01',
            originalPath: 'draft_attachments/hash1/att_01.jpg',
            editedPath: 'draft_attachments/hash1/att_01_edit.jpg',
            uploadState: AttachmentUploadStates.readyUpstream,
            customName: '按钮截图',
          ),
        );
        final row = await attachments.getAttachment(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          attId: 'att_01',
        );
        expect(row, isNotNull);
        expect(row!.originalLocalPath, 'draft_attachments/hash1/att_01.jpg');
        expect(row.editedLocalPath, 'draft_attachments/hash1/att_01_edit.jpg');
        expect(row.thumbLocalPath, 'draft_attachments/abc/att_01_thumb.jpg');
        expect(row.kind, 'image');
        expect(row.name, 'photo.jpg');
        expect(row.customName, '按钮截图');
        expect(row.mimeType, 'image/jpeg');
        expect(row.size, 12345);
        expect(row.width, 800);
        expect(row.height, 600);
        expect(row.exifOriented, isTrue);
        expect(row.compressed, isFalse);
        expect(row.clientFileId, 'cf_att_01');
        expect(row.uploadState, AttachmentUploadStates.readyUpstream);
        expect(row.upstreamFileId, 'file_upstream_1');
        expect(row.expiresAtMs, 9999999999);
        expect(row.updatedAtMs, 2000);
      },
    );

    test(
      'upsertAttachments updates existing row on same primary key',
      () async {
        await attachments.upsertAttachment(attachmentRow(attId: 'att_01'));
        await attachments.upsertAttachments([
          DraftAttachmentFilesCompanion.insert(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
            attId: 'att_01',
            originalLocalPath: 'draft_attachments/hash1/att_01.jpg',
            kind: 'image',
            name: 'photo.jpg',
            mimeType: 'image/jpeg',
            size: 12345,
            clientFileId: 'cf_att_01',
            uploadState: AttachmentUploadStates.uploading,
            updatedAtMs: 3000,
          ),
          attachmentRow(attId: 'att_02'),
        ]);
        final map = await attachments.listForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(map.keys.toSet(), {'att_01', 'att_02'});
        expect(map['att_01']!.uploadState, AttachmentUploadStates.uploading);
        expect(map['att_01']!.updatedAtMs, 3000);
      },
    );

    test(
      'listByAttIds batch loads requested ids in map for order assembly',
      () async {
        await attachments.upsertAttachments([
          attachmentRow(attId: 'att_a'),
          attachmentRow(attId: 'att_b'),
          attachmentRow(attId: 'att_c'),
        ]);
        final order = ['att_c', 'att_a'];
        final map = await attachments.listByAttIds(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          attIds: order,
        );
        expect(map.keys.toSet(), {'att_a', 'att_c'});
        final assembled = [for (final id in order) map[id]!.attId];
        expect(assembled, ['att_c', 'att_a']);
        expect(
          await attachments.listByAttIds(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
            attIds: const [],
          ),
          isEmpty,
        );
      },
    );

    test(
      'attachments are isolated by scope and delete works by attId/scope',
      () async {
        await attachments.upsertAttachments([
          attachmentRow(attId: 'att_1'),
          attachmentRow(attId: 'att_2'),
          attachmentRow(attId: 'att_1', s: 's:other:a:main'),
        ]);
        await attachments.deleteAttachment(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
          attId: 'att_1',
        );
        final map = await attachments.listForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(map.keys.toSet(), {'att_2'});
        // 其他 scope 不受影响。
        final other = await attachments.listForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: 's:other:a:main',
        );
        expect(other.keys.toSet(), {'att_1'});

        final removed = await attachments.deleteForScope(
          hostId: hostId,
          ownerUserKey: owner,
          scopeKey: scope,
        );
        expect(removed, 1);
        expect(
          await attachments.listForScope(
            hostId: hostId,
            ownerUserKey: owner,
            scopeKey: scope,
          ),
          isEmpty,
        );
      },
    );
  });

  group('HostProfile / Settings / ReadCursor', () {
    test('host profile CRUD and listing order', () async {
      await hosts.upsertHost(
        hostId: 'h1',
        name: 'First',
        mode: HostModes.gateway,
        lanBaseUrl: 'http://192.168.1.2:18800',
        nowMs: 100,
      );
      await hosts.upsertHost(
        hostId: 'h2',
        name: 'Second',
        mode: HostModes.direct,
        pinned: true,
        nowMs: 200,
      );
      final list = await hosts.listHosts();
      expect(list.map((h) => h.hostId).toList(), ['h2', 'h1']);
      expect(list[0].mode, HostModes.direct);
      expect(list[1].lanBaseUrl, 'http://192.168.1.2:18800');

      await hosts.upsertHost(
        hostId: 'h1',
        name: 'First Renamed',
        mode: HostModes.gateway,
        activeBaseUrl: 'https://gw.example.com',
        nowMs: 300,
      );
      final updated = await hosts.getHost('h1');
      expect(updated!.name, 'First Renamed');
      expect(updated.createdAtMs, 100);
      expect(updated.updatedAtMs, 300);
      expect(updated.lanBaseUrl, 'http://192.168.1.2:18800');
      expect(updated.activeBaseUrl, 'https://gw.example.com');
    });

    test(
      'settings isolate by key, owner and host, and support global host',
      () async {
        await settings.upsertSetting(
          key: 'composer.running_send_mode',
          ownerUserKey: owner,
          value: 'steer',
          nowMs: 100,
        );
        await settings.upsertSetting(
          key: 'composer.running_send_mode',
          ownerUserKey: 'u_bob',
          value: 'queue',
          nowMs: 100,
        );
        await settings.upsertSetting(
          key: 'composer.running_send_mode',
          ownerUserKey: owner,
          hostId: hostId,
          value: 'queue',
          nowMs: 100,
        );
        expect(
          await settings.getSetting(
            key: 'composer.running_send_mode',
            ownerUserKey: owner,
          ),
          'steer',
        );
        expect(
          await settings.getSetting(
            key: 'composer.running_send_mode',
            ownerUserKey: 'u_bob',
          ),
          'queue',
        );
        expect(
          await settings.getSetting(
            key: 'composer.running_send_mode',
            ownerUserKey: owner,
            hostId: hostId,
          ),
          'queue',
        );
        expect(
          await settings.getSetting(key: 'missing', ownerUserKey: owner),
          isNull,
        );

        await settings.upsertSetting(
          key: 'composer.running_send_mode',
          ownerUserKey: owner,
          value: 'queue',
          nowMs: 200,
        );
        expect(
          await settings.getSetting(
            key: 'composer.running_send_mode',
            ownerUserKey: owner,
          ),
          'queue',
        );
        await settings.deleteSetting(
          key: 'composer.running_send_mode',
          ownerUserKey: owner,
        );
        expect(
          await settings.getSetting(
            key: 'composer.running_send_mode',
            ownerUserKey: owner,
          ),
          isNull,
        );
      },
    );

    test('read cursors are isolated by host/owner/session/agent', () async {
      await cursors.upsertCursor(
        hostId: hostId,
        ownerUserKey: owner,
        sessionId: 's1',
        agentId: 'main',
        cursor: 'c-main',
        headMarkerJson: '{"rev":1}',
        nowMs: 100,
      );
      await cursors.upsertCursor(
        hostId: hostId,
        ownerUserKey: owner,
        sessionId: 's1',
        agentId: 'btw-1',
        cursor: 'c-btw',
        nowMs: 100,
      );
      await cursors.upsertCursor(
        hostId: hostId,
        ownerUserKey: 'u_bob',
        sessionId: 's1',
        agentId: 'main',
        cursor: 'c-bob',
        nowMs: 100,
      );

      final main = await cursors.getCursor(
        hostId: hostId,
        ownerUserKey: owner,
        sessionId: 's1',
        agentId: 'main',
      );
      expect(main!.cursor, 'c-main');
      expect(main.headMarkerJson, '{"rev":1}');
      expect(
        (await cursors.getCursor(
          hostId: hostId,
          ownerUserKey: owner,
          sessionId: 's1',
          agentId: 'btw-1',
        ))!.cursor,
        'c-btw',
      );
      expect(
        (await cursors.getCursor(
          hostId: hostId,
          ownerUserKey: 'u_bob',
          sessionId: 's1',
          agentId: 'main',
        ))!.cursor,
        'c-bob',
      );

      await cursors.upsertCursor(
        hostId: hostId,
        ownerUserKey: owner,
        sessionId: 's1',
        agentId: 'main',
        cursor: 'c-main-2',
        nowMs: 200,
      );
      expect(
        (await cursors.getCursor(
          hostId: hostId,
          ownerUserKey: owner,
          sessionId: 's1',
          agentId: 'main',
        ))!.cursor,
        'c-main-2',
      );
      await cursors.deleteCursor(
        hostId: hostId,
        ownerUserKey: owner,
        sessionId: 's1',
        agentId: 'main',
      );
      expect(
        await cursors.getCursor(
          hostId: hostId,
          ownerUserKey: owner,
          sessionId: 's1',
          agentId: 'main',
        ),
        isNull,
      );
    });
  });
}
